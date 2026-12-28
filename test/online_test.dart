import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reefy/online/calendar.dart';
import 'package:reefy/online/cloud_save.dart';
import 'package:reefy/online/online_models.dart';
import 'package:reefy/online/online_service.dart';
import 'package:reefy/progression/clock.dart';
import 'package:reefy/progression/player_progress.dart';
import 'package:reefy/progression/player_save.dart';
import 'package:reefy/rules/round_config.dart';
import 'package:reefy/rules/round_result.dart';
import 'package:reefy/services/analytics.dart';
import 'package:reefy/services/reefy_services.dart';
import 'package:reefy/shell/account_card.dart';
import 'package:reefy/shell/game_over_panel.dart';
import 'package:reefy/shell/main_menu_screen.dart';
import 'package:reefy/shell/rankings_screen.dart';
import 'package:reefy/shell/strings.dart';
import 'package:reefy/shell/reefy_scope.dart';
import 'package:reefy/shell/reefy_theme.dart';

/// Records what the game asks of the backend, with canned answers.
class FakeOnline extends OnlineService {
  FakeOnline({this.cloud, this.linkOutcome = LinkOutcome.linked});

  final List<String> started = <String>[];
  final List<RoundResult> finished = <RoundResult>[];
  final List<PlayerSave> uploads = <PlayerSave>[];
  CloudSave? cloud;
  LinkOutcome linkOutcome;
  bool linked = false;
  LeagueResult? result;
  LeagueView? leagueView;
  BoardView? boardView;
  int leaves = 0;

  @override
  bool get available => true;

  @override
  Future<void> leaveLeagues() async {
    leaves++;
  }

  @override
  OnlineStatus get status => OnlineStatus.ready;

  @override
  AccountInfo? get account => AccountInfo(
    uid: 'me',
    name: 'Adri',
    providers: <AccountProvider>{
      linked ? AccountProvider.google : AccountProvider.anonymous,
    },
  );

  @override
  Set<AccountProvider> get signInProviders => <AccountProvider>{
    AccountProvider.google,
    AccountProvider.apple,
  };

  int starts = 0;
  int leagueLoads = 0;
  int deletes = 0;

  @override
  Future<void> start() async {
    starts++;
  }

  @override
  Future<void> stop() async {}

  @override
  void roundStarted(String mode) => started.add(mode);

  @override
  Future<SubmitOutcome?> roundFinished(
    RoundResult result, {
    String? localDay,
  }) async {
    finished.add(result);
    return const SubmitOutcome(accepted: true);
  }

  @override
  Future<BoardView?> board(BoardKind kind, {required String localDay}) async =>
      boardView;

  @override
  Future<LeagueView?> league() async {
    leagueLoads++;
    return leagueView;
  }

  @override
  Future<LeagueResult?> pendingResult() async => result;

  @override
  Future<int> claim(LeagueResult result) async {
    this.result = null;
    return result.rewardCoins;
  }

  @override
  Future<String?> setName(String name) async => null;

  @override
  Future<LinkOutcome> signIn(AccountProvider provider) async {
    linked = linkOutcome != LinkOutcome.failed;
    notifyListeners();
    return linkOutcome;
  }

  @override
  Future<void> signOut() async {
    linked = false;
    notifyListeners();
  }

  @override
  Future<bool> deleteAccount({bool startFresh = true}) async {
    deletes++;
    return true;
  }

  @override
  Future<CloudSave?> fetchCloudSave() async => cloud;

  @override
  Future<bool> uploadSave(PlayerSave save) async {
    uploads.add(save);
    return true;
  }
}

CloudSave cloudOf(PlayerSave save) =>
    CloudSave(data: save.encode(), xp: save.xp, coins: save.coins);

void main() {
  group('calendar', () {
    test('week keys match the server', () {
      // Same fixtures as backend/functions/test/rules.test.ts.
      expect(OnlineCalendar.weekKey(DateTime.utc(2026, 12, 3, 9)), '2026-W49');
      expect(OnlineCalendar.weekKey(DateTime.utc(2026, 12, 28)), '2026-W53');
      expect(
        OnlineCalendar.weekKey(DateTime.utc(2027, 1, 3, 23, 59)),
        '2026-W53',
      );
      expect(OnlineCalendar.weekKey(DateTime.utc(2027, 1, 4)), '2027-W01');
      expect(OnlineCalendar.weekKey(DateTime.utc(2025, 12, 29)), '2026-W01');
      expect(
        OnlineCalendar.weekEnd(DateTime.utc(2026, 12, 6, 23)),
        DateTime.utc(2026, 12, 7),
      );
    });

    test('board ids', () {
      final DateTime now = DateTime.utc(2026, 12, 3);
      expect(
        OnlineCalendar.boardId(BoardKind.allTime, now, '2026-12-03'),
        'alltime',
      );
      expect(
        OnlineCalendar.boardId(BoardKind.week, now, '2026-12-03'),
        'week-2026-W49',
      );
      expect(
        OnlineCalendar.boardId(BoardKind.daily, now, '2026-12-04'),
        'daily-2026-12-04',
      );
    });
  });

  test('default names match the server', () {
    expect(defaultPlayerName('abc'), 'Diver 6354');
    expect(defaultPlayerName('Xy9QpLmN0aBcDeFgHiJkLmNoPq12'), 'Diver 0560');
  });

  test('the server score ceiling still covers the best possible sort', () {
    // backend/functions/src/rules/scoring.ts LIMITS.maxPointsPerSort. If a
    // balance change breaks this, raise the limit there and redeploy, or
    // honest rounds get refused.
    const RoundConfig config = RoundConfig();
    var bestMultiplier = 1;
    for (final milestone in config.combos.milestones) {
      if (milestone.multiplier > bestMultiplier) {
        bestMultiplier = milestone.multiplier;
      }
    }
    // Fever lets the player eat a bigger fish, which doubles the base again.
    const int frenzyBiggerBite = 2;
    final int best =
        (config.pointsPerCorrect + config.perfectBonus) *
        config.wildMultiplier *
        frenzyBiggerBite *
        bestMultiplier *
        config.feverMultiplier;
    expect(best, lessThanOrEqualTo(480));
    expect(config.dodgePoints, lessThanOrEqualTo(5));
  });

  test('the round report carries what the server checks', () {
    const RoundResult result = RoundResult(
      score: 420,
      bestCombo: 12,
      bestCleanStreak: 12,
      mistakes: 2,
      objectsSorted: 30,
      durationSeconds: 41.23456,
      difficultyStep: 3,
      scoreMarks: <ScoreMark>[],
      gameOver: true,
      perfectSorts: 7,
      bombsDodged: 1,
      mode: 'daily',
    );
    expect(runReport(result, localDay: '2026-12-03'), <String, Object>{
      'mode': 'daily',
      'score': 420,
      'durationSeconds': 41.23,
      'objectsSorted': 30,
      'perfectSorts': 7,
      'bombsDodged': 1,
      'bestCombo': 12,
      'mistakes': 2,
      'dayKey': '2026-12-03',
    });
    expect(
      runReport(
        const RoundResult(
          score: 1,
          bestCombo: 1,
          bestCleanStreak: 1,
          mistakes: 0,
          objectsSorted: 1,
          durationSeconds: 1,
          difficultyStep: 0,
          scoreMarks: <ScoreMark>[],
          gameOver: true,
        ),
        localDay: '2026-12-03',
      ).containsKey('dayKey'),
      isFalse,
    );
  });

  group('cloud save choice', () {
    final PlayerSave played = const PlayerSave.initial().copyWith(
      xp: 900,
      coins: 300,
      totalGames: 12,
    );
    final PlayerSave other = played.copyWith(xp: 2000, coins: 50);

    test('no cloud save keeps the phone', () {
      expect(chooseSave(local: played, cloud: null), SaveChoice.keepLocal);
    });

    test('a fresh phone takes the account', () {
      expect(
        chooseSave(local: const PlayerSave.initial(), cloud: cloudOf(other)),
        SaveChoice.useCloud,
      );
    });

    test('the same progress needs no question', () {
      expect(
        chooseSave(local: played, cloud: cloudOf(played)),
        SaveChoice.keepLocal,
      );
    });

    test('different progress asks', () {
      expect(chooseSave(local: played, cloud: cloudOf(other)), SaveChoice.ask);
    });

    test('an unreadable cloud save is ignored', () {
      expect(
        chooseSave(
          local: played,
          cloud: const CloudSave(data: '{', xp: 5, coins: 5),
        ),
        SaveChoice.keepLocal,
      );
    });
  });

  group('services', () {
    ReefyServices build(FakeOnline online, {PlayerSave? save}) => ReefyServices(
      progress: PlayerProgress(initial: save),
      analytics: const NoOpAnalytics(),
      online: online,
      trackSession: false,
    );

    test('nothing online runs before the player opts in', () async {
      final FakeOnline online = FakeOnline();
      final ReefyServices services = build(online);
      await services.attachPlatformSave();
      services.noteRoundStarted(mode: 'daily');
      services.noteRoundFinished(
        const RoundSettlement(
          result: RoundResult(
            score: 10,
            bestCombo: 1,
            bestCleanStreak: 1,
            mistakes: 0,
            objectsSorted: 1,
            durationSeconds: 2,
            difficultyStep: 0,
            scoreMarks: <ScoreMark>[],
            gameOver: true,
            mode: 'daily',
          ),
          roundCoins: 1,
          challengeIds: <String>[],
          challengeCoins: 0,
        ),
      );
      expect(online.starts, 0);
      expect(online.started, isEmpty);
      expect(online.finished, isEmpty);
      expect(await services.signIn(AccountProvider.google), LinkOutcome.failed);
    });

    test('rounds go to the backend only while rankings are on', () async {
      final FakeOnline online = FakeOnline();
      final ReefyServices services = build(online);
      await services.setRankingsConsent(true);
      expect(online.starts, 1);
      services.noteRoundStarted(mode: 'daily');
      expect(online.started, <String>['daily']);
      await services.setRankingsConsent(false);
      services.noteRoundStarted(mode: 'endless');
      expect(online.started, <String>['daily']);
      expect(services.progress.save.rankingsEverOn, isTrue);
    });

    test('leaving tells the server to stop the weekly seat', () async {
      final FakeOnline online = FakeOnline();
      final ReefyServices services = build(online);
      await services.setRankingsConsent(false);
      // Saying no before ever joining calls nothing.
      expect(online.leaves, 0);
      await services.setRankingsConsent(true);
      expect(online.leaves, 0);
      await services.setRankingsConsent(false);
      expect(online.leaves, 1);
    });

    test('linking uploads this phone', () async {
      final FakeOnline online = FakeOnline();
      final ReefyServices services = build(
        online,
        save: const PlayerSave.initial().copyWith(xp: 50, totalGames: 1),
      );
      await services.setRankingsConsent(true);
      await services.signIn(AccountProvider.google);
      expect(online.uploads.single.xp, 50);
      await services.uploadSaveNow();
      expect(online.uploads, hasLength(1), reason: 'unchanged save');
    });

    test('switching to an account with other progress asks first', () async {
      final PlayerSave cloud = const PlayerSave.initial().copyWith(
        xp: 5000,
        coins: 999,
        totalGames: 80,
      );
      final FakeOnline online = FakeOnline(
        cloud: cloudOf(cloud),
        linkOutcome: LinkOutcome.switched,
      );
      final ReefyServices services = build(
        online,
        save: const PlayerSave.initial().copyWith(xp: 50, totalGames: 1),
      );
      await services.setRankingsConsent(true);
      await services.signIn(AccountProvider.apple);
      expect(services.saveConflict.value, isNotNull);
      expect(online.uploads, isEmpty);

      await services.resolveSaveConflict(useCloud: true);
      expect(services.saveConflict.value, isNull);
      expect(services.progress.save.xp, 5000);
      expect(online.uploads.single.xp, 5000);
    });

    test('a fresh phone restores the account without asking', () async {
      final PlayerSave cloud = const PlayerSave.initial().copyWith(
        xp: 700,
        coins: 120,
        totalGames: 9,
      );
      final FakeOnline online = FakeOnline(
        cloud: cloudOf(cloud),
        linkOutcome: LinkOutcome.switched,
      );
      final ReefyServices services = build(online);
      await services.setRankingsConsent(true);
      await services.signIn(AccountProvider.google);
      expect(services.saveConflict.value, isNull);
      expect(services.progress.save.coins, 120);
    });

    test('claiming a week adds its coins', () async {
      final FakeOnline online = FakeOnline();
      final ReefyServices services = build(online);
      await services.setRankingsConsent(true);
      final int before = services.progress.save.coins;
      final int coins = await services.claimLeagueResult(
        const LeagueResult(
          week: '2026-W48',
          rank: 1,
          groupSize: 20,
          division: Division.bronze,
          nextDivision: Division.silver,
          outcome: LeagueOutcome.up,
          rewardCoins: 550,
        ),
      );
      expect(coins, 550);
      expect(services.progress.save.coins, before + 550);
    });
  });

  group('screens', () {
    final PlayerSave rankingsOn = const PlayerSave.initial().copyWith(
      rankingsConsent: RankingsConsent.granted,
      rankingsEverOn: true,
    );

    Future<ReefyServices> pump(
      WidgetTester tester,
      FakeOnline online,
      Widget screen, {
      PlayerSave? save,
    }) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final ReefyServices services = ReefyServices(
        progress: PlayerProgress(initial: save),
        analytics: const NoOpAnalytics(),
        online: online,
        trackSession: false,
      );
      await tester.pumpWidget(
        ReefyScope(
          services: services,
          child: MaterialApp(
            theme: reefyTheme(),
            locale: const Locale('es'),
            supportedLocales: Strings.supportedLocales,
            localizationsDelegates: const <LocalizationsDelegate<Object>>[
              FallbackMaterialLocalizationsDelegate(),
              FallbackWidgetsLocalizationsDelegate(),
              FallbackCupertinoLocalizationsDelegate(),
            ],
            home: screen,
          ),
        ),
      );
      await tester.pumpAndSettle();
      return services;
    }

    List<BoardEntry> members(int count) => <BoardEntry>[
      for (var i = 0; i < count; i++)
        BoardEntry(
          uid: 'u$i',
          name: i == 3 ? 'Adri' : 'Jugador $i',
          score: 5000 - i * 100,
          rank: i + 1,
          isMe: i == 3,
        ),
    ];

    testWidgets('league tab shows the group, zones and last week', (
      tester,
    ) async {
      final FakeOnline online = FakeOnline()
        ..leagueView = LeagueView(
          division: Division.gold,
          members: members(12),
          weekEndsAt: DateTime.now().add(const Duration(days: 2, hours: 3)),
          promoteCount: 2,
          demoteCount: 2,
        )
        ..result = const LeagueResult(
          week: '2026-W48',
          rank: 2,
          groupSize: 25,
          division: Division.silver,
          nextDivision: Division.gold,
          outcome: LeagueOutcome.up,
          rewardCoins: 600,
        );
      final ReefyServices services = await pump(
        tester,
        online,
        const RankingsScreen(),
        save: rankingsOn,
      );

      expect(find.text('Liga Oro'), findsOneWidget);
      expect(find.text('¡Subes a Oro!'), findsOneWidget);
      expect(find.text('Zona de ascenso'), findsOneWidget);
      expect(find.text('Adri (Tú)'), findsOneWidget);

      final int before = services.progress.save.coins;
      await tester.tap(find.text('Cobrar 600'));
      await tester.pumpAndSettle();
      expect(services.progress.save.coins, before + 600);
      expect(find.text('Cobrar 600'), findsNothing);
    });

    testWidgets('a week carried over shows the group without the join button', (
      tester,
    ) async {
      final FakeOnline online = FakeOnline()
        ..leagueView = LeagueView(
          division: Division.silver,
          members: <BoardEntry>[
            const BoardEntry(uid: 'u0', name: 'Jugador 0', score: 300, rank: 1),
            for (var i = 1; i < 4; i++)
              BoardEntry(
                uid: 'u$i',
                name: i == 3 ? 'Adri' : 'Jugador $i',
                score: 0,
                rank: i + 1,
                isMe: i == 3,
              ),
          ],
          weekEndsAt: DateTime.now().add(const Duration(days: 6)),
          promoteCount: LeagueView.promotedFor(1, Division.silver),
          demoteCount: LeagueView.demotedFor(1, Division.silver),
        );
      await pump(tester, online, const RankingsScreen(), save: rankingsOn);
      expect(find.text('Liga Plata'), findsOneWidget);
      expect(find.text('Adri (Tú)'), findsOneWidget);
      expect(find.text(Strings.spanish.leaguePlayToJoin), findsNothing);
      expect(find.text(Strings.spanish.leagueNotJoined), findsNothing);
      expect(find.text('Zona de descenso'), findsNothing);
    });

    testWidgets('board tabs show the top and my row', (tester) async {
      final FakeOnline online = FakeOnline()
        ..leagueView = LeagueView(
          division: Division.bronze,
          members: const <BoardEntry>[],
          weekEndsAt: DateTime.now().add(const Duration(days: 1)),
          promoteCount: 0,
          demoteCount: 0,
        )
        ..boardView = BoardView(
          kind: BoardKind.week,
          top: members(3),
          me: const BoardEntry(
            uid: 'me',
            name: 'Adri',
            score: 10,
            rank: 812,
            isMe: true,
          ),
        );
      await pump(tester, online, const RankingsScreen(), save: rankingsOn);
      expect(find.text(Strings.spanish.leagueNotJoined), findsOneWidget);
      expect(find.text(Strings.spanish.leaguePlayToJoin), findsOneWidget);

      await tester.tap(find.text('Semana'));
      await tester.pumpAndSettle();
      expect(find.text('Jugador 0'), findsOneWidget);
      expect(find.text('812'), findsOneWidget);
      expect(find.text('Adri (Tú)'), findsOneWidget);
    });

    testWidgets('no backend shows the offline card', (tester) async {
      final FakeOnline online = FakeOnline();
      await pump(tester, online, const RankingsScreen(), save: rankingsOn);
      expect(find.text(Strings.spanish.offlineRankings), findsOneWidget);
    });

    testWidgets('opening rankings asks before any online call', (tester) async {
      final FakeOnline online = FakeOnline()
        ..leagueView = LeagueView(
          division: Division.bronze,
          members: const <BoardEntry>[],
          weekEndsAt: DateTime.now().add(const Duration(days: 1)),
          promoteCount: 0,
          demoteCount: 0,
        );
      final ReefyServices services = await pump(
        tester,
        online,
        const RankingsScreen(),
      );
      expect(find.text('Ahora no'), findsOneWidget);
      expect(online.starts, 0);
      expect(online.leagueLoads, 0);
      await tester.tap(find.text('Ahora no'));
      await tester.pumpAndSettle();
      expect(online.starts, 0);
      expect(online.leagueLoads, 0);
      expect(services.progress.save.rankingsConsent, RankingsConsent.denied);
      expect(services.progress.save.rankingsEverOn, isFalse);
    });

    testWidgets('account card offers sign-in to guests', (tester) async {
      final FakeOnline online = FakeOnline();
      final ReefyServices services = await pump(
        tester,
        online,
        const Scaffold(body: SizedBox()),
        save: rankingsOn,
      );
      await tester.pumpWidget(
        ReefyScope(
          services: services,
          child: MaterialApp(
            locale: const Locale('es'),
            localizationsDelegates: const <LocalizationsDelegate<Object>>[
              FallbackMaterialLocalizationsDelegate(),
              FallbackWidgetsLocalizationsDelegate(),
              FallbackCupertinoLocalizationsDelegate(),
            ],
            supportedLocales: Strings.supportedLocales,
            home: Scaffold(body: AccountCard(services: services)),
          ),
        ),
      );
      expect(find.text('Continuar con Apple'), findsOneWidget);
      expect(find.text('Continuar con Google'), findsOneWidget);

      await tester.tap(find.text('Continuar con Google'));
      await tester.pumpAndSettle();
      expect(find.text('Continuar con Google'), findsNothing);
      expect(find.text('Eliminar cuenta'), findsOneWidget);
    });
  });

  group('league invite', () {
    ReefyServices services(OnlineService online, [PlayerSave? save]) =>
        ReefyServices(
          progress: PlayerProgress(initial: save),
          analytics: const NoOpAnalytics(),
          online: online,
          trackSession: false,
        );

    test('the first results invite, then every few days while out', () {
      final FixedClock clock = FixedClock(DateTime(2026, 12, 3, 20));
      final ReefyServices s = ReefyServices(
        progress: PlayerProgress(clock: clock),
        analytics: const NoOpAnalytics(),
        online: FakeOnline(),
        trackSession: false,
      );
      expect(s.leagueInvitePending, isTrue);
      expect(s.takeLeagueInvite(), isTrue);
      expect(s.takeLeagueInvite(), isFalse);
      clock.instant = DateTime(2026, 12, 5, 23);
      expect(s.takeLeagueInvite(), isFalse);
      clock.instant = DateTime(2026, 12, 6, 8);
      expect(s.takeLeagueInvite(), isTrue);
      expect(s.takeLeagueInvite(), isFalse);

      // "Not now" does not stop it; the invite comes back days later.
      s.progress.setRankingsConsent(false);
      expect(s.leagueInvitePending, isFalse);
      clock.instant = DateTime(2026, 12, 9, 8);
      expect(s.takeLeagueInvite(), isTrue);
    });

    test('the invite date survives a save round trip', () {
      final PlayerSave save = const PlayerSave.initial().copyWith(
        leagueInviteDate: '2026-12-03',
      );
      expect(PlayerSave.decode(save.encode()).leagueInviteDate, '2026-12-03');
    });

    test('no invite without a backend', () {
      final ReefyServices s = services(OfflineService());
      expect(s.leagueInvitePending, isFalse);
      expect(s.takeLeagueInvite(), isFalse);
    });

    test('no invite once in the league, or after leaving it', () {
      for (final PlayerSave save in <PlayerSave>[
        const PlayerSave.initial().copyWith(
          rankingsConsent: RankingsConsent.granted,
          rankingsEverOn: true,
        ),
        const PlayerSave.initial().copyWith(
          rankingsConsent: RankingsConsent.denied,
          rankingsEverOn: true,
        ),
      ]) {
        final ReefyServices s = services(FakeOnline(), save);
        expect(s.leagueInvitePending, isFalse);
        expect(s.takeLeagueInvite(), isFalse);
      }
    });

    Future<void> pumpPanel(WidgetTester tester, VoidCallback? onJoin) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('es'),
          supportedLocales: Strings.supportedLocales,
          localizationsDelegates: const <LocalizationsDelegate<Object>>[
            FallbackMaterialLocalizationsDelegate(),
            FallbackWidgetsLocalizationsDelegate(),
            FallbackCupertinoLocalizationsDelegate(),
          ],
          home: GameOverPanel(
            score: 420,
            bestScore: 420,
            coinsEarned: 12,
            onPlayAgain: () {},
            onMenu: () {},
            onJoinLeague: onJoin,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('results show the invite and its button opens the league', (
      tester,
    ) async {
      var opened = 0;
      await pumpPanel(tester, () => opened++);
      expect(find.text(Strings.spanish.leagueInviteTitle), findsOneWidget);
      expect(find.text(Strings.spanish.leagueInviteBody(420)), findsOneWidget);
      await tester.tap(find.text(Strings.spanish.leagueInviteCta));
      await tester.pumpAndSettle();
      expect(opened, 1);
    });

    testWidgets('results without the invite stay as before', (tester) async {
      await pumpPanel(tester, null);
      expect(find.text(Strings.spanish.leagueInviteTitle), findsNothing);
    });

    Future<void> pumpMenu(WidgetTester tester, ReefyServices s) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ReefyScope(
          services: s,
          child: MaterialApp(
            theme: reefyTheme(),
            locale: const Locale('en'),
            supportedLocales: Strings.supportedLocales,
            localizationsDelegates: const <LocalizationsDelegate<Object>>[
              FallbackMaterialLocalizationsDelegate(),
              FallbackWidgetsLocalizationsDelegate(),
              FallbackCupertinoLocalizationsDelegate(),
            ],
            home: const MainMenuScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    final PlayerSave played = const PlayerSave.initial().copyWith(
      totalGames: 1,
      hintSeen: true,
      analyticsConsent: AnalyticsConsent.denied,
    );

    testWidgets('the menu tags the leagues after the first round', (
      tester,
    ) async {
      await pumpMenu(tester, services(FakeOnline(), played));
      expect(find.text(Strings.english.newTag), findsOneWidget);
    });

    testWidgets('no tag before playing, offline, or after answering', (
      tester,
    ) async {
      await pumpMenu(tester, services(FakeOnline()));
      expect(find.text(Strings.english.newTag), findsNothing);
      await pumpMenu(tester, services(OfflineService(), played));
      expect(find.text(Strings.english.newTag), findsNothing);
      await pumpMenu(
        tester,
        services(
          FakeOnline(),
          played.copyWith(rankingsConsent: RankingsConsent.denied),
        ),
      );
      expect(find.text(Strings.english.newTag), findsNothing);
    });
  });
}
