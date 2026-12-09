import 'package:flutter/foundation.dart';

import 'package:reefy/online/calendar.dart';
import 'package:reefy/online/cloud_save.dart';
import 'package:reefy/online/online_models.dart';
import 'package:reefy/progression/player_save.dart';
import 'package:reefy/rules/round_result.dart';

/// Rankings, leagues, the account, and the cloud save.
///
/// A seam: the game talks to this, tests use [OfflineService] or a fake, and
/// release builds use the Firebase one. Every method fails soft. The game
/// must play the same with no network.
abstract class OnlineService extends ChangeNotifier {
  /// False when this build has no backend (tests, desktop, no Firebase keys).
  bool get available;

  OnlineStatus get status;

  /// Null until signed in, even anonymously.
  AccountInfo? get account;

  /// Sign-in buttons to show on this platform.
  Set<AccountProvider> get signInProviders;

  /// Signs in (anonymously the first time). Safe to call more than once.
  Future<void> start();

  /// Drops the local session without contacting the server.
  Future<void> stop();

  /// Asks the server for a run token, so the round can count.
  void roundStarted(String mode);

  /// Sends a finished round. Null when it could not be sent.
  Future<SubmitOutcome?> roundFinished(RoundResult result, {String? localDay});

  Future<BoardView?> board(BoardKind kind, {required String localDay});

  Future<LeagueView?> league();

  /// The oldest finished week not yet claimed.
  Future<LeagueResult?> pendingResult();

  /// Marks [result] paid. Returns the coins to add to the save.
  Future<int> claim(LeagueResult result);

  /// Null on success, or why the name was refused: `length`, `characters`,
  /// `blocked`, or `network`.
  Future<String?> setName(String name);

  Future<LinkOutcome> signIn(AccountProvider provider);

  /// Back to a fresh anonymous player. Local progress stays on the phone.
  Future<void> signOut();

  /// Deletes the account and its server data.
  ///
  /// When [startFresh] is true, starts another anonymous player. When false,
  /// leaves the session signed out.
  Future<bool> deleteAccount({bool startFresh = true});

  /// Stores this phone's Cloud Messaging token on the account, so the
  /// server can send league results. Null removes it.
  Future<void> setPushToken(String? token, {required String language}) async {}

  /// The player left the leagues: the server stops seating them in the next
  /// week's group on its own. Best effort.
  Future<void> leaveLeagues() async {}

  Future<CloudSave?> fetchCloudSave();

  Future<bool> uploadSave(PlayerSave save);
}

/// Used when there is no backend. Every call is a no-op.
class OfflineService extends OnlineService {
  @override
  bool get available => false;

  @override
  OnlineStatus get status => OnlineStatus.off;

  @override
  AccountInfo? get account => null;

  @override
  Set<AccountProvider> get signInProviders => const <AccountProvider>{};

  @override
  Future<void> start() async {}

  @override
  Future<void> stop() async {}

  @override
  void roundStarted(String mode) {}

  @override
  Future<SubmitOutcome?> roundFinished(
    RoundResult result, {
    String? localDay,
  }) async => null;

  @override
  Future<BoardView?> board(BoardKind kind, {required String localDay}) async =>
      null;

  @override
  Future<LeagueView?> league() async => null;

  @override
  Future<LeagueResult?> pendingResult() async => null;

  @override
  Future<int> claim(LeagueResult result) async => 0;

  @override
  Future<String?> setName(String name) async => 'network';

  @override
  Future<LinkOutcome> signIn(AccountProvider provider) async =>
      LinkOutcome.failed;

  @override
  Future<void> signOut() async {}

  @override
  Future<bool> deleteAccount({bool startFresh = true}) async => false;

  @override
  Future<CloudSave?> fetchCloudSave() async => null;

  @override
  Future<bool> uploadSave(PlayerSave save) async => false;
}

/// The report the server checks. Mirrors parseReport in
/// backend/functions/src/rules/scoring.ts.
Map<String, Object> runReport(RoundResult result, {String? localDay}) {
  return <String, Object>{
    'mode': result.mode,
    'score': result.score,
    'durationSeconds': double.parse(result.durationSeconds.toStringAsFixed(2)),
    'objectsSorted': result.objectsSorted,
    'perfectSorts': result.perfectSorts,
    'bombsDodged': result.bombsDodged,
    'bestCombo': result.bestCombo,
    'mistakes': result.mistakes,
    if (result.mode == 'daily' && localDay != null) 'dayKey': localDay,
  };
}

/// Name before the player picks one. Same as defaultName on the server.
String defaultPlayerName(String uid) {
  var hash = 0;
  for (final int unit in uid.codeUnits) {
    hash = (hash * 31 + unit) & 0xFFFFFFFF;
  }
  return 'Diver ${(hash % 10000).toString().padLeft(4, '0')}';
}
