import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reefy/progression/player_progress.dart';
import 'package:reefy/rules/difficulty.dart';
import 'package:reefy/rules/object_color.dart';
import 'package:reefy/rules/round.dart';
import 'package:reefy/rules/round_config.dart';
import 'package:reefy/rules/round_result.dart';
import 'package:reefy/services/ad_gateway.dart';
import 'package:reefy/services/ad_policy.dart';
import 'package:reefy/services/analytics.dart';
import 'package:reefy/services/audio.dart';
import 'package:reefy/services/rewards.dart';
import 'package:reefy/services/reefy_services.dart';

void main() {
  const RoundConfig quiet = RoundConfig(
    beltSpeed: 1,
    spawnInterval: 30,
    difficultySteps: <DifficultyStep>[],
  );

  Round endedRound() {
    final Round round = Round(config: quiet);
    for (var i = 0; i < 3; i++) {
      round.spawn(color: ObjectColor.red, position: 0.2);
      round.classify(ObjectColor.blue);
    }
    return round;
  }

  test('rewarded ads are opt-in and interstitials follow the gap rules', () {
    const AdPolicy policy = AdPolicy(interstitialEveryRounds: 2);
    expect(policy.allowRewarded(optedIn: false, duringRound: false), isFalse);
    expect(policy.allowRewarded(optedIn: true, duringRound: true), isFalse);
    expect(policy.allowRewarded(optedIn: true, duringRound: false), isTrue);

    bool allow({
      bool duringRound = false,
      bool betweenRounds = true,
      bool coldStart = false,
      bool previous = false,
      int roundsSince = 2,
      bool adsRemoved = false,
    }) {
      return policy.allowInterstitial(
        duringRound: duringRound,
        betweenRounds: betweenRounds,
        coldStart: coldStart,
        previousWasInterstitial: previous,
        roundsSinceInterstitial: roundsSince,
        adsRemoved: adsRemoved,
      );
    }

    expect(allow(), isTrue);
    expect(allow(duringRound: true), isFalse);
    expect(allow(betweenRounds: false), isFalse);
    expect(allow(coldStart: true), isFalse);
    expect(allow(previous: true), isFalse);
    expect(allow(roundsSince: 1), isFalse);
    expect(allow(adsRemoved: true), isFalse);
  });

  test(
    'back to back interstitials are refused even when the cap would allow',
    () {
      const AdPolicy everyRound = AdPolicy(interstitialEveryRounds: 1);
      final AdSession session = AdSession();
      final List<String> shown = <String>[];

      bool consider() {
        return session.considerInterstitial(
          policy: everyRound,
          adsRemoved: false,
          record: () => shown.add('ad'),
        );
      }

      session.noteRoundStarted();
      session.noteRoundFinished();
      expect(consider(), isTrue);
      session.noteRoundStarted();
      session.noteRoundFinished();
      expect(consider(), isFalse);
      session.noteRoundStarted();
      session.noteRoundFinished();
      expect(consider(), isTrue);
      expect(shown, <String>['ad', 'ad']);
    },
  );

  test('rewards are granted only when the gateway completes', () async {
    final DebugAnalytics analytics = DebugAnalytics();
    final LocalAdGateway silent = LocalAdGateway(analytics: analytics);
    final LocalAdGateway completing = LocalAdGateway(
      analytics: analytics,
      completeRewarded: true,
    );
    const RewardService rewards = RewardService();
    final PlayerProgress progress = PlayerProgress();
    final Round round = endedRound();

    expect(silent.offersRewardedPlacements, isFalse);
    expect(
      await rewards.continueRound(
        gateway: silent,
        analytics: analytics,
        round: round,
        optedIn: true,
      ),
      isFalse,
    );
    expect(round.isGameOver, isTrue);
    expect(round.lives, 0);
    expect(silent.shown, <String>['rewarded:continue']);

    expect(
      await rewards.doubleCoins(
        gateway: silent,
        analytics: analytics,
        progress: progress,
        coinsEarned: 8,
        optedIn: true,
      ),
      0,
    );
    expect(progress.save.coins, 0);
    expect(
      await rewards.extraDaily(
        gateway: silent,
        analytics: analytics,
        progress: progress,
        optedIn: false,
      ),
      0,
    );

    expect(
      await rewards.continueRound(
        gateway: completing,
        analytics: analytics,
        round: round,
        optedIn: true,
      ),
      isTrue,
    );
    expect(round.isGameOver, isFalse);
    expect(round.lives, 1);
    expect(
      await rewards.doubleCoins(
        gateway: completing,
        analytics: analytics,
        progress: progress,
        coinsEarned: 8,
        optedIn: true,
      ),
      8,
    );
    expect(progress.save.coins, 8);
    final int extra = await rewards.extraDaily(
      gateway: completing,
      analytics: analytics,
      progress: progress,
      optedIn: true,
    );
    expect(extra, 15);
    expect(progress.dailyAvailable(), isTrue);

    expect(
      analytics.events.map((AnalyticsEvent event) => event.name),
      containsAll(<String>[
        AnalyticsEvent.adImpression,
        AnalyticsEvent.adRewardCompleted,
        AnalyticsEvent.rewardClaimed,
      ]),
    );
  });

  test(
    'game finished carries score, duration, difficulty, mistakes, and mode',
    () {
      final DebugAnalytics analytics = DebugAnalytics();
      final ReefyServices services = ReefyServices(
        analytics: analytics,
        trackSession: false,
      );
      services.noteRoundFinished(
        const RoundSettlement(
          result: RoundResult(
            score: 80,
            bestCombo: 4,
            bestCleanStreak: 4,
            mistakes: 3,
            objectsSorted: 8,
            durationSeconds: 42,
            difficultyStep: 2,
            scoreMarks: <ScoreMark>[],
            gameOver: true,
          ),
          roundCoins: 9,
          challengeIds: <String>['games.1'],
          challengeCoins: 5,
        ),
      );
      final AnalyticsEvent finished = analytics.events.firstWhere(
        (AnalyticsEvent event) => event.name == AnalyticsEvent.gameFinished,
      );
      expect(finished.score, 80);
      expect(finished.durationSeconds, 42);
      expect(finished.difficultyStep, 2);
      expect(finished.mistakes, 3);
      expect(finished.mode, 'endless');
      expect(
        analytics.events.map((AnalyticsEvent event) => event.name),
        contains(AnalyticsEvent.challengeCompleted),
      );
    },
  );

  test('interstitials wait for the break between rounds', () async {
    final DebugAnalytics analytics = DebugAnalytics();
    final LocalAdGateway ads = LocalAdGateway(analytics: analytics);
    final ReefyServices services = ReefyServices(
      analytics: analytics,
      ads: ads,
      adPolicy: const AdPolicy(interstitialEveryRounds: 2),
      trackSession: false,
    );
    const RoundSettlement settlement = RoundSettlement(
      result: RoundResult(
        score: 80,
        bestCombo: 4,
        bestCleanStreak: 4,
        mistakes: 3,
        objectsSorted: 8,
        durationSeconds: 42,
        difficultyStep: 2,
        scoreMarks: <ScoreMark>[],
        gameOver: true,
      ),
      roundCoins: 9,
      challengeIds: <String>[],
      challengeCoins: 0,
    );
    Future<void> round() async {
      services.noteRoundStarted();
      services.noteRoundFinished(settlement);
      await services.breakBetweenRounds();
    }

    // Finishing a round never shows an ad by itself; it only makes sure the
    // consent flow has started.
    services.noteRoundStarted();
    services.noteRoundFinished(settlement);
    expect(ads.shown, isEmpty);
    expect(ads.starts, 1);
    await services.breakBetweenRounds();
    expect(ads.shown, isEmpty);

    await round();
    expect(ads.shown, <String>['interstitial']);

    // A rewarded video in this break means no interstitial after it.
    await round();
    services.noteRoundStarted();
    services.noteRoundFinished(settlement);
    services.noteRewardedWatched();
    await services.breakBetweenRounds();
    expect(ads.shown, <String>['interstitial']);

    // Remove ads stops interstitials for good.
    services.progress.replaceSave(
      services.progress.save.copyWith(adsRemoved: true),
    );
    for (int i = 0; i < 4; i += 1) {
      await round();
    }
    expect(ads.shown, <String>['interstitial']);
    expect(services.adsRemoved, isTrue);
  });

  test('store ad policy spares new players and spaces interstitials', () {
    const AdPolicy policy = AdPolicy.store;
    bool allow({int lifetime = 20, double? since, int rounds = 3}) {
      return policy.allowInterstitial(
        duringRound: false,
        betweenRounds: true,
        coldStart: false,
        previousWasInterstitial: false,
        roundsSinceInterstitial: rounds,
        adsRemoved: false,
        secondsSinceInterstitial: since,
        lifetimeRounds: lifetime,
      );
    }

    expect(allow(), isTrue);
    expect(allow(lifetime: 4), isFalse);
    expect(allow(lifetime: 5), isTrue);
    expect(allow(rounds: 2), isFalse);
    expect(allow(since: 60), isFalse);
    expect(allow(since: 180), isTrue);
  });

  test('music and effects are independent and cues exist on disk', () async {
    final RecordingAudioOutput output = RecordingAudioOutput();
    final AudioDirector audio = AudioDirector(
      output: output,
      music: 0.4,
      effects: 0.5,
    );
    audio.play(AudioCue.correct);
    await Future<void>.delayed(Duration.zero);
    expect(output.effects, <AudioCue>[AudioCue.correct]);
    expect(output.effectVolumes, <double>[0.5]);

    audio.setEffectsVolume(0);
    audio.play(AudioCue.wrong);
    audio.setMusicVolume(0.25);
    await Future<void>.delayed(Duration.zero);
    expect(output.effects, <AudioCue>[AudioCue.correct]);
    expect(output.musicVolumes, <double>[0.25]);

    audio.setEffectsVolume(1);
    audio.play(AudioCue.gameOver);
    await Future<void>.delayed(Duration.zero);
    expect(output.effects, <AudioCue>[AudioCue.correct, AudioCue.gameOver]);
    expect(output.musicVolumes, <double>[0.25]);

    for (final String name in <String>[
      'correct',
      'wrong',
      'combo',
      'button',
      'reward',
      'game_over',
      'music',
    ]) {
      final File file = File('assets/audio/$name.wav');
      expect(file.existsSync(), isTrue, reason: name);
      expect(file.lengthSync(), greaterThan(44));
    }
  });

  test('domain code does not reference an ad, purchase, or analytics SDK', () {
    final String pubspec = File('pubspec.yaml').readAsStringSync();
    // AdMob is the one ad SDK, and only its gateway imports it.
    expect(pubspec.contains('google_mobile_ads'), isTrue);
    // The store SDK is allowed in one file, behind the StoreBackend seam.
    expect(pubspec.contains('in_app_purchase'), isTrue);
    for (final FileSystemEntity entity in Directory(
      'lib',
    ).listSync(recursive: true)) {
      final String path = entity.path.replaceAll(r'\', '/');
      if (entity is! File || !path.endsWith('.dart')) {
        continue;
      }
      final String source = entity.readAsStringSync();
      if (path != 'lib/services/admob_gateway.dart') {
        expect(source.contains('package:google_mobile_ads'), isFalse);
        expect(source.contains('package:app_tracking_transparency'), isFalse);
      }
      if (path != 'lib/services/purchases.dart') {
        expect(
          source.contains('package:in_app_purchase'),
          isFalse,
          reason: path,
        );
      }
    }
    // Firebase is the one analytics and online SDK, and only these files
    // import it. Screens talk to the OnlineService seam.
    const Set<String> firebaseFiles = <String>{
      'lib/core/firebase_config.dart',
      'lib/services/firebase_analytics_sink.dart',
      'lib/services/firebase_bootstrap.dart',
      'lib/online/firebase_online_service.dart',
      'lib/notifications/firebase_push_platform.dart',
    };
    for (final FileSystemEntity entity in Directory(
      'lib',
    ).listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) {
        continue;
      }
      final String path = entity.path.replaceAll(r'\', '/');
      if (firebaseFiles.contains(path)) {
        continue;
      }
      final String source = entity.readAsStringSync();
      for (final String sdk in <String>[
        'package:firebase_',
        'package:cloud_firestore',
        'package:cloud_functions',
        'package:google_sign_in',
      ]) {
        expect(source.contains(sdk), isFalse, reason: path);
      }
    }
    for (final FileSystemEntity entity in Directory('lib/rules').listSync()) {
      if (entity is! File || !entity.path.endsWith('.dart')) {
        continue;
      }
      final String source = entity.readAsStringSync();
      expect(source.contains('google_mobile_ads'), isFalse);
      expect(source.contains('in_app_purchase'), isFalse);
      expect(source.contains('firebase'), isFalse);
      expect(source.contains('package:reefy/services'), isFalse);
      expect(source.contains('package:reefy/shell'), isFalse);
    }
  });
}
