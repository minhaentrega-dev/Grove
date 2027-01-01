import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Guards the Android home-screen widget contract, which Dart tests
/// cannot execute directly: manifest receivers, signature permission,
/// encrypted-storage reads/writes in Kotlin, and PT string coverage.
void main() {
  String read(String path) => File(path).readAsStringSync();
  const kotlin = 'android/app/src/main/kotlin/com/resurrect/grove';

  test('manifest: widgets exported + signature permission, no INTERNET', () {
    final manifest = read('android/app/src/main/AndroidManifest.xml');
    for (final receiver in [
      '.CalendarWidgetProvider',
      '.TreeWidgetProvider',
      '.CheckInWidgetProvider',
    ]) {
      expect(
        manifest.contains('android:name="$receiver"'),
        isTrue,
        reason: '$receiver missing from manifest',
      );
    }
    expect(
      'android:permission="com.resurrect.grove.permission.WIDGET_ACTION"'
          .allMatches(manifest)
          .length,
      3,
    );
    expect(manifest.contains('android.permission.INTERNET'), isFalse);
    expect(manifest.contains('android:allowBackup="false"'), isTrue);
    expect(manifest.contains('@xml/data_extraction_rules'), isTrue);
  });

  test('every Kotlin habit load decrypts; check-in write encrypts', () {
    for (final file in [
      'TreeWidgetProvider.kt',
      'CalendarWidgetProvider.kt',
      'CheckInWidgetProvider.kt',
      'HabitPickerActivity.kt',
    ]) {
      final src = read('$kotlin/$file');
      expect(
        src.contains('GroveCrypto.decrypt(stored)'),
        isTrue,
        reason: '$file must decrypt stored habit JSON',
      );
      expect(
        src.contains('Log.'),
        isFalse,
        reason: '$file must not log habit data',
      );
    }
    final checkIn = read('$kotlin/CheckInWidgetProvider.kt');
    expect(checkIn.contains('GroveCrypto.encrypt(habit.toString())'), isTrue);
    final crypto = read('$kotlin/GroveCrypto.kt');
    expect(crypto.contains('AndroidKeyStore'), isTrue);
    expect(crypto.contains('AES/GCM/NoPadding'), isTrue);
  });

  test('widget layouts and strings are localized to PT', () {
    Set<String> stringNames(String path) => RegExp(
      r'name="([^"]+)"',
    ).allMatches(read(path)).map((m) => m.group(1)!).toSet();
    final en = stringNames('android/app/src/main/res/values/strings.xml');
    final pt = stringNames('android/app/src/main/res/values-pt/strings.xml');
    expect(
      pt,
      containsAll(en),
      reason: 'every EN widget string needs a PT translation',
    );

    for (final layout in [
      'widget_tree.xml',
      'widget_calendar.xml',
      'widget_checkin.xml',
    ]) {
      final src = read('android/app/src/main/res/layout/$layout');
      final hardcoded = RegExp(
        r'android:text="([A-Za-z][^"]*)"',
      ).allMatches(src).map((m) => m.group(1)).toList();
      expect(
        hardcoded,
        isEmpty,
        reason: '$layout has hardcoded text: $hardcoded',
      );
    }
  });
}
