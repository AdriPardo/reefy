import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reefy/shell/tablet_frame.dart';

void main() {
  test('phones keep their own size', () {
    for (final Size phone in const <Size>[
      Size(375, 667),
      Size(390, 844),
      Size(440, 956),
      Size(412, 915),
    ]) {
      final TabletLayout layout = TabletFrame.layoutFor(phone);
      expect(layout.isIdentity(phone), isTrue, reason: '$phone');
    }
  });

  test('iPads and tablets scale a phone-like canvas up', () {
    final TabletLayout ipad = TabletFrame.layoutFor(const Size(1032, 1376));
    expect(ipad.scale, closeTo(1.72, 0.01));
    expect(ipad.canvas.height, closeTo(800, 0.5));
    expect(ipad.canvas.width, greaterThanOrEqualTo(390));

    final TabletLayout mini = TabletFrame.layoutFor(const Size(744, 1133));
    expect(mini.scale, greaterThan(1.3));
    expect(mini.canvas.width, greaterThanOrEqualTo(390));
  });

  test('wide windows get a centered portrait column', () {
    final TabletLayout land = TabletFrame.layoutFor(const Size(1280, 800));
    expect(land.column.width, closeTo(640, 0.5));
    expect(land.column.height, 800);
    expect(land.canvas.width / land.canvas.height, closeTo(0.8, 0.01));
  });

  testWidgets('taps land on the scaled widget', (tester) async {
    tester.view.physicalSize = const Size(1032, 1376) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var taps = 0;
    late Size seen;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => TabletFrame(child: child!),
        home: Builder(
          builder: (context) {
            seen = MediaQuery.sizeOf(context);
            return Align(
              alignment: Alignment.bottomRight,
              child: SizedBox(
                width: 80,
                height: 40,
                child: GestureDetector(onTap: () => taps++),
              ),
            );
          },
        ),
      ),
    );
    expect(seen.height, closeTo(800, 0.5));
    // The 80 x 40 box is drawn 1.72 times larger in the bottom-right corner.
    await tester.tapAt(const Offset(1032 - 60, 1376 - 30));
    expect(taps, 1);
    await tester.tapAt(const Offset(1032 - 200, 1376 - 30));
    expect(taps, 1);
  });
}
