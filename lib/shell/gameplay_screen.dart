import 'dart:async';
import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';

import 'package:reefy/core/route_names.dart';
import 'package:reefy/game/presentation.dart';
import 'package:reefy/game/reefy_playfield.dart';
import 'package:reefy/progression/boosters.dart';
import 'package:reefy/progression/missions.dart';
import 'package:reefy/progression/player_progress.dart';
import 'package:reefy/progression/player_save.dart';
import 'package:reefy/rules/difficulty.dart';
import 'package:reefy/rules/object_color.dart';
import 'package:reefy/rules/round.dart';
import 'package:reefy/rules/round_config.dart';
import 'package:reefy/rules/round_event.dart';
import 'package:reefy/rules/round_result.dart';
import 'package:reefy/rules/round_snapshot.dart';
import 'package:reefy/services/ad_gateway.dart';
import 'package:reefy/services/analytics.dart';
import 'package:reefy/services/audio.dart';
import 'package:reefy/services/haptics.dart';
import 'package:reefy/services/reefy_services.dart';
import 'package:reefy/shell/continue_offer.dart';
import 'package:reefy/shell/game_over_panel.dart';
import 'package:reefy/shell/pause_panel.dart';
import 'package:reefy/shell/play_hud.dart';
import 'package:reefy/shell/strings.dart';
import 'package:reefy/shell/reefy_colors.dart';
import 'package:reefy/shell/reefy_scope.dart';

/// Which kind of round the play route runs.
enum GameMode { endless, daily }

/// Route arguments for the play route.
class GameplayArgs {
  const GameplayArgs({this.mode = GameMode.endless});

  final GameMode mode;
}

/// The opening of a first-ever round: slower, scripted, with the schedule
/// pushed back so the player learns the verb before anything new appears.
RoundConfig tutorialConfig() {
  return RoundConfig(
    beltSpeed: 0.18,
    spawnInterval: 1.2,
    safeOpeningSeconds: 14,
    difficultySteps: <DifficultyStep>[
      DifficultyStep(atSeconds: 14, beltSpeed: 0.24),
      DifficultyStep(atSeconds: 20, spawnInterval: 0.95),
      for (final DifficultyStep step in defaultDifficultySteps)
        DifficultyStep(
          atSeconds: step.atSeconds + 20,
          beltSpeed: step.beltSpeed,
          spawnInterval: step.spawnInterval,
          colors: step.colors,
          lanes: step.lanes,
          wave: step.wave,
          unlock: step.unlock,
          swaps: step.swaps,
        ),
    ],
  );
}

/// Saved tip id for a novelty key. Special objects keep their older
/// `kind_*` ids so players who already saw them are not told again.
String noveltyTip(String key) => key.startsWith('kind_') ? key : 'novelty_$key';

/// Novelties [save] has already announced, as round novelty keys.
Set<String> knownNovelties(PlayerSave save) {
  return <String>{
    for (final String tip in save.seenTips)
      if (tip.startsWith('novelty_'))
        tip.substring('novelty_'.length)
      else if (tip.startsWith('kind_'))
        tip,
  };
}

/// The play route: HUD, belts, pause, tutorial, unlock banners, and results.
class GameplayScreen extends StatefulWidget {
  const GameplayScreen({super.key});

  @override
  State<GameplayScreen> createState() => _GameplayScreenState();
}

class _GameplayScreenState extends State<GameplayScreen>
    with WidgetsBindingObserver {
  ReefyPlayfield? _game;
  ReefyServices? _services;
  GameMode _mode = GameMode.endless;
  bool _bound = false;
  bool _settled = false;

  /// True while the "watch an ad to continue" offer covers a game over that
  /// is not settled yet. Settling waits so a continued round counts as one.
  bool _offeringContinue = false;

  /// True while a rewarded video or an interstitial is on screen or loading.
  bool _adBusy = false;

  /// True once double coins was claimed for the current results.
  bool _doubled = false;

  /// Whether this round's results invite the player to the leagues.
  bool _leagueInvite = false;
  bool _tutorial = false;
  bool _tipShown = false;
  int _seenEvent = 0;
  int _seenMilestones = 0;
  int _seenUnlock = 0;
  int _seenSwapWarning = 0;
  int _seenSwap = 0;
  bool _seenFever = false;
  RoundSettlement? _settlement;
  _Notice? _notice;
  Timer? _noticeTimer;
  _Splash? _splash;
  int _splashSerial = 0;
  Timer? _splashTimer;

  /// Seconds left before a resumed round starts again, or null.
  int? _countdown;
  Timer? _countdownTimer;

  AdGateway? _ads;

  /// A video finished loading or was used: refresh the ad buttons.
  void _onAds() {
    if (mounted) {
      setState(() {});
    }
  }

  String get _modeName => _mode == GameMode.daily ? 'daily' : 'endless';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ReefyServices? services = ReefyScope.maybeOf(context);
    _services = services;
    _game?.reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_bound || services == null) {
      return;
    }
    _bound = true;
    _ads = services.ads..addListener(_onAds);
    final Object? args = ModalRoute.of(context)?.settings.arguments;
    if (args is GameplayArgs) {
      _mode = args.mode;
    }
    final PlayerSave save = services.progress.save;
    _tutorial = !save.hintSeen && _mode == GameMode.endless;
    final Strings s = Strings.of(context);
    final Set<String> known = knownNovelties(save);
    final Round round = switch (_mode) {
      GameMode.daily => Round(
        random: math.Random(dateSeed(services.progress.today)),
        knownNovelties: known,
      ),
      GameMode.endless when _tutorial => Round(
        config: tutorialConfig(),
        scriptedColors: const <ObjectColor>[
          ObjectColor.red,
          ObjectColor.blue,
          ObjectColor.yellow,
          ObjectColor.blue,
          ObjectColor.red,
          ObjectColor.yellow,
        ],
        knownNovelties: known,
      ),
      GameMode.endless => Round(
        config: RoundConfig(pace: services.progress.paceForNextRound()),
        knownNovelties: known,
      ),
    };
    final ReefyPlayfield game = ReefyPlayfield(
      round: round,
      presentation: resolvePresentation(
        themeId: save.selectedTheme,
        objectSkinId: save.selectedObjectSkin,
        containerId: save.selectedContainer,
        backgroundId: save.selectedBackground,
      ),
      labels: PlayfieldLabels(
        perfect: s.perfect,
        fever: s.fever,
        dodged: s.dodged,
        coin: s.coinPlus,
        swap: s.swapCue,
        grew: s.grew,
      ),
    );
    game.guide = _tutorial;
    game.reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    game.hud.addListener(_onHud);
    _game = game;
    services.noteRoundStarted(mode: _modeName);
    if (_tutorial) {
      _notice = _Notice(icon: Icons.swipe_rounded, title: s.tutorialTap);
      _noticeTimer = Timer(const Duration(seconds: 6), () {
        if (mounted) {
          setState(() => _notice = null);
        }
      });
    }
  }

  @override
  void dispose() {
    _ads?.removeListener(_onAds);
    WidgetsBinding.instance.removeObserver(this);
    _noticeTimer?.cancel();
    _splashTimer?.cancel();
    _countdownTimer?.cancel();
    final ReefyPlayfield? game = _game;
    if (game != null) {
      game.hud.removeListener(_onHud);
      game.hud.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      _cancelCountdown();
      _game?.pauseRound();
    }
  }

  /// Hides the pause panel and counts 3, 2, 1 before the belt moves again,
  /// so the player has their fingers back on the bins.
  void _startCountdown() {
    final ReefyPlayfield? game = _game;
    if (game == null || !game.round.isPaused || _countdown != null) {
      return;
    }
    _countdownTimer?.cancel();
    setState(() => _countdown = 3);
    _services?.haptics.fire(HapticCue.tap);
    _countdownTimer = Timer.periodic(const Duration(milliseconds: 600), (
      Timer timer,
    ) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final int next = (_countdown ?? 1) - 1;
      if (next <= 0) {
        timer.cancel();
        setState(() => _countdown = null);
        game.resumeRound();
        _services?.haptics.fire(HapticCue.success);
        return;
      }
      _services?.haptics.fire(HapticCue.tap);
      setState(() => _countdown = next);
    });
  }

  /// Stops a running countdown; the round stays paused.
  void _cancelCountdown() {
    if (_countdown == null) {
      return;
    }
    _countdownTimer?.cancel();
    if (mounted) {
      setState(() => _countdown = null);
    }
  }

  void _showNotice(_Notice notice, {double seconds = 3.2}) {
    _noticeTimer?.cancel();
    setState(() => _notice = notice);
    _noticeTimer = Timer(Duration(milliseconds: (seconds * 1000).round()), () {
      if (mounted) {
        setState(() => _notice = null);
      }
    });
  }

  void _onHud() {
    if (!mounted) {
      return;
    }
    final ReefyServices? services = _services;
    final ReefyPlayfield? game = _game;
    if (services == null || game == null) {
      return;
    }
    final RoundSnapshot snapshot = game.hud.value;
    final PlayerProgress progress = services.progress;
    if (_mode == GameMode.endless && snapshot.score > progress.save.bestScore) {
      progress.noteScore(snapshot.score);
    }
    final List<String> completed = progress.observe(game.round);
    for (final String id in completed) {
      services.analytics.track(
        AnalyticsEvent(
          name: AnalyticsEvent.challengeCompleted,
          rewardType: id,
          score: snapshot.score,
          mode: _modeName,
        ),
      );
      services.audio.play(AudioCue.reward);
    }
    if (snapshot.eventSerial != _seenEvent) {
      _seenEvent = snapshot.eventSerial;
      _playEvent(services, snapshot);
      _tutorialStep(game);
    }
    if (snapshot.fever && !_seenFever) {
      services.audio.play(AudioCue.fever);
      services.haptics.fire(HapticCue.heavy);
    }
    _seenFever = snapshot.fever;
    if (snapshot.unlockSerial > _seenUnlock) {
      _seenUnlock = snapshot.unlockSerial;
      _announce(services, snapshot);
    }
    if (snapshot.swapWarningSerial > _seenSwapWarning) {
      _seenSwapWarning = snapshot.swapWarningSerial;
      // Heard and felt, so the warning works without looking at the bins.
      services.audio.play(AudioCue.unlock, rate: 1.25);
      services.haptics.fire(HapticCue.milestone);
    }
    if (snapshot.swapSerial > _seenSwap) {
      _seenSwap = snapshot.swapSerial;
      services.haptics.fire(HapticCue.heavy);
    }
    if (snapshot.milestonesReached > _seenMilestones) {
      _seenMilestones = snapshot.milestonesReached;
      services.analytics.track(
        AnalyticsEvent(
          name: AnalyticsEvent.comboReached,
          score: snapshot.score,
          mode: _modeName,
        ),
      );
    }
    if (snapshot.isGameOver && !_settled && !_offeringContinue && !_adBusy) {
      if (_canOfferContinue(services, game)) {
        setState(() => _offeringContinue = true);
        return;
      }
      _settle(services, game);
    }
  }

  /// One continue per round, endless mode only (the daily run stays fair),
  /// never during the tutorial, and only with a video ready to play.
  bool _canOfferContinue(ReefyServices services, ReefyPlayfield game) {
    return _mode == GameMode.endless &&
        !_tutorial &&
        !game.round.continueUsed &&
        services.rewardedAvailable;
  }

  void _settle(ReefyServices services, ReefyPlayfield game) {
    final PlayerProgress progress = services.progress;
    if (_settled) {
      return;
    }
    _settled = true;
    if (_tutorial) {
      _finishTutorial(services);
      game.guide = false;
    }
    final RoundSettlement settlement = progress.finish(
      game.round,
      mode: _modeName,
    );
    services.noteRoundFinished(settlement);
    _leagueInvite = services.takeLeagueInvite();
    if (settlement.leveledUp) {
      services.audio.play(AudioCue.levelUp);
    }
    setState(() => _settlement = settlement);
  }

  void _tutorialStep(ReefyPlayfield game) {
    if (!_tutorial) {
      return;
    }
    final int sorted = game.round.objectsSorted;
    if (sorted >= 4 && game.guide) {
      game.guide = false;
    }
    if (sorted >= 6 && !_tipShown) {
      _tipShown = true;
      _showNotice(
        _Notice(
          icon: Icons.auto_awesome_rounded,
          title: Strings.of(context).tutorialPerfect,
        ),
        seconds: 5,
      );
    }
    if (sorted >= 10) {
      final ReefyServices? services = _services;
      if (services != null) {
        _finishTutorial(services);
      }
    }
  }

  void _finishTutorial(ReefyServices services) {
    services.progress.markHintSeen();
    _tutorial = false;
    services.analytics.track(
      const AnalyticsEvent(name: AnalyticsEvent.tutorialCompleted),
    );
  }

  void _announce(ReefyServices services, RoundSnapshot snapshot) {
    final String? key = snapshot.lastUnlockKey;
    if (!snapshot.lastUnlockAnnounced || key == null) {
      // Already known: it slides in without a banner. A light tick is enough.
      services.haptics.fire(HapticCue.tap);
      return;
    }
    // Each novelty gets its banner once, ever.
    services.progress.firstTimeTip(noveltyTip(key));
    final Strings s = Strings.of(context);
    final _Splash? splash = switch (snapshot.lastUnlock) {
      RoundUnlock.color => _Splash(
        headline: s.splashNewColor,
        title: s
            .colorName(ObjectColor.values[snapshot.activeColors - 1])
            .toUpperCase(),
        color: ReefyColors.sorting[snapshot.activeColors - 1],
        icon: Icons.add_rounded,
      ),
      RoundUnlock.lane => _Splash(
        headline: s.splashNewBelt,
        title: s.beltCount(snapshot.lanes).toUpperCase(),
        color: ReefyColors.sky,
        icon: Icons.view_column_rounded,
      ),
      RoundUnlock.wave => _Splash(
        headline: s.splashWave,
        title: s.waveCount(_game?.round.wave ?? 2).toUpperCase(),
        color: ReefyColors.sun,
        icon: Icons.dynamic_feed_rounded,
      ),
      RoundUnlock.swap => _Splash(
        headline: s.splashSwap,
        title: s.swapTitle.toUpperCase(),
        color: ReefyColors.coral,
        icon: Icons.swap_horiz_rounded,
      ),
      _ => null,
    };
    if (splash != null) {
      services.audio.play(AudioCue.unlock);
      services.haptics.fire(HapticCue.milestone);
      _splashTimer?.cancel();
      setState(() {
        _splash = splash;
        _splashSerial += 1;
      });
      final bool firstExtraBelt =
          snapshot.lastUnlock == RoundUnlock.lane && snapshot.lanes == 2;
      final bool firstSwaps = snapshot.lastUnlock == RoundUnlock.swap;
      _splashTimer = Timer(const Duration(milliseconds: 2400), () {
        if (!mounted) {
          return;
        }
        setState(() => _splash = null);
        if (firstExtraBelt && services.progress.firstTimeTip('belts')) {
          // The tip waits for the splash so the two do not overlap.
          _showNotice(
            _Notice(
              icon: Icons.view_column_rounded,
              title: s.beltCount(2),
              body: s.newBeltHint,
              color: ReefyColors.sky,
            ),
            seconds: 4.5,
          );
        } else if (firstSwaps && services.progress.firstTimeTip('swaps')) {
          _showNotice(
            _Notice(
              icon: Icons.swap_horiz_rounded,
              title: s.swapTitle,
              body: s.swapHint,
              color: ReefyColors.coral,
            ),
            seconds: 5,
          );
        }
      });
      return;
    }
    final _Notice? notice = switch (snapshot.lastUnlock) {
      RoundUnlock.kind when snapshot.lastUnlockedKind != null => _Notice(
        icon: switch (snapshot.lastUnlockedKind!) {
          ObjectKind.bomb => Icons.dangerous_rounded,
          ObjectKind.wild => Icons.auto_awesome_rounded,
          ObjectKind.chameleon => Icons.change_circle_rounded,
          ObjectKind.coin => Icons.monetization_on_rounded,
          ObjectKind.normal => Icons.circle,
        },
        title: s.kindTitle(snapshot.lastUnlockedKind!),
        body: s.kindBody(snapshot.lastUnlockedKind!),
        color: snapshot.lastUnlockedKind == ObjectKind.bomb
            ? ReefyColors.coral
            : ReefyColors.sun,
      ),
      _ => null,
    };
    if (notice == null) {
      return;
    }
    services.audio.play(AudioCue.unlock);
    services.haptics.fire(HapticCue.milestone);
    _showNotice(notice, seconds: 3.6);
  }

  void _playEvent(ReefyServices services, RoundSnapshot snapshot) {
    switch (snapshot.lastEvent) {
      case RoundEvent.gameOver:
        services.audio.play(AudioCue.gameOver);
        services.haptics.fire(HapticCue.heavy);
      case RoundEvent.correct:
        if (snapshot.lastEventMilestone) {
          services.audio.play(AudioCue.combo);
          services.haptics.fire(HapticCue.milestone);
        } else if (snapshot.lastEventPerfect) {
          services.audio.play(AudioCue.perfect);
          services.haptics.fire(HapticCue.success);
        } else {
          final double rate = 1 + math.min(snapshot.combo, 24) * 0.015;
          services.audio.play(AudioCue.correct, rate: rate);
          services.haptics.fire(HapticCue.success);
        }
      case RoundEvent.wrong || RoundEvent.miss:
        services.audio.play(AudioCue.wrong);
        services.haptics.fire(HapticCue.mistake);
      case RoundEvent.bomb:
        services.audio.play(AudioCue.bomb);
        services.haptics.fire(HapticCue.heavy);
      case RoundEvent.dodged:
        services.audio.play(AudioCue.button);
        services.haptics.fire(HapticCue.tap);
      case RoundEvent.none:
        break;
    }
  }

  /// Leaves the results screen: an interstitial may play first (policy
  /// permitting), then [next] runs.
  Future<void> _leaveResults(void Function() next) async {
    final ReefyServices? services = _services;
    if (services == null || _adBusy) {
      return;
    }
    setState(() => _adBusy = true);
    try {
      await services.breakBetweenRounds();
    } finally {
      if (mounted) {
        setState(() => _adBusy = false);
      }
    }
    if (mounted) {
      next();
    }
  }

  void _playAgain() {
    final ReefyPlayfield? game = _game;
    final ReefyServices? services = _services;
    if (game == null || services == null) {
      return;
    }
    _settled = false;
    _offeringContinue = false;
    _doubled = false;
    _leagueInvite = false;
    _seenEvent = 0;
    _seenMilestones = 0;
    _seenUnlock = 0;
    _seenSwapWarning = 0;
    _seenSwap = 0;
    _seenFever = false;
    _splashTimer?.cancel();
    setState(() {
      _settlement = null;
      _notice = null;
      _splash = null;
    });
    game.restart(
      pace: _mode == GameMode.endless
          ? services.progress.paceForNextRound()
          : null,
    );
    services.noteRoundStarted(mode: _modeName);
  }

  void _use(Booster booster) {
    final ReefyPlayfield? game = _game;
    final ReefyServices? services = _services;
    if (game == null || services == null) {
      return;
    }
    final PlayerSave? next = booster.use(game.round, services.progress.save);
    if (next == null) {
      return;
    }
    services.progress.replaceSave(next);
    game.syncHud();
    services.audio.play(AudioCue.reward);
    services.haptics.fire(HapticCue.milestone);
  }

  /// The player chose to watch a video for one more life. On success the
  /// round comes back paused and counts 3, 2, 1 like a resume.
  Future<void> _continue() async {
    final ReefyPlayfield? game = _game;
    final ReefyServices? services = _services;
    if (game == null || services == null || _adBusy) {
      return;
    }
    setState(() => _adBusy = true);
    bool restored = false;
    try {
      restored = await services.rewards.continueRound(
        gateway: services.ads,
        analytics: services.analytics,
        round: game.round,
        optedIn: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _adBusy = false;
          _offeringContinue = false;
        });
      }
    }
    if (!mounted) {
      return;
    }
    if (!restored) {
      _declineContinue();
      return;
    }
    services.noteRewardedWatched();
    game.syncHud();
    game.pauseRound();
    _startCountdown();
  }

  /// No thanks, a timeout, or a video that did not finish: settle the round
  /// and show the results.
  void _declineContinue() {
    final ReefyPlayfield? game = _game;
    final ReefyServices? services = _services;
    if (game == null || services == null || !mounted) {
      return;
    }
    setState(() => _offeringContinue = false);
    if (game.round.isGameOver) {
      _settle(services, game);
    }
  }

  Future<void> _doubleCoins() async {
    final ReefyServices? services = _services;
    if (services == null || _adBusy || _doubled) {
      return;
    }
    setState(() => _adBusy = true);
    int added = 0;
    try {
      added = await services.rewards.doubleCoins(
        gateway: services.ads,
        analytics: services.analytics,
        progress: services.progress,
        coinsEarned: services.progress.lastRoundCoins,
        optedIn: true,
      );
    } finally {
      if (mounted) {
        setState(() => _adBusy = false);
      }
    }
    if (!mounted || added <= 0) {
      return;
    }
    services.noteRewardedWatched();
    services.audio.play(AudioCue.reward);
    services.haptics.fire(HapticCue.milestone);
    setState(() => _doubled = true);
  }

  GameOverDetails _details(PlayerProgress progress, RoundSettlement? done) {
    if (done == null) {
      return const GameOverDetails();
    }
    final List<MissionStatus> missions = progress.missions();
    final List<MissionStatus> weekly = progress.weeklyMissions();
    final next = progress.nearestChallenge(done.result);
    final RoundResult result = done.result;
    final int lost =
        result.livesLostToMisses +
        result.livesLostToWrongTaps +
        result.livesLostToBombs;
    return GameOverDetails(
      livesLostLine: lost == 0
          ? null
          : Strings.of(context).livesLost(
              missed: result.livesLostToMisses,
              wrong: result.livesLostToWrongTaps,
              bombs: result.livesLostToBombs,
            ),
      newBest: done.newBest,
      previousBest: done.previousBest,
      xpGained: done.xpGained,
      level: progress.level,
      xpInto: progress.xpIntoLevel,
      xpNeed: progress.xpForNext,
      levelRewards: done.levelRewards,
      challengesDone: done.challengeIds,
      missionsDone: <MissionDefinition>[
        for (final int slot in done.missionsCompleted)
          if (slot < missions.length) missions[slot].definition,
      ],
      weeklyDone: <MissionDefinition>[
        for (final int slot in done.weeklyCompleted)
          if (slot < weekly.length) weekly[slot].definition,
      ],
      achievementsReached: done.achievementsReached,
      nextChallengeId: next?.id,
      nextChallengeProgress: next?.progress ?? 0,
      title: _mode == GameMode.daily ? Strings.of(context).dailyRun : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ReefyPlayfield? game = _game;
    final ReefyServices? services = ReefyScope.watch(context) ?? _services;
    if (game == null || services == null) {
      return const ColoredBox(color: ReefyColors.ink);
    }
    final Strings s = Strings.of(context);
    final PlayerSave save = services.progress.save;
    final int shownBest = _mode == GameMode.daily
        ? services.progress.dailyRunBest
        : save.bestScore;

    // A back gesture (iOS edge swipe, Android back) must never drop the
    // round. It pauses instead; the pause panel has the way out.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (didPop) {
          return;
        }
        if (game.round.isGameOver) {
          Navigator.of(context).pop();
          return;
        }
        if (_countdown != null) {
          _cancelCountdown();
          return;
        }
        if (game.pauseRound()) {
          services.audio.play(AudioCue.button);
        }
      },
      child: Scaffold(
        backgroundColor: game.presentation.background,
        body: Stack(
          children: <Widget>[
            Positioned.fill(
              child: ColoredBox(color: game.presentation.background),
            ),
            SafeArea(
              child: Column(
                children: <Widget>[
                  ValueListenableBuilder<RoundSnapshot>(
                    valueListenable: game.hud,
                    builder: (BuildContext context, RoundSnapshot snapshot, _) {
                      return PlayHud(
                        snapshot: snapshot,
                        bestScore: shownBest,
                        onPause: snapshot.isGameOver || snapshot.isPaused
                            ? null
                            : () {
                                game.pauseRound();
                              },
                        actions: <HudAction>[
                          for (final Booster booster in boosterCatalog)
                            if (_charges(booster, save) > 0)
                              HudAction(
                                label: booster.id == 'second_chance'
                                    ? s.secondChance
                                    : s.slow,
                                icon: booster.id == 'second_chance'
                                    ? Icons.favorite_rounded
                                    : Icons.slow_motion_video_rounded,
                                count: _charges(booster, save),
                                onPressed: booster.canUse(game.round, save)
                                    ? () => _use(booster)
                                    : null,
                              ),
                        ],
                      );
                    },
                  ),
                  Expanded(
                    child: Stack(
                      children: <Widget>[
                        Positioned.fill(
                          child: GameWidget<ReefyPlayfield>(
                            game: game,
                            autofocus: false,
                          ),
                        ),
                        if (_splash != null)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: Align(
                                // High on the belts, so the objects about to
                                // reach the bins stay in sight.
                                alignment: const Alignment(0, -0.55),
                                child: _SplashView(
                                  key: ValueKey<int>(_splashSerial),
                                  splash: _splash!,
                                ),
                              ),
                            ),
                          ),
                        Positioned(
                          left: 12,
                          right: 12,
                          top: 8,
                          child: IgnorePointer(
                            ignoring: _notice == null,
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 280),
                              transitionBuilder:
                                  (Widget child, Animation<double> animation) {
                                    return SlideTransition(
                                      position: Tween<Offset>(
                                        begin: const Offset(0, -0.6),
                                        end: Offset.zero,
                                      ).animate(animation),
                                      child: FadeTransition(
                                        opacity: animation,
                                        child: child,
                                      ),
                                    );
                                  },
                              child: _notice == null
                                  ? const SizedBox.shrink()
                                  : _NoticeCard(
                                      key: ValueKey<_Notice>(_notice!),
                                      notice: _notice!,
                                      onDismiss: () {
                                        _noticeTimer?.cancel();
                                        setState(() => _notice = null);
                                      },
                                      dismissLabel: s.gotIt,
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            ValueListenableBuilder<RoundSnapshot>(
              valueListenable: game.hud,
              builder: (BuildContext context, RoundSnapshot snapshot, _) {
                if (snapshot.isPaused && _countdown != null) {
                  return _CountdownView(value: _countdown!);
                }
                if (snapshot.isPaused) {
                  return PausePanel(
                    onResume: _startCountdown,
                    onMenu: () {
                      Navigator.of(context).pop();
                    },
                  );
                }
                if (!snapshot.isGameOver) {
                  return const SizedBox.shrink();
                }
                if (_offeringContinue) {
                  return ContinueOffer(
                    score: snapshot.score,
                    busy: _adBusy,
                    onWatch: _continue,
                    onDecline: _declineContinue,
                  );
                }
                final RoundSettlement? done = _settlement;
                final int coins =
                    done?.coinsAwarded ??
                    services.progress.lastRoundCoins +
                        services.progress.lastChallengeCoins;
                final bool canDouble =
                    services.rewardedAvailable &&
                    !_doubled &&
                    services.progress.lastRoundCoins > 0;
                return GameOverPanel(
                  score: snapshot.score,
                  bestScore: shownBest,
                  coinsEarned: _doubled
                      ? coins + services.progress.lastRoundCoins
                      : coins,
                  details: _details(services.progress, done),
                  onPlayAgain: () => _leaveResults(_playAgain),
                  onMenu: () => _leaveResults(() {
                    Navigator.of(context).pop();
                  }),
                  onDoubleCoins: canDouble ? () => _doubleCoins() : null,
                  onJoinLeague: _leagueInvite && services.leagueInviteAllowed
                      ? () {
                          Navigator.of(context)
                              .pushReplacementNamed(RouteNames.rankings);
                        }
                      : null,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  int _charges(Booster booster, PlayerSave save) {
    return booster.id == 'second_chance'
        ? save.secondChanceCharges
        : save.slowMotionCharges;
  }
}

/// The 3, 2, 1 shown over the frozen belt before play resumes.
class _CountdownView extends StatelessWidget {
  const _CountdownView({required this.value});

  final int value;

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: ColoredBox(
        color: const Color(0x6604182C),
        child: Center(
          child: TweenAnimationBuilder<double>(
            key: ValueKey<int>(value),
            tween: Tween<double>(begin: 1.6, end: 1),
            duration: const Duration(milliseconds: 380),
            curve: Curves.easeOutBack,
            builder: (BuildContext context, double scale, Widget? child) {
              return Transform.scale(scale: scale, child: child);
            },
            child: Text(
              '$value',
              style: const TextStyle(
                color: ReefyColors.cream,
                fontSize: 120,
                fontWeight: FontWeight.w900,
                height: 1,
                shadows: <Shadow>[
                  Shadow(color: Color(0xAA000000), offset: Offset(0, 8)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Big centered announcement for a new color, belt, or wave.
class _Splash {
  const _Splash({
    required this.headline,
    required this.title,
    required this.color,
    required this.icon,
  });

  final String headline;
  final String title;
  final Color color;
  final IconData icon;
}

class _SplashView extends StatefulWidget {
  const _SplashView({required this.splash, super.key});

  final _Splash splash;

  @override
  State<_SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<_SplashView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final _Splash splash = widget.splash;
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        final double t = _controller.value;
        final double scale = t < 0.18
            ? Curves.easeOutBack.transform(t / 0.18)
            : 1 + 0.03 * math.sin((t - 0.18) * 18);
        final double opacity = t < 0.8 ? 1 : (1 - (t - 0.8) / 0.2);
        return Opacity(
          opacity: opacity.clamp(0.0, 1.0),
          child: Transform.scale(scale: scale, child: child),
        );
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 32),
        padding: const EdgeInsets.fromLTRB(18, 12, 22, 12),
        decoration: BoxDecoration(
          color: const Color(0xD90B3A5C),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: splash.color, width: 3),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: splash.color.withValues(alpha: 0.45),
              blurRadius: 28,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: splash.color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 4),
              ),
              child: Icon(splash.icon, color: Colors.white, size: 32),
            ),
            const SizedBox(width: 14),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    splash.headline,
                    style: const TextStyle(
                      color: ReefyColors.cream,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      splash.title,
                      style: TextStyle(
                        color: splash.color,
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        height: 1.05,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Notice {
  _Notice({
    required this.icon,
    required this.title,
    this.body,
    this.color = ReefyColors.sun,
  });

  final IconData icon;
  final String title;
  final String? body;
  final Color color;
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({
    required this.notice,
    required this.onDismiss,
    required this.dismissLabel,
    super.key,
  });

  final _Notice notice;
  final VoidCallback onDismiss;
  final String dismissLabel;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xEE0B3A5C),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: notice.color, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        child: Row(
          children: <Widget>[
            Icon(notice.icon, color: notice.color, size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    notice.title,
                    style: const TextStyle(
                      color: ReefyColors.cream,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (notice.body != null)
                    Text(
                      notice.body!,
                      style: const TextStyle(
                        color: ReefyColors.mist,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
            TextButton(
              onPressed: onDismiss,
              child: Text(
                dismissLabel,
                style: const TextStyle(
                  color: ReefyColors.sun,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
