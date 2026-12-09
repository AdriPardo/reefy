import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reefy/core/product_info.dart';
import 'package:reefy/shell/main_menu_screen.dart';
import 'package:reefy/shell/strings.dart';
import 'package:reefy/shell/reefy_app.dart';
import 'package:reefy/shell/reefy_theme.dart';

void main() {
  Future<void> usePortraitSurface(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('main menu shows REEFY, the tagline, and Play', (tester) async {
    await usePortraitSurface(tester);
    await tester.pumpWidget(
      MaterialApp(theme: reefyTheme(), home: const MainMenuScreen()),
    );

    expect(find.bySemanticsLabel(ProductInfo.name), findsOneWidget);
    expect(find.text(Strings.english.tagline), findsOneWidget);
    expect(find.text('Play'), findsOneWidget);
  });

  testWidgets('the menu speaks Spanish on a Spanish device', (tester) async {
    await usePortraitSurface(tester);
    await tester.pumpWidget(const ReefyApp(locale: Locale('es')));
    await tester.pump();
    await tester.pump();

    expect(find.text('Jugar'), findsOneWidget);
    expect(find.text(Strings.spanish.tagline), findsOneWidget);
    expect(find.text('Misiones'), findsOneWidget);
    expect(find.text('Reto del día'), findsOneWidget);
  });

  testWidgets('bootstrap opens the menu and Play reaches the round', (
    tester,
  ) async {
    await usePortraitSurface(tester);
    await tester.pumpWidget(const ReefyApp());
    await tester.pump();
    await tester.pump();

    expect(find.bySemanticsLabel(ProductInfo.name), findsOneWidget);
    expect(find.text(Strings.english.tagline), findsOneWidget);

    await tester.tap(find.text('Play'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // No Menu button during play: leaving goes through Pause.
    expect(find.text('Menu'), findsNothing);
    expect(find.text('0'), findsOneWidget);
    expect(find.bySemanticsLabel('Lives 3'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Pause'));
    await tester.pump();
    await tester.tap(find.text('Menu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.bySemanticsLabel(ProductInfo.name), findsOneWidget);
    expect(find.text('Play'), findsOneWidget);
  });
}
