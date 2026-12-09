import 'package:reefy/progression/player_save.dart';
import 'package:reefy/rules/round.dart';

/// One limited action inside a round.
///
/// More boosters are another implementation added to [boosterCatalog].
/// Charges live on the save. The effect is a method on [Round].
abstract interface class Booster {
  String get id;
  String get label;

  bool canUse(Round round, PlayerSave save);

  /// Applies the effect and spends one charge, or returns null.
  PlayerSave? use(Round round, PlayerSave save);
}

class SecondChanceBooster implements Booster {
  const SecondChanceBooster();

  @override
  String get id => 'second_chance';

  @override
  String get label => 'Second chance';

  @override
  bool canUse(Round round, PlayerSave save) {
    return save.secondChanceCharges > 0 &&
        !round.secondChanceUsed &&
        round.status == RoundStatus.playing &&
        round.lives > 0 &&
        round.lives < round.config.startingLives;
  }

  @override
  PlayerSave? use(Round round, PlayerSave save) {
    if (!canUse(round, save)) {
      return null;
    }
    if (!round.restoreOneLife()) {
      return null;
    }
    return save.copyWith(secondChanceCharges: save.secondChanceCharges - 1);
  }
}

class SlowMotionBooster implements Booster {
  const SlowMotionBooster();

  @override
  String get id => 'slow_motion';

  @override
  String get label => 'Slow';

  @override
  bool canUse(Round round, PlayerSave save) {
    return save.slowMotionCharges > 0 &&
        round.status == RoundStatus.playing &&
        !round.slowMotionActive;
  }

  @override
  PlayerSave? use(Round round, PlayerSave save) {
    if (!canUse(round, save)) {
      return null;
    }
    if (!round.startSlowMotion()) {
      return null;
    }
    return save.copyWith(slowMotionCharges: save.slowMotionCharges - 1);
  }
}

/// The boosters shipped in this build. Append to add another.
const List<Booster> boosterCatalog = <Booster>[
  SecondChanceBooster(),
  SlowMotionBooster(),
];
