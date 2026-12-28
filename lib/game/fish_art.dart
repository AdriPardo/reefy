import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'package:reefy/game/playfield_palette.dart';
import 'package:reefy/game/presentation.dart';
import 'package:reefy/rules/object_color.dart';

/// Fish drawing shared by the current, the flying fish and shop previews.
///
/// Every fish faces left and drifts down the current. The body silhouette
/// comes from the equipped skin: a classic fish, a puffer, an angelfish, a
/// boxfish or a starfish. Each color also carries a symbol on the body, so
/// players who do not tell hues apart can still sort.
abstract final class ObjectArt {
  static final Path _path = Path();
  static final Path _tail = Path();
  static final Paint _jelly = Paint()..color = const Color(0xCCE58BFF);
  static final Paint _jellyShine = Paint()..color = const Color(0x66FFFFFF);
  static final Paint _tentacle = Paint()
    ..color = const Color(0xAAF2B8FF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5
    ..strokeCap = StrokeCap.round;
  static final Paint _danger = Paint()
    ..color = PlayfieldPalette.coral
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;
  static final Paint _cross = Paint()
    ..color = PlayfieldPalette.cream
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round;
  static final Paint _white = Paint()..color = PlayfieldPalette.cream;
  static final Paint _pupil = Paint()..color = const Color(0xFF0A1A2A);
  static final Paint _pearl = Paint()..color = const Color(0xFFFFF4D6);
  static final Paint _pearlEdge = Paint()
    ..color = const Color(0xFFE0B64A)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;
  static final Paint _dash = Paint()
    ..color = PlayfieldPalette.cream
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5
    ..strokeCap = StrokeCap.round;

  /// Body rect: the fish without its tail. The tail takes the right side.
  static Rect bodyRect(Rect rect, ObjectShape skin) {
    if (skin == ObjectShape.star) {
      return rect;
    }
    return Rect.fromLTRB(
      rect.left,
      rect.top + rect.height * 0.04,
      rect.right - rect.width * 0.24,
      rect.bottom - rect.height * 0.04,
    );
  }

  /// The whole silhouette (body and tail) as one path.
  static Path shape(Rect rect, ObjectShape skin) {
    final Path p = _path..reset();
    final Rect body = bodyRect(rect, skin);
    switch (skin) {
      case ObjectShape.rounded:
        p.addOval(body);
      case ObjectShape.circle:
        p.addOval(
          Rect.fromCircle(
            center: body.center,
            radius: math.min(body.width, body.height) / 2,
          ),
        );
      case ObjectShape.diamond:
        p
          ..moveTo(body.center.dx, body.top - body.height * 0.08)
          ..lineTo(body.right, body.center.dy)
          ..lineTo(body.center.dx, body.bottom + body.height * 0.08)
          ..lineTo(body.left, body.center.dy)
          ..close();
      case ObjectShape.hexagon:
        p.addRRect(
          RRect.fromRectAndRadius(body, Radius.circular(body.height * 0.22)),
        );
      case ObjectShape.star:
        _star(p, rect.center, rect.shortestSide / 2 * 1.15, 0.5);
        return p;
    }
    // Forked tail on the right.
    final double tx = body.right - body.width * 0.06;
    final double cy = body.center.dy;
    final double reach = rect.right;
    final double half = rect.height * 0.36;
    _tail
      ..reset()
      ..moveTo(tx, cy)
      ..lineTo(reach, cy - half)
      ..quadraticBezierTo(reach - rect.width * 0.08, cy, reach, cy + half)
      ..close();
    p.addPath(_tail, Offset.zero);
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
    final Path p = Path();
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

  static void _eye(Canvas canvas, Rect rect, ObjectShape skin) {
    if (skin == ObjectShape.star) {
      return;
    }
    final Rect body = bodyRect(rect, skin);
    final double r = body.shortestSide * 0.13;
    final Offset at = Offset(
      body.left + body.width * 0.2,
      body.center.dy - body.height * 0.14,
    );
    canvas.drawCircle(at, r, _white);
    canvas.drawCircle(at + Offset(-r * 0.25, 0), r * 0.55, _pupil);
  }

  static void _fin(Canvas canvas, Rect rect, ObjectShape skin, Paint paint) {
    if (skin == ObjectShape.star) {
      return;
    }
    final Rect body = bodyRect(rect, skin);
    final Path fin = Path()
      ..moveTo(body.center.dx - body.width * 0.18, body.top + body.height * 0.1)
      ..quadraticBezierTo(
        body.center.dx,
        body.top - body.height * 0.26,
        body.center.dx + body.width * 0.24,
        body.top + body.height * 0.12,
      )
      ..close();
    canvas.drawPath(fin, paint);
  }

  /// Where the color symbol sits: the middle of the body, a bit to the tail
  /// so the eye stays clear.
  static Offset symbolCenter(Rect rect, ObjectShape skin) {
    final Rect body = bodyRect(rect, skin);
    if (skin == ObjectShape.star) {
      return body.center;
    }
    return Offset(body.center.dx + body.width * 0.1, body.center.dy + 1);
  }

  /// Draws one fish of [color] and [kind] filling [rect].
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
      _drawJelly(canvas, rect, clock);
      return;
    }
    // A gentle swim wiggle.
    final double wiggle = math.sin(clock * 6 + rect.center.dy * 0.05) * 0.04;
    canvas.save();
    canvas.translate(rect.center.dx, rect.center.dy);
    canvas.rotate(wiggle);
    canvas.translate(-rect.center.dx, -rect.center.dy);

    canvas.drawPath(
      shape(rect.shift(const Offset(0, 5)), skin),
      PlayfieldPaints.shadow,
    );
    if (kind == ObjectKind.wild) {
      // Rainbow fish.
      _fin(canvas, rect, skin, PlayfieldPaints.shade(ObjectColor.purple));
      canvas.save();
      canvas.clipPath(shape(rect, skin));
      final double band = rect.width / ObjectColor.values.length;
      for (var i = 0; i < ObjectColor.values.length; i++) {
        canvas.drawRect(
          Rect.fromLTWH(rect.left + band * i, rect.top, band + 1, rect.height),
          PlayfieldPaints.fill(ObjectColor.values[i]),
        );
      }
      canvas.restore();
      final Path star = Path();
      _star(star, symbolCenter(rect, skin), rect.shortestSide * 0.26, 0.45);
      canvas.drawPath(star, _white);
      _eye(canvas, rect, skin);
      canvas.restore();
      return;
    }
    _fin(canvas, rect, skin, PlayfieldPaints.shade(color));
    canvas.drawPath(shape(rect, skin), PlayfieldPaints.shade(color));
    canvas.drawPath(
      shape(
        Rect.fromLTRB(rect.left, rect.top, rect.right, rect.bottom - 4),
        skin,
      ),
      PlayfieldPaints.fill(color),
    );
    final Rect body = bodyRect(rect, skin);
    canvas.drawOval(
      Rect.fromLTWH(
        body.left + body.width * 0.3,
        body.top + body.height * 0.12,
        body.width * 0.4,
        body.height * 0.18,
      ),
      PlayfieldPaints.gloss,
    );
    symbol(canvas, symbolCenter(rect, skin), rect.shortestSide * 0.3, color);
    _eye(canvas, rect, skin);
    canvas.restore();
    if (kind == ObjectKind.chameleon) {
      // Octopus ink ring: a spinning dashed ring warns that the color will
      // change.
      final double r = rect.shortestSide / 2 + 8;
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
      // A pearl rides on the fish: sorting it drops a coin.
      final Offset at = rect.topRight + const Offset(-2, 2);
      final double r = rect.shortestSide * 0.2;
      canvas.drawCircle(at, r, _pearl);
      canvas.drawCircle(at, r, _pearlEdge);
      canvas.drawCircle(
        at + Offset(-r * 0.35, -r * 0.35),
        r * 0.3,
        PlayfieldPaints.gloss,
      );
    }
  }

  /// Jellyfish: never touch it.
  static void _drawJelly(Canvas canvas, Rect rect, double clock) {
    final double r = rect.shortestSide / 2 * 0.8;
    final Offset c = rect.center + Offset(0, -r * 0.25);
    final double pulse = 0.5 + 0.5 * math.sin(clock * 5);
    // Tentacles.
    for (var i = 0; i < 5; i++) {
      final double x = c.dx - r * 0.7 + i * r * 0.35;
      final Path t = Path()..moveTo(x, c.dy);
      for (var k = 1; k <= 4; k++) {
        t.lineTo(
          x + math.sin(clock * 4 + i + k) * r * 0.16,
          c.dy + k * r * 0.32,
        );
      }
      canvas.drawPath(t, _tentacle);
    }
    // Bell.
    final Rect bell = Rect.fromCenter(
      center: c,
      width: r * 2 * (1 + 0.06 * pulse),
      height: r * 1.7,
    );
    final Path dome = Path()
      ..addArc(bell, math.pi, math.pi)
      ..close();
    canvas.drawPath(dome.shift(const Offset(0, 4)), PlayfieldPaints.shadow);
    canvas.drawPath(dome, _jelly);
    canvas.drawOval(
      Rect.fromLTWH(c.dx - r * 0.55, c.dy - r * 0.6, r * 0.5, r * 0.25),
      _jellyShine,
    );
    _danger.color = PlayfieldPalette.coral.withValues(alpha: 0.4 + 0.6 * pulse);
    canvas.drawCircle(rect.center, r * 1.35, _danger);
    // An X: do not touch.
    final double x = r * 0.3;
    final Offset m = c + Offset(0, -r * 0.3);
    canvas.drawLine(m + Offset(-x, -x), m + Offset(x, x), _cross);
    canvas.drawLine(m + Offset(x, -x), m + Offset(-x, x), _cross);
  }
}
