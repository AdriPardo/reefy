import 'package:material_ui/material_ui.dart';

import 'package:reefy/core/release_flags.dart';
import 'package:reefy/progression/challenges.dart';
import 'package:reefy/progression/player_save.dart';
import 'package:reefy/services/purchases.dart';
import 'package:reefy/shell/account_card.dart';
import 'package:reefy/shell/store_section.dart';
import 'package:reefy/shell/strings.dart';
import 'package:reefy/shell/reefy_colors.dart';
import 'package:reefy/shell/reefy_page.dart';
import 'package:reefy/shell/reefy_scope.dart';
import 'package:reefy/shell/reefy_widgets.dart';

/// Music, effects, vibration, the tutorial, and a few lifetime numbers.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final Strings s = Strings.of(context);
    final services = ReefyScope.watch(context);
    final PlayerSave save =
        services?.progress.save ?? const PlayerSave.initial();
    const TextStyle label = TextStyle(
      color: ReefyColors.cream,
      fontSize: 16,
      fontWeight: FontWeight.w800,
    );

    Widget stat(String name, String value) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                name,
                style: const TextStyle(
                  color: ReefyColors.mist,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              value,
              style: const TextStyle(
                color: ReefyColors.cream,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      );
    }

    return ReefyPage(
      title: s.settings,
      showCoins: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: <Widget>[
          ReefyCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.music_note_rounded,
                      color: ReefyColors.sun,
                    ),
                    const SizedBox(width: 8),
                    Text(s.music, style: label),
                  ],
                ),
                Slider(
                  value: save.musicVolume,
                  onChanged: services == null
                      ? null
                      : (double value) {
                          services.progress.setMusicVolume(value);
                          services.audio.setMusicVolume(value);
                        },
                ),
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.volume_up_rounded,
                      color: ReefyColors.sun,
                    ),
                    const SizedBox(width: 8),
                    Text(s.effects, style: label),
                  ],
                ),
                Slider(
                  value: save.effectsVolume,
                  onChanged: services == null
                      ? null
                      : (double value) {
                          services.progress.setEffectsVolume(value);
                          services.audio.setEffectsVolume(value);
                        },
                ),
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.vibration_rounded,
                      color: ReefyColors.sun,
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(s.vibration, style: label)),
                    Switch(
                      value: save.hapticsOn,
                      onChanged: services == null
                          ? null
                          : (bool on) {
                              services.progress.setHaptics(on);
                              services.haptics.enabled = on;
                            },
                    ),
                  ],
                ),
                if (services != null && services.notificationsAvailable)
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.notifications_active_rounded,
                        color: ReefyColors.sun,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(s.notificationsSetting, style: label),
                      ),
                      Switch(
                        value: services.notificationsOn,
                        onChanged: (bool on) async {
                          final ScaffoldMessengerState? messenger =
                              ScaffoldMessenger.maybeOf(context);
                          final bool allowed = await services.setNotifications(
                            on,
                          );
                          if (on && !allowed) {
                            messenger?.showSnackBar(
                              SnackBar(content: Text(s.notificationsBlocked)),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                if (services != null && services.analyticsAvailable)
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.insights_rounded,
                        color: ReefyColors.sun,
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(s.statsSharing, style: label)),
                      Switch(
                        value:
                            save.analyticsConsent == AnalyticsConsent.granted,
                        onChanged: (bool on) {
                          services.setAnalyticsConsent(on);
                        },
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ReefyCard(
            onTap: services == null
                ? null
                : () {
                    services.progress.replaceSave(
                      save.copyWith(hintSeen: false, seenTips: <String>[]),
                    );
                    ScaffoldMessenger.maybeOf(
                      context,
                    )?.showSnackBar(SnackBar(content: Text(s.tutorialReset)));
                  },
            child: Row(
              children: <Widget>[
                const Icon(Icons.school_rounded, color: ReefyColors.mint),
                const SizedBox(width: 10),
                Expanded(child: Text(s.replayTutorial, style: label)),
                const Icon(
                  Icons.replay_rounded,
                  color: ReefyColors.mist,
                  size: 22,
                ),
              ],
            ),
          ),
          if (services != null &&
              services.adPrivacyOptionsRequired) ...<Widget>[
            const SizedBox(height: 12),
            ReefyCard(
              onTap: () => services.showAdPrivacyOptions(),
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.privacy_tip_rounded,
                    color: ReefyColors.sky,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(s.adPrivacy, style: label),
                        Text(
                          s.adPrivacyBody,
                          style: const TextStyle(
                            color: ReefyColors.mist,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: ReefyColors.mist,
                    size: 22,
                  ),
                ],
              ),
            ),
          ],
          if (services != null && services.online.available) ...<Widget>[
            SectionTitle(s.account),
            AccountCard(services: services),
          ],
          SectionTitle(s.stats),
          ReefyCard(
            child: Column(
              children: <Widget>[
                stat(s.gamesPlayed, '${save.totalGames}'),
                stat(s.bestScore, '${save.bestScore}'),
                stat(s.bestCombo, '${save.bestCombo}'),
                stat(
                  s.challengesDone,
                  '${save.completedChallenges.where((String id) => challengeById(id) != null).length} / ${challengeCatalog.length}',
                ),
              ],
            ),
          ),
          if (services != null &&
              ReleaseFlags.realMoney &&
              services.purchases.available) ...<Widget>[
            const SizedBox(height: 12),
            if (save.adsRemoved && ReleaseFlags.ads)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  s.adsRemovedNote,
                  style: const TextStyle(
                    color: ReefyColors.mint,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ReefyCard(
              onTap: () async {
                final PurchaseService purchases = services.purchases;
                await purchases.restore();
                final PurchaseNotice? notice = purchases.notice.value;
                purchases.notice.value = null;
                if (notice != null && context.mounted) {
                  showPurchaseNotice(context, notice);
                }
              },
              child: Row(
                children: <Widget>[
                  const Icon(Icons.restore_rounded, color: ReefyColors.sky),
                  const SizedBox(width: 10),
                  Expanded(child: Text(s.restorePurchases, style: label)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
