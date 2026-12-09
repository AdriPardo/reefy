import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'package:reefy/game/playfield_layout.dart';
import 'package:reefy/game/playfield_palette.dart';
import 'package:reefy/game/presentation.dart';
import 'package:reefy/rules/adaptive_pace.dart';
import 'package:reefy/rules/belt_object.dart';
import 'package:reefy/rules/classification.dart';
import 'package:reefy/rules/object_color.dart';
import 'package:reefy/rules/round.dart';
import 'package:reefy/rules/round_event.dart';
import 'package:reefy/rules/round_snapshot.dart';
import 'package:reefy/rules/tap_guard.dart';

/// Short texts the playfield floats over the action. The shell passes
/// translated strings; the defaults are English.
class PlayfieldLabels {
  const PlayfieldLabels({
    this.perfect = 'PERFECT',
    this.fever = 'FEVER!',
    this.dodged = 'DODGED',
    this.coin = '+1 coin',
    this.swap = 'SWAP!',
  });

  final String perfect;
  final String fever;
  final String dodged;
  final String coin;

  /// Shown over two containers that are about to trade places.
  final String swap;
}

/// Flame playfield for one round.
///
/// Drawing and pointer routing live here. Score, lives, and which object is
/// the lead live on [round]. A long frame is clamped so one hitch cannot shove
/// every object off the belt. Feedback never locks the next press.
class ReefyPlayfield extends FlameGame {
  ReefyPlayfield({
    Round? round,
    Presentation? presentation,
    PlayfieldLabels labels = const PlayfieldLabels(),
  }) : this._(round ?? Round(), presentation ?? Presentation.classic, labels);

  ReefyPlayfield._(this.round, this.presentation, this.labels)
    : style = PlayfieldStyle(presentation),
      hud = ValueNotifier<RoundSnapshot>(_capture(round));

  final Round round;
  final Presentation presentation;
  final PlayfieldStyle style;
  final PlayfieldLabels labels;

  /// Score, lives, and game over. The shell listens. The screen disposes it.
  final ValueNotifier<RoundSnapshot> hud;

  /// When true, a pulsing marker shows which container the lead object needs.
  bool guide = false;

  /// When true (the system asked to reduce motion), swapping containers jump
  /// straight to their new places and the warning does not shake or pulse.
  bool reduceMotion = false;

  static const double _maxFrameStep = 0.1;
  static const double _feedbackSeconds = 0.32;
  static const double _morphSeconds = 0.45;
  static const double _swapSeconds = 0.5;

  final TapGuard _taps = TapGuard();
  final Map<ObjectColor, double> _positiveUntil = <ObjectColor, double>{};
  final Map<ObjectColor, double> _negativeUntil = <ObjectColor, double>{};
  final Map<ObjectColor, double> _bumpAt = <ObjectColor, double>{};
  final Map<int, double> _spawnedAt = <int, double>{};

  PlayfieldLayout? _layout;
  PlayfieldLayout? _fromLayout;
  double _morphStart = -10;
  double _layoutW = double.nan;
  double _layoutH = double.nan;
  int _layoutBins = -1;
  int _layoutLanes = -1;
  double _clock = 0;
  double _missUntil = 0;
  double _shake = 0;
  int _seenEventSerial = 0;

  /// Where each of the two swapping containers stood when the swap began.
  final Map<ObjectColor, BinFrame> _swapFrom = <ObjectColor, BinFrame>{};
  double _swapStart = -10;

  double get clock => _clock;

  /// The layout the round is heading to. Bins and belts ease toward it.
  PlayfieldLayout get layout {
    final double width = hasLayout ? canvasSize.x : 0;
    final double height = hasLayout ? canvasSize.y : 0;
    final int bins = round.activeColors;
    final int lanes = round.lanes;
    final PlayfieldLayout? cached = _layout;
    if (cached != null &&
        _layoutW == width &&
        _layoutH == height &&
        _layoutBins == bins &&
        _layoutLanes == lanes) {
      return cached;
    }
    final bool sizeChanged = _layoutW != width || _layoutH != height;
    if (cached != null && !sizeChanged) {
      _fromLayout = cached;
      _morphStart = _clock;
    } else {
      _fromLayout = null;
    }
    _layoutW = width;
    _layoutH = height;
    _layoutBins = bins;
    _layoutLanes = lanes;
    final PlayfieldLayout created = PlayfieldLayout(
      width,
      height,
      bins: bins,
      lanes: lanes,
    );
    _layout = created;
    return created;
  }

  double get _morphT {
    if (_fromLayout == null) {
      return 1;
    }
    final double t = ((_clock - _morphStart) / _morphSeconds).clamp(0.0, 1.0);
    return _easeOutBack(t);
  }

  /// Belt rectangle of [lane] as drawn this frame.
  Rect laneRect(int lane) {
    final PlayfieldLayout to = layout;
    final Rect target = to.lanes[lane.clamp(0, to.laneCount - 1)];
    final PlayfieldLayout? from = _fromLayout;
    final double t = _morphT;
    if (from == null || t >= 1) {
      return target;
    }
    final Rect start = lane < from.laneCount
        ? from.lanes[lane]
        : from.lanes[from.laneCount - 1];
    return Rect.lerp(start, target, t)!;
  }

  /// Container frame for [color] as drawn this frame. Inactive colors have
  /// zero width. A container follows its color's place in [Round.binOrder].
  BinFrame binFrameFor(ObjectColor color) {
    final PlayfieldLayout to = layout;
    final int slot = round.slotOf(color);
    if (slot < 0 || slot >= to.frames.length) {
      final BinFrame last = to.frames.last;
      return BinFrame(left: last.right, top: last.top, width: 0, height: 0);
    }
    final BinFrame target = to.frames[slot];
    var frame = target;
    final PlayfieldLayout? from = _fromLayout;
    final double t = _morphT;
    if (from != null && t < 1) {
      final BinFrame start = slot < from.frames.length
          ? from.frames[slot]
          : BinFrame(
              left: from.frames.last.right,
              top: target.top,
              width: 0,
              height: target.height,
            );
      frame = BinFrame.lerp(start, target, t.clamp(0.0, 1.0));
    }
    final BinFrame? swapFrom = _swapFrom[color];
    if (swapFrom == null || reduceMotion) {
      return frame;
    }
    final double u = ((_clock - _swapStart) / _swapSeconds).clamp(0.0, 1.0);
    if (u >= 1) {
      return frame;
    }
    // Both slide across; the one heading right hops over the other.
    final BinFrame moved = BinFrame.lerp(swapFrom, frame, _easeInOut(u));
    final double hop =
        (swapFrom.left < frame.left ? -0.32 : 0.08) *
        frame.height *
        math.sin(u * math.pi);
    return BinFrame(
      left: moved.left,
      top: moved.top + hop,
      width: moved.width,
      height: moved.height,
    );
  }

  /// True while [color]'s container is one of the two about to swap.
  bool swapPending(ObjectColor color) {
    final (ObjectColor, ObjectColor)? pending = round.pendingSwap;
    return pending != null && (pending.$1 == color || pending.$2 == color);
  }

  bool get showMissFlash => _clock < _missUntil;

  /// Horizontal belt shake. Containers are not moved, so taps stay put.
  double get shakeOffset {
    if (_shake <= 0) {
      return 0;
    }
    return math.sin(_clock * 46) * 6 * _shake;
  }

  bool binPositive(ObjectColor color) => _clock < (_positiveUntil[color] ?? 0);

  bool binNegative(ObjectColor color) => _clock < (_negativeUntil[color] ?? 0);

  /// 0 at rest, up to 1 right after an object lands in the bin.
  double binBump(ObjectColor color) {
    final double at = _bumpAt[color] ?? -10;
    final double age = _clock - at;
    if (age < 0 || age > 0.35) {
      return 0;
    }
    return math.sin((age / 0.35) * math.pi) * (1 - age / 0.35 * 0.5);
  }

  @override
  Color backgroundColor() => presentation.backgroundBottom;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    // World (0, 0) is the top-left of the canvas, matching the layout.
    camera.viewfinder.anchor = Anchor.topLeft;
    world.add(_Backdrop());
    world.add(_Conveyor());
    world.add(_BeltObjects());
    for (final ObjectColor color in ObjectColor.values) {
      world.add(_ColorBin(color));
    }
    world.add(_Guide());
    world.add(_SwapCue());
    round.begin();
    _noteSpawns();
    _placeBins();
    _publish();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _layout = null;
    _fromLayout = null;
    _placeBins();
  }

  @override
  void update(double dt) {
    // A paused round does not advance belt time. Passing 0 keeps the tree
    // mounted without moving stripes, spawns, or feedback clocks.
    if (round.isPaused) {
      super.update(0);
      return;
    }
    final double step = dt > _maxFrameStep ? _maxFrameStep : dt;
    if (step > 0) {
      _clock += step;
      if (_shake > 0) {
        _shake -= step * 3;
        if (_shake < 0) {
          _shake = 0;
        }
      }
      if (!round.isGameOver) {
        final int livesBefore = round.lives;
        final int serialBefore = round.eventSerial;
        final int unlockBefore = round.unlockSerial;
        final bool feverBefore = round.feverActive;
        final int swapBefore = round.swapSerial;
        final int warningBefore = round.swapWarningSerial;
        final (ObjectColor, ObjectColor)? pending = round.pendingSwap;
        final Map<ObjectColor, BinFrame> before = <ObjectColor, BinFrame>{
          if (pending != null && hasLayout) ...<ObjectColor, BinFrame>{
            pending.$1: binFrameFor(pending.$1),
            pending.$2: binFrameFor(pending.$2),
          },
        };
        round.tick(step);
        _noteSpawns();
        if (round.swapSerial != swapBefore) {
          _swapFrom
            ..clear()
            ..addAll(before);
          _swapStart = _clock;
        }
        if (round.lives != livesBefore) {
          _missUntil = _clock + _feedbackSeconds;
          _shake = 1;
        }
        if (round.eventSerial != serialBefore &&
            round.lives == livesBefore &&
            round.lastEvent == RoundEvent.dodged &&
            hasLayout) {
          // A bomb left the belt untouched.
          _floatText(
            labels.dodged,
            layout.width / 2,
            layout.beltBottom - 8,
            color: PlayfieldPalette.mist,
            size: 18,
          );
        }
        if (round.eventSerial != serialBefore ||
            round.unlockSerial != unlockBefore ||
            round.swapSerial != swapBefore ||
            round.swapWarningSerial != warningBefore ||
            round.feverActive != feverBefore) {
          _publish();
        }
      }
      _placeBins();
    }
    super.update(step);
  }

  /// Classifies the lead object on the first down of [pointerId].
  ///
  /// A repeated down for the same pointer is ignored. The release of that
  /// pointer, or a different pointer, can classify again on the same frame
  /// the previous object left. Nothing here waits for the flash to finish.
  void pressContainer(int pointerId, ObjectColor color) {
    if (!_taps.accept(pointerId) || round.status != RoundStatus.playing) {
      return;
    }
    if (color.index >= round.activeColors) {
      return;
    }
    final BeltObject? lead = round.lead;
    final ObjectColor? leadColor = lead?.color;
    final ObjectKind? leadKind = lead?.kind;
    final ClassificationResult result = round.classify(color);
    if (result.verdict == ClassificationVerdict.correct) {
      _flash(color, positive: true);
      _launch(result, leadColor ?? color, leadKind ?? ObjectKind.normal, color);
    } else if (result.verdict == ClassificationVerdict.wrong) {
      _flash(color, positive: false);
      _shake = 1;
      _missUntil = _clock + _feedbackSeconds;
    }
    _noteSpawns();
    _publish();
  }

  /// Freezes the round. False when it is not playing.
  bool pauseRound() {
    final bool paused = round.pause();
    if (paused) {
      _publish();
    }
    return paused;
  }

  /// Continues a paused round. False from any other status.
  bool resumeRound() {
    final bool resumed = round.resume();
    if (resumed) {
      _publish();
    }
    return resumed;
  }

  /// Pushes the current round numbers to the HUD after a booster or continue.
  void syncHud() {
    _noteSpawns();
    _publish();
  }

  void releasePointer(int pointerId) {
    _taps.release(pointerId);
  }

  /// New round in place: 0 points, full lives, a new opening object.
  void restart({PaceConfig? pace}) {
    round.restart(pace: pace);
    _taps.clear();
    _positiveUntil.clear();
    _negativeUntil.clear();
    _bumpAt.clear();
    _missUntil = 0;
    _shake = 0;
    _spawnedAt.clear();
    _swapFrom.clear();
    _swapStart = -10;
    _layout = null;
    _fromLayout = null;
    _seenEventSerial = 0;
    _noteSpawns();
    final List<_Transient> transient = world.children
        .whereType<_Transient>()
        .toList();
    for (final _Transient component in transient) {
      component.removeFromParent();
    }
    _publish();
  }

  void _flash(ObjectColor color, {required bool positive}) {
    final double until = _clock + _feedbackSeconds;
    if (positive) {
      _positiveUntil[color] = until;
      _negativeUntil.remove(color);
    } else {
      _negativeUntil[color] = until;
      _positiveUntil.remove(color);
    }
  }

  void _launch(
    ClassificationResult result,
    ObjectColor objectColor,
    ObjectKind kind,
    ObjectColor bin,
  ) {
    if (!hasLayout) {
      return;
    }
    final PlayfieldLayout frame = layout;
    final Offset from = Offset(
      laneRect(result.lane).center.dx,
      frame.objectCenterY(result.position, round.config.beltLength),
    );
    final BinFrame target = binFrameFor(bin);
    final Offset to = Offset(target.centerX, target.top + target.height * 0.2);
    world.add(
      _FlyingObject(
        from: from,
        to: to,
        size: frame.objectSize,
        color: kind == ObjectKind.wild ? bin : objectColor,
        onArrive: () => _arrive(bin, to, result),
      ),
    );
  }

  void _arrive(ObjectColor bin, Offset at, ClassificationResult result) {
    _bumpAt[bin] = _clock;
    world.add(
      _Burst(
        origin: at,
        color: PlayfieldPalette.fill(bin),
        count: result.perfect || result.milestone ? 18 : 11,
        power: result.perfect ? 1.4 : 1,
      ),
    );
    final double x = at.dx;
    final double y = at.dy - 6;
    _floatText(
      '+${result.pointsAwarded}',
      x,
      y,
      color: round.feverActive ? PlayfieldPalette.gold : PlayfieldPalette.cream,
      size: 26,
    );
    var lift = 30.0;
    if (result.perfect) {
      _floatText(
        labels.perfect,
        x,
        y - lift,
        color: PlayfieldPalette.gold,
        size: 18,
      );
      lift += 24;
    }
    if (result.milestone) {
      _floatText(
        'x${result.multiplier}',
        layout.width / 2,
        layout.beltTop + layout.beltHeight * 0.42,
        color: PlayfieldPalette.gold,
        size: 64,
        life: 0.8,
      );
    }
    if (result.feverStarted) {
      _floatText(
        labels.fever,
        layout.width / 2,
        layout.beltTop + layout.beltHeight * 0.3,
        color: PlayfieldPalette.coral,
        size: 48,
        life: 1,
      );
    }
    if (result.kind == ObjectKind.coin) {
      _floatText(
        labels.coin,
        x,
        y - lift,
        color: PlayfieldPalette.gold,
        size: 16,
      );
    }
  }

  void _floatText(
    String text,
    double x,
    double y, {
    required Color color,
    required double size,
    double life = 0.6,
  }) {
    if (!hasLayout) {
      return;
    }
    world.add(
      _FloatingText(
        text: text,
        x: x,
        y: y,
        color: color,
        size: size,
        life: life,
      ),
    );
  }

  void _noteSpawns() {
    final Set<int> live = <int>{};
    for (final BeltObject object in round.objects) {
      live.add(object.id);
      _spawnedAt.putIfAbsent(object.id, () => _clock);
    }
    _spawnedAt.removeWhere((int id, double _) => !live.contains(id));
  }

  double _objectScale(int id) {
    final double age = _clock - (_spawnedAt[id] ?? _clock);
    final double t = (age / 0.22).clamp(0.0, 1.0);
    return 0.4 + 0.6 * _easeOutBack(t);
  }

  void _placeBins() {
    if (!hasLayout || canvasSize.x <= 0 || canvasSize.y <= 0) {
      return;
    }
    for (final _ColorBin bin in world.children.whereType<_ColorBin>()) {
      final BinFrame rect = binFrameFor(bin.color);
      bin.position.setValues(rect.left, rect.top);
      bin.size.setValues(rect.width, rect.height);
    }
  }

  void _publish() {
    _seenEventSerial = round.eventSerial;
    final RoundSnapshot next = _capture(round);
    if (next == hud.value) {
      return;
    }
    hud.value = next;
  }

  /// Serial of the latest round event pushed to the HUD.
  int get publishedEventSerial => _seenEventSerial;
}

double _easeInOut(double t) {
  return t < 0.5 ? 4 * t * t * t : 1 - math.pow(-2 * t + 2, 3) / 2;
}

double _easeOutBack(double t) {
  const double c1 = 1.70158;
  const double c3 = c1 + 1;
  final double x = t - 1;
  return 1 + c3 * x * x * x + c1 * x * x;
}

RoundSnapshot _capture(Round round) {
  int? next;
  for (final milestone in round.config.combos.milestones) {
    if (milestone.streak > round.combo &&
        (next == null || milestone.streak < next)) {
      next = milestone.streak;
    }
  }
  return RoundSnapshot(
    score: round.score,
    lives: round.lives,
    startingLives: round.config.startingLives,
    isGameOver: round.isGameOver,
    combo: round.combo,
    multiplier: round.multiplier,
    isPaused: round.isPaused,
    milestonesReached: round.milestonesReached,
    eventSerial: round.eventSerial,
    lastEvent: round.lastEvent,
    lastEventMilestone: round.lastEventMilestone,
    lastEventPerfect: round.lastEventPerfect,
    slowMotion: round.slowMotionActive,
    difficultyStep: round.difficultyStep,
    fever: round.feverActive,
    activeColors: round.activeColors,
    lanes: round.lanes,
    unlockSerial: round.unlockSerial,
    lastUnlock: round.lastUnlock,
    lastUnlockedKind: round.lastUnlockedKind,
    nextMilestone: next,
    swapSerial: round.swapSerial,
    swapWarningSerial: round.swapWarningSerial,
    lastUnlockKey: round.lastUnlockKey,
    lastUnlockAnnounced: round.lastUnlockAnnounced,
  );
}

/// Marker for short-lived effects that a restart clears.
mixin _Transient on Component {}

/// Field gradient, fever glow, and the red edge flash after a mistake.
class _Backdrop extends Component with HasGameReference<ReefyPlayfield> {
  _Backdrop() : super(priority: -1);

  final Paint _gradient = Paint();
  final Paint _glow = Paint();
  double _w = -1;
  double _h = -1;

  @override
  void render(Canvas canvas) {
    final double w = game.canvasSize.x;
    final double h = game.canvasSize.y;
    if (w <= 0 || h <= 0) {
      return;
    }
    if (_w != w || _h != h) {
      _w = w;
      _h = h;
      _gradient.shader = ui.Gradient.linear(Offset.zero, Offset(0, h), <Color>[
        game.presentation.background,
        game.presentation.backgroundBottom,
      ]);
    }
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), _gradient);
    if (game.round.feverActive) {
      final double pulse = 0.5 + 0.5 * math.sin(game.clock * 8);
      _glow
        ..color = PlayfieldPalette.gold.withValues(alpha: 0.18 + 0.14 * pulse)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14 + 6 * pulse;
      canvas.drawRect(Rect.fromLTWH(0, 0, w, h), _glow);
    } else if (game.showMissFlash) {
      _glow
        ..color = PlayfieldPalette.coral.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 18;
      canvas.drawRect(Rect.fromLTWH(0, 0, w, h), _glow);
    }
  }
}

class _Conveyor extends Component with HasGameReference<ReefyPlayfield> {
  _Conveyor() : super(priority: 0);

  static const double _period = 30;
  final List<double> _offsets = <double>[0, 0, 0, 0];
  final Paint _zone = Paint()..color = const Color(0x14FFFFFF);
  final Paint _inner = Paint()..color = const Color(0x33000000);

  @override
  void update(double dt) {
    if (game.round.isGameOver ||
        game.round.isPaused ||
        game.round.frozen ||
        dt <= 0) {
      return;
    }
    for (var lane = 0; lane < _offsets.length; lane++) {
      final double pixelsPerSecond =
          game.layout.objectTravel * game.round.laneSpeed(lane);
      _offsets[lane] = (_offsets[lane] + pixelsPerSecond * dt) % _period;
    }
  }

  @override
  void render(Canvas canvas) {
    final PlayfieldLayout layout = game.layout;
    if (layout.beltHeight <= 1) {
      return;
    }
    canvas.save();
    canvas.translate(game.shakeOffset, 0);
    for (var lane = 0; lane < layout.laneCount; lane++) {
      _drawBelt(canvas, layout, game.laneRect(lane), _offsets[lane]);
    }
    canvas.restore();
  }

  void _drawBelt(
    Canvas canvas,
    PlayfieldLayout layout,
    Rect rect,
    double offset,
  ) {
    if (rect.width <= 1) {
      return;
    }
    final Radius radius = Radius.circular(rect.width * 0.18);
    final RRect rail = RRect.fromRectAndRadius(rect.inflate(5), radius);
    final RRect belt = RRect.fromRectAndRadius(rect, radius);
    canvas.drawRRect(rail.shift(const Offset(0, 5)), PlayfieldPaints.shadow);
    canvas.drawRRect(rail, game.style.rail);
    canvas.drawRRect(belt, game.style.belt);
    canvas.save();
    canvas.clipRRect(belt);
    // Chevrons moving toward the containers.
    final double chevronWidth = rect.width - 28;
    for (
      double y = rect.top - _period + offset;
      y < rect.bottom;
      y += _period
    ) {
      final Path chevron = Path()
        ..moveTo(rect.left + 14, y)
        ..lineTo(rect.center.dx, y + 9)
        ..lineTo(rect.left + 14 + chevronWidth, y)
        ..lineTo(rect.left + 14 + chevronWidth, y + 6)
        ..lineTo(rect.center.dx, y + 15)
        ..lineTo(rect.left + 14, y + 6)
        ..close();
      canvas.drawPath(chevron, game.style.stripe);
    }
    _drawMotif(canvas, rect);
    // Perfect zone: the last stretch of the belt.
    final double zoneTop = layout.objectCenterY(
      game.round.config.perfectFrom * game.round.config.beltLength,
      game.round.config.beltLength,
    );
    canvas.drawRect(
      Rect.fromLTRB(rect.left, zoneTop, rect.right, rect.bottom),
      _zone,
    );
    // Inner shade on the sides.
    canvas.drawRect(Rect.fromLTWH(rect.left, rect.top, 6, rect.height), _inner);
    canvas.drawRect(
      Rect.fromLTWH(rect.right - 6, rect.top, 6, rect.height),
      _inner,
    );
    canvas.restore();

    final RRect mark = RRect.fromRectAndRadius(
      Rect.fromLTWH(rect.left + 14, rect.bottom - 12, rect.width - 28, 6),
      const Radius.circular(3),
    );
    canvas.drawRRect(
      mark,
      game.showMissFlash ? PlayfieldPaints.miss : PlayfieldPaints.endMark,
    );
  }

  void _drawMotif(Canvas canvas, Rect rect) {
    final BackgroundMotif motif = game.presentation.backgroundMotif;
    if (motif == BackgroundMotif.plain) {
      return;
    }
    if (motif == BackgroundMotif.dots) {
      const double step = 22;
      for (double y = rect.top + 16; y < rect.bottom - 10; y += step) {
        canvas.drawCircle(
          Offset(rect.left + rect.width * 0.2, y),
          2.2,
          game.style.motif,
        );
        canvas.drawCircle(
          Offset(rect.left + rect.width * 0.8, y + 8),
          2.2,
          game.style.motif,
        );
      }
      return;
    }
    for (double y = rect.top + 8; y < rect.bottom; y += 18) {
      canvas.drawRect(Rect.fromLTWH(rect.left + 8, y, 4, 8), game.style.motif);
      canvas.drawRect(
        Rect.fromLTWH(rect.right - 12, y + 9, 4, 8),
        game.style.motif,
      );
    }
  }
}

/// Shape and symbol drawing shared by belt objects and flying objects.
abstract final class ObjectArt {
  static final Path _path = Path();
  static final Paint _bomb = Paint()..color = const Color(0xFF262A3F);
  static final Paint _bombShine = Paint()..color = const Color(0x55FFFFFF);
  static final Paint _fuse = Paint()
    ..color = const Color(0xFFB98A5A)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round;
  static final Paint _spark = Paint()..color = PlayfieldPalette.gold;
  static final Paint _danger = Paint()
    ..color = PlayfieldPalette.coral
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;
  static final Paint _white = Paint()..color = PlayfieldPalette.cream;
  static final Paint _gold = Paint()..color = PlayfieldPalette.gold;
  static final Paint _goldEdge = Paint()
    ..color = const Color(0xFFC98A00)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;
  static final Paint _dash = Paint()
    ..color = PlayfieldPalette.cream
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5
    ..strokeCap = StrokeCap.round;

  static Path shape(Rect rect, ObjectShape shape) {
    final Path p = _path..reset();
    switch (shape) {
      case ObjectShape.circle:
        p.addOval(
          Rect.fromCircle(center: rect.center, radius: rect.shortestSide / 2),
        );
      case ObjectShape.diamond:
        p
          ..moveTo(rect.center.dx, rect.top)
          ..lineTo(rect.right, rect.center.dy)
          ..lineTo(rect.center.dx, rect.bottom)
          ..lineTo(rect.left, rect.center.dy)
          ..close();
      case ObjectShape.hexagon:
        final double r = rect.shortestSide / 2 * 1.08;
        for (var i = 0; i < 6; i++) {
          final double a = math.pi / 6 + i * math.pi / 3;
          final Offset point =
              rect.center + Offset(math.cos(a), math.sin(a)) * r;
          if (i == 0) {
            p.moveTo(point.dx, point.dy);
          } else {
            p.lineTo(point.dx, point.dy);
          }
        }
        p.close();
      case ObjectShape.star:
        _star(p, rect.center, rect.shortestSide / 2 * 1.15, 0.5);
      case ObjectShape.rounded:
        p.addRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(rect.height * 0.3)),
        );
    }
    return p;
  }

  static void _star(Path p, Offset center, double r, double inner) {
    for (var i = 0; i < 10; i++) {
      final double a = -math.pi / 2 + i * math.pi / 5;
      final double radius = i.isEven ? r : r * inner;
      final Offset point = center + Offset(math.cos(a), math.sin(a)) * radius;
      if (i == 0) {
        p.moveTo(point.dx, point.dy);
      } else {
        p.lineTo(point.dx, point.dy);
      }
    }
    p.close();
  }

  /// The symbol that names a color without relying on hue.
  static void symbol(Canvas canvas, Offset c, double s, ObjectColor color) {
    final Paint paint = PlayfieldPaints.label(color);
    final Path p = _path..reset();
    switch (color) {
      case ObjectColor.red:
        canvas.drawCircle(c, s * 0.5, paint);
        return;
      case ObjectColor.blue:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: c, width: s * 0.9, height: s * 0.9),
            Radius.circular(s * 0.15),
          ),
          paint,
        );
        return;
      case ObjectColor.yellow:
        p
          ..moveTo(c.dx, c.dy - s * 0.55)
          ..lineTo(c.dx + s * 0.55, c.dy + s * 0.42)
          ..lineTo(c.dx - s * 0.55, c.dy + s * 0.42)
          ..close();
      case ObjectColor.green:
        final double t = s * 0.2;
        canvas.drawRect(
          Rect.fromCenter(center: c, width: s, height: t * 2),
          paint,
        );
        canvas.drawRect(
          Rect.fromCenter(center: c, width: t * 2, height: s),
          paint,
        );
        return;
      case ObjectColor.purple:
        _star(p, c, s * 0.6, 0.45);
    }
    canvas.drawPath(p, paint);
  }

  /// Draws one object of [color] and [kind] filling [rect].
  static void draw(
    Canvas canvas,
    Rect rect,
    ObjectShape skin,
    ObjectColor color,
    ObjectKind kind, {
    ObjectColor? alternate,
    double clock = 0,
  }) {
    if (kind == ObjectKind.bomb) {
      _drawBomb(canvas, rect, clock);
      return;
    }
    final Path body = shape(rect.shift(const Offset(0, 5)), skin);
    canvas.drawPath(body, PlayfieldPaints.shadow);
    if (kind == ObjectKind.wild) {
      final Path wild = shape(rect, skin);
      canvas.save();
      canvas.clipPath(wild);
      final double band = rect.width / ObjectColor.values.length;
      for (var i = 0; i < ObjectColor.values.length; i++) {
        canvas.drawRect(
          Rect.fromLTWH(rect.left + band * i, rect.top, band + 1, rect.height),
          PlayfieldPaints.fill(ObjectColor.values[i]),
        );
      }
      canvas.restore();
      _star(_path..reset(), rect.center, rect.shortestSide * 0.3, 0.45);
      canvas.drawPath(_path, _white);
      return;
    }
    canvas.drawPath(shape(rect, skin), PlayfieldPaints.shade(color));
    canvas.drawPath(
      shape(
        Rect.fromLTRB(rect.left, rect.top, rect.right, rect.bottom - 4),
        skin,
      ),
      PlayfieldPaints.fill(color),
    );
    canvas.drawOval(
      Rect.fromLTWH(
        rect.left + rect.width * 0.18,
        rect.top + rect.height * 0.12,
        rect.width * 0.34,
        rect.height * 0.2,
      ),
      PlayfieldPaints.gloss,
    );
    symbol(canvas, rect.center, rect.shortestSide * 0.34, color);
    if (kind == ObjectKind.chameleon) {
      // A spinning dashed ring warns that the color will change.
      final double r = rect.shortestSide / 2 + 6;
      for (var i = 0; i < 8; i++) {
        final double a = clock * 3 + i * math.pi / 4;
        canvas.drawArc(
          Rect.fromCircle(center: rect.center, radius: r),
          a,
          math.pi / 8,
          false,
          _dash,
        );
      }
      if (alternate != null) {
        canvas.drawCircle(
          rect.topRight + const Offset(-4, 4),
          rect.shortestSide * 0.16,
          PlayfieldPaints.fill(alternate),
        );
      }
    }
    if (kind == ObjectKind.coin) {
      final Offset at = rect.topRight + const Offset(-2, 2);
      final double r = rect.shortestSide * 0.2;
      canvas.drawCircle(at, r, _gold);
      canvas.drawCircle(at, r, _goldEdge);
      canvas.drawCircle(at, r * 0.45, _goldEdge);
    }
  }

  static void _drawBomb(Canvas canvas, Rect rect, double clock) {
    final double r = rect.shortestSide / 2;
    final Offset c = rect.center;
    canvas.drawCircle(c + const Offset(0, 5), r, PlayfieldPaints.shadow);
    canvas.drawCircle(c, r, _bomb);
    canvas.drawCircle(c + Offset(-r * 0.35, -r * 0.35), r * 0.22, _bombShine);
    final double pulse = 0.5 + 0.5 * math.sin(clock * 14);
    _danger.color = PlayfieldPalette.coral.withValues(alpha: 0.4 + 0.6 * pulse);
    canvas.drawCircle(c, r + 4, _danger);
    final Offset top = c + Offset(r * 0.5, -r * 0.8);
    canvas.drawLine(top, top + Offset(r * 0.3, -r * 0.35), _fuse);
    canvas.drawCircle(top + Offset(r * 0.3, -r * 0.35), 3 + 2 * pulse, _spark);
    // An X: do not tap.
    final double x = r * 0.36;
    _fuse.color = PlayfieldPalette.cream;
    canvas.drawLine(c + Offset(-x, -x), c + Offset(x, x), _fuse);
    canvas.drawLine(c + Offset(x, -x), c + Offset(-x, x), _fuse);
    _fuse.color = const Color(0xFFB98A5A);
  }
}

class _BeltObjects extends Component with HasGameReference<ReefyPlayfield> {
  _BeltObjects() : super(priority: 1);

  @override
  void render(Canvas canvas) {
    final PlayfieldLayout layout = game.layout;
    final Round round = game.round;
    if (layout.beltHeight <= 1 || round.objects.isEmpty) {
      return;
    }
    canvas.save();
    canvas.translate(game.shakeOffset, 0);
    final BeltObject? lead = round.lead;
    for (final BeltObject object in round.objects) {
      if (!identical(object, lead)) {
        _drawObject(canvas, layout, round, object, isLead: false);
      }
    }
    if (lead != null) {
      _drawObject(canvas, layout, round, lead, isLead: true);
    }
    canvas.restore();
  }

  void _drawObject(
    Canvas canvas,
    PlayfieldLayout layout,
    Round round,
    BeltObject object, {
    required bool isLead,
  }) {
    final double width = layout.objectSize;
    final double height = width * 0.8;
    final Rect lane = game.laneRect(object.lane);
    final Offset center = Offset(
      lane.center.dx,
      layout.objectCenterY(object.position, round.config.beltLength),
    );
    final double scale = game._objectScale(object.id);
    final Rect rect = Rect.fromCenter(
      center: center,
      width: width * scale,
      height: height * scale,
    );
    if (isLead) {
      final double pulse = 0.5 + 0.5 * math.sin(game.clock * 9);
      PlayfieldPaints.leadRing.color = PlayfieldPalette.cream.withValues(
        alpha: 0.55 + 0.45 * pulse,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rect.inflate(7 + 2 * pulse),
          Radius.circular(rect.height * 0.4),
        ),
        PlayfieldPaints.leadRing,
      );
    }
    ObjectArt.draw(
      canvas,
      rect,
      game.presentation.objectShape,
      object.color,
      object.kind,
      alternate: object.switched ? null : object.alternateColor,
      clock: game.clock,
    );
  }
}

class _ColorBin extends PositionComponent
    with TapCallbacks, HasGameReference<ReefyPlayfield> {
  _ColorBin(this.color) : super(priority: 10, anchor: Anchor.topLeft);

  final ObjectColor color;
  final Paint _top = Paint();
  final Paint _flash = Paint();

  @override
  bool containsLocalPoint(Vector2 point) {
    if (size.x < 8 || color.index >= game.round.activeColors) {
      return false;
    }
    return super.containsLocalPoint(point);
  }

  @override
  void onTapDown(TapDownEvent event) {
    game.pressContainer(event.pointerId, color);
  }

  @override
  void onTapUp(TapUpEvent event) {
    game.releasePointer(event.pointerId);
  }

  @override
  void onTapCancel(TapCancelEvent event) {
    game.releasePointer(event.pointerId);
  }

  @override
  void render(Canvas canvas) {
    if (size.x <= 4 || size.y <= 4) {
      return;
    }
    final double bump = game.binBump(color);
    final double squashY = 1 - 0.1 * bump;
    final double stretchX = 1 + 0.05 * bump;
    canvas.save();
    canvas.translate(size.x / 2, size.y);
    canvas.scale(stretchX, squashY);
    if (game.swapPending(color) && !game.reduceMotion) {
      // A nervous wobble: this container is about to move.
      canvas.rotate(math.sin(game.clock * 26) * 0.05);
    }
    canvas.translate(-size.x / 2, -size.y);

    const double lip = 7;
    final Radius radius = Radius.circular(size.y * 0.24);
    final RRect base = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, lip, size.x, size.y - lip),
      radius,
    );
    final RRect body = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.x, size.y - lip),
      radius,
    );
    canvas.drawRRect(base.shift(const Offset(0, 4)), PlayfieldPaints.shadow);
    canvas.drawRRect(base, PlayfieldPaints.shade(color));
    canvas.drawRRect(body, PlayfieldPaints.fill(color));
    _top.color = PlayfieldPalette.light(color).withValues(alpha: 0.5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(6, 4, size.x - 12, (size.y - lip) * 0.22),
        Radius.circular(size.y * 0.12),
      ),
      _top,
    );
    final bool slim = game.presentation.containerLook == ContainerLook.slim;
    final double mouthHeight = slim ? size.y * 0.12 : size.y * 0.2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(10, 10, size.x - 20, mouthHeight),
        Radius.circular(mouthHeight / 2),
      ),
      PlayfieldPaints.mouth,
    );
    if (slim) {
      canvas.drawRRect(body, PlayfieldPaints.slimRim);
    }
    final double symbolSize = math.min(size.x, size.y) * 0.3;
    ObjectArt.symbol(
      canvas,
      Offset(
        size.x / 2,
        10 + mouthHeight + (size.y - lip - 10 - mouthHeight) / 2,
      ),
      symbolSize,
      color,
    );
    if (game.binPositive(color)) {
      canvas.drawRRect(body, PlayfieldPaints.positiveFlash);
    } else if (game.binNegative(color)) {
      _flash.color = const Color(0x99000000);
      canvas.drawRRect(body, _flash);
    }
    canvas.restore();
  }
}

/// Pulsing ring over the container the lead object needs. First round only.
class _Guide extends Component with HasGameReference<ReefyPlayfield> {
  _Guide() : super(priority: 30);

  final Paint _ring = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4;
  final Paint _dot = Paint();

  @override
  void render(Canvas canvas) {
    if (!game.guide || game.round.isGameOver || game.round.isPaused) {
      return;
    }
    final BeltObject? lead = game.round.lead;
    if (lead == null || lead.kind == ObjectKind.bomb) {
      return;
    }
    final BinFrame frame = game.binFrameFor(lead.color);
    if (frame.width < 8) {
      return;
    }
    final double t = (game.clock * 1.4) % 1;
    _ring.color = PlayfieldPalette.cream.withValues(alpha: 1 - t);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        frame.rect.inflate(3 + 10 * t),
        Radius.circular(frame.height * 0.24 + 6),
      ),
      _ring,
    );
    // A bobbing arrow above the container.
    _dot.color = PlayfieldPalette.cream;
    final double bob = math.sin(game.clock * 7) * 5;
    final double cx = frame.centerX;
    final double tip = frame.top - 6 + bob;
    final Path arrow = Path()
      ..moveTo(cx, tip)
      ..lineTo(cx + 14, tip - 16)
      ..lineTo(cx + 5, tip - 16)
      ..lineTo(cx + 5, tip - 30)
      ..lineTo(cx - 5, tip - 30)
      ..lineTo(cx - 5, tip - 16)
      ..lineTo(cx - 14, tip - 16)
      ..close();
    canvas.drawPath(arrow, _dot);
  }
}

/// Warning over two containers that are about to trade places: a bright
/// outline on both and a two-headed arc between them that fills up as the
/// moment nears. Static, apart from the fill, when motion is reduced.
class _SwapCue extends Component with HasGameReference<ReefyPlayfield> {
  _SwapCue() : super(priority: 25);

  final Paint _outline = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4;
  final Paint _arc = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5
    ..strokeCap = StrokeCap.round;
  final Paint _fill = Paint()
    ..color = PlayfieldPalette.gold
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5
    ..strokeCap = StrokeCap.round;
  final Paint _head = Paint()..color = PlayfieldPalette.cream;
  TextPainter? _label;

  @override
  void render(Canvas canvas) {
    final Round round = game.round;
    final (ObjectColor, ObjectColor)? pending = round.pendingSwap;
    if (pending == null || round.isGameOver || round.isPaused) {
      return;
    }
    BinFrame a = game.binFrameFor(pending.$1);
    BinFrame b = game.binFrameFor(pending.$2);
    if (a.width < 8 || b.width < 8) {
      return;
    }
    if (b.left < a.left) {
      final BinFrame swap = a;
      a = b;
      b = swap;
    }
    final double pulse = game.reduceMotion
        ? 1
        : 0.5 + 0.5 * math.sin(game.clock * 12);
    _outline.color = PlayfieldPalette.cream.withValues(
      alpha: 0.55 + 0.45 * pulse,
    );
    for (final BinFrame frame in <BinFrame>[a, b]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          frame.rect.inflate(4),
          Radius.circular(frame.height * 0.24 + 4),
        ),
        _outline,
      );
    }

    final double y = a.top - 6;
    final double rise = math.min(48, (b.centerX - a.centerX) * 0.32);
    final Offset start = Offset(a.centerX, y);
    final Offset end = Offset(b.centerX, y);
    final Path arc = Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(
        (start.dx + end.dx) / 2,
        y - rise * 2,
        end.dx,
        end.dy,
      );
    _arc.color = PlayfieldPalette.cream.withValues(alpha: 0.85);
    canvas.drawPath(arc, _arc);
    // The arc fills from both ends toward the middle as the swap nears.
    final double warning = round.config.swapWarningSeconds;
    final double progress = (1 - round.swapWarningLeft / warning).clamp(
      0.0,
      1.0,
    );
    for (final ui.PathMetric metric in arc.computeMetrics()) {
      final double half = metric.length / 2 * progress;
      canvas.drawPath(metric.extractPath(0, half), _fill);
      canvas.drawPath(
        metric.extractPath(metric.length - half, metric.length),
        _fill,
      );
    }
    _arrowHead(canvas, start);
    _arrowHead(canvas, end);

    final TextPainter label = _label ??= TextPainter(
      text: TextSpan(
        text: game.labels.swap,
        style: const TextStyle(
          color: PlayfieldPalette.cream,
          fontSize: 16,
          fontWeight: FontWeight.w900,
          shadows: <Shadow>[
            Shadow(
              color: Color(0xAA000000),
              offset: Offset(0, 2),
              blurRadius: 4,
            ),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(
      canvas,
      Offset(
        (start.dx + end.dx) / 2 - label.width / 2,
        y - rise - label.height - 4,
      ),
    );
  }

  void _arrowHead(Canvas canvas, Offset tip) {
    const double s = 9;
    final Path head = Path()
      ..moveTo(tip.dx, tip.dy + 4)
      ..lineTo(tip.dx - s, tip.dy - s)
      ..lineTo(tip.dx + s, tip.dy - s)
      ..close();
    canvas.drawPath(head, _head);
  }
}

class _FlyingObject extends Component
    with HasGameReference<ReefyPlayfield>, _Transient {
  _FlyingObject({
    required this.from,
    required this.to,
    required this.size,
    required this.color,
    required this.onArrive,
  }) : super(priority: 15);

  final Offset from;
  final Offset to;
  final double size;
  final ObjectColor color;
  final VoidCallback onArrive;
  double _age = 0;
  static const double _life = 0.16;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (_age >= _life) {
      onArrive();
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final double t = (_age / _life).clamp(0.0, 1.0);
    final double eased = t * t;
    final Offset at =
        Offset.lerp(from, to, eased)! + Offset(0, -24 * math.sin(t * math.pi));
    final double s = size * (1 - 0.45 * t);
    ObjectArt.draw(
      canvas,
      Rect.fromCenter(center: at, width: s, height: s * 0.8),
      game.presentation.objectShape,
      color,
      ObjectKind.normal,
    );
  }
}

class _Burst extends Component with _Transient {
  _Burst({
    required Offset origin,
    required Color color,
    required int count,
    double power = 1,
  }) : _paint = Paint()..color = color,
       _xs = List<double>.filled(count, origin.dx),
       _ys = List<double>.filled(count, origin.dy),
       _vx = List<double>.filled(count, 0),
       _vy = List<double>.filled(count, 0),
       _r = List<double>.filled(count, 0),
       _color = color,
       super(priority: 18) {
    final math.Random random = math.Random();
    for (var i = 0; i < count; i++) {
      final double a = -math.pi * random.nextDouble();
      final double speed = (140 + random.nextDouble() * 160) * power;
      _vx[i] = math.cos(a) * speed;
      _vy[i] = math.sin(a) * speed;
      _r[i] = 3 + random.nextDouble() * 4;
    }
  }

  final Paint _paint;
  final Color _color;
  final List<double> _xs;
  final List<double> _ys;
  final List<double> _vx;
  final List<double> _vy;
  final List<double> _r;
  double _age = 0;
  static const double _life = 0.5;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    for (var i = 0; i < _xs.length; i++) {
      _vy[i] += 600 * dt;
      _xs[i] += _vx[i] * dt;
      _ys[i] += _vy[i] * dt;
    }
    if (_age >= _life) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final double fade = (1 - _age / _life).clamp(0.0, 1.0);
    _paint.color = _color.withValues(alpha: fade);
    for (var i = 0; i < _xs.length; i++) {
      canvas.drawCircle(
        Offset(_xs[i], _ys[i]),
        _r[i] * (0.5 + fade * 0.5),
        _paint,
      );
    }
  }
}

class _FloatingText extends Component with _Transient {
  _FloatingText({
    required String text,
    required this.x,
    required this.y,
    required Color color,
    required double size,
    required this.life,
  }) : painter = TextPainter(
         text: TextSpan(
           text: text,
           style: TextStyle(
             color: color,
             fontSize: size,
             fontWeight: FontWeight.w900,
             shadows: const <Shadow>[
               Shadow(
                 color: Color(0x88000000),
                 offset: Offset(0, 3),
                 blurRadius: 4,
               ),
             ],
           ),
         ),
         textDirection: TextDirection.ltr,
       )..layout(),
       super(priority: 20);

  final TextPainter painter;
  final double life;
  double x;
  double y;
  double _age = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    y -= 40 * dt;
    if (_age >= life) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final double t = (_age / 0.18).clamp(0.0, 1.0);
    final double pop = _easeOutBack(t);
    final double fade = _age > life * 0.6
        ? (1 - (_age - life * 0.6) / (life * 0.4)).clamp(0.0, 1.0)
        : 1;
    canvas.save();
    canvas.translate(x, y);
    canvas.scale(pop.clamp(0.01, 2));
    if (fade < 1) {
      canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, fade));
    }
    painter.paint(canvas, Offset(-painter.width / 2, -painter.height));
    if (fade < 1) {
      canvas.restore();
    }
    canvas.restore();
  }
}
