import 'package:flutter_test/flutter_test.dart';
import 'package:reefy/game/playfield_layout.dart';

void main() {
  const List<({double width, double height})> phones =
      <({double width, double height})>[
        (width: 320, height: 500),
        (width: 360, height: 640),
        (width: 390, height: 700),
        (width: 430, height: 820),
        (width: 768, height: 900),
      ];

  for (final ({double width, double height}) phone in phones) {
    test(
      'containers stay on a ${phone.width} by ${phone.height} playfield',
      () {
        final PlayfieldLayout layout = PlayfieldLayout(
          phone.width,
          phone.height,
        );

        expect(layout.frames, hasLength(3));
        expect(layout.beltTop, greaterThanOrEqualTo(0));
        expect(layout.beltLeft, greaterThanOrEqualTo(0));
        expect(
          layout.beltLeft + layout.beltWidth,
          lessThanOrEqualTo(phone.width + 0.01),
        );
        expect(layout.beltBottom, lessThanOrEqualTo(layout.frames.first.top));
        expect(layout.frames.first.left, greaterThanOrEqualTo(0));
        expect(layout.frames.last.right, lessThanOrEqualTo(phone.width + 0.01));
        expect(layout.frames.first.top, greaterThanOrEqualTo(0));
        expect(
          layout.frames.first.bottom,
          lessThanOrEqualTo(phone.height + 0.01),
        );

        for (final BinFrame frame in layout.frames) {
          expect(frame.width, greaterThanOrEqualTo(64));
          expect(frame.height, greaterThanOrEqualTo(56));
        }
        expect(
          layout.frames[1].left - layout.frames[0].right,
          greaterThanOrEqualTo(6),
        );
        expect(
          layout.frames[2].left - layout.frames[1].right,
          greaterThanOrEqualTo(6),
        );

        final double half = layout.objectSize / 2;
        final double top = layout.objectCenterY(0, 1);
        final double bottom = layout.objectCenterY(1, 1);
        expect(top - half, greaterThanOrEqualTo(layout.beltTop - 0.01));
        expect(bottom + half, lessThanOrEqualTo(layout.beltBottom + 0.01));
        expect(
          layout.objectCenterX - half,
          greaterThanOrEqualTo(layout.beltLeft - 0.01),
        );
        expect(
          layout.objectCenterX + half,
          lessThanOrEqualTo(layout.beltLeft + layout.beltWidth + 0.01),
        );
      },
    );
  }

  test('a wide playfield keeps the containers in reach', () {
    final PlayfieldLayout layout = PlayfieldLayout(768, 1024);
    final BinFrame middle = layout.frames[1];
    final double center = middle.left + middle.width / 2;
    expect((center - layout.width / 2).abs(), lessThan(40));
  });
}
