import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reefy/game/reefy_playfield.dart';
import 'package:reefy/online/calendar.dart';
import 'package:reefy/online/online_models.dart';
import 'package:reefy/online/online_service.dart';
import 'package:reefy/progression/player_progress.dart';
import 'package:reefy/progression/player_save.dart';
import 'package:reefy/rules/belt_object.dart';
import 'package:reefy/rules/object_color.dart';
import 'package:reefy/services/ad_gateway.dart';
import 'package:reefy/services/analytics.dart';
import 'package:reefy/services/catalog.dart';
import 'package:reefy/services/firebase_analytics_sink.dart';
import 'package:reefy/services/permission_flow.dart';
import 'package:reefy/services/reefy_services.dart';
import 'package:reefy/shell/reefy_app.dart';
import 'package:reefy/shell/reefy_theme.dart';
import 'package:reefy/shell/reefy_widgets.dart';

import 'online_test.dart' show FakeOnline;
import 'purchases_test.dart' show FakeStore;

/// Phone-size previews of the main screens, for design review.
/// Off unless UI_PREVIEW=1.
///
/// ```bash
/// UI_PREVIEW=1 flutter test test/ui_preview_test.dart
/// ```
void main() {
  final String? out = Platform.environment['UI_PREVIEW_DIR'];
  final bool on = Platform.environment['UI_PREVIEW'] == '1';
  final String dir = out ?? 'build/ui_preview';
  final String lang = Platform.environment['UI_PREVIEW_LANG'] ?? 'es';
  // UI_PREVIEW_DEVICE=ipad13 | ipad11 | tablet | tablet_land | phone.
  final String device = Platform.environment['UI_PREVIEW_DEVICE'] ?? 'phone';
  final Size logical = switch (device) {
    'ipad13' => const Size(1032, 1376),
    'ipad11' => const Size(834, 1194),
    'ipad_mini' => const Size(744, 1133),
    'tablet' => const Size(800, 1280),
    'tablet_land' => const Size(1280, 800),
    _ => const Size(390, 844),
  };
  final String prefix = device == 'phone' ? lang : '${lang}_$device';

  Future<void> fonts(WidgetTester tester) async {
    final String root = Platform.environment['FLUTTER_ROOT']!;
    final String base = '$root/bin/cache/artifacts/material_fonts';
    await tester.runAsync(() async {
      for (final String name in <String>[
        'Roboto-Regular.ttf',
        'Roboto-Medium.ttf',
        'Roboto-Bold.ttf',
        'Roboto-Black.ttf',
      ]) {
        final Uint8List bytes = File('$base/$name').readAsBytesSync();
        await ui.loadFontFromList(bytes, fontFamily: 'Roboto');
        await ui.loadFontFromList(bytes, fontFamily: 'Ahem');
      }
      await ui.loadFontFromList(
        File('$base/MaterialIcons-Regular.otf').readAsBytesSync(),
        fontFamily: 'MaterialIcons',
      );
    });
  }

  Future<ReefyServices> boot(
    WidgetTester tester, {
    PlayerSave? save,
    Analytics? analytics,
    OnlineService? online,
    FakeStore? store,
    AdGateway? ads,
  }) async {
    tester.view.physicalSize = logical * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final ReefyServices services = ReefyServices(
      progress: PlayerProgress(initial: save),
      analytics: analytics,
      online: online,
      storeBackend: store,
      ads: ads,
      trackSession: false,
    );
    if (store != null) {
      await tester.runAsync(services.purchases.start);
    }
    await tester.pumpWidget(
      RepaintBoundary(
        child: ReefyApp(
          services: services,
          theme: reefyTheme(fontFamily: 'Roboto'),
          locale: Locale(lang),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    return services;
  }

  Future<void> shot(WidgetTester tester, String name) async {
    final RenderRepaintBoundary boundary = tester
        .renderObject<RenderRepaintBoundary>(
          find.byType(RepaintBoundary).first,
        );
    final ui.Image image = (await tester.runAsync(
      () => boundary.toImage(pixelRatio: 2),
    ))!;
    final ByteData? data = await tester.runAsync<ByteData?>(
      () => image.toByteData(format: ui.ImageByteFormat.png),
    );
    image.dispose();
    final File file = File('$dir/${prefix}_$name.png');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(data!.buffer.asUint8List());
  }

  ReefyPlayfield playfield(WidgetTester tester) {
    return tester
        .widget<GameWidget<ReefyPlayfield>>(
          find.byType(GameWidget<ReefyPlayfield>),
        )
        .game!;
  }

  /// Plays the round forward perfectly without rendering, sorting each lead
  /// object late (in the perfect zone) and letting bombs pass.
  void autoplay(ReefyPlayfield game, double seconds) {
    var pointer = 1000;
    for (double t = 0; t < seconds; t += 0.02) {
      game.update(0.02);
      final BeltObject? lead = game.round.lead;
      if (lead != null &&
          lead.kind != ObjectKind.bomb &&
          lead.position > 0.74) {
        game.pressContainer(pointer, lead.color);
        game.releasePointer(pointer);
        pointer += 1;
      }
    }
  }

  const PlayerSave veteran = PlayerSave(
    saveVersion: 4,
    coins: 640,
    bestScore: 2380,
    totalGames: 24,
    totalPoints: 22000,
    unlockedCosmetics: <String>[
      'theme.ink',
      'skin.classic',
      'container.classic',
      'background.ink',
      'theme.tide',
      'theme.noir',
    ],
    completedChallenges: <String>[
      'score.50',
      'score.100',
      'combo.5',
      'games.1',
    ],
    selectedTheme: 'theme.ink',
    selectedObjectSkin: 'skin.classic',
    selectedContainer: 'container.classic',
    selectedBackground: 'background.ink',
    adsRemoved: false,
    lastDailyRewardDate: null,
    dailyRewardIndex: 0,
    musicVolume: 0.7,
    effectsVolume: 1,
    hintSeen: true,
    secondChanceCharges: 2,
    slowMotionCharges: 1,
    xp: 520,
    bestCombo: 34,
    levelRewardsClaimed: 5,
    stats: <String, int>{
      'sorted': 640,
      'perfects': 170,
      'fevers': 14,
      'bombsDodged': 22,
      'missions': 6,
      'dailyRuns': 2,
      'coinsEarned': 1300,
    },
    achievementTiers: <String, int>{'sorted': 1, 'rounds': 1},
    selectedTitle: 'title.rookie',
  );

  testWidgets('menu', (tester) async {
    if (!on) return;
    await fonts(tester);
    await boot(tester, save: veteran);
    await shot(tester, '01_menu');
  });

  testWidgets('splash intro', (tester) async {
    if (!on) return;
    await fonts(tester);
    AmbientMotion.enabled = true;
    addTearDown(() => AmbientMotion.enabled = false);
    tester.view.physicalSize = logical * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final ReefyServices services = ReefyServices(trackSession: false);
    await tester.pumpWidget(
      RepaintBoundary(
        child: ReefyApp(
          services: services,
          theme: reefyTheme(fontFamily: 'Roboto'),
          locale: Locale(lang),
        ),
      ),
    );
    await tester.pump();
    var elapsed = 0;
    for (final int ms in <int>[60, 300, 700, 1100, 1300, 1600, 2000, 2480]) {
      await tester.pump(Duration(milliseconds: ms - elapsed));
      elapsed = ms;
      await shot(tester, '20_splash_${ms.toString().padLeft(4, '0')}');
    }
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('splash permission cards', (tester) async {
    if (!on) return;
    await fonts(tester);
    AmbientMotion.enabled = true;
    addTearDown(() => AmbientMotion.enabled = false);
    tester.view.physicalSize = logical * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final ReefyServices services = ReefyServices(
      analytics: ConsentedAnalytics(sink: _PreviewSink()),
      trackSession: false,
    );
    services.permissions
      ..register(
        NotificationPermissionStep(
          undecided: () => true,
          request: () async => true,
        ),
      )
      ..register(
        AdConsentStep(undecided: () async => true, request: () async {}),
      );
    await tester.pumpWidget(
      RepaintBoundary(
        child: ReefyApp(
          services: services,
          theme: reefyTheme(fontFamily: 'Roboto'),
          locale: Locale(lang),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2600));
    await tester.pump(const Duration(milliseconds: 800));
    await shot(tester, '21_permission_stats');
    await tester.tap(find.text(lang == 'es' ? 'Ahora no' : 'Not now'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await shot(tester, '22_permission_notifications');
    await tester.tap(find.text(lang == 'es' ? 'Ahora no' : 'Not now'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await shot(tester, '23_permission_ads');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('postponed question back in the menu', (tester) async {
    if (!on) return;
    await fonts(tester);
    final ReefyServices services = await boot(
      tester,
      save: veteran.copyWith(
        seenTips: <String>[
          PermissionFlow.launchTip(PermissionKind.analytics),
          'permission_later_analytics_2026-01-01',
        ],
      ),
      analytics: ConsentedAnalytics(sink: _PreviewSink()),
    );
    services.adSession.noteRoundStarted();
    services.adSession.noteRoundFinished();
    services.progress.rememberTip('preview_refresh');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    await shot(tester, '24_permission_later_menu');
  });

  testWidgets('first-launch stats question', (tester) async {
    if (!on) return;
    await fonts(tester);
    await boot(tester, analytics: ConsentedAnalytics(sink: _PreviewSink()));
    await shot(tester, '09_consent');
  });

  testWidgets('first round with tutorial', (tester) async {
    if (!on) return;
    await fonts(tester);
    await boot(tester);
    await tester.tap(find.bySemanticsLabel(lang == 'es' ? 'Jugar' : 'Play'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await shot(tester, '02_tutorial');
  });

  testWidgets('late round with more belts and colors', (tester) async {
    if (!on) return;
    await fonts(tester);
    await boot(tester, save: veteran);
    await tester.tap(find.bySemanticsLabel(lang == 'es' ? 'Jugar' : 'Play'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final ReefyPlayfield game = playfield(tester);

    /// Plays until the difficulty clock passes [clock], topping lives up so
    /// the preview bot reaches the late game.
    Future<void> reach(double clock, String name) async {
      while (game.round.difficultyClock < clock) {
        autoplay(game, 0.5);
        game.round.lives = 3;
      }
      for (var i = 0; i < 14; i++) {
        await tester.pump(const Duration(milliseconds: 30));
      }
      await shot(tester, name);
    }

    await reach(35.1, '03_new_color');
    await reach(48, '04_two_belts');
    await reach(110.1, '10_three_belts');
    await reach(200, '11_four_belts');
    while (!game.round.swapsActive) {
      autoplay(game, 0.05);
      game.round.lives = 3;
    }
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    await shot(tester, '12_swap_unlock');
    // Play until two containers are warned, well into the warning.
    while (game.round.pendingSwap == null || game.round.swapWarningLeft > 1.2) {
      autoplay(game, 0.05);
      game.round.lives = 3;
    }
    await tester.pump(const Duration(milliseconds: 30));
    await shot(tester, '12_swap_warning');
  });

  testWidgets('results', (tester) async {
    if (!on) return;
    await fonts(tester);
    await boot(tester, save: veteran);
    await tester.tap(find.bySemanticsLabel(lang == 'es' ? 'Jugar' : 'Play'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final ReefyPlayfield game = playfield(tester);
    autoplay(game, 70);
    for (var i = 0; i < 3; i++) {
      game.round.objects.clear();
      game.round.spawn(color: ObjectColor.red, position: 0.3);
      game.pressContainer(9000 + i, ObjectColor.blue);
    }
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await shot(tester, '05_results');
  });

  testWidgets('ad offers', (tester) async {
    if (!on) return;
    await fonts(tester);
    await boot(
      tester,
      save: veteran,
      ads: LocalAdGateway(completeRewarded: true),
    );
    await tester.tap(find.bySemanticsLabel(lang == 'es' ? 'Jugar' : 'Play'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final ReefyPlayfield game = playfield(tester);
    autoplay(game, 70);
    for (var i = 0; i < 3; i++) {
      game.round.objects.clear();
      game.round.spawn(color: ObjectColor.red, position: 0.3);
      game.pressContainer(9000 + i, ObjectColor.blue);
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));
    await shot(tester, '22_continue_offer');
    await tester.tap(find.text(lang == 'es' ? 'No, gracias' : 'No, thanks'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await shot(tester, '23_results_double_coins');
  });

  testWidgets('pause', (tester) async {
    if (!on) return;
    await fonts(tester);
    await boot(tester, save: veteran);
    await tester.tap(find.bySemanticsLabel(lang == 'es' ? 'Jugar' : 'Play'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await tester.tap(find.bySemanticsLabel(lang == 'es' ? 'Pausa' : 'Pause'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await shot(tester, '06_pause');
  });

  testWidgets('shop and missions', (tester) async {
    if (!on) return;
    await fonts(tester);
    await boot(tester, save: veteran);
    await tester.tap(find.text(lang == 'es' ? 'Tienda' : 'Shop'));
    await tester.pumpAndSettle();
    await shot(tester, '07_shop');
    await tester.tap(find.bySemanticsLabel(lang == 'es' ? 'Atrás' : 'Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(lang == 'es' ? 'Misiones' : 'Missions'));
    await tester.pumpAndSettle();
    await shot(tester, '08_missions');
  });

  testWidgets('real-money store', (tester) async {
    if (!on) return;
    await fonts(tester);
    await boot(
      tester,
      save: veteran,
      store: FakeStore(
        prices: <String, String>{
          for (final StoreProduct p in storeCatalog)
            p.storeId:
                '${(p.referencePriceCents / 100).toStringAsFixed(2).replaceAll('.', ',')} €',
        },
      ),
    );
    await tester.tap(find.text(lang == 'es' ? 'Tienda' : 'Shop'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -110));
    await tester.pumpAndSettle();
    await shot(tester, '22_store_offers');
  });

  testWidgets('achievements and looks', (tester) async {
    if (!on) return;
    await fonts(tester);
    await boot(tester, save: veteran);
    await tester.tap(find.text(lang == 'es' ? 'Logros' : 'Achievements'));
    await tester.pumpAndSettle();
    await shot(tester, '10_achievements');
    await tester.tap(find.bySemanticsLabel(lang == 'es' ? 'Atrás' : 'Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(lang == 'es' ? 'Estilos' : 'Looks'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -1400));
    await tester.pumpAndSettle();
    await shot(tester, '11_titles');
  });

  testWidgets('leagues and boards', (tester) async {
    if (!on) return;
    await fonts(tester);
    await boot(
      tester,
      save: veteran.copyWith(
        rankingsConsent: RankingsConsent.granted,
        rankingsEverOn: true,
      ),
      online: previewOnline(),
    );
    await tester.tap(
      find.bySemanticsLabel(
        lang == 'es' ? 'Ligas y ranking' : 'Leagues & ranking',
      ),
    );
    await tester.pumpAndSettle();
    await shot(tester, '12_league');
    await tester.tap(find.text(lang == 'es' ? 'Semana' : 'Week'));
    await tester.pumpAndSettle();
    await shot(tester, '13_board');
  });

  testWidgets('not enough coins and resume countdown', (tester) async {
    if (!on) return;
    await fonts(tester);
    await boot(tester, save: veteran.copyWith(coins: 120));
    await tester.tap(find.text(lang == 'es' ? 'Tienda' : 'Shop'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('200').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump(const Duration(milliseconds: 400));
    await shot(tester, '15_not_enough');
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(lang == 'es' ? 'Atrás' : 'Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(lang == 'es' ? 'Jugar' : 'Play'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.tap(find.bySemanticsLabel(lang == 'es' ? 'Pausa' : 'Pause'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.bySemanticsLabel(lang == 'es' ? 'Seguir' : 'Resume'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await shot(tester, '16_countdown');
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('popups', (tester) async {
    if (!on) return;
    await fonts(tester);
    await boot(tester, save: veteran, online: previewOnline());
    await tester.tap(
      find.bySemanticsLabel(
        lang == 'es' ? 'Ligas y ranking' : 'Leagues & ranking',
      ),
    );
    await tester.pumpAndSettle();
    await shot(tester, '17_join_leagues');
    await tester.tap(find.text(lang == 'es' ? 'Participar' : 'Join').last);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(lang == 'es' ? 'Atrás' : 'Back'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.bySemanticsLabel(lang == 'es' ? 'Ajustes' : 'Settings'),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.text(lang == 'es' ? 'Cambiar nombre' : 'Change name'),
    );
    await tester.pumpAndSettle();
    await shot(tester, '18_name');
  });

  testWidgets('league invite after the first round', (tester) async {
    if (!on) return;
    await fonts(tester);
    final FakeOnline online = previewOnline();
    final LeagueView full = online.leagueView!;
    online.leagueView = LeagueView(
      division: Division.bronze,
      members: <BoardEntry>[
        for (final BoardEntry e in full.members)
          if (!e.isMe)
            BoardEntry(
              uid: e.uid,
              name: e.name,
              score: e.score ~/ 6,
              rank: e.rank < 4 ? e.rank : e.rank - 1,
              isMe: false,
            ),
      ],
      weekEndsAt: full.weekEndsAt,
      promoteCount: 3,
      demoteCount: 0,
    );
    online.result = null;
    await boot(
      tester,
      save: const PlayerSave.initial().copyWith(hintSeen: true),
      online: online,
    );
    await tester.tap(find.bySemanticsLabel(lang == 'es' ? 'Jugar' : 'Play'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final ReefyPlayfield game = playfield(tester);
    autoplay(game, 25);
    for (var i = 0; i < 3; i++) {
      game.round.objects.clear();
      game.round.spawn(color: ObjectColor.red, position: 0.3);
      game.pressContainer(9000 + i, ObjectColor.blue);
    }
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await shot(tester, '19_league_invite');
    await tester.tap(find.text(lang == 'es' ? 'Menú' : 'Menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await shot(tester, '20_menu_league_tag');
    await tester.tap(
      find.bySemanticsLabel(
        lang == 'es' ? 'Ligas y ranking' : 'Leagues & ranking',
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(lang == 'es' ? 'Participar' : 'Join').last);
    await tester.pumpAndSettle();
    await shot(tester, '21_league_play_to_join');
  });

  testWidgets('settings', (tester) async {
    if (!on) return;
    await fonts(tester);
    await boot(
      tester,
      save: veteran.copyWith(
        rankingsConsent: RankingsConsent.granted,
        rankingsEverOn: true,
      ),
      online: previewOnline(),
    );
    await tester.tap(
      find.bySemanticsLabel(lang == 'es' ? 'Ajustes' : 'Settings'),
    );
    await tester.pumpAndSettle();
    await shot(tester, '14_settings');
  });
}

FakeOnline previewOnline() {
  final List<String> names = <String>[
    'Lucía',
    'Marcos',
    'Nora',
    'Adri',
    'Iker',
    'Sofía',
    'Pablo',
    'Vera',
    'Hugo',
    'Alba',
    'Leo',
    'Carla',
  ];
  List<BoardEntry> members(int count) => <BoardEntry>[
    for (var i = 0; i < count; i++)
      BoardEntry(
        uid: 'u$i',
        name: names[i % names.length],
        score: 52000 - i * 3100,
        rank: i + 1,
        isMe: i == 3,
      ),
  ];
  return FakeOnline()
    ..leagueView = LeagueView(
      division: Division.gold,
      members: members(12),
      weekEndsAt: DateTime.now().add(const Duration(days: 2, hours: 3)),
      promoteCount: 3,
      demoteCount: 3,
    )
    ..result = const LeagueResult(
      week: '2026-W48',
      rank: 2,
      groupSize: 25,
      division: Division.silver,
      nextDivision: Division.gold,
      outcome: LeagueOutcome.up,
      rewardCoins: 600,
    )
    ..boardView = BoardView(
      kind: BoardKind.week,
      top: members(8),
      me: const BoardEntry(
        uid: 'me',
        name: 'Adri',
        score: 21400,
        rank: 812,
        isMe: true,
      ),
    );
}

class _PreviewSink implements AnalyticsSink {
  @override
  Future<void> start() async {}

  @override
  Future<void> setEnabled(bool enabled) async {}

  @override
  Future<void> send(String name, Map<String, Object> parameters) async {}
}
