import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/neon_theme.dart';
import 'package:roy_casual_kit/presentation/widgets/common/swipe_card_stack.dart';

import '../../support/golden_matrix.dart';
import 'golden_test_support.dart';

void main() {
  final previous = installGoldenTolerance('swipe_card_stack_golden_test.dart');
  tearDownAll(() => goldenFileComparator = previous);

  testWidgets('swipe card stack at rest', (tester) async {
    tester.view.physicalSize = const Size(390, 520);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await runGoldenMatrix(
      tester,
      (_) => SizedBox(
        height: 500,
        child: SwipeCardStack<String>(
          items: const ['Ruby', 'Sapphire', 'Emerald', 'Topaz'],
          allowUndoLast: true,
          pickLabel: 'Keep',
          skipLabel: 'Drop',
          undoLabel: 'Undo',
          onSwiped: (_, _) {},
          cardBuilder: (context, gem) => DecoratedBox(
            decoration: BoxDecoration(
              color: NeonTheme.card,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: NeonTheme.purple, width: 2),
            ),
            child: Center(
              child: Text(
                gem,
                style: TextStyle(
                  color: NeonTheme.ink,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
      goldenBaseName: 'swipecardstack_rest',
    );
  });
}
