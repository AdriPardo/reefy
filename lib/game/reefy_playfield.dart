import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'package:reefy/game/fish_art.dart';
import 'package:reefy/game/playfield_palette.dart';
import 'package:reefy/game/presentation.dart';
import 'package:reefy/rules/adaptive_pace.dart';
import 'package:reefy/rules/object_color.dart';
import 'package:reefy/rules/round.dart';
import 'package:reefy/rules/round_event.dart';
import 'package:reefy/rules/round_snapshot.dart';
import 'package:reefy/rules/swim_fish.dart';

/// Short texts the playfield floats over the action. The shell passes
/// translated strings; the defaults are English.
class PlayfieldLabels {
  const PlayfieldLabels({
    this.perfect = 'BIG BITE',
    this.fever = 'FRENZY!',
    this.dodged = 'DODGED',
    this.coin = '+1 coin',
    this.swap = 'CURRENT!',
    this.grew = 'YOU GREW!',
  });

  final String perfect;
  final String fever;
  final String dodged;
  final String coin;

  /// Shown when a current is about to push.
  final String swap;

  /// Shown when the player reaches a new growth stage.
  final String grew;
}

/// Flame playfield for one swim.
///
/// Drawing and the drag that steers the fish live here. Score, lives, sizes
/// and contacts live on [round]. A long frame is clamped so one hitch cannot
/// teleport the reef.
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

  /// When true, a ring and a hand point at the nearest fish to eat.
  bool guide = false;

  /// When true (the system asked to reduce motion), sways and shakes stop.
  bool reduceMotion = false;

  static const double _maxFrameStep = 0.1;
  static const double _feedbackSeconds = 0.32;

  double _clock = 0;
  double _missUntil = 0;
  double _shake = 0;
  double _scroll = 0;
  double _gulpAt = -10;
  int _seenEventSerial = 0;

  double get clock => _clock;

  /// Distance the reef has scrolled, in pixels, for the seabed decoration.
  double get scroll => _scroll;

  /// Last time the player ate, for the mouth animation.
  double get gulpAt => _gulpAt;

  bool get showMissFlash => _clock < _missUntil;

  double get shakeOffset {
    if (_shake <= 0 || reduceMotion) {
      return 0;
    }
    return math.sin(_clock * 70) * 8 * _shake;
  }

  double get _w => hasLayout ? canvasSize.x : 0;
  double get _h => hasLayout ? canvasSize.y : 0;

  /// Screen position of a point in round coordinates.
  Offset toScreen(double x, double y) => Offset(x * _w + shakeOffset, y * _h);

  /// Fish radius in pixels.
  double radiusPx(SwimFish fish) => round.radiusOf(fish) * _w;

  double get playerRadiusPx => Round.playerRadius * _w;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    camera.viewfinder.anchor = Anchor.topLeft;
    world.add(_Backdrop());
    world.add(_Seabed());
    world.add(_Fishes());
    world.add(_Player());
    world.add(_CurrentCue());
    world.add(_Guide());
    world.add(_TouchPad());
    _syncAspect();
    round.begin();
    _publish();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _syncAspect();
    for (final _TouchPad pad in world.children.whereType<_TouchPad>()) {
      pad.size.setFrom(size);
    }
  }

  void _syncAspect() {
    if (hasLayout && canvasSize.x > 0 && canvasSize.y > 0) {
      round.aspect = canvasSize.y / canvasSize.x;
    }
  }

  @override
  void update(double dt) {
    if (round.isPaused) {
      super.update(0);
      return;
    }
    final double step = dt > _maxFrameStep ? _maxFrameStep : dt;
    if (step > 0) {
      _clock += step;
      if (_shake > 0) {
        _shake = math.max(0, _shake - step * 3);
      }
      if (!round.isGameOver) {
        final int livesBefore = round.lives;
        final int serialBefore = round.eventSerial;
        final int unlockBefore = round.unlockSerial;
        final bool feverBefore = round.feverActive;
        final int swapBefore = round.swapSerial;
        final int warningBefore = round.swapWarningSerial;
        round.tick(step);
        if (!round.frozen) {
          _scroll += round.beltSpeed * step * _h;
        }
        for (final BiteResult bite in round.bites) {
          _react(bite);
        }
        if (round.lives != livesBefore) {
          _missUntil = _clock + _feedbackSeconds;
          _shake = 1;
        }
        if (round.eventSerial != serialBefore &&
            round.lives == livesBefore &&
            round.lastEvent == RoundEvent.dodged &&
            hasLayout) {
          _floatText(
            labels.dodged,
            _w / 2,
            _h * 0.94,
            color: PlayfieldPalette.mist,
            size: 18,
          );
        }
        if (round.swapWarningSerial != warningBefore && hasLayout) {
          _floatText(
            labels.swap,
            _w / 2,
            _h * 0.3,
            color: PlayfieldPalette.mist,
            size: 34,
            life: 1.2,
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
    }
    super.update(step);
  }

  /// Steers the player by a drag of ([dx], [dy]) pixels.
  void dragBy(double dx, double dy) {
    if (!hasLayout || _w <= 0 || _h <= 0 || round.isPaused) {
      return;
    }
    round.steerBy(dx / _w, dy / _h);
  }

  bool pauseRound() {
    final bool paused = round.pause();
    if (paused) {
      _publish();
    }
    return paused;
  }

  bool resumeRound() {
    final bool resumed = round.resume();
    if (resumed) {
      _publish();
    }
    return resumed;
  }

  /// Pushes the current round numbers to the HUD after a booster or continue.
  void syncHud() => _publish();

  /// New swim in place.
  void restart({PaceConfig? pace}) {
    round.restart(pace: pace);
    _missUntil = 0;
    _shake = 0;
    _gulpAt = -10;
    _seenEventSerial = 0;
    final List<_Transient> transient = world.children
        .whereType<_Transient>()
        .toList();
    for (final _Transient component in transient) {
      component.removeFromParent();
    }
    _publish();
  }

  void _react(BiteResult bite) {
    if (!hasLayout) {
      return;
    }
    final Offset at = toScreen(bite.fish.x, bite.fish.y);
    if (bite.verdict == BiteVerdict.hurt) {
      world.add(_Burst(origin: at, color: PlayfieldPalette.coral, count: 10));
      return;
    }
    _gulpAt = _clock;
    final Color color = bite.fish.kind == ObjectKind.wild
        ? PlayfieldPalette.gold
        : PlayfieldPalette.fill(bite.fish.color);
    world.add(
      _Burst(
        origin: at,
        color: color,
        count: bite.perfect || bite.milestone ? 16 : 9,
        power: bite.perfect ? 1.3 : 0.9,
      ),
    );
    final double x = at.dx;
    final double y = at.dy - 10;
    _floatText(
      '+${bite.pointsAwarded}',
      x,
      y,
      color: round.feverActive ? PlayfieldPalette.gold : PlayfieldPalette.cream,
      size: 24,
    );
    var lift = 28.0;
    if (bite.perfect) {
      _floatText(
        labels.perfect,
        x,
        y - lift,
        color: PlayfieldPalette.gold,
        size: 17,
      );
      lift += 22;
    }
    if (bite.fish.kind == ObjectKind.coin) {
      _floatText(
        labels.coin,
        x,
        y - lift,
        color: PlayfieldPalette.gold,
        size: 16,
      );
    }
    if (bite.milestone) {
      _floatText(
        'x${bite.multiplier}',
        _w / 2,
        _h * 0.4,
        color: PlayfieldPalette.gold,
        size: 64,
        life: 0.8,
      );
    }
    if (bite.feverStarted) {
      _floatText(
        labels.fever,
        _w / 2,
        _h * 0.3,
        color: PlayfieldPalette.coral,
        size: 48,
        life: 1,
      );
    }
    if (bite.grew) {
      _floatText(
        labels.grew,
        _w / 2,
        _h * 0.52,
        color: PlayfieldPalette.mist,
        size: 34,
        life: 1.1,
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
  final Paint _ray = Paint()..color = const Color(0x0AFFFFFF);
  final Paint _bubble = Paint()
    ..color = const Color(0x33FFFFFF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;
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
    _drawSea(canvas, w, h);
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

  /// Sun rays from the surface and bubbles rising in the background.
  void _drawSea(Canvas canvas, double w, double h) {
    final double sway = game.reduceMotion ? 0 : math.sin(game.clock * 0.6) * 18;
    for (var i = 0; i < 4; i++) {
      final double x = w * (0.12 + i * 0.26) + sway;
      final Path ray = Path()
        ..moveTo(x - w * 0.04, 0)
        ..lineTo(x + w * 0.05, 0)
        ..lineTo(x + w * 0.16, h * 0.75)
        ..lineTo(x - w * 0.02, h * 0.75)
        ..close();
      canvas.drawPath(ray, _ray);
    }
    for (var i = 0; i < 14; i++) {
      final double speed = 18 + (i * 7) % 23;
      final double y = h - ((game.clock * speed + i * 137) % (h + 40)) + 20;
      final double x =
          w * (((i * 53) % 100) / 100) + math.sin(game.clock * 1.5 + i) * 6;
      canvas.drawCircle(Offset(x, y), 2.5 + (i % 4).toDouble(), _bubble);
    }
  }
}

/// Rocks, coral and kelp sliding past on both sides: the sense of swimming
/// forward.
class _Seabed extends Component with HasGameReference<ReefyPlayfield> {
  _Seabed() : super(priority: 0);

  static const double _period = 150;

  @override
  void render(Canvas canvas) {
    final double w = game.canvasSize.x;
    final double h = game.canvasSize.y;
    if (w <= 0 || h <= 0) {
      return;
    }
    final double offset = game.scroll % _period;
    final BackgroundMotif motif = game.presentation.backgroundMotif;
    var i = 0;
    for (double y = -_period + offset; y < h + _period; y += _period) {
      final int k = ((game.scroll - offset) / _period).round() - i;
      i++;
      _side(canvas, w, y, k, left: true, motif: motif);
      _side(canvas, w, y + _period / 2, k + 7, left: false, motif: motif);
    }
    if (motif == BackgroundMotif.dots) {
      // Plankton drifting with the water.
      for (var p = 0; p < 26; p++) {
        final double px = w * (((p * 61) % 100) / 100);
        final double py = (p * 97 + game.scroll * 0.6) % (h + 20) - 10;
        canvas.drawCircle(Offset(px, py), 1.6, game.style.motif);
      }
    }
  }

  void _side(
    Canvas canvas,
    double w,
    double y,
    int k, {
    required bool left,
    required BackgroundMotif motif,
  }) {
    final double depth = w * (0.05 + ((k * 37) % 5) * 0.012);
    final double x = left ? 0 : w;
    final double dir = left ? 1 : -1;
    final RRect rock = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(x, y),
        width: depth * 2,
        height: _period * 0.7,
      ),
      Radius.circular(depth),
    );
    canvas.drawRRect(rock, game.style.belt);
    // A coral fan or a sponge on the rock, in the theme accent.
    final Offset tip = Offset(x + dir * depth * 0.9, y - _period * 0.12);
    if (k.isEven) {
      for (var b = -1; b <= 1; b++) {
        canvas.drawLine(
          Offset(x + dir * depth * 0.6, y),
          tip + Offset(dir * b.abs() * 6, b * 14),
          _coral..color = game.presentation.rail.withValues(alpha: 0.85),
        );
      }
    } else {
      canvas.drawCircle(
        tip,
        depth * 0.35,
        Paint()..color = game.presentation.rail.withValues(alpha: 0.6),
      );
    }
    if (motif == BackgroundMotif.stripes) {
      // Kelp strands swaying.
      final double sway = game.reduceMotion
          ? 0
          : math.sin(game.clock * 1.4 + k) * 10;
      final Path kelp = Path()
        ..moveTo(x + dir * depth * 0.5, y + _period * 0.3)
        ..quadraticBezierTo(
          x + dir * (depth + 14) + sway,
          y,
          x + dir * (depth * 0.8) + sway,
          y - _period * 0.4,
        );
      canvas.drawPath(kelp, _kelp);
    }
  }

  final Paint _coral = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4
    ..strokeCap = StrokeCap.round;
  final Paint _kelp = Paint()
    ..color = const Color(0xAA2ED47A)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5
    ..strokeCap = StrokeCap.round;
}

/// Every fish on screen, heads down toward the player.
class _Fishes extends Component with HasGameReference<ReefyPlayfield> {
  _Fishes() : super(priority: 2);

  final Paint _danger = Paint();
  final Paint _spike = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5
    ..strokeCap = StrokeCap.round;

  @override
  void render(Canvas canvas) {
    final Round round = game.round;
    if (!game.hasLayout || round.objects.isEmpty) {
      return;
    }
    for (final SwimFish fish in round.objects) {
      final Offset c = game.toScreen(fish.x, fish.y);
      final double r = game.radiusPx(fish);
      final bool edible = round.edible(fish);
      if (!edible && fish.kind != ObjectKind.bomb) {
        // Too big to eat: a pulsing red halo says "keep away".
        final double pulse = 0.5 + 0.5 * math.sin(game.clock * 6 + fish.id);
        _danger.color = PlayfieldPalette.coral.withValues(
          alpha: 0.16 + 0.14 * pulse,
        );
        canvas.drawCircle(c, r * 1.35, _danger);
      }
      if (fish.kind == ObjectKind.bomb) {
        ObjectArt.draw(
          canvas,
          Rect.fromCircle(center: c, radius: r * 1.1),
          ObjectShape.circle,
          fish.color,
          fish.kind,
          clock: game.clock,
        );
        continue;
      }
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(-math.pi / 2);
      final Rect rect = Rect.fromCenter(
        center: Offset.zero,
        width: r * 2.4,
        height: r * 1.9,
      );
      if (fish.kind == ObjectKind.chameleon && fish.puffed) {
        _spike.color = PlayfieldPalette.shade(fish.color);
        for (var i = 0; i < 12; i++) {
          final double a = i * math.pi / 6;
          canvas.drawLine(
            Offset(math.cos(a), math.sin(a)) * r * 0.8,
            Offset(math.cos(a), math.sin(a)) * r * 1.25,
            _spike,
          );
        }
      }
      ObjectArt.draw(
        canvas,
        rect,
        fish.kind == ObjectKind.chameleon && fish.puffed
            ? ObjectShape.circle
            : game.presentation.objectShape,
        fish.color,
        fish.kind == ObjectKind.chameleon && fish.puffed
            ? ObjectKind.normal
            : fish.kind,
        clock: game.clock,
      );
      canvas.restore();
    }
  }
}

/// The player's fish: an orange reef fish with white bands, facing up,
/// ringed by its belly meter.
class _Player extends Component with HasGameReference<ReefyPlayfield> {
  _Player() : super(priority: 5);

  static const Color _orange = Color(0xFFFF8A2A);
  static const Color _orangeDeep = Color(0xFFD9601A);
  final Paint _body = Paint()..color = _orange;
  final Paint _deep = Paint()..color = _orangeDeep;
  final Paint _band = Paint()..color = const Color(0xFFFFF8EC);
  final Paint _outline = Paint()
    ..color = const Color(0xFF3A1A08)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;
  final Paint _ring = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5
    ..strokeCap = StrokeCap.round;
  final Paint _ringBack = Paint()
    ..color = const Color(0x33FFFFFF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5;
  final Paint _glow = Paint();
  final Paint _eye = Paint()..color = const Color(0xFFFFF8EC);
  final Paint _pupil = Paint()..color = const Color(0xFF0A1A2A);

  @override
  void render(Canvas canvas) {
    final Round round = game.round;
    if (!game.hasLayout) {
      return;
    }
    if (round.invulnerable &&
        !round.isGameOver &&
        (game.clock * 10).floor().isEven) {
      return;
    }
    final Offset c = game.toScreen(round.playerX, round.playerY);
    final double r = game.playerRadiusPx;
    if (round.feverActive) {
      final double pulse = 0.5 + 0.5 * math.sin(game.clock * 10);
      _glow.color = PlayfieldPalette.gold.withValues(alpha: 0.25 + 0.2 * pulse);
      canvas.drawCircle(c, r * 1.7, _glow);
    }
    // Belly meter.
    final Rect ringRect = Rect.fromCircle(center: c, radius: r * 1.45);
    canvas.drawCircle(c, r * 1.45, _ringBack);
    _ring.color = round.hunger < 0.3
        ? PlayfieldPalette.coral
        : const Color(0xFF35E0A1);
    canvas.drawArc(
      ringRect,
      -math.pi / 2,
      math.pi * 2 * round.hunger.clamp(0.0, 1.0),
      false,
      _ring,
    );

    final double gulp = (game.clock - game.gulpAt).clamp(0.0, 0.25) / 0.25;
    final double bump = 1 + 0.15 * math.sin(gulp * math.pi);
    final double wiggle = game.reduceMotion
        ? 0
        : math.sin(game.clock * 9) * 0.06;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(math.pi / 2 + wiggle);
    canvas.scale(bump);
    final Rect rect = Rect.fromCenter(
      center: Offset.zero,
      width: r * 2.5,
      height: r * 1.9,
    );
    final Path body = ObjectArt.shape(rect, ObjectShape.rounded);
    canvas.drawPath(body, _deep);
    canvas.save();
    canvas.clipPath(body);
    canvas.drawRect(rect.deflate(2), _body);
    final Rect bodyRect = ObjectArt.bodyRect(rect, ObjectShape.rounded);
    for (final double t in <double>[0.32, 0.68]) {
      final double x = bodyRect.left + bodyRect.width * t;
      canvas.drawRect(
        Rect.fromLTRB(x - r * 0.14, rect.top, x + r * 0.14, rect.bottom),
        _band,
      );
    }
    canvas.restore();
    _outline.color = game.presentation.containerLook == ContainerLook.slim
        ? PlayfieldPalette.cream
        : const Color(0xFF3A1A08);
    canvas.drawPath(body, _outline);
    final Offset eye = Offset(
      bodyRect.left + bodyRect.width * 0.16,
      bodyRect.center.dy - bodyRect.height * 0.12,
    );
    canvas.drawCircle(eye, r * 0.2, _eye);
    canvas.drawCircle(eye + Offset(-r * 0.05, 0), r * 0.11, _pupil);
    canvas.restore();
  }
}

/// Arrows across the sea while a current is announced or pushing.
class _CurrentCue extends Component with HasGameReference<ReefyPlayfield> {
  _CurrentCue() : super(priority: 8);

  final Paint _arrow = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final Paint _streak = Paint()
    ..color = const Color(0x33FFFFFF)
    ..strokeWidth = 2
    ..strokeCap = StrokeCap.round;

  @override
  void render(Canvas canvas) {
    final Round round = game.round;
    final double w = game.canvasSize.x;
    final double h = game.canvasSize.y;
    if (w <= 0) {
      return;
    }
    final int warning = round.currentWarning;
    if (warning != 0) {
      final double blink = 0.5 + 0.5 * math.sin(game.clock * 14);
      _arrow.color = PlayfieldPalette.cream.withValues(
        alpha: game.reduceMotion ? 0.8 : 0.35 + 0.55 * blink,
      );
      for (var i = 0; i < 3; i++) {
        final double y = h * (0.35 + i * 0.18);
        final double x = warning > 0 ? w * 0.82 : w * 0.18;
        final double s = 18;
        final Path chevron = Path()
          ..moveTo(x - warning * s, y - s)
          ..lineTo(x, y)
          ..lineTo(x - warning * s, y + s);
        canvas.drawPath(chevron, _arrow);
      }
    }
    final int push = round.currentDirection;
    if (push != 0) {
      for (var i = 0; i < 14; i++) {
        final double y = h * ((i * 0.071 + 0.03) % 1);
        final double len = 40 + (i % 3) * 20;
        final double x =
            ((game.clock * 420 * push + i * 97) % (w + len)) - len / 2;
        canvas.drawLine(Offset(x, y), Offset(x + len, y), _streak);
      }
    }
  }
}

/// First swim only: a ring on the nearest fish to eat.
class _Guide extends Component with HasGameReference<ReefyPlayfield> {
  _Guide() : super(priority: 9);

  final Paint _ring = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;
  final Paint _dot = Paint();

  @override
  void render(Canvas canvas) {
    final Round round = game.round;
    if (!game.guide || !game.hasLayout || round.isGameOver) {
      return;
    }
    SwimFish? best;
    var bestD = double.infinity;
    for (final SwimFish fish in round.objects) {
      if (!round.edible(fish) || fish.y < 0) {
        continue;
      }
      final double d =
          (fish.x - round.playerX).abs() + (fish.y - round.playerY).abs();
      if (d < bestD) {
        bestD = d;
        best = fish;
      }
    }
    if (best == null) {
      return;
    }
    final Offset c = game.toScreen(best.x, best.y);
    final double pulse = 0.5 + 0.5 * math.sin(game.clock * 7);
    _ring.color = PlayfieldPalette.cream.withValues(alpha: 0.5 + 0.5 * pulse);
    canvas.drawCircle(c, game.radiusPx(best) * 1.6 + 4 * pulse, _ring);
    final Offset from = game.toScreen(round.playerX, round.playerY);
    _dot.color = PlayfieldPalette.cream.withValues(alpha: 0.6);
    for (var i = 1; i < 8; i++) {
      canvas.drawCircle(Offset.lerp(from, c, i / 8)!, 3, _dot);
    }
  }
}

/// Covers the whole field and turns drags into steering.
class _TouchPad extends PositionComponent
    with DragCallbacks, HasGameReference<ReefyPlayfield> {
  _TouchPad() : super(priority: 30);

  @override
  Future<void> onLoad() async {
    size.setFrom(game.canvasSize);
  }

  @override
  bool containsLocalPoint(Vector2 point) => true;

  @override
  void onDragUpdate(DragUpdateEvent event) {
    super.onDragUpdate(event);
    game.dragBy(event.localDelta.x, event.localDelta.y);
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
