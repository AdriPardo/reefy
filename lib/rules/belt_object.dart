import 'package:reefy/rules/object_color.dart';

/// One colored object riding a belt.
///
/// [position] is in belt lengths and is advanced by the round. 0 is the spawn
/// end. [lane] is the belt it rides; lanes can run at different speeds, so an
/// object on a faster lane can overtake one on a slower lane. Callers must
/// not replace objects in the round's list.
class BeltObject {
  BeltObject({
    required this.id,
    required this.color,
    required this.position,
    this.kind = ObjectKind.normal,
    this.lane = 0,
    this.alternateColor,
  });

  final int id;
  ObjectColor color;
  final ObjectKind kind;
  final int lane;
  double position;

  /// The color a chameleon switches to. Null for every other kind.
  final ObjectColor? alternateColor;

  /// True once a chameleon has switched.
  bool switched = false;
}
