import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';
import 'package:roy_casual_kit_example/main.dart' as app;
import 'package:roy_casual_kit_example/screens/widget_showcase_screen.dart';

/// Real-device check for the stat bar, dropdown, bottom nav bar, onboarding
/// carousel and quantity stepper on the widget showcase. Run on a physical
/// phone (never a simulator):
///   flutter test integration_test/new_widgets_device_test.dart \
///     -d DEVICE_SERIAL --dart-define=E2E_TEST=true
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('new showcase widgets respond on a real device', (tester) async {
    await app.app();
    await tester.pump(const Duration(seconds: 2));
    final navigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );
    navigator.push<void>(
      MaterialPageRoute(builder: (_) => const WidgetShowcaseScreen()),
    );
    await tester.pump(const Duration(seconds: 1));

    final list = find.descendant(
      of: find.byKey(const ValueKey('widgetShowcaseList')),
      matching: find.byType(Scrollable),
    );
    final position = tester.state<ScrollableState>(list.first).position;

    Future<void> reveal(Finder target) async {
      for (var i = 0; i < 200 && target.evaluate().isEmpty; i++) {
        final next = (position.pixels + position.viewportDimension * 0.8).clamp(
          0.0,
          position.maxScrollExtent,
        );
        if (next == position.pixels) break;
        position.jumpTo(next);
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(target, findsOneWidget, reason: 'demo must be reachable');
      await tester.ensureVisible(target);
      await tester.pump(const Duration(milliseconds: 300));
    }

    // --- StatBar: Hurt drops the value, the lag strip follows, Heal restores.
    final bar = find.byKey(const Key('showcaseStatBar'));
    await reveal(bar);
    expect(
      find.descendant(of: bar, matching: find.text('80 / 100')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('showcaseStatHurt')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      find.descendant(of: bar, matching: find.text('55 / 100')),
      findsOneWidget,
    );
    final lag = find.byKey(const ValueKey('stat_bar_lag'));
    final fill = find.byKey(const ValueKey('stat_bar_fill'));
    expect(
      tester.getSize(lag).width,
      greaterThan(tester.getSize(fill).width),
      reason: 'lag strip still shows the old level right after a hit',
    );
    await tester.pump(const Duration(seconds: 2));
    expect(
      tester.getSize(lag).width,
      closeTo(tester.getSize(fill).width, 1),
      reason: 'lag strip caught up',
    );
    await tester.tap(find.byKey(const Key('showcaseStatHeal')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.descendant(of: bar, matching: find.text('80 / 100')),
      findsOneWidget,
    );

    // --- CandyDropdown: search narrows, picking shows the choice.
    final dropdown = find.byKey(const Key('showcaseDropdown'));
    await reveal(dropdown);
    await tester.tap(dropdown);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.enterText(find.byType(TextField).last, 'jap');
    await tester.pump(const Duration(milliseconds: 400));
    final japan = find.descendant(
      of: find.byType(ListView).last,
      matching: find.text('Japan'),
    );
    expect(japan, findsOneWidget);
    expect(find.text('Brazil'), findsNothing);
    await tester.tap(japan);
    await tester.pump(const Duration(milliseconds: 700));
    expect(
      find.descendant(of: dropdown, matching: find.text('Japan')),
      findsOneWidget,
    );

    // --- CandyBottomNavBar: tapping selects, the badge caps at 99+.
    final nav = find.byKey(const Key('showcaseBottomNav'));
    await reveal(nav);
    CandyBottomNavBar current() => tester.widget<CandyBottomNavBar>(nav);
    expect(current().currentIndex, 0);
    await tester.tap(find.descendant(of: nav, matching: find.text('Quests')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(current().currentIndex, 2);
    expect(
      find.descendant(of: nav, matching: find.text('99+')),
      findsOneWidget,
    );

    // --- OnboardingCarousel: swipe and Forward move between pages.
    final carousel = find.byKey(const Key('showcaseOnboarding'));
    await reveal(carousel);
    expect(
      find.descendant(
        of: carousel,
        matching: find.text('Match tiles to score'),
      ),
      findsOneWidget,
    );
    await tester.drag(
      find.descendant(of: carousel, matching: find.byType(PageView)),
      const Offset(-300, 0),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(
      find.descendant(of: carousel, matching: find.text('Use boosters wisely')),
      findsOneWidget,
      reason: 'a real swipe moves to page 2',
    );
    final forward = find.descendant(
      of: carousel,
      matching: find.byKey(const ValueKey('onboardingNext')),
    );
    await tester.tap(forward);
    await tester.pump(const Duration(milliseconds: 600));
    expect(
      find.descendant(
        of: carousel,
        matching: find.text('Come back daily for rewards'),
      ),
      findsOneWidget,
    );

    // --- QuantityStepper: tap, hold repeats, release stops, min is respected.
    final stepper = find.byKey(const Key('showcaseQuantityStepper'));
    await reveal(stepper);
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
    expect(shown(), start + 1);
    final held = await tester.startGesture(tester.getCenter(plus));
    await tester.pump(const Duration(seconds: 2));
    await held.up();
    await tester.pump(const Duration(milliseconds: 200));
    final afterHold = shown();
    expect(afterHold, greaterThan(start + 3));
    await tester.pump(const Duration(seconds: 1));
    expect(shown(), afterHold, reason: 'repeat stops on release');
    final down = await tester.startGesture(tester.getCenter(minus));
    await tester.pump(const Duration(seconds: 6));
    await down.up();
    await tester.pump(const Duration(milliseconds: 200));
    expect(shown(), 1, reason: 'hold-minus stops at min');

    navigator.pop();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });
}
