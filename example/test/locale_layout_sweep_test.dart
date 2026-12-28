import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/core/app_translations.dart';
import 'package:roy_casual_kit/core/locale_service.dart';
import 'package:roy_casual_kit/core/neon_theme.dart';
import 'package:roy_casual_kit/core/storage_service.dart';
import 'package:roy_casual_kit_example/screens/home_screen.dart';
import 'package:roy_casual_kit_example/screens/mini_game_hub_screen.dart';
import 'package:roy_casual_kit_example/screens/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/leak_tracking.dart';

/// Smoke test: every supported language renders the main example screens
/// with its own translated text and no framework exception on a small
/// landscape phone at 2x text. It does NOT prove real-device glyph metrics:
/// flutter_test draws every glyph with a test font, and Baloo2 lacks Thai and
/// Japanese glyphs (the phone falls back to a system font), so check those two
/// on a device before shipping them.
Future<void> _boot() async {
  SharedPreferences.setMockInitialValues({});
  final store = StorageService(await SharedPreferences.getInstance());
  Get.put(store, permanent: true);
  Get.put(LocaleService(store), permanent: true);
}

const _settingsTitle = {
  'es': 'Ajustes',
  'pt': 'Configurações',
  'id': 'Pengaturan',
  'th': 'ตั้งค่า',
  'ja': '設定',
  'en': 'Settings',
  'vi': 'Cài đặt',
};

void main() {
  enableLeakTracking();
  tearDown(() async {
    await resetGet();
    NeonTheme.dark = false;
  });

  final screens = <String, Widget Function()>{
    'Home': () => const HomeScreen(),
    'Settings': () => const SettingsScreen(),
    'MiniGameHub': () => const MiniGameHubScreen(),
  };

  for (final locale in AppTranslations.supported) {
    for (final entry in screens.entries) {
      testWidgets(
        '${entry.key} lays out in ${locale.languageCode} at 2x text',
        (tester) async {
          await _boot();
          tester.view.physicalSize = const Size(568, 320);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(
            GetMaterialApp(
              translations: AppTranslations(),
              locale: locale,
              fallbackLocale: AppTranslations.fallback,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
              home: entry.value(),
            ),
          );
          await tester.pump(const Duration(milliseconds: 300));
          expect(tester.takeException(), isNull);
          expect(
            'settings'.tr,
            _settingsTitle[locale.languageCode],
            reason: 'translation for ${locale.languageCode} not resolved',
          );
        },
      );
    }
  }
}
