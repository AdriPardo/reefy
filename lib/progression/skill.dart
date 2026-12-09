import 'dart:math' as math;

import 'package:reefy/progression/player_save.dart';
import 'package:reefy/rules/adaptive_pace.dart';
import 'package:reefy/rules/round_result.dart';

/// Dynamic difficulty between rounds.
///
/// Each endless round leaves a "reach": how far into the difficulty schedule
/// the player got. [PlayerSave.skillRating] is a moving average of it. The
/// next round starts from that:
///
/// - A new or struggling player starts slower (pace 0.8) and the schedule
///   adapts gently.
/// - A strong player starts faster: the schedule runs up to pace 1.3 and
///   skips up to 20 s of the slow opening.
/// - The belts start near the speed the player already handles: 75 % of
///   [PlayerSave.comfortSpeed], the top speed their recent rounds reached,
///   up to 2.2 times the opening speed. Only speed jumps ahead; new colors,
///   belts, and objects still arrive one at a time from the start. A new
///   player, with no rounds yet, always starts at normal speed.
/// - After two short rounds in a row the next one is a mercy round: slower,
///   no head start, longer breathers after a mistake.
/// - After three rounds in a row well past the rating, the next one starts a
///   little hotter.
///
/// Within the round, [AdaptivePace] keeps nudging the pace up or down.
class SkillModel {
  const SkillModel();

  /// Weight of the latest round in the moving average.
  static const double weight = 0.3;

  /// Share of [PlayerSave.comfortSpeed] the next round starts at.
  static const double comfortShare = 0.75;

  /// Fastest start, as a multiple of the opening speed.
  static const double maxStartSpeed = 2.2;

  /// A round below this fraction of the rating counts as tough.
  static const double toughBelow = 0.7;

  /// A round above this multiple of the rating counts as hot.
  static const double hotAbove = 1.25;

  bool isMercy(PlayerSave save) => save.toughRounds >= 2;

  bool isHot(PlayerSave save) => save.hotRounds >= 3;

  PaceConfig paceFor(PlayerSave save) {
    final double rating = save.skillRating;
    if (rating <= 0) {
      return const PaceConfig(adaptive: true, startPace: 0.9);
    }
    double start = _lerpPoints(rating, const <List<double>>[
      <double>[40, 0.8],
      <double>[90, 1.0],
      <double>[180, 1.2],
      <double>[260, 1.3],
    ]);
    double head = ((rating - 100) * 0.2).clamp(0, 20).toDouble();
    double speed = _lerpPoints(rating, const <List<double>>[
      <double>[100, 1.0],
      <double>[150, 1.1],
      <double>[200, 1.2],
      <double>[260, 1.3],
    ]);
    final double comfort = save.comfortSpeed;
    if (isMercy(save)) {
      return PaceConfig(
        adaptive: true,
        startPace: (start * 0.85).clamp(0.7, 1.0).toDouble(),
        minPace: 0.5,
        maxPace: 1.3,
        breatherSeconds: 7,
        // Still not back to the crawl they have long outgrown.
        startSpeed: (comfort * 0.6).clamp(1.0, 1.6).toDouble(),
      );
    }
    speed = math.max(
      speed,
      (comfort * comfortShare).clamp(1.0, maxStartSpeed).toDouble(),
    );
    if (isHot(save)) {
      start += 0.1;
      head = (head + 5).clamp(0, 24).toDouble();
      speed = math.min(maxStartSpeed + 0.1, speed + 0.05);
    }
    return PaceConfig(
      adaptive: true,
      startPace: start,
      headStartSeconds: head,
      startSpeed: speed,
    );
  }

  /// Folds an endless round into the profile. Other modes are ignored, so the
  /// daily run stays the same for everyone.
  PlayerSave update(PlayerSave save, RoundResult result) {
    if (result.mode != 'endless') {
      return save;
    }
    final double reach = result.reachedClock;
    final double oldComfort = save.comfortSpeed;
    final double comfort = oldComfort <= 0
        ? result.topSpeed
        : oldComfort * (1 - weight) + result.topSpeed * weight;
    save = save.copyWith(comfortSpeed: comfort);
    final double old = save.skillRating;
    if (old <= 0) {
      return save.copyWith(skillRating: reach, toughRounds: 0, hotRounds: 0);
    }
    final double rating = old * (1 - weight) + reach * weight;
    if (reach < old * toughBelow) {
      return save.copyWith(
        skillRating: rating,
        toughRounds: save.toughRounds + 1,
        hotRounds: 0,
      );
    }
    if (reach > old * hotAbove) {
      return save.copyWith(
        skillRating: rating,
        toughRounds: 0,
        hotRounds: save.hotRounds + 1,
      );
    }
    return save.copyWith(skillRating: rating, toughRounds: 0, hotRounds: 0);
  }

  static double _lerpPoints(double x, List<List<double>> points) {
    if (x <= points.first[0]) {
      return points.first[1];
    }
    for (var i = 1; i < points.length; i++) {
      final List<double> a = points[i - 1];
      final List<double> b = points[i];
      if (x <= b[0]) {
        return a[1] + (x - a[0]) / (b[0] - a[0]) * (b[1] - a[1]);
      }
    }
    return points.last[1];
  }
}
