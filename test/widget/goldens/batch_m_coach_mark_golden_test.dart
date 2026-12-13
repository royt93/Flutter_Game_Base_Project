import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/presentation/widgets/common/coach_mark.dart';
import 'package:roy_casual_kit/presentation/widgets/common/tooltip_bubble.dart';

import '../../support/golden_matrix.dart';
import 'golden_test_support.dart';

/// Linux baselines for the hint above and below its target.
///
/// The hint lives in the root Overlay, which is OUTSIDE the page's own
/// RepaintBoundary, so the matrix's usual target capture would miss it. Each
/// case therefore runs the matrix one case at a time and captures the whole
/// app (`MaterialApp`) instead.
void main() {
  final previous = installGoldenTolerance(
    'batch_m_coach_mark_golden_test.dart',
  );
  tearDownAll(() => goldenFileComparator = previous);

  final cases = <String, CoachMarkPlacement>{
    'below': CoachMarkPlacement.below,
    'above': CoachMarkPlacement.above,
  };

  for (final entry in cases.entries) {
    testWidgets('CoachMark ${entry.key}', (tester) async {
      tester.view.physicalSize = const Size(390, 420);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final c in defaultGoldenMatrix()) {
        final key = GlobalKey();
        BuildContext? ctx;
        await runGoldenMatrix(
          tester,
          (context) {
            ctx = context;
            return Container(
              key: key,
              width: 120,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.teal,
                borderRadius: BorderRadius.circular(12),
              ),
            );
          },
          matrix: [c],
          guidelines: const [],
          afterPump: (t) async {
            CoachMark.show(
              ctx!,
              target: key,
              message: 'Tap here to start',
              placement: entry.value,
            );
            await t.pump();
            await t.pump(const Duration(milliseconds: 400));
            // Guard against a blank capture: the hint must really be there.
            expect(find.byType(TooltipBubble), findsOneWidget, reason: c.name);
            await expectLater(
              find.byType(MaterialApp),
              matchesGoldenFile('goldens/coachmark_${entry.key}_${c.name}.png'),
            );
          },
        );
      }
    });
  }
}
