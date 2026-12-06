import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/presentation/widgets/common/step_progress_indicator.dart';

import '../../support/viewport_sweep.dart';

Widget _wrap(Widget child, {TextDirection dir = TextDirection.ltr}) =>
    MaterialApp(
      builder: (context, c) => Directionality(textDirection: dir, child: c!),
      home: Scaffold(
        body: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    );

void main() {
  group('constructor validation', () {
    test('steps must be between 2 and 7', () {
      for (final n in [0, 1, 8]) {
        expect(
          () => StepProgressIndicator(
            steps: [for (var i = 0; i < n; i++) 'Step $i'],
            currentIndex: 0,
          ),
          throwsArgumentError,
          reason: '$n steps',
        );
      }
    });

    test('currentIndex is in 0..steps.length (length means all done)', () {
      final steps = ['Cart', 'Shipping', 'Payment'];
      for (final i in [-1, 4]) {
        expect(
          () => StepProgressIndicator(steps: steps, currentIndex: i),
          throwsArgumentError,
        );
      }
      for (final i in [0, 1, 3]) {
        expect(
          () => StepProgressIndicator(steps: steps, currentIndex: i),
          returnsNormally,
        );
      }
    });

    test('labels must not be blank or duplicated', () {
      expect(
        () => StepProgressIndicator(steps: ['A', '  '], currentIndex: 0),
        throwsArgumentError,
      );
      expect(
        () => StepProgressIndicator(steps: ['A', 'A'], currentIndex: 0),
        throwsArgumentError,
      );
    });
  });

  group('rendering', () {
    testWidgets('shows each label and a check for completed steps', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          StepProgressIndicator(
            steps: const ['Cart', 'Shipping', 'Payment'],
            currentIndex: 1,
          ),
        ),
      );
      for (final label in ['Cart', 'Shipping', 'Payment']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });

    testWidgets('currentIndex 0 has no completed checks', (tester) async {
      await tester.pumpWidget(
        _wrap(
          StepProgressIndicator(
            steps: const ['Cart', 'Shipping', 'Payment'],
            currentIndex: 0,
          ),
        ),
      );
      expect(find.byIcon(Icons.check_rounded), findsNothing);
    });

    testWidgets('currentIndex == length means all steps complete', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          StepProgressIndicator(
            steps: const ['Cart', 'Shipping', 'Payment'],
            currentIndex: 3,
          ),
        ),
      );
      expect(find.byIcon(Icons.check_rounded), findsNWidgets(3));
    });

    testWidgets('custom active color is accepted', (tester) async {
      await tester.pumpWidget(
        _wrap(
          StepProgressIndicator(
            steps: const ['Cart', 'Payment'],
            currentIndex: 0,
            activeColor: Colors.orange,
          ),
        ),
      );
      expect(find.text('Cart'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('long labels are truncated, not wrapped or overflowed', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _wrap(
          StepProgressIndicator(
            steps: const [
              'Very long account verification step',
              'Extremely long shipping address step',
              'Payment confirmation',
            ],
            currentIndex: 1,
          ),
        ),
      );
      for (final text in tester.widgetList<Text>(find.byType(Text))) {
        expect(text.maxLines, 1);
        expect(text.overflow, TextOverflow.ellipsis);
      }
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('each step has at least a 44dp tap/read area', (tester) async {
    await tester.pumpWidget(
      _wrap(
        StepProgressIndicator(
          steps: const ['One', 'Two', 'Three'],
          currentIndex: 1,
        ),
      ),
    );
    for (final label in ['One', 'Two', 'Three']) {
      final box = find
          .ancestor(of: find.text(label), matching: find.byType(Semantics))
          .first;
      expect(tester.getSize(box).height, greaterThanOrEqualTo(44));
    }
  });

  group('semantics', () {
    testWidgets('one item per label says its position and state', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _wrap(
          StepProgressIndicator(
            steps: const ['Cart', 'Shipping', 'Payment'],
            currentIndex: 1,
          ),
        ),
      );
      expect(
        find.bySemanticsLabel('Cart, step 1 of 3, completed'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Shipping, step 2 of 3, current'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Payment, step 3 of 3, upcoming'),
        findsOneWidget,
      );
      final node = tester.getSemantics(
        find.bySemanticsLabel('Shipping, step 2 of 3, current'),
      );
      expect(
        // ignore: deprecated_member_use
        node.getSemanticsData().hasFlag(SemanticsFlag.isSelected),
        isTrue,
      );
      handle.dispose();
    });
  });

  group('RTL and layout', () {
    testWidgets('RTL reverses the visual order', (tester) async {
      await tester.pumpWidget(
        _wrap(
          StepProgressIndicator(
            steps: const ['First', 'Middle', 'Last'],
            currentIndex: 1,
          ),
          dir: TextDirection.rtl,
        ),
      );
      expect(
        tester.getCenter(find.text('First')).dx,
        greaterThan(tester.getCenter(find.text('Last')).dx),
      );
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('viewport sweep at $scale text', (tester) async {
        await runViewportSweep(
          tester,
          () => StepProgressIndicator(
            steps: const ['Account', 'Shipping', 'Payment', 'Confirm'],
            currentIndex: 2,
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
