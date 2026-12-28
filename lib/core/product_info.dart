/// Product identity and layout constants shared by the shell and tests.
///
/// Balance values for scoring and difficulty do not belong here.
/// This library does not import Flame or Flutter.
abstract final class ProductInfo {
  static const String name = 'REEFY';
  static const String tagline = 'Eat. Grow. Dodge. One more dive.';

  /// Current local save version. Version 1 is the first field set and migrates
  /// forward. See `PlayerSave`.
  static const int saveVersion = 4;

  /// Logical design frame. Screens use Flutter constraints, not a fixed canvas.
  static const int referenceWidth = 1080;
  static const int referenceHeight = 1920;

  /// Commercial frame-rate target. Flutter follows the display refresh rate.
  static const int targetFrameRate = 60;

  /// Android application id and iOS bundle id.
  static const String applicationId = 'com.reefyapp.game';

  static const String companyName = 'Reefy';
}
