import 'dart:async';

import 'package:reefy/progression/player_progress.dart';
import 'package:reefy/progression/player_save.dart';

/// The questions the app asks the player for permission.
///
/// The order here is the order the splash asks them in: the gentle,
/// in-app question first, then notifications, then the ad consent that ends
/// on a system alert (ATT on iOS, the Google consent form in the EEA/UK).
enum PermissionKind { analytics, notifications, ads }

/// One permission question.
///
/// A step never decides when it is asked. [PermissionFlow] does: once on
/// the splash, and later at a good moment when the player said "not now".
abstract interface class PermissionStep {
  PermissionKind get kind;

  /// True while the player has not given a final answer and this build can
  /// ask. Async because ATT and the Google consent form must be queried.
  Future<bool> isPending();

  /// Whether the card may offer "Not now". False for the ad consent: Apple
  /// asks that a screen before the tracking alert only leads to it.
  bool get canPostpone;

  /// The player tapped the main button. Shows the system alert when there is
  /// one and stores the answer.
  Future<void> accept();

  /// The player tapped "Not now". Nothing is stored as a final answer.
  Future<void> postpone();
}

/// Anonymous stats (Firebase Analytics). "Not now" leaves the answer
/// unasked; the menu asks again later with a final Yes/No card.
class AnalyticsPermissionStep implements PermissionStep {
  AnalyticsPermissionStep({
    required this._available,
    required this._current,
    required this._answer,
  });

  final bool Function() _available;
  final AnalyticsConsent Function() _current;
  final Future<void> Function(bool granted) _answer;

  @override
  PermissionKind get kind => PermissionKind.analytics;

  @override
  bool get canPostpone => true;

  @override
  Future<bool> isPending() async =>
      _available() && _current() == AnalyticsConsent.unasked;

  @override
  Future<void> accept() => _answer(true);

  @override
  Future<void> postpone() async {}
}

/// Push and local reminders. Wraps the notifications service so this file
/// does not depend on it: [undecided] is true while the player has never
/// answered, [request] shows the system alert, [later] records "not now".
class NotificationPermissionStep implements PermissionStep {
  NotificationPermissionStep({
    required this._undecided,
    required this._request,
    this._later,
  });

  final bool Function() _undecided;
  final Future<bool> Function() _request;
  final void Function()? _later;

  @override
  PermissionKind get kind => PermissionKind.notifications;

  @override
  bool get canPostpone => true;

  @override
  Future<bool> isPending() async => _undecided();

  @override
  Future<void> accept() async {
    await _request();
  }

  @override
  Future<void> postpone() async => _later?.call();
}

/// Ad consent: the Google consent form where the law needs it, then the
/// iOS tracking alert. Only one button leads on to the system alert.
class AdConsentStep implements PermissionStep {
  AdConsentStep({required this._undecided, required this._request});

  final Future<bool> Function() _undecided;
  final Future<void> Function() _request;

  @override
  PermissionKind get kind => PermissionKind.ads;

  @override
  bool get canPostpone => false;

  @override
  Future<bool> isPending() => _undecided();

  @override
  Future<void> accept() => _request();

  @override
  Future<void> postpone() async {}
}

/// Decides when each permission question is asked.
///
/// - First launch: the splash asks every pending question, one card at a
///   time. A kind is asked on the splash once ever, so a player who updates
///   the app and has a new question pending also sees it there once.
/// - If a step fails (a platform error), it is not marked, so the next
///   launch asks again.
/// - "Not now" brings the question back later as a card in the menu, at a
///   good moment: back from a round, once the player has played a few
///   rounds, at least [offerGapDays] days after the last offer, one
///   question at a time, and at most [maxOffers] times in all.
class PermissionFlow {
  PermissionFlow({required this.progress, List<PermissionStep>? steps})
    : _steps = <PermissionStep>[...?steps];

  final PlayerProgress progress;
  final List<PermissionStep> _steps;

  /// Rounds a player has finished before the menu asks again.
  static const int laterMinGames = 3;

  /// Days between two offers of the same question.
  static const int offerGapDays = 2;

  /// Times a question is offered in all, the splash included.
  static const int maxOffers = 3;

  /// Adds a step. Steps are kept in [PermissionKind] order; a second step of
  /// the same kind replaces the first.
  void register(PermissionStep step) {
    _steps
      ..removeWhere((PermissionStep s) => s.kind == step.kind)
      ..add(step)
      ..sort(
        (PermissionStep a, PermissionStep b) =>
            a.kind.index.compareTo(b.kind.index),
      );
  }

  List<PermissionStep> get steps => List<PermissionStep>.unmodifiable(_steps);

  static String launchTip(PermissionKind kind) =>
      'permission_launch_${kind.name}';

  static String _laterPrefix(PermissionKind kind) =>
      'permission_later_${kind.name}_';

  /// Whether the splash has already asked about [kind].
  bool askedAtLaunch(PermissionKind kind) =>
      progress.save.seenTips.contains(launchTip(kind));

  /// Local dates of every "not now" for [kind], oldest first.
  List<String> postponedOn(PermissionKind kind) {
    final String prefix = _laterPrefix(kind);
    return <String>[
      for (final String tip in progress.save.seenTips)
        if (tip.startsWith(prefix)) tip.substring(prefix.length),
    ]..sort();
  }

  /// The questions the splash should ask now, in order. A step that throws
  /// while checking is skipped this time.
  Future<List<PermissionStep>> launchQueue() async {
    final List<PermissionStep> queue = <PermissionStep>[];
    for (final PermissionStep step in _steps) {
      if (askedAtLaunch(step.kind)) {
        continue;
      }
      bool pending;
      try {
        pending = await step.isPending();
      } on Object {
        continue;
      }
      if (pending) {
        queue.add(step);
      } else {
        // Already answered elsewhere (an older version, Settings): never
        // show this card on the splash.
        _markLaunch(step.kind);
      }
    }
    return queue;
  }

  /// Runs the player's answer, on the splash or on a later card. Returns
  /// false when the step failed; a splash question is then asked again on
  /// the next launch.
  Future<bool> answer(PermissionStep step, {required bool accepted}) async {
    try {
      if (accepted) {
        await step.accept();
      } else {
        await step.postpone();
      }
    } on Object {
      return false;
    }
    _markLaunch(step.kind);
    if (!accepted) {
      progress.rememberTip('${_laterPrefix(step.kind)}${progress.today}');
    }
    return true;
  }

  void _markLaunch(PermissionKind kind) {
    progress.firstTimeTip(launchTip(kind));
  }

  /// The question to ask again in the menu now, or null.
  ///
  /// [playedThisSession] is true once a round has started since launch, so
  /// the card shows on the way back from a round and never at cold start.
  Future<PermissionStep?> laterQuestion({
    required bool playedThisSession,
  }) async {
    if (!playedThisSession || progress.save.totalGames < laterMinGames) {
      return null;
    }
    final DateTime today = DateTime.parse(progress.today);
    for (final PermissionStep step in _steps) {
      if (!step.canPostpone) {
        continue;
      }
      final List<String> later = postponedOn(step.kind);
      // Never postponed means answered (or not asked yet): leave it alone.
      if (later.isEmpty || later.length >= maxOffers) {
        continue;
      }
      final DateTime? last = DateTime.tryParse(later.last);
      if (last != null && today.difference(last).inDays < offerGapDays) {
        continue;
      }
      try {
        if (await step.isPending()) {
          return step;
        }
      } on Object {
        continue;
      }
    }
    return null;
  }
}
