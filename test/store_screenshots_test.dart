import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reefy/game/reefy_playfield.dart';
import 'package:reefy/progression/clock.dart';
import 'package:reefy/progression/cosmetics.dart';
import 'package:reefy/progression/missions.dart';
import 'package:reefy/progression/player_progress.dart';
import 'package:reefy/progression/player_save.dart';
import 'package:reefy/rules/belt_object.dart';
import 'package:reefy/rules/object_color.dart';
import 'package:reefy/services/analytics.dart';
import 'package:reefy/services/reefy_services.dart';
import 'package:reefy/shell/strings.dart';
import 'package:reefy/shell/reefy_app.dart';
import 'package:reefy/shell/reefy_colors.dart';
import 'package:reefy/shell/reefy_theme.dart';

/// Store frames. Off unless STORE_SCREENSHOTS=1, so `flutter test` stays fast.
///
/// ```bash
/// STORE_SCREENSHOTS=1 flutter test test/store_screenshots_test.dart
/// ```
///
/// STORE_SCREENSHOTS_SET=apple or =play writes only that store's frames
/// (default: both). Google Play tablet frames go to
/// `android/fastlane/metadata/android/<locale>/images/` in fastlane's layout.
void main() {
  testWidgets('writes App Store screenshots when asked', (tester) async {
    if (Platform.environment['STORE_SCREENSHOTS'] != '1') {
      return;
    }
    await _loadRoboto(tester);

    const List<_LocaleShots> locales = <_LocaleShots>[
      _LocaleShots(Locale('en'), 'en-US', Strings.english),
      _LocaleShots(Locale('es'), 'es-ES', Strings.spanish),
    ];

    final String only = Platform.environment['STORE_SCREENSHOTS_SET'] ?? '';
    final List<_Canvas> canvases = <_Canvas>[
      // 6.9" iPhone and 13" iPad, the two sizes App Store Connect requires.
      if (only != 'play') ...const <_Canvas>[
        _Canvas('iphone69', Size(1320, 2868), Size(402, 874), 3),
        _Canvas('ipad13', Size(2064, 2752), Size(1032, 1376), 2),
      ],
      // Google Play tablet sets, 7" and 10", portrait.
      if (only != 'apple') ...const <_Canvas>[
        _Canvas(
          'play7',
          Size(1200, 1920),
          Size(600, 960),
          2,
          playFolder: 'sevenInchScreenshots',
        ),
        _Canvas(
          'play10',
          Size(1600, 2560),
          Size(800, 1280),
          2,
          playFolder: 'tenInchScreenshots',
        ),
      ],
    ];

    for (final _LocaleShots locale in locales) {
      final Strings s = locale.strings;
      final List<_Shot> shots = <_Shot>[
        _Shot(
          '01_menu',
          s.es ? 'Otra ronda' : 'One more round',
          s.es ? 'Título, racha y logros.' : 'A title, a streak, and goals.',
          (WidgetTester tester) async {
            await _boot(tester);
          },
        ),
        _Shot(
          '02_play',
          s.es ? 'Cuatro cintas' : 'Four belts',
          s.es
              ? 'Clasifica el más cercano al final.'
              : 'Sort the one closest to the end.',
          (WidgetTester tester) async {
            await _openPlay(tester, s);
            final ReefyPlayfield game = _playfield(tester);
            await _reach(tester, game, 192);
            game.pauseRound();
            await tester.pump(const Duration(milliseconds: 2600));
            game.resumeRound();
            _fillBelts(game);
            await tester.pump();
          },
        ),
        _Shot(
          '03_splash',
          s.es ? 'Nuevo color' : 'A new color',
          s.es
              ? 'Y un cubo nuevo a la derecha.'
              : 'And a new bin on the right.',
          (WidgetTester tester) async {
            await _openPlay(tester, s);
            final ReefyPlayfield game = _playfield(tester);
            await _reach(tester, game, 35.15);
            await tester.pump(const Duration(milliseconds: 200));
          },
        ),
        _Shot(
          '04_achievements',
          s.es ? 'Logros' : 'Achievements',
          s.es
              ? 'Cinco niveles. Los altos dan títulos.'
              : 'Five tiers. The high ones grant titles.',
          (WidgetTester tester) async {
            await _boot(tester);
            await tester.tap(find.text(s.achievements));
            await tester.pumpAndSettle();
          },
        ),
        _Shot(
          '05_shop',
          s.es ? 'Oferta del día' : 'Deal of the day',
          s.es
              ? 'Estilos por monedas. Nada cambia las reglas.'
              : 'Looks for coins. The rules stay the same.',
          (WidgetTester tester) async {
            await _boot(tester);
            await tester.tap(find.text(s.shop));
            await tester.pumpAndSettle();
          },
        ),
        _Shot(
          '06_missions',
          s.es ? 'Esta semana' : 'This week',
          s.es
              ? 'Misiones de hoy y de la semana.'
              : 'Goals for today and for the week.',
          (WidgetTester tester) async {
            await _boot(tester);
            await tester.tap(find.text(s.missions));
            await tester.pumpAndSettle();
          },
        ),
      ];

      for (final _Shot shot in shots) {
        for (final _Canvas canvas in canvases) {
          final ui.Image app = await _captureApp(
            tester,
            locale.locale,
            shot.prepare,
            logical: canvas.appSize,
            pixelRatio: canvas.appPixelRatio,
          );
          expect(find.text(s.store), findsNothing);
          expect(find.text(s.doubleCoins), findsNothing);
          await _saveFrame(
            tester,
            size: canvas.size,
            app: app,
            title: shot.title,
            subtitle: shot.subtitle,
            path: canvas.playFolder == null
                ? 'fastlane/screenshots/${locale.folder}/${canvas.prefix}_${shot.file}.png'
                : 'android/fastlane/metadata/android/${locale.folder}/images/'
                      '${canvas.playFolder}/${shot.file}.png',
          );
          app.dispose();
        }
      }
    }
  }, timeout: const Timeout(Duration(minutes: 6)));
}

PlayerSave _showcaseSave() {
  final String today = localDate(DateTime.now());
  return PlayerSave(
    saveVersion: 4,
    coins: 860,
    bestScore: 2480,
    totalGames: 24,
    totalPoints: 22000,
    unlockedCosmetics: const <String>[
      CosmeticIds.themeInk,
      CosmeticIds.skinClassic,
      CosmeticIds.containerClassic,
      CosmeticIds.backgroundInk,
      CosmeticIds.themeTide,
      CosmeticIds.themeNoir,
      CosmeticIds.themeCandy,
      CosmeticIds.titleOperator,
    ],
    completedChallenges: const <String>['score.50', 'combo.5', 'games.1'],
    selectedTheme: CosmeticIds.themeInk,
    selectedObjectSkin: CosmeticIds.skinClassic,
    selectedContainer: CosmeticIds.containerClassic,
    selectedBackground: CosmeticIds.backgroundInk,
    adsRemoved: false,
    lastDailyRewardDate: null,
    dailyRewardIndex: 2,
    musicVolume: 0.7,
    effectsVolume: 1,
    hintSeen: true,
    secondChanceCharges: 2,
    slowMotionCharges: 1,
    xp: 860,
    dailyStreak: 5,
    missionsDate: today,
    missionProgress: const <int>[2, 18, 6],
    missionClaimed: const <bool>[false, false, false],
    weeklyDate: weekStart(today),
    weeklyProgress: const <int>[12, 40, 8],
    weeklyClaimed: const <bool>[false, false, false],
    hapticsOn: true,
    bestCombo: 34,
    levelRewardsClaimed: 5,
    analyticsConsent: AnalyticsConsent.denied,
    stats: const <String, int>{
      'sorted': 640,
      'perfects': 170,
      'fevers': 14,
      'bombsDodged': 22,
      'missions': 6,
      'dailyRuns': 2,
      'coinsEarned': 1300,
    },
    achievementTiers: const <String, int>{'sorted': 1, 'rounds': 1},
    selectedTitle: CosmeticIds.titleOperator,
  );
}

Future<void> _openPlay(WidgetTester tester, Strings s) async {
  await _boot(tester);
  await tester.tap(find.text(s.play));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

ReefyPlayfield _playfield(WidgetTester tester) {
  return tester
      .widget<GameWidget<ReefyPlayfield>>(
        find.byType(GameWidget<ReefyPlayfield>),
      )
      .game!;
}

/// Plays forward without painting, topping up lives so the shot reaches
/// late game. [clock] is the difficulty clock in seconds.
Future<void> _reach(
  WidgetTester tester,
  ReefyPlayfield game,
  double clock,
) async {
  var pointer = 1000;
  while (game.round.difficultyClock < clock && !game.round.isGameOver) {
    for (var step = 0; step < 25; step++) {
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
    game.round.lives = 3;
    await tester.pump(const Duration(milliseconds: 1));
  }
}

/// Places a full set of objects on the four belts.
void _fillBelts(ReefyPlayfield game) {
  const List<ObjectColor> colors = <ObjectColor>[
    ObjectColor.red,
    ObjectColor.blue,
    ObjectColor.yellow,
    ObjectColor.green,
    ObjectColor.purple,
    ObjectColor.red,
    ObjectColor.blue,
    ObjectColor.yellow,
  ];
  for (var i = 0; i < colors.length; i++) {
    game.round.spawn(
      color: colors[i],
      lane: i % 4,
      position: 0.18 + (i ~/ 4) * 0.38 + (i % 4) * 0.04,
      kind: i == 3 ? ObjectKind.wild : ObjectKind.normal,
    );
  }
  game.syncHud();
}

Future<void> _loadRoboto(WidgetTester tester) async {
  final String? root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) {
    throw StateError('FLUTTER_ROOT is required to render store screenshots');
  }
  final Directory fonts = Directory('$root/bin/cache/artifacts/material_fonts');
  await tester.runAsync(() async {
    for (final String name in <String>[
      'Roboto-Regular.ttf',
      'Roboto-Medium.ttf',
      'Roboto-Bold.ttf',
      'Roboto-Black.ttf',
    ]) {
      final Uint8List bytes = File('${fonts.path}/$name').readAsBytesSync();
      // Roboto is the caption and theme family. Ahem is the test binding's
      // default, so button styles that omit a family would otherwise draw
      // squares. Registering Roboto under that name paints real letters.
      await ui.loadFontFromList(bytes, fontFamily: 'Roboto');
      await ui.loadFontFromList(bytes, fontFamily: 'Ahem');
    }
    final Uint8List icons = File('${fonts.path}/MaterialIcons-Regular.otf')
        .readAsBytesSync();
    await ui.loadFontFromList(icons, fontFamily: 'MaterialIcons');
  });
}

ThemeData _storeTheme() {
  const String family = 'Roboto';
  final ThemeData base = reefyTheme(fontFamily: family);
  const TextStyle button = TextStyle(
    fontFamily: family,
    fontSize: 18,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.2,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: family),
    primaryTextTheme: base.primaryTextTheme.apply(fontFamily: family),
    filledButtonTheme: FilledButtonThemeData(
      style: base.filledButtonTheme.style?.copyWith(
        textStyle: const WidgetStatePropertyAll<TextStyle>(button),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: ReefyColors.coral,
        textStyle: button,
      ),
    ),
  );
}

Future<void> _boot(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
  // The menu replaces bootstrap with a short route transition.
  await tester.pump(const Duration(milliseconds: 400));
}

Future<ui.Image> _captureApp(
  WidgetTester tester,
  Locale locale,
  Future<void> Function(WidgetTester tester) prepare, {
  required Size logical,
  required double pixelRatio,
}) async {
  tester.view.physicalSize = logical * pixelRatio;
  tester.view.devicePixelRatio = pixelRatio;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    RepaintBoundary(
      child: ReefyApp(
        services: ReefyServices(
          progress: PlayerProgress(initial: _showcaseSave()),
          analytics: const NoOpAnalytics(),
          trackSession: false,
        ),
        theme: _storeTheme(),
        locale: locale,
      ),
    ),
  );
  await prepare(tester);

  final RenderRepaintBoundary boundary = tester
      .renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
  final ui.Image image = (await tester.runAsync(
    () => boundary.toImage(pixelRatio: pixelRatio),
  ))!;
  return image;
}

Future<void> _saveFrame(
  WidgetTester tester, {
  required Size size,
  required ui.Image app,
  required String title,
  required String subtitle,
  required String path,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(size: size),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox(
          width: size.width,
          height: size.height,
          child: RepaintBoundary(
            child: _Frame(title: title, subtitle: subtitle, app: app),
          ),
        ),
      ),
    ),
  );
  await tester.pump();

  final RenderRepaintBoundary boundary = tester
      .renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
  final ui.Image image = (await tester.runAsync(
    () => boundary.toImage(pixelRatio: 1),
  ))!;
  final ByteData? raw = await tester.runAsync<ByteData?>(
    () => image.toByteData(format: ui.ImageByteFormat.rawStraightRgba),
  );
  final int width = image.width;
  final int height = image.height;
  image.dispose();
  final File file = File(path);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(_rgbPng(width, height, raw!.buffer.asUint8List()));
}

/// Apple treats an alpha channel as a grey plate, so the file is RGB only.
Uint8List _rgbPng(int width, int height, Uint8List rgba) {
  final BytesBuilder scanlines = BytesBuilder(copy: false);
  for (var y = 0; y < height; y++) {
    scanlines.addByte(0);
    final int row = y * width * 4;
    for (var x = 0; x < width; x++) {
      final int i = row + x * 4;
      final int alpha = rgba[i + 3];
      int red = rgba[i];
      int green = rgba[i + 1];
      int blue = rgba[i + 2];
      if (alpha < 255) {
        red = (red * alpha + 0x14 * (255 - alpha)) ~/ 255;
        green = (green * alpha + 0x1B * (255 - alpha)) ~/ 255;
        blue = (blue * alpha + 0x3A * (255 - alpha)) ~/ 255;
      }
      scanlines
        ..addByte(red)
        ..addByte(green)
        ..addByte(blue);
    }
  }
  final List<int> compressed = ZLibEncoder().convert(scanlines.toBytes());
  final BytesBuilder png = BytesBuilder(copy: false)
    ..add(const <int>[137, 80, 78, 71, 13, 10, 26, 10]);
  _pngChunk(png, 'IHDR', <int>[
    (width >> 24) & 0xff,
    (width >> 16) & 0xff,
    (width >> 8) & 0xff,
    width & 0xff,
    (height >> 24) & 0xff,
    (height >> 16) & 0xff,
    (height >> 8) & 0xff,
    height & 0xff,
    8,
    2,
    0,
    0,
    0,
  ]);
  _pngChunk(png, 'IDAT', compressed);
  _pngChunk(png, 'IEND', const <int>[]);
  return png.toBytes();
}

void _pngChunk(BytesBuilder out, String type, List<int> data) {
  final int length = data.length;
  out.add(<int>[
    (length >> 24) & 0xff,
    (length >> 16) & 0xff,
    (length >> 8) & 0xff,
    length & 0xff,
  ]);
  final List<int> typed = <int>[
    type.codeUnitAt(0),
    type.codeUnitAt(1),
    type.codeUnitAt(2),
    type.codeUnitAt(3),
    ...data,
  ];
  out.add(typed);
  final int crc = _crc32(typed);
  out.add(<int>[
    (crc >> 24) & 0xff,
    (crc >> 16) & 0xff,
    (crc >> 8) & 0xff,
    crc & 0xff,
  ]);
}

int _crc32(List<int> data) {
  var crc = 0xffffffff;
  for (final int byte in data) {
    crc ^= byte;
    for (var bit = 0; bit < 8; bit++) {
      crc = (crc & 1) != 0 ? (0xedb88320 ^ (crc >> 1)) : (crc >> 1);
    }
  }
  return crc ^ 0xffffffff;
}

class _LocaleShots {
  const _LocaleShots(this.locale, this.folder, this.strings);

  final Locale locale;
  final String folder;
  final Strings strings;
}

class _Shot {
  const _Shot(this.file, this.title, this.subtitle, this.prepare);

  final String file;
  final String title;
  final String subtitle;
  final Future<void> Function(WidgetTester tester) prepare;
}

class _Canvas {
  const _Canvas(
    this.prefix,
    this.size,
    this.appSize,
    this.appPixelRatio, {
    this.playFolder,
  });

  /// Set for Google Play frames: the fastlane `images/` subfolder.
  final String? playFolder;

  final String prefix;

  /// Pixel size of the store image.
  final Size size;

  /// Logical screen size the app is captured at, and its pixel ratio.
  final Size appSize;
  final double appPixelRatio;
}

class _Frame extends StatelessWidget {
  const _Frame({
    required this.title,
    required this.subtitle,
    required this.app,
  });

  final String title;
  final String subtitle;
  final ui.Image app;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: ReefyColors.ink,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(72, 88, 72, 72),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'REEFY',
              style: TextStyle(
                color: ReefyColors.coral,
                fontFamily: 'Roboto',
                fontSize: 36,
                fontWeight: FontWeight.w800,
                letterSpacing: 4,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              style: const TextStyle(
                color: ReefyColors.cream,
                fontFamily: 'Roboto',
                fontSize: 80,
                fontWeight: FontWeight.w800,
                height: 1.02,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              subtitle,
              style: const TextStyle(
                color: ReefyColors.mist,
                fontFamily: 'Roboto',
                fontSize: 40,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 40),
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(48),
                  border: Border.all(color: ReefyColors.coral, width: 4),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(44),
                  child: ColoredBox(
                    color: ReefyColors.ink,
                    child: RawImage(
                      image: app,
                      fit: BoxFit.contain,
                      width: double.infinity,
                      height: double.infinity,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
