import 'package:flutter_test/flutter_test.dart';
import 'package:reefy/core/product_info.dart';
import 'package:reefy/core/release_flags.dart';
import 'package:reefy/core/route_names.dart';
import 'package:reefy/rules/round_config.dart';

void main() {
  test('product identity matches the specification', () {
    expect(ProductInfo.name, 'REEFY');
    expect(ProductInfo.tagline, 'Eat. Grow. Dodge. One more dive.');
    expect(ProductInfo.saveVersion, 4);
    expect(ProductInfo.companyName, 'Reefy');
    expect(ProductInfo.applicationId, 'com.reefyapp.game');
  });

  test('ads and real money are on', () {
    expect(ReleaseFlags.ads, isTrue);
    expect(
      ReleaseFlags.realMoney,
      isTrue,
      reason: 'The shop hides store products until the store prices them.',
    );
  });

  test('reference layout is a portrait 1080 by 1920 frame', () {
    expect(ProductInfo.referenceWidth, 1080);
    expect(ProductInfo.referenceHeight, 1920);
    expect(
      ProductInfo.referenceHeight,
      greaterThan(ProductInfo.referenceWidth),
    );
    expect(ProductInfo.targetFrameRate, 60);
  });

  test('route names cover bootstrap, main menu, and gameplay', () {
    expect(RouteNames.bootstrap, '/');
    expect(RouteNames.mainMenu, '/menu');
    expect(RouteNames.gameplay, '/play');
    expect(<String>{
      RouteNames.bootstrap,
      RouteNames.mainMenu,
      RouteNames.gameplay,
    }, hasLength(3));
  });

  test('phase 1 round scores 10 and starts with 3 lives', () {
    const RoundConfig config = RoundConfig();
    expect(config.pointsPerCorrect, 10);
    expect(config.startingLives, 3);
    expect(config.beltSpeed, greaterThan(0));
    expect(config.spawnInterval, greaterThan(0));
  });
}
