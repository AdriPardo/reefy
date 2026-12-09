import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'package:reefy/core/release_flags.dart';
import 'package:reefy/notifications/firebase_push_platform.dart';
import 'package:reefy/notifications/push_platform.dart';
import 'package:reefy/notifications/reminder_plan.dart';
import 'package:reefy/online/cloud_save.dart';
import 'package:reefy/online/firebase_online_service.dart';
import 'package:reefy/online/online_models.dart';
import 'package:reefy/online/online_service.dart';
import 'package:reefy/progression/player_progress.dart';
import 'package:reefy/progression/player_save.dart';
import 'package:reefy/progression/save_store.dart';
import 'package:reefy/services/ad_gateway.dart';
import 'package:reefy/services/ad_policy.dart';
import 'package:reefy/services/admob_gateway.dart';
import 'package:reefy/services/analytics.dart';
import 'package:reefy/services/audio.dart';
import 'package:reefy/services/firebase_analytics_sink.dart';
import 'package:reefy/services/haptics.dart';
import 'package:reefy/services/permission_flow.dart';
import 'package:reefy/services/purchases.dart';
import 'package:reefy/services/rewards.dart';

/// The shell's handles for save, audio, analytics, and the ad/store seams.
///
/// Rules are not constructed here. A round stays on the playfield.
class ReefyServices {
  ReefyServices({
    PlayerProgress? progress,
    Analytics? analytics,
    AdGateway? ads,
    AudioDirector? audio,
    StoreBackend? storeBackend,
    AdPolicy? adPolicy,
    RewardService? rewards,
    AdSession? adSession,
    HapticDirector? haptics,
    OnlineService? online,
    PushPlatform? push,
    bool trackSession = true,
  }) : progress = progress ?? PlayerProgress(),
       push = push ?? createPush(),
       online = online ?? createOnline(),
       haptics = haptics ?? HapticDirector(),
       analytics = analytics ?? createAnalytics(),
       audio = audio ?? AudioDirector(),
       adPolicy = adPolicy ?? AdPolicy.store,
       rewards = rewards ?? const RewardService(),
       adSession = adSession ?? AdSession(),
       ads =
           ads ??
           LocalAdGateway(analytics: analytics ?? const NoOpAnalytics()) {
    if (ads == null) {
      this.ads = createAds(
        analytics: this.analytics,
        onFullScreenChanged: _muteForAd,
      );
    }
    purchases = PurchaseService(
      progress: this.progress,
      backend: storeBackend ?? createStoreBackend(),
      analytics: this.analytics,
    );
    if (trackSession) {
      this.analytics.track(
        const AnalyticsEvent(name: AnalyticsEvent.sessionStarted),
      );
    }
    permissions = PermissionFlow(
      progress: this.progress,
      steps: <PermissionStep>[
        AnalyticsPermissionStep(
          available: () => analyticsAvailable,
          current: () => this.progress.save.analyticsConsent,
          answer: setAnalyticsConsent,
        ),
        AdConsentStep(undecided: adConsentUndecided, request: requestAdConsent),
        NotificationPermissionStep(
          undecided: () => notificationPermissionUndecided,
          request: requestNotificationPermission,
          later: postponeNotifications,
        ),
      ],
    );
  }

  final PlayerProgress progress;
  final Analytics analytics;
  AdGateway ads;
  final AudioDirector audio;
  final HapticDirector haptics;

  /// Real-money shop: coin packs, bundles, and remove-ads.
  late final PurchaseService purchases;
  final AdPolicy adPolicy;
  final RewardService rewards;
  final AdSession adSession;

  /// Rankings, leagues, the account and the cloud save.
  final OnlineService online;

  /// The phone's notifications: permission, reminders, Cloud Messaging.
  final PushPlatform push;

  /// Words for local reminders. The app sets it from the device language;
  /// until then no reminder is scheduled.
  ReminderCopy? reminderCopy;

  /// Screen a tapped notification asks for (`rankings`, `missions`). The app
  /// opens it and sets this back to null.
  final ValueNotifier<String?> openRoute = ValueNotifier<String?>(null);

  StreamSubscription<String>? _tokenRefresh;
  StreamSubscription<String?>? _openedSub;

  /// Set when an account's progress and this phone's differ and the player
  /// must pick one. The app shows a dialog while it is not null.
  final ValueNotifier<SaveConflict?> saveConflict =
      ValueNotifier<SaveConflict?>(null);

  /// When and in what order the app asks for permissions. The splash asks
  /// the first time; the menu asks again later after a "not now".
  late final PermissionFlow permissions;

  final Completer<void> _ready = Completer<void>();

  /// Completes once the saved profile is loaded, so the splash knows whether
  /// this is a first launch. A graph built without [attachPlatformSave]
  /// (tests, previews) is ready at once.
  Future<void> get ready => _attaching ? _ready.future : Future<void>.value();
  bool _attaching = false;

  Timer? _uploadTimer;
  String? _lastUploaded;
  bool _watchingSave = false;

  /// Opens a file-backed profile when the platform can provide a directory.
  ///
  /// The widget tree does not wait on this. Until it returns, the in-memory
  /// defaults are what the menu shows.
  Future<void> attachPlatformSave() async {
    _attaching = true;
    try {
      await _attachPlatformSave();
    } finally {
      if (!_ready.isCompleted) {
        _ready.complete();
      }
    }
  }

  Future<void> _attachPlatformSave() async {
    final SaveRepository repository = await openSaveRepository();
    progress.attachRepository(repository);
    await progress.load();
    audio.applySaved(
      music: progress.save.musicVolume,
      effects: progress.save.effectsVolume,
    );
    haptics.enabled = progress.save.hapticsOn;
    await _applyConsent();
    if (ReleaseFlags.realMoney) {
      unawaited(purchases.start());
    }
    unawaited(_startAdsIfDecided());
    if (rankingsOptedIn && online.available) {
      unawaited(startOnline());
    }
    if (push.available) {
      _openedSub ??= push.opened.listen(_onNotificationOpened);
      if (notificationsOn) {
        unawaited(_startNotifications());
      }
    }
  }

  // Notifications. When to ask lives in the splash/permission flow; these are
  // the calls it uses.

  /// True when this build can show notifications (false in tests and on
  /// desktop).
  bool get notificationsAvailable => push.available;

  /// True when the player said yes in the game.
  bool get notificationsOn =>
      progress.save.notificationsConsent == NotificationsConsent.granted;

  /// True while the player has never answered about notifications.
  bool get notificationPermissionUndecided =>
      notificationsAvailable &&
      progress.save.notificationsConsent == NotificationsConsent.unasked;

  /// True on a first launch: undecided and never offered before.
  bool get shouldAskNotificationsAtLaunch =>
      notificationPermissionUndecided && progress.save.notificationAsks == 0;

  /// Shows the system prompt and stores the answer. Safe to call more than
  /// once; never throws. True when notifications are allowed.
  Future<bool> requestNotificationPermission() async {
    if (!notificationsAvailable) {
      return false;
    }
    final bool allowed = await push.requestPermission();
    progress.setNotificationsConsent(allowed);
    analytics.track(
      AnalyticsEvent(
        name: allowed
            ? AnalyticsEvent.notificationsAllowed
            : AnalyticsEvent.notificationsDenied,
      ),
    );
    if (allowed) {
      await _startNotifications();
    }
    return allowed;
  }

  /// Same as [requestNotificationPermission].
  Future<bool> enableNotifications() => requestNotificationPermission();

  /// The player said "not now" to the game's own card. Counts the offer so
  /// the flow can space the next one out; the answer stays undecided.
  void postponeNotifications() {
    progress.noteNotificationAsk();
  }

  /// The settings switch. On asks the system again (Android re-prompts; iOS
  /// only returns the saved answer). Off clears reminders and the token.
  Future<bool> setNotifications(bool on) async {
    if (on) {
      return requestNotificationPermission();
    }
    progress.setNotificationsConsent(false);
    await _tokenRefresh?.cancel();
    _tokenRefresh = null;
    await push.cancelScheduled();
    await push.setTopics(subscribed: false, language: _language);
    if (rankingsOptedIn) {
      await online.setPushToken(null, language: _language);
    }
    return false;
  }

  String get _language =>
      PlatformDispatcher.instance.locale.languageCode == 'es' ? 'es' : 'en';

  Future<void> _startNotifications() async {
    await push.start();
    await push.setTopics(subscribed: true, language: _language);
    await _sendPushToken();
    _tokenRefresh ??= push.tokenRefresh.listen((String token) {
      if (rankingsOptedIn && notificationsOn) {
        unawaited(online.setPushToken(token, language: _language));
      }
    });
  }

  Future<void> _sendPushToken() async {
    if (!notificationsOn || !rankingsOptedIn || !online.available) {
      return;
    }
    final String? token = await push.token();
    if (token != null) {
      await online.setPushToken(token, language: _language);
    }
  }

  void _onNotificationOpened(String? route) {
    analytics.track(
      AnalyticsEvent(
        name: AnalyticsEvent.notificationOpened,
        rewardType: route ?? 'menu',
      ),
    );
    if (route != null && route.isNotEmpty) {
      openRoute.value = route;
    }
  }

  /// The reminders to leave for a player who leaves now.
  List<LocalNote> reminderNotes(ReminderCopy copy) {
    final DateTime now = progress.clock.now();
    final PlayerSave save = progress.save;
    final bool claimedToday = !progress.dailyAvailable();
    final int liveStreak = claimedToday
        ? save.dailyStreak
        : progress.daily.streakAfterClaim(save, now) - 1;
    final List<PlannedReminder> plan = planReminders(
      ReminderInputs(
        now: now,
        dailyStreak: liveStreak,
        dailyClaimedToday: claimedToday,
        inLeague: rankingsOptedIn,
      ),
    );
    return <LocalNote>[
      for (final PlannedReminder reminder in plan)
        LocalNote(
          id: reminder.kind.id,
          at: reminder.at,
          title: copy.reminderTitle(reminder),
          body: copy.reminderBody(reminder, bestScore: save.bestScore),
          route: reminder.kind.route,
        ),
    ];
  }

  /// The app went to the background: leave reminders for later.
  Future<void> appPaused() async {
    final ReminderCopy? copy = reminderCopy;
    if (!notificationsOn || !push.available || copy == null) {
      return;
    }
    await push.schedule(
      reminderNotes(copy),
      channelName: copy.notificationChannel,
    );
  }

  /// The player is back: reminders that have not fired are not needed.
  Future<void> appResumed() async {
    if (!notificationsOn || !push.available) {
      return;
    }
    await push.cancelScheduled();
  }

  /// True only after the player joins leagues and rankings.
  bool get rankingsOptedIn =>
      progress.save.rankingsConsent == RankingsConsent.granted;

  /// True when this build can talk to the rankings backend.
  bool get rankingsAvailable => online.available;

  /// Days between two league invites on the results screen.
  static const int leagueInviteEveryDays = 3;

  /// True while the player has not answered the leagues question and this
  /// build can reach the backend. Drives the menu tag.
  bool get leagueInvitePending =>
      rankingsAvailable &&
      progress.save.rankingsConsent == RankingsConsent.unasked;

  /// True while the player is out of the leagues and could be invited:
  /// never asked, or said "not now". Someone who left after joining is not
  /// chased.
  bool get leagueInviteAllowed =>
      rankingsAvailable && !rankingsOptedIn && !progress.save.rankingsEverOn;

  /// Whether this results screen should invite the player to the leagues.
  ///
  /// Call once per finished round. The first round always invites; after
  /// that, at most once every [leagueInviteEveryDays] days while the player
  /// stays out. Never without a backend.
  bool takeLeagueInvite() {
    if (!leagueInviteAllowed) {
      return false;
    }
    return progress.takeLeagueInvite(everyDays: leagueInviteEveryDays);
  }

  /// Stores the rankings choice. Joining is what first contacts the server.
  ///
  /// Once joined, the server keeps the player in the leagues week after week.
  /// Leaving tells it to stop, so the next week starts without them.
  Future<void> setRankingsConsent(bool granted) async {
    final bool wasIn = rankingsOptedIn;
    progress.setRankingsConsent(granted);
    if (granted) {
      if (online.available) {
        await startOnline();
      }
    } else {
      if (wasIn && online.available) {
        await online.leaveLeagues();
      }
      await stopOnline();
    }
  }

  /// Stops uploads and round reports. Does not call the server.
  Future<void> stopOnline() async {
    _uploadTimer?.cancel();
    if (_watchingSave) {
      progress.removeListener(_scheduleUpload);
      _watchingSave = false;
    }
    await online.stop();
  }

  /// Deletes the server copy after the player has left. Explicit, so this
  /// call is allowed to contact the server.
  Future<bool> deleteOnlineData() async {
    if (!online.available) {
      return false;
    }
    final bool deleted = await online.deleteAccount(startFresh: false);
    await stopOnline();
    if (deleted) {
      progress.forgetOnlineData();
    }
    return deleted;
  }

  /// Signs in (anonymously at first) and pulls the account's progress.
  Future<void> startOnline() async {
    await online.start();
    if (!_watchingSave) {
      _watchingSave = true;
      progress.addListener(_scheduleUpload);
    }
    await syncCloudSave();
    if (notificationsOn) {
      await _sendPushToken();
    }
  }

  /// Compares the account's progress with this phone's and acts on it.
  Future<void> syncCloudSave() async {
    if (!(online.account?.linked ?? false)) {
      return;
    }
    final CloudSave? cloud = await online.fetchCloudSave();
    switch (chooseSave(local: progress.save, cloud: cloud)) {
      case SaveChoice.keepLocal:
        await uploadSaveNow();
      case SaveChoice.useCloud:
        _applyCloud(cloud!);
      case SaveChoice.ask:
        saveConflict.value = SaveConflict(
          local: progress.save,
          cloud: cloud!.decode()!,
        );
    }
  }

  /// Rankings opt-in is this phone's choice. A cloud profile must not clear it.
  PlayerSave _keepRankingsChoice(PlayerSave incoming) {
    return incoming.copyWith(
      notificationsConsent: progress.save.notificationsConsent,
      notificationAskDate: progress.save.notificationAskDate,
      notificationAsks: progress.save.notificationAsks,
      rankingsConsent: progress.save.rankingsConsent,
      rankingsEverOn: progress.save.rankingsEverOn || incoming.rankingsEverOn,
    );
  }

  void _applyCloud(CloudSave cloud) {
    final PlayerSave? incoming = cloud.decode();
    if (incoming == null) {
      return;
    }
    final PlayerSave save = _keepRankingsChoice(incoming);
    _lastUploaded = save.encode();
    progress.replaceSave(save);
    audio.applySaved(music: save.musicVolume, effects: save.effectsVolume);
    haptics.enabled = save.hapticsOn;
  }

  /// The player's pick after [saveConflict].
  Future<void> resolveSaveConflict({required bool useCloud}) async {
    final SaveConflict? conflict = saveConflict.value;
    saveConflict.value = null;
    if (conflict == null) {
      return;
    }
    if (useCloud) {
      progress.replaceSave(_keepRankingsChoice(conflict.cloud));
      audio.applySaved(
        music: conflict.cloud.musicVolume,
        effects: conflict.cloud.effectsVolume,
      );
      haptics.enabled = conflict.cloud.hapticsOn;
    }
    await uploadSaveNow();
  }

  /// Signs in with Google or Apple and keeps the progress safe.
  Future<LinkOutcome> signIn(AccountProvider provider) async {
    if (!rankingsOptedIn) {
      return LinkOutcome.failed;
    }
    final LinkOutcome outcome = await online.signIn(provider);
    switch (outcome) {
      case LinkOutcome.linked:
        await uploadSaveNow();
      case LinkOutcome.switched:
        _lastUploaded = null;
        await syncCloudSave();
      case LinkOutcome.cancelled:
      case LinkOutcome.failed:
        break;
    }
    return outcome;
  }

  /// Pays a finished league week into the save. Returns the coins added.
  Future<int> claimLeagueResult(LeagueResult result) async {
    if (!rankingsOptedIn) {
      return 0;
    }
    final int coins = await online.claim(result);
    progress.addCoins(coins);
    return coins;
  }

  void _scheduleUpload() {
    if (!(online.account?.linked ?? false) || saveConflict.value != null) {
      return;
    }
    _uploadTimer?.cancel();
    _uploadTimer = Timer(const Duration(seconds: 15), () {
      unawaited(uploadSaveNow());
    });
  }

  /// Writes the progress to the account now, unless it has not changed.
  Future<void> uploadSaveNow() async {
    _uploadTimer?.cancel();
    if (!rankingsOptedIn || saveConflict.value != null) {
      return;
    }
    final String encoded = progress.save.encode();
    if (encoded == _lastUploaded) {
      return;
    }
    if (await online.uploadSave(progress.save)) {
      _lastUploaded = encoded;
    }
  }

  /// True when a Firebase project is configured for this platform, so the
  /// first-launch question and the settings switch make sense.
  bool get analyticsAvailable {
    final Analytics current = analytics;
    return current is ConsentedAnalytics && current.available;
  }

  /// Stores the player's answer and starts or stops sending.
  Future<void> setAnalyticsConsent(bool granted) async {
    progress.setAnalyticsConsent(granted);
    await _applyConsent();
    if (granted) {
      analytics.track(
        const AnalyticsEvent(name: AnalyticsEvent.analyticsAllowed),
      );
    }
  }

  Future<void> _applyConsent() async {
    final Analytics current = analytics;
    if (current is ConsentedAnalytics) {
      await current.setAllowed(
        progress.save.analyticsConsent == AnalyticsConsent.granted,
      );
    }
  }

  void noteRoundStarted({String mode = 'endless'}) {
    adSession.noteRoundStarted();
    progress.noteRoundStart();
    if (rankingsOptedIn) {
      online.roundStarted(mode);
    }
    analytics.track(
      AnalyticsEvent(name: AnalyticsEvent.gameStarted, mode: mode),
    );
  }

  void noteRoundFinished(RoundSettlement settlement) {
    adSession.noteRoundFinished();
    final result = settlement.result;
    if (rankingsOptedIn) {
      unawaited(online.roundFinished(result, localDay: progress.today));
    }
    analytics.track(
      AnalyticsEvent(
        name: AnalyticsEvent.gameFinished,
        score: result.score,
        durationSeconds: result.durationSeconds,
        difficultyStep: result.difficultyStep,
        mistakes: result.mistakes,
        mode: result.mode,
        level: settlement.levelAfter,
      ),
    );
    if (settlement.leveledUp) {
      analytics.track(
        AnalyticsEvent(
          name: AnalyticsEvent.levelUp,
          level: settlement.levelAfter,
        ),
      );
    }
    for (final String id in settlement.challengeIds) {
      analytics.track(
        AnalyticsEvent(
          name: AnalyticsEvent.challengeCompleted,
          rewardType: id,
          mode: result.mode,
          score: result.score,
        ),
      );
    }
    if (ReleaseFlags.ads) {
      // Safety net: if no splash asked for ad consent yet, ask now that the
      // first round is over. Later calls just wait on the first one.
      unawaited(requestAdConsent());
    }
  }

  // --- Ads -----------------------------------------------------------------

  /// Runs the ad consent flow (UMP form where required, then ATT on iOS),
  /// starts AdMob and preloads ads. Idempotent and never throws. Does
  /// nothing in tests, on desktop, or with [ReleaseFlags.ads] off.
  Future<void> requestAdConsent() async {
    if (!ReleaseFlags.ads) {
      return;
    }
    await ads.start();
  }

  /// True when [requestAdConsent] would show a prompt (UMP form still
  /// required, or ATT never answered on iOS).
  Future<bool> adConsentUndecided() async {
    if (!ReleaseFlags.ads) {
      return false;
    }
    return ads.consentUndecided();
  }

  /// On a later launch, consent is already decided, so AdMob can start with
  /// no dialog at all. A pending prompt waits for the splash or round one.
  Future<void> _startAdsIfDecided() async {
    if (!ReleaseFlags.ads || await ads.consentUndecided()) {
      return;
    }
    await ads.start();
  }

  /// True when the player bought "Remove ads". Rewarded videos stay on
  /// offer because the player chooses them.
  bool get adsRemoved => progress.save.adsRemoved;

  /// True when a rewarded button should show on the results screen.
  bool get rewardedAvailable =>
      ReleaseFlags.ads && ads.offersRewardedPlacements;

  /// True when settings must offer a way to change ad consent (GDPR).
  bool get adPrivacyOptionsRequired =>
      ReleaseFlags.ads && ads.privacyOptionsRequired;

  Future<void> showAdPrivacyOptions() => ads.showPrivacyOptions();

  /// Records a rewarded video, so no interstitial follows it in this break.
  void noteRewardedWatched() => adSession.noteRewardedWatched();

  /// Call on the way out of the results screen (play again or menu). Shows
  /// an interstitial when the policy allows one and waits for it to close.
  Future<void> breakBetweenRounds() async {
    if (!ReleaseFlags.ads) {
      return;
    }
    bool allowed = false;
    adSession.considerInterstitial(
      policy: adPolicy,
      adsRemoved: adsRemoved,
      lifetimeRounds: progress.save.totalGames,
      now: DateTime.now(),
      record: () => allowed = true,
    );
    if (allowed) {
      await ads.showInterstitial();
    }
  }

  void _muteForAd(bool showing) {
    audio.setMusicVolume(showing ? 0 : progress.save.musicVolume);
  }
}

/// AdMob on Android and iOS when ads are on. Tests, desktop and builds with
/// ads off get the offline gateway, which never shows anything.
AdGateway createAds({
  required Analytics analytics,
  void Function(bool showing)? onFullScreenChanged,
}) {
  final bool mobile = Platform.isAndroid || Platform.isIOS;
  if (!ReleaseFlags.ads ||
      !mobile ||
      Platform.environment.containsKey('FLUTTER_TEST')) {
    return LocalAdGateway(analytics: analytics);
  }
  return AdMobGateway(
    analytics: analytics,
    onFullScreenChanged: onFullScreenChanged,
  );
}

Future<SaveRepository> openSaveRepository() async {
  if (Platform.environment.containsKey('FLUTTER_TEST')) {
    return SaveRepository(MemorySaveStore());
  }
  try {
    final Directory directory = await getApplicationDocumentsDirectory();
    return SaveRepository(FileSaveStore(directory));
  } on Object catch (error) {
    debugPrint('Save directory unavailable, using memory: $error');
    return SaveRepository(MemorySaveStore());
  }
}

/// Local logging, plus Firebase when this platform has a configured project.
/// Firebase still sends nothing until the player says yes.
Analytics createAnalytics() {
  final options = FirebaseAnalyticsSink.optionsForPlatform();
  return ConsentedAnalytics(
    local: createLocalAnalytics(),
    sink: options == null ? null : FirebaseAnalyticsSink(options),
  );
}

/// Notifications through Firebase when this platform has a configured
/// project. Tests and desktop builds get the no-op.
PushPlatform createPush() {
  final options = FirebaseAnalyticsSink.optionsForPlatform();
  if (options == null || Platform.environment.containsKey('FLUTTER_TEST')) {
    return NoPushPlatform();
  }
  return FirebasePushPlatform(options);
}

/// Firebase rankings and accounts when this platform has a configured
/// project. Tests and desktop builds get the offline no-op.
OnlineService createOnline() {
  final options = FirebaseAnalyticsSink.optionsForPlatform();
  if (options == null || Platform.environment.containsKey('FLUTTER_TEST')) {
    return OfflineService();
  }
  return FirebaseOnlineService(options);
}
