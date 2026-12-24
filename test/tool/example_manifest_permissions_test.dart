import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The kit has no ads and makes no network calls, so the example app's release
// manifest must not ask for the Advertising ID or for internet access (Google
// Play infers an Ads declaration from AD_ID). Debug and profile manifests may
// keep INTERNET: Flutter needs it for hot reload.
List<String> _permissions(String path) => RegExp(
  r'<uses-permission[^>]*android:name="([^"]+)"',
).allMatches(File(path).readAsStringSync()).map((m) => m.group(1)!).toList();

void main() {
  const main = 'example/android/app/src/main/AndroidManifest.xml';

  test('the release manifest does not declare AD_ID or INTERNET', () {
    final permissions = _permissions(main);
    expect(permissions, isNotEmpty);
    expect(
      permissions,
      isNot(contains('com.google.android.gms.permission.AD_ID')),
    );
    expect(permissions, isNot(contains('android.permission.INTERNET')));
  });

  test('the release manifest keeps what the reminders need', () {
    expect(
      _permissions(main),
      containsAll([
        'android.permission.POST_NOTIFICATIONS',
        'android.permission.RECEIVE_BOOT_COMPLETED',
        'android.permission.VIBRATE',
        'android.permission.ACCESS_NETWORK_STATE',
      ]),
    );
  });

  test('debug and profile manifests keep INTERNET for hot reload', () {
    for (final flavour in ['debug', 'profile']) {
      expect(
        _permissions('example/android/app/src/$flavour/AndroidManifest.xml'),
        contains('android.permission.INTERNET'),
        reason: flavour,
      );
    }
  });
}
