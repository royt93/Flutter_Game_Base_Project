import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:integration_test/integration_test.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';
import 'package:roy_casual_kit_example/main.dart' as app;
import 'package:roy_casual_kit_example/screens/settings_screen.dart';
import 'package:roy_casual_kit_example/screens/widget_showcase_screen.dart';

/// Real-device check for the settings rows and QuantityStepper hold-to-repeat.
/// Run on the TECNO (never a simulator):
///   flutter test integration_test/settings_stepper_device_test.dart \
///     -d TECNO_SERIAL --dart-define=E2E_TEST=true
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('settings language row and QuantityStepper hold on device', (
    tester,
  ) async {
    await app.app();
    await tester.pump(const Duration(seconds: 2));
    final navigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );

    // --- Settings: language row opens a sheet and changes the locale.
    navigator.push<void>(
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SettingsSwitchTile), findsWidgets);
    final language = find.byType(SettingsChoiceTile<Locale>);
    expect(language, findsOneWidget);
    final before = Get.locale?.languageCode ?? 'en';
    await tester.ensureVisible(language);
    await tester.tap(language);
    await tester.pump(const Duration(milliseconds: 600));
    final target = before == 'vi' ? 'EN' : 'VI';
    await tester.tap(find.text(target).last);
    await tester.pump(const Duration(milliseconds: 600));
    expect(Get.locale?.languageCode, target.toLowerCase());
    // Put the language back so later runs start from the same state.
    await tester.tap(language);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text(before.toUpperCase()).last);
    await tester.pump(const Duration(milliseconds: 600));
    expect(Get.locale?.languageCode, before);
    navigator.pop();
    await tester.pump(const Duration(milliseconds: 500));

    // --- Showcase: QuantityStepper tap, hold, release, bounds.
    navigator.push<void>(
      MaterialPageRoute(builder: (_) => const WidgetShowcaseScreen()),
    );
    await tester.pump(const Duration(seconds: 1));
    final stepper = find.byKey(const Key('showcaseQuantityStepper'));
    // The showcase list builds lazily and this demo sits near the end; jump
    // the outer list step by step (same approach as app_boot_test.dart).
    final list = find.descendant(
      of: find.byKey(const ValueKey('widgetShowcaseList')),
      matching: find.byType(Scrollable),
    );
    final position = tester.state<ScrollableState>(list.first).position;
    for (var i = 0; i < 200 && stepper.evaluate().isEmpty; i++) {
      final next = (position.pixels + position.viewportDimension * 0.8).clamp(
        0.0,
        position.maxScrollExtent,
      );
      if (next == position.pixels) break;
      position.jumpTo(next);
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(stepper, findsOneWidget, reason: 'stepper demo must be reachable');
    await tester.ensureVisible(stepper);
    await tester.pump(const Duration(milliseconds: 300));

    int shown() {
      final text = tester.widget<Text>(
        find.descendant(of: stepper, matching: find.byType(Text)),
      );
      return int.parse(text.data!.replaceAll(RegExp(r'[^0-9]'), ''));
    }

    final plus = find.descendant(
      of: stepper,
      matching: find.byIcon(Icons.add_rounded),
    );
    final minus = find.descendant(
      of: stepper,
      matching: find.byIcon(Icons.remove_rounded),
    );

    final start = shown();
    await tester.tap(plus);
    await tester.pump(const Duration(milliseconds: 200));
    expect(shown(), start + 1, reason: 'one tap steps by one');

    final held = await tester.startGesture(tester.getCenter(plus));
    await tester.pump(const Duration(seconds: 2));
    await held.up();
    await tester.pump(const Duration(milliseconds: 200));
    final afterHold = shown();
    expect(afterHold, greaterThan(start + 3), reason: 'hold repeats');
    expect(afterHold, lessThanOrEqualTo(99));
    // Released: no further change.
    await tester.pump(const Duration(seconds: 1));
    expect(shown(), afterHold, reason: 'repeat stops on release');

    final down = await tester.startGesture(tester.getCenter(minus));
    await tester.pump(const Duration(seconds: 6));
    await down.up();
    await tester.pump(const Duration(milliseconds: 200));
    expect(shown(), 1, reason: 'hold-minus stops at min (1), never below');

    navigator.pop();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });
}
