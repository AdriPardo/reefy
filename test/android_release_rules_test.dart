import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('R8 keeps the Room database constructors WorkManager needs', () {
    // Without this rule the release build crashes at launch: R8 drops the
    // no-argument constructor of androidx.work.impl.WorkDatabase_Impl.
    final rules = File('android/app/proguard-rules.pro');
    expect(rules.existsSync(), isTrue);
    final text = rules.readAsStringSync();
    expect(text, contains('-keep class * extends androidx.room.RoomDatabase'));
    expect(text, contains('<init>();'));
  });
}
