import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/presentation/widgets/common/stat_bar.dart';

import '../../support/viewport_sweep.dart';

Widget _wrap(
  Widget child, {
  TextDirection dir = TextDirection.ltr,
  bool reducedMotion = false,
  double width = 300,
}) => MaterialApp(
  builder: (context, c) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reducedMotion),
    child: Directionality(textDirection: dir, child: c!),
  ),
  home: Scaffold(
    body: Center(
      child: SizedBox(width: width, child: child),
    ),
  ),
);

double _w(WidgetTester t, String key) =>
    t.getSize(find.byKey(ValueKey(key))).width;
double _fill(WidgetTester t) => _w(t, 'stat_bar_fill');
double _lag(WidgetTester t) => _w(t, 'stat_bar_lag');

void main() {
  group('constructor validation', () {
    test('max must be positive and finite', () {
      for (final bad in [0.0, -1.0, double.nan, double.infinity]) {
        expect(() => StatBar(value: 1, max: bad), throwsArgumentError);
      }
    });
    test('value NaN is rejected, other values are accepted', () {
      expect(() => StatBar(value: double.nan, max: 10), throwsArgumentError);
      expect(() => StatBar(value: -5, max: 10), returnsNormally);
      expect(() => StatBar(value: 50, max: 10), returnsNormally);
    });
    test('height and durations are validated', () {
      expect(() => StatBar(value: 1, max: 2, height: 0), throwsArgumentError);
      expect(
        () =>
            StatBar(value: 1, max: 2, lagDuration: const Duration(seconds: -1)),
        throwsArgumentError,
      );
    });
  });

  group('display', () {
    testWidgets('shows label and value / max with a locale separator', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(StatBar(value: 1234, max: 5000, label: 'HP')),
      );
      expect(find.text('HP'), findsOneWidget);
      expect(find.text('1,234 / 5,000'), findsOneWidget);
    });

    testWidgets('showValue false hides the numbers', (tester) async {
      await tester.pumpWidget(
        _wrap(StatBar(value: 5, max: 10, label: 'XP', showValue: false)),
      );
      expect(find.textContaining('/'), findsNothing);
    });

    testWidgets('value is clamped to 0..max in both bar and text', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(StatBar(value: 99, max: 10, label: 'HP')));
      expect(find.text('10 / 10'), findsOneWidget);
      await tester.pumpWidget(_wrap(StatBar(value: -4, max: 10, label: 'HP')));
      expect(find.text('0 / 10'), findsOneWidget);
    });

    testWidgets('an over-full or negative value never draws outside the bar', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(StatBar(value: 99, max: 10, showValue: false)),
      );
      expect(_fill(tester), closeTo(300, 0.5), reason: 'capped at the track');
      expect(_lag(tester), closeTo(300, 0.5));
      // A fresh bar (not a drop from 99), so there is no lag strip to wait on.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _wrap(StatBar(value: -4, max: 10, showValue: false)),
      );
      expect(_fill(tester), 0);
      expect(_lag(tester), 0);
    });

    testWidgets('fill width follows value / max: 0, half and full', (
      tester,
    ) async {
      Future<double> fill(double v) async {
        await tester.pumpWidget(
          _wrap(StatBar(value: v, max: 10, showValue: false)),
        );
        await tester.pump();
        return _fill(tester);
      }

      expect(await fill(0), 0);
      expect(await fill(5), closeTo(150, 0.5));
      expect(await fill(10), closeTo(300, 0.5));
    });
  });

  group('lag strip', () {
    testWidgets('after a drop the lag strip stays, then catches up', (
      tester,
    ) async {
      Widget bar(double v) => _wrap(
        StatBar(
          value: v,
          max: 10,
          showValue: false,
          lagDelay: const Duration(milliseconds: 200),
          lagDuration: const Duration(milliseconds: 400),
        ),
      );
      await tester.pumpWidget(bar(10));
      await tester.pumpWidget(bar(4));
      await tester.pump();
      expect(
        _fill(tester),
        closeTo(120, 0.5),
        reason: 'main bar drops at once',
      );
      expect(
        _lag(tester),
        closeTo(300, 0.5),
        reason: 'lag holds the old level',
      );

      await tester.pump(const Duration(milliseconds: 100));
      expect(_lag(tester), closeTo(300, 0.5), reason: 'still waiting');

      // 100ms in, the 200ms delay is over (the first frame after it only
      // starts the animation), so 200ms more puts the strip part-way down.
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 200));
      expect(_lag(tester), lessThan(300), reason: 'shrinking');
      expect(_lag(tester), greaterThan(120), reason: 'not there yet');

      await tester.pump(const Duration(seconds: 1));
      expect(_lag(tester), closeTo(120, 0.5), reason: 'caught up');
    });

    testWidgets('a gain shows at once, no lag strip ahead of the bar', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(StatBar(value: 2, max: 10, showValue: false)),
      );
      await tester.pumpWidget(
        _wrap(StatBar(value: 8, max: 10, showValue: false)),
      );
      await tester.pump();
      expect(_fill(tester), closeTo(240, 0.5));
      expect(_lag(tester), closeTo(240, 0.5));
    });

    testWidgets('reduced motion jumps straight to the new value', (
      tester,
    ) async {
      Widget bar(double v) => _wrap(
        StatBar(value: v, max: 10, showValue: false),
        reducedMotion: true,
      );
      await tester.pumpWidget(bar(10));
      await tester.pumpWidget(bar(3));
      await tester.pump();
      expect(_fill(tester), closeTo(90, 0.5));
      expect(_lag(tester), closeTo(90, 0.5), reason: 'no lag animation');
    });

    testWidgets('rapid changes end on the last value and leave no timers', (
      tester,
    ) async {
      Widget bar(double v) => _wrap(
        StatBar(
          value: v,
          max: 10,
          showValue: false,
          lagDelay: const Duration(milliseconds: 100),
          lagDuration: const Duration(milliseconds: 100),
        ),
      );
      await tester.pumpWidget(bar(10));
      for (final v in [8.0, 6.0, 9.0, 3.0, 5.0, 1.0]) {
        await tester.pumpWidget(bar(v));
        await tester.pump(const Duration(milliseconds: 30));
        expect(
          _fill(tester),
          closeTo(v * 30, 0.5),
          reason: 'main bar tracks $v',
        );
        expect(
          _lag(tester),
          greaterThanOrEqualTo(_fill(tester) - 0.5),
          reason: 'lag strip never falls below the bar',
        );
      }
      // Frame-sized steps, as on a device: one big pump would fire the delay
      // timer without giving the animation a frame to start on.
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(_fill(tester), closeTo(30, 0.5));
      expect(_lag(tester), closeTo(30, 0.5), reason: 'settles on the last');
    });

    testWidgets('disposed while the lag delay is pending: no error', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(StatBar(value: 10, max: 10)));
      await tester.pumpWidget(_wrap(StatBar(value: 2, max: 10)));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
    });
  });

  group('semantics', () {
    testWidgets('reads label then "value of max" as one node', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _wrap(StatBar(value: 1234, max: 5000, label: 'HP')),
      );
      final node = tester.getSemantics(find.byType(StatBar));
      expect(node.label, 'HP');
      expect(node.value, '1,234 of 5,000');
      handle.dispose();
    });

    testWidgets('semanticLabel overrides the label', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _wrap(StatBar(value: 1, max: 2, label: 'HP', semanticLabel: 'Health')),
      );
      expect(tester.getSemantics(find.byType(StatBar)).label, 'Health');
      handle.dispose();
    });
  });

  group('layout', () {
    testWidgets('RTL fills from the right edge', (tester) async {
      await tester.pumpWidget(
        _wrap(
          StatBar(value: 5, max: 10, showValue: false),
          dir: TextDirection.rtl,
        ),
      );
      await tester.pump();
      final bar = find.descendant(
        of: find.byType(StatBar),
        matching: find.byType(PositionedDirectional),
      );
      final track = tester.getRect(find.byType(ClipRRect));
      final fill = tester.getRect(bar.last);
      expect(fill.right, closeTo(track.right, 0.5));
      expect(fill.left, greaterThan(track.left));
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('viewport sweep at $scale text', (tester) async {
        await runViewportSweep(
          tester,
          () => Padding(
            padding: const EdgeInsets.all(16),
            child: StatBar(value: 1234, max: 99999, label: 'Experience points'),
          ),
          viewports: const [
            ViewportCase('320x480', Size(320, 480)),
            ViewportCase('568x320-landscape', Size(568, 320)),
            ViewportCase('640x320-landscape', Size(640, 320)),
          ],
          textScale: scale,
        );
      });
    }
  });
}
