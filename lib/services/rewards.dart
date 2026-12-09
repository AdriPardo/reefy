import 'package:reefy/progression/player_progress.dart';
import 'package:reefy/rules/round.dart';
import 'package:reefy/services/ad_gateway.dart';
import 'package:reefy/services/ad_policy.dart';
import 'package:reefy/services/analytics.dart';

/// Grants continue, double coins, or an extra daily only after the gateway
/// reports completion. A gateway that cannot complete leaves the save alone.
class RewardService {
  const RewardService({this.policy = const AdPolicy()});

  final AdPolicy policy;

  Future<bool> continueRound({
    required AdGateway gateway,
    required Analytics analytics,
    required Round round,
    required bool optedIn,
  }) async {
    if (!policy.allowRewarded(optedIn: optedIn, duringRound: false)) {
      return false;
    }
    if (!round.isGameOver) {
      return false;
    }
    final bool completed = await gateway.showRewarded(rewardType: 'continue');
    if (!completed || !round.continueOnce()) {
      return false;
    }
    analytics.track(
      const AnalyticsEvent(
        name: AnalyticsEvent.rewardClaimed,
        rewardType: 'continue',
        mode: 'endless',
      ),
    );
    return true;
  }

  Future<int> doubleCoins({
    required AdGateway gateway,
    required Analytics analytics,
    required PlayerProgress progress,
    required int coinsEarned,
    required bool optedIn,
  }) async {
    if (coinsEarned <= 0) {
      return 0;
    }
    if (!policy.allowRewarded(optedIn: optedIn, duringRound: false)) {
      return 0;
    }
    final bool completed = await gateway.showRewarded(
      rewardType: 'double_coins',
    );
    if (!completed) {
      return 0;
    }
    progress.addCoins(coinsEarned);
    analytics.track(
      AnalyticsEvent(
        name: AnalyticsEvent.rewardClaimed,
        rewardType: 'double_coins',
        mode: 'endless',
      ),
    );
    return coinsEarned;
  }

  Future<int> extraDaily({
    required AdGateway gateway,
    required Analytics analytics,
    required PlayerProgress progress,
    required bool optedIn,
  }) async {
    if (!policy.allowRewarded(optedIn: optedIn, duringRound: false)) {
      return 0;
    }
    final bool completed = await gateway.showRewarded(
      rewardType: 'extra_daily',
    );
    if (!completed) {
      return 0;
    }
    final int coins = progress.claimExtraDaily();
    if (coins <= 0) {
      return 0;
    }
    analytics.track(
      const AnalyticsEvent(
        name: AnalyticsEvent.rewardClaimed,
        rewardType: 'extra_daily',
        mode: 'endless',
      ),
    );
    return coins;
  }
}
