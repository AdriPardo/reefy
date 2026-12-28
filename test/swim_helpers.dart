import 'dart:math' as math;

import 'package:reefy/rules/object_color.dart';
import 'package:reefy/rules/round.dart';
import 'package:reefy/rules/swim_fish.dart';

/// Feeds [round] one small fish of [color] right at the player's mouth.
BiteResult? eat(
  Round round, [
  ObjectColor color = ObjectColor.red,
  ObjectKind kind = ObjectKind.normal,
  double sizeFactor = 0.5,
]) {
  final SwimFish? fish = round.spawnAtPlayer(
    color: color,
    kind: kind,
    sizeFactor: sizeFactor,
  );
  return fish == null ? null : round.touch(fish);
}

/// Bumps the player into a fish bigger than it: one life lost.
BiteResult? hurt(Round round, {ObjectKind kind = ObjectKind.normal}) {
  final SwimFish? fish = round.spawnAtPlayer(kind: kind, sizeFactor: 2.5);
  return fish == null ? null : round.touch(fish, ignoreGrace: true);
}

/// A simple swimmer: heads for the closest fish it can eat above it and
/// sidesteps danger in its way. [care] is the chance it notices a danger.
void autopilot(Round round, {double care = 1, math.Random? dice}) {
  SwimFish? target;
  var best = double.infinity;
  for (final SwimFish fish in round.objects) {
    if (!round.edible(fish) || fish.y < 0.02 || fish.y > round.playerY + 0.04) {
      continue;
    }
    final double d =
        (fish.x - round.playerX).abs() + (round.playerY - fish.y) * 0.6;
    if (d < best) {
      best = d;
      target = fish;
    }
  }
  final double want = target?.x ?? 0.5;
  double ty = target == null
      ? Round.startY
      : (target.y + 0.12).clamp(Round.minPlayerY, Round.maxPlayerY);
  final List<SwimFish> threats = <SwimFish>[
    for (final SwimFish fish in round.objects)
      if (!round.edible(fish) &&
          fish.y > round.playerY - 0.45 &&
          fish.y < round.playerY + 0.1 &&
          (dice == null || dice.nextDouble() < care))
        fish,
  ];
  bool safe(double x) {
    for (final SwimFish fish in threats) {
      final double reach = round.radiusOf(fish) + Round.playerRadius + 0.05;
      final bool close = (fish.y - round.playerY).abs() < 0.12;
      final double lo = (close ? math.min(x, round.playerX) : x) - reach;
      final double hi = (close ? math.max(x, round.playerX) : x) + reach;
      if (fish.x > lo && fish.x < hi) {
        return false;
      }
    }
    return true;
  }

  var tx = want;
  if (!safe(want)) {
    var bestScore = double.infinity;
    for (var i = 0; i <= 20; i++) {
      final double x = 0.07 + i * 0.043;
      if (!safe(x)) {
        continue;
      }
      final double score = (x - want).abs();
      if (score < bestScore) {
        bestScore = score;
        tx = x;
      }
    }
    if (bestScore == double.infinity) {
      tx = round.playerX;
    }
    ty = Round.maxPlayerY;
  }
  round.steer(tx, ty);
}
