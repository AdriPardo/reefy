import 'package:reefy/progression/clock.dart';
import 'package:reefy/progression/player_save.dart';

/// One optional claim per local calendar day on a seven-day streak calendar.
///
/// Claiming on consecutive days walks the calendar. Missing a day starts the
/// calendar again from day 1. The last day also grants one charge of each
/// booster. Skipping a claim never blocks play.
class DailyRewardTrack {
  const DailyRewardTrack({
    this.coins = const <int>[15, 20, 25, 35, 45, 60, 120],
    this.boosterDay = 7,
  });

  final List<int> coins;

  /// Day of the calendar (1-based) that also grants boosters.
  final int boosterDay;

  bool isAvailable(PlayerSave save, DateTime now) {
    if (coins.isEmpty) {
      return false;
    }
    return save.lastDailyRewardDate != localDate(now);
  }

  /// Streak the player would have after claiming today.
  int streakAfterClaim(PlayerSave save, DateTime now) {
    final String? last = save.lastDailyRewardDate;
    if (last == localDate(now)) {
      return save.dailyStreak;
    }
    if (last != null && last == localDate(_yesterday(now))) {
      return save.dailyStreak + 1;
    }
    return 1;
  }

  /// Day of the calendar (0-based) today's claim pays, or the day just paid.
  int dayIndex(PlayerSave save, DateTime now) {
    if (coins.isEmpty) {
      return 0;
    }
    return (streakAfterClaim(save, now) - 1) % coins.length;
  }

  int peek(PlayerSave save, [DateTime? now]) {
    if (coins.isEmpty) {
      return 0;
    }
    if (now == null) {
      return coins[save.dailyRewardIndex % coins.length];
    }
    return coins[dayIndex(save, now)];
  }

  /// Grants today's reward. Returns the coins added, or 0 when already claimed
  /// or the sequence is empty.
  DailyClaim claim(PlayerSave save, DateTime now) {
    if (!isAvailable(save, now)) {
      return DailyClaim(save, 0);
    }
    final int streak = streakAfterClaim(save, now);
    final int day = (streak - 1) % coins.length;
    final int reward = coins[day];
    final bool boosters = day + 1 == boosterDay;
    return DailyClaim(
      save.copyWith(
        coins: save.coins + reward,
        dailyRewardIndex: day + 1,
        dailyStreak: streak,
        lastDailyRewardDate: localDate(now),
        secondChanceCharges: save.secondChanceCharges + (boosters ? 1 : 0),
        slowMotionCharges: save.slowMotionCharges + (boosters ? 1 : 0),
      ),
      reward,
      boosters: boosters,
    );
  }

  /// An extra reward from a completed rewarded placement.
  ///
  /// It does not consume today's optional claim or move the streak.
  DailyClaim claimExtra(PlayerSave save) {
    if (coins.isEmpty) {
      return DailyClaim(save, 0);
    }
    final int reward = coins[save.dailyRewardIndex % coins.length];
    return DailyClaim(
      save.copyWith(
        coins: save.coins + reward,
        dailyRewardIndex: save.dailyRewardIndex + 1,
      ),
      reward,
    );
  }
}

DateTime _yesterday(DateTime now) {
  final DateTime local = now.toLocal();
  return DateTime(local.year, local.month, local.day - 1, 12);
}

class DailyClaim {
  const DailyClaim(this.save, this.coins, {this.boosters = false});

  final PlayerSave save;
  final int coins;

  /// True when this claim also added booster charges.
  final bool boosters;
}
