import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/presentation/widgets/common/step_progress_indicator.dart';

import '../../support/golden_matrix.dart';
import 'golden_test_support.dart';

/// Linux baselines for the step indicator in its three typical states.
void main() {
  final previous = installGoldenTolerance(
    'batch_i_step_progress_golden_test.dart',
  );
  tearDownAll(() => goldenFileComparator = previous);

  const labels = ['Account', 'Shipping', 'Payment', 'Confirm'];
  final cases = {'start': 0, 'middle': 2, 'done': 4};

  for (final entry in cases.entries) {
    testWidgets('StepProgressIndicator ${entry.key}', (tester) async {
      tester.view.physicalSize = const Size(390, 140);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await runGoldenMatrix(
        tester,
        (_) => Padding(
          padding: const EdgeInsets.all(16),
          child: Align(
            alignment: Alignment.topCenter,
            child: StepProgressIndicator(
              steps: labels,
              currentIndex: entry.value,
            ),
          ),
        ),
        goldenBaseName: 'stepprogress_${entry.key}',
        guidelines: const [],
      );
    });
  }
}
