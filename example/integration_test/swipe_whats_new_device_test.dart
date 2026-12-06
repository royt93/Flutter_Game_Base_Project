import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:roy_casual_kit_example/main.dart' as app;
import 'package:roy_casual_kit_example/screens/settings_screen.dart';
import 'package:roy_casual_kit_example/screens/widget_showcase_screen.dart';

/// Real-device check for SwipeDirectionDetector (including a swipe that starts
/// at the left screen edge, where the system back gesture lives) and the
/// settings "What's new" row. Run on a physical phone, never a simulator:
///   flutter test integration_test/swipe_whats_new_device_test.dart \
///     -d DEVICE_SERIAL --dart-define=E2E_TEST=true
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('swipe directions, edge swipe and the What\'s new row', (
    tester,
  ) async {
    await app.app();
    await tester.pump(const Duration(seconds: 2));
    final navigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );

    // --- Settings: the manual What's new row opens and closes the sheet.
    navigator.push<void>(
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
    await tester.pump(const Duration(seconds: 1));
    final row = find.byKey(const Key('settingsWhatsNew'));
    await tester.ensureVisible(row);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(row);
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('Quantity picker'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('whatsNewClose')));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(BottomSheet), findsNothing);
    navigator.pop();
    await tester.pump(const Duration(milliseconds: 500));

    // --- Showcase: swipe the demo box in four directions.
    navigator.push<void>(
      MaterialPageRoute(builder: (_) => const WidgetShowcaseScreen()),
    );
    await tester.pump(const Duration(seconds: 1));
    final result = find.byKey(const Key('showcaseSwipeResult'));
    final list = find.descendant(
      of: find.byKey(const ValueKey('widgetShowcaseList')),
      matching: find.byType(Scrollable),
    );
    final position = tester.state<ScrollableState>(list.first).position;
    for (var i = 0; i < 200 && result.evaluate().isEmpty; i++) {
      final next = (position.pixels + position.viewportDimension * 0.8).clamp(
        0.0,
        position.maxScrollExtent,
      );
      if (next == position.pixels) break;
      position.jumpTo(next);
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(result, findsOneWidget, reason: 'swipe demo must be reachable');
    await tester.ensureVisible(result);
    await tester.pump(const Duration(milliseconds: 400));

    Future<void> swipe(Offset from, Offset by) async {
      final g = await tester.startGesture(from);
      for (var i = 1; i <= 6; i++) {
        await g.moveBy(by / 6);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await tester.pump(const Duration(milliseconds: 200));
    }

    final center = tester.getCenter(result);
    await swipe(center, const Offset(-90, 0));
    expect(find.text('Last swipe: left'), findsOneWidget);
    await swipe(center, const Offset(90, 0));
    expect(find.text('Last swipe: right'), findsOneWidget);
    await swipe(center, const Offset(0, -60));
    expect(find.text('Last swipe: up'), findsOneWidget);
    await swipe(center, const Offset(0, 60));
    expect(find.text('Last swipe: down'), findsOneWidget);
    // A diagonal goes to the longer axis.
    await swipe(center, const Offset(80, 30));
    expect(find.text('Last swipe: right'), findsOneWidget);

    // --- A swipe that starts close to the left screen edge still arrives.
    final box = tester.getRect(find.byKey(const Key('showcaseSwipe')));
    final edgeStart = Offset(box.left + 4, box.center.dy);
    await swipe(edgeStart, const Offset(100, 0));
    expect(
      find.text('Last swipe: right'),
      findsOneWidget,
      reason: 'a swipe starting 4px inside the box edge is reported',
    );

    // --- A tap is not a swipe.
    await swipe(center, const Offset(-90, 0));
    expect(find.text('Last swipe: left'), findsOneWidget);
    final tap = await tester.startGesture(center);
    await tap.up();
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      find.text('Last swipe: left'),
      findsOneWidget,
      reason: 'tap ignored',
    );

    navigator.pop();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });
}
