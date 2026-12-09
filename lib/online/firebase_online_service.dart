import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import 'package:reefy/core/firebase_config.dart';
import 'package:reefy/online/calendar.dart';
import 'package:reefy/online/cloud_save.dart';
import 'package:reefy/online/online_models.dart';
import 'package:reefy/online/online_service.dart';
import 'package:reefy/progression/player_save.dart';
import 'package:reefy/rules/round_result.dart';
import 'package:reefy/services/firebase_bootstrap.dart';

/// [OnlineService] on Firebase Auth, Firestore and Cloud Functions.
///
/// Boards and leagues are read straight from Firestore. Everything that
/// changes them goes through the callable functions in backend/functions,
/// which check each round before it counts.
class FirebaseOnlineService extends OnlineService {
  FirebaseOnlineService(this.options);

  final FirebaseOptions options;

  OnlineStatus _status = OnlineStatus.off;
  AccountInfo? _account;
  Future<void>? _starting;
  Future<String?>? _runToken;
  bool _googleReady = false;
  StreamSubscription<User?>? _userChanges;

  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  FirebaseFunctions get _functions =>
      FirebaseFunctions.instanceFor(region: FirebaseConfig.functionsRegion);

  @override
  bool get available => true;

  @override
  OnlineStatus get status => _status;

  @override
  AccountInfo? get account => _account;

  @override
  Set<AccountProvider> get signInProviders {
    if (Platform.isIOS) {
      // App Store rule 4.8: Google sign-in on iOS needs Apple next to it.
      if (!FirebaseConfig.appleSignInReady) {
        return const <AccountProvider>{};
      }
      return <AccountProvider>{
        AccountProvider.apple,
        if (FirebaseConfig.googleIosClientId.isNotEmpty) AccountProvider.google,
      };
    }
    return <AccountProvider>{
      if (FirebaseConfig.googleWebClientId.isNotEmpty) AccountProvider.google,
      // Apple on Android opens a web page and needs a Services ID and key.
      if (FirebaseConfig.appleSignInAndroidReady) AccountProvider.apple,
    };
  }

  @override
  Future<void> stop() async {
    await _userChanges?.cancel();
    _userChanges = null;
    _starting = null;
    _runToken = null;
    _account = null;
    _setStatus(OnlineStatus.off);
  }

  @override
  Future<void> start() => _starting ??= _start().catchError((Object error) {
    _starting = null;
    _setStatus(OnlineStatus.failed);
    debugPrint('online start failed: $error');
  });

  Future<void> _start() async {
    _setStatus(OnlineStatus.connecting);
    await FirebaseBootstrap.ensure(options);
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
      providerApple: kDebugMode
          ? const AppleDebugProvider()
          : const AppleAppAttestWithDeviceCheckFallbackProvider(),
    );
    _userChanges ??= _auth.userChanges().listen((User? user) {
      unawaited(_refreshAccount(user));
    });
    if (_auth.currentUser == null) {
      await _auth.signInAnonymously();
    }
    await _refreshAccount(_auth.currentUser);
    _setStatus(OnlineStatus.ready);
  }

  Future<void> _refreshAccount(User? user) async {
    if (user == null) {
      _account = null;
      notifyListeners();
      return;
    }
    var name = _account?.uid == user.uid
        ? _account!.name
        : defaultPlayerName(user.uid);
    try {
      final DocumentSnapshot<Map<String, dynamic>> doc = await _db
          .collection('players')
          .doc(user.uid)
          .get();
      final Object? stored = doc.data()?['name'];
      if (stored is String && stored.isNotEmpty) {
        name = stored;
      }
    } on Object catch (error) {
      debugPrint('player read failed: $error');
    }
    _account = AccountInfo(
      uid: user.uid,
      name: name,
      email: user.email,
      providers: <AccountProvider>{
        if (user.isAnonymous) AccountProvider.anonymous,
        for (final UserInfo info in user.providerData)
          if (info.providerId == 'google.com')
            AccountProvider.google
          else if (info.providerId == 'apple.com')
            AccountProvider.apple,
      },
    );
    notifyListeners();
  }

  void _setStatus(OnlineStatus next) {
    if (_status != next) {
      _status = next;
      notifyListeners();
    }
  }

  Future<bool> _ready() async {
    if (_status != OnlineStatus.ready) {
      await start();
    }
    return _status == OnlineStatus.ready && _auth.currentUser != null;
  }

  Future<Map<String, dynamic>> _call(
    String name, [
    Map<String, Object?> data = const <String, Object?>{},
  ]) async {
    final HttpsCallableResult<dynamic> result = await _functions
        .httpsCallable(name)
        .call<dynamic>(data);
    final Object? body = result.data;
    return body is Map ? Map<String, dynamic>.from(body) : <String, dynamic>{};
  }

  @override
  void roundStarted(String mode) {
    _runToken = () async {
      try {
        if (!await _ready()) {
          return null;
        }
        final Map<String, dynamic> body = await _call('startRun', {
          'mode': mode,
        });
        return body['runId'] as String?;
      } on Object catch (error) {
        debugPrint('startRun failed: $error');
        return null;
      }
    }();
  }

  @override
  Future<SubmitOutcome?> roundFinished(
    RoundResult result, {
    String? localDay,
  }) async {
    final Future<String?>? token = _runToken;
    _runToken = null;
    final String? runId = token == null ? null : await token;
    if (runId == null) {
      return null;
    }
    try {
      final Map<String, dynamic> body = await _call('submitRun', {
        'runId': runId,
        'report': runReport(result, localDay: localDay),
      });
      final Object? league = body['league'];
      return SubmitOutcome(
        accepted: body['accepted'] == true,
        reason: body['reason'] as String?,
        leaguePoints: league is Map ? league['points'] as int? : null,
      );
    } on Object catch (error) {
      debugPrint('submitRun failed: $error');
      return null;
    }
  }

  @override
  Future<BoardView?> board(BoardKind kind, {required String localDay}) async {
    if (!await _ready()) {
      return null;
    }
    final String uid = _auth.currentUser!.uid;
    final CollectionReference<Map<String, dynamic>> entries = _db
        .collection('leaderboards')
        .doc(OnlineCalendar.boardId(kind, DateTime.now(), localDay))
        .collection('entries');
    try {
      final QuerySnapshot<Map<String, dynamic>> top = await entries
          .orderBy('score', descending: true)
          .limit(50)
          .get();
      final List<BoardEntry> rows = <BoardEntry>[];
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in top.docs) {
        rows.add(_entry(doc.id, doc.data(), 'score', rows.length + 1, uid));
      }
      BoardEntry? me;
      for (final BoardEntry row in rows) {
        if (row.isMe) {
          me = row;
        }
      }
      if (me == null) {
        final DocumentSnapshot<Map<String, dynamic>> mine = await entries
            .doc(uid)
            .get();
        final Map<String, dynamic>? data = mine.data();
        if (data != null) {
          final int score = (data['score'] as num?)?.toInt() ?? 0;
          final AggregateQuerySnapshot above = await entries
              .where('score', isGreaterThan: score)
              .count()
              .get();
          me = _entry(uid, data, 'score', (above.count ?? 0) + 1, uid);
        }
      }
      return BoardView(kind: kind, top: rows, me: me);
    } on Object catch (error) {
      debugPrint('board read failed: $error');
      return null;
    }
  }

  BoardEntry _entry(
    String id,
    Map<String, dynamic> data,
    String field,
    int rank,
    String uid,
  ) {
    return BoardEntry(
      uid: id,
      name: data['name'] as String? ?? defaultPlayerName(id),
      score: (data[field] as num?)?.toInt() ?? 0,
      rank: rank,
      isMe: id == uid,
    );
  }

  @override
  Future<LeagueView?> league() async {
    if (!await _ready()) {
      return null;
    }
    final String uid = _auth.currentUser!.uid;
    final DateTime now = DateTime.now();
    final String week = OnlineCalendar.weekKey(now);
    try {
      final Map<String, dynamic> player =
          (await _db.collection('players').doc(uid).get()).data() ??
          <String, dynamic>{};
      var division = divisionFrom(player['division']);
      final List<BoardEntry> members = <BoardEntry>[];
      final Object? seat = player['league'];
      if (seat is Map && seat['week'] == week && seat['groupId'] is String) {
        division = divisionFrom(seat['division']);
        final QuerySnapshot<Map<String, dynamic>> group = await _db
            .collection('leagues')
            .doc(week)
            .collection('groups')
            .doc(seat['groupId'] as String)
            .collection('members')
            .orderBy('points', descending: true)
            .limit(40)
            .get();
        for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
            in group.docs) {
          members.add(
            _entry(doc.id, doc.data(), 'points', members.length + 1, uid),
          );
        }
      }
      final List<BoardEntry> active = members
          .where((BoardEntry e) => e.score > 0)
          .toList();
      return LeagueView(
        division: division,
        members: members,
        weekEndsAt: OnlineCalendar.weekEnd(now),
        promoteCount: LeagueView.promotedFor(active.length, division),
        demoteCount: LeagueView.demotedFor(active.length, division),
      );
    } on Object catch (error) {
      debugPrint('league read failed: $error');
      return null;
    }
  }

  @override
  Future<LeagueResult?> pendingResult() async {
    if (!await _ready()) {
      return null;
    }
    try {
      final QuerySnapshot<Map<String, dynamic>> results = await _db
          .collection('players')
          .doc(_auth.currentUser!.uid)
          .collection('leagueResults')
          .where('claimed', isEqualTo: false)
          .limit(1)
          .get();
      if (results.docs.isEmpty) {
        return null;
      }
      final Map<String, dynamic> data = results.docs.first.data();
      return LeagueResult(
        week: results.docs.first.id,
        rank: (data['rank'] as num?)?.toInt() ?? 0,
        groupSize: (data['groupSize'] as num?)?.toInt() ?? 0,
        division: divisionFrom(data['division']),
        nextDivision: divisionFrom(data['nextDivision']),
        outcome: switch (data['outcome']) {
          'up' => LeagueOutcome.up,
          'down' => LeagueOutcome.down,
          _ => LeagueOutcome.stay,
        },
        rewardCoins: (data['rewardCoins'] as num?)?.toInt() ?? 0,
      );
    } on Object catch (error) {
      debugPrint('league result read failed: $error');
      return null;
    }
  }

  @override
  Future<int> claim(LeagueResult result) async {
    try {
      final Map<String, dynamic> body = await _call('claimLeagueResult', {
        'week': result.week,
      });
      return (body['coins'] as num?)?.toInt() ?? 0;
    } on Object catch (error) {
      debugPrint('claim failed: $error');
      return 0;
    }
  }

  @override
  Future<String?> setName(String name) async {
    if (!await _ready()) {
      return 'network';
    }
    try {
      final Map<String, dynamic> body = await _call('setName', {'name': name});
      final AccountInfo? current = _account;
      if (current != null) {
        _account = AccountInfo(
          uid: current.uid,
          name: body['name'] as String? ?? name,
          email: current.email,
          providers: current.providers,
        );
        notifyListeners();
      }
      return null;
    } on FirebaseFunctionsException catch (error) {
      if (error.code == 'invalid-argument') {
        return error.message ?? 'blocked';
      }
      return 'network';
    } on Object {
      return 'network';
    }
  }

  @override
  Future<LinkOutcome> signIn(AccountProvider provider) async {
    if (!await _ready()) {
      return LinkOutcome.failed;
    }
    final User user = _auth.currentUser!;
    try {
      switch (provider) {
        case AccountProvider.google:
          final AuthCredential credential = await _googleCredential();
          try {
            await user.linkWithCredential(credential);
            return LinkOutcome.linked;
          } on FirebaseAuthException catch (error) {
            if (!_alreadyInUse(error)) {
              rethrow;
            }
            await _auth.signInWithCredential(error.credential ?? credential);
            return LinkOutcome.switched;
          }
        case AccountProvider.apple:
          if (Platform.isIOS) {
            return await _linkAppleCredential(
              user,
              await _iosAppleCredential(),
            );
          }
          // Android has no native Apple sheet. Firebase opens its web handler
          // for the Services ID. Do not use sign_in_with_apple here.
          final AppleAuthProvider apple = AppleAuthProvider()
            ..addScope('email');
          try {
            await user.linkWithProvider(apple);
            return LinkOutcome.linked;
          } on FirebaseAuthException catch (error) {
            if (!_alreadyInUse(error)) {
              rethrow;
            }
            final AuthCredential? credential = error.credential;
            if (credential != null) {
              await _auth.signInWithCredential(credential);
            } else {
              await _auth.signInWithProvider(apple);
            }
            return LinkOutcome.switched;
          }
        case AccountProvider.anonymous:
          return LinkOutcome.failed;
      }
    } on SignInWithAppleAuthorizationException catch (error) {
      return error.code == AuthorizationErrorCode.canceled
          ? LinkOutcome.cancelled
          : LinkOutcome.failed;
    } on GoogleSignInException catch (error) {
      return error.code == GoogleSignInExceptionCode.canceled
          ? LinkOutcome.cancelled
          : LinkOutcome.failed;
    } on FirebaseAuthException catch (error) {
      debugPrint('sign-in failed: ${error.code}');
      return error.code.contains('cancel')
          ? LinkOutcome.cancelled
          : LinkOutcome.failed;
    } on Object catch (error) {
      debugPrint('sign-in failed: $error');
      return LinkOutcome.failed;
    } finally {
      await _refreshAccount(_auth.currentUser);
    }
  }

  /// Native iOS token. The nonce in the token is the SHA-256 of [rawNonce];
  /// Firebase checks that pair. The Apple provider's client id is the
  /// Services ID, and the token's audience is the bundle id, which Firebase
  /// accepts because that bundle id is listed on the provider.
  Future<AuthCredential> _iosAppleCredential() async {
    final String rawNonce = _appleNonce();
    final String hashed = sha256.convert(utf8.encode(rawNonce)).toString();
    final AuthorizationCredentialAppleID apple =
        await SignInWithApple.getAppleIDCredential(
          scopes: <AppleIDAuthorizationScopes>[
            AppleIDAuthorizationScopes.email,
          ],
          nonce: hashed,
        );
    final String? token = apple.identityToken;
    if (token == null || token.isEmpty) {
      throw FirebaseAuthException(
        code: 'missing-apple-token',
        message: 'Apple did not return an identity token.',
      );
    }
    return OAuthProvider('apple.com')
        .credential(idToken: token, rawNonce: rawNonce);
  }

  String _appleNonce([int length = 32]) {
    const String alphabet =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final Random random = Random.secure();
    return List<String>.generate(
      length,
      (_) => alphabet[random.nextInt(alphabet.length)],
    ).join();
  }

  Future<LinkOutcome> _linkAppleCredential(
    User user,
    AuthCredential credential,
  ) async {
    try {
      await user.linkWithCredential(credential);
      return LinkOutcome.linked;
    } on FirebaseAuthException catch (error) {
      if (!_alreadyInUse(error)) {
        rethrow;
      }
      await _auth.signInWithCredential(error.credential ?? credential);
      return LinkOutcome.switched;
    }
  }

  bool _alreadyInUse(FirebaseAuthException error) =>
      error.code == 'credential-already-in-use' ||
      error.code == 'email-already-in-use' ||
      error.code == 'account-exists-with-different-credential';

  Future<AuthCredential> _googleCredential() async {
    final GoogleSignIn google = GoogleSignIn.instance;
    if (!_googleReady) {
      await google.initialize(
        clientId: Platform.isIOS ? FirebaseConfig.googleIosClientId : null,
        serverClientId: FirebaseConfig.googleWebClientId.isEmpty
            ? null
            : FirebaseConfig.googleWebClientId,
      );
      _googleReady = true;
    }
    final GoogleSignInAccount account = await google.authenticate();
    return GoogleAuthProvider.credential(
      idToken: account.authentication.idToken,
    );
  }

  @override
  Future<void> signOut() async {
    try {
      if (_googleReady) {
        await GoogleSignIn.instance.signOut();
      }
      await _auth.signOut();
      await _auth.signInAnonymously();
    } on Object catch (error) {
      debugPrint('sign-out failed: $error');
    }
    await _refreshAccount(_auth.currentUser);
  }

  @override
  Future<void> setPushToken(String? token, {required String language}) async {
    try {
      if (!await _ready()) {
        return;
      }
      await _call('setPushToken', <String, Object?>{
        'token': token,
        'language': language,
      });
    } on Object catch (error) {
      debugPrint('push token not stored: $error');
    }
  }

  @override
  Future<void> leaveLeagues() async {
    try {
      if (!await _ready()) {
        return;
      }
      await _call('leaveLeagues');
    } on Object catch (error) {
      debugPrint('leave leagues failed: $error');
    }
  }

  @override
  Future<bool> deleteAccount({bool startFresh = true}) async {
    try {
      if (!await _ready()) {
        return false;
      }
      await _call('deleteAccount');
      if (_googleReady) {
        await GoogleSignIn.instance.signOut();
      }
      await _auth.signOut();
    } on Object catch (error) {
      debugPrint('delete failed: $error');
      return false;
    }
    _account = null;
    _starting = null;
    _runToken = null;
    if (!startFresh) {
      await _userChanges?.cancel();
      _userChanges = null;
      _setStatus(OnlineStatus.off);
      return true;
    }
    try {
      await _auth.signInAnonymously();
      await _refreshAccount(_auth.currentUser);
      _setStatus(OnlineStatus.ready);
    } on Object catch (error) {
      debugPrint('fresh sign-in failed: $error');
      _setStatus(OnlineStatus.failed);
    }
    return true;
  }

  @override
  Future<CloudSave?> fetchCloudSave() async {
    if (!await _ready() || !(_account?.linked ?? false)) {
      return null;
    }
    try {
      final Map<String, dynamic>? data =
          (await _db.collection('saves').doc(_auth.currentUser!.uid).get())
              .data();
      final Object? raw = data?['data'];
      if (data == null || raw is! String) {
        return null;
      }
      return CloudSave(
        data: raw,
        xp: (data['xp'] as num?)?.toInt() ?? 0,
        coins: (data['coins'] as num?)?.toInt() ?? 0,
        updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
      );
    } on Object catch (error) {
      debugPrint('cloud save read failed: $error');
      return null;
    }
  }

  @override
  Future<bool> uploadSave(PlayerSave save) async {
    final User? user = _auth.currentUser;
    if (_status != OnlineStatus.ready ||
        user == null ||
        !(_account?.linked ?? false)) {
      return false;
    }
    try {
      await _db.collection('saves').doc(user.uid).set(<String, Object>{
        'data': save.encode(),
        'saveVersion': save.saveVersion,
        'xp': save.xp,
        'coins': save.coins,
        'device': Platform.operatingSystem,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return true;
    } on Object catch (error) {
      debugPrint('cloud save write failed: $error');
      return false;
    }
  }

  @override
  void dispose() {
    unawaited(_userChanges?.cancel());
    super.dispose();
  }
}
