import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/presentation/widgets/common/quantity_stepper.dart';

import '../../support/golden_matrix.dart';
import 'golden_test_support.dart';

void main() {
  final previous = installGoldenTolerance('quantity_stepper_golden_test.dart');
  tearDownAll(() => goldenFileComparator = previous);

  testWidgets('quantity stepper states', (tester) async {
    tester.view.physicalSize = const Size(390, 420);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget row(String caption, QuantityStepper stepper) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          Text(caption, style: const TextStyle(fontSize: 12)),
          stepper,
        ],
      ),
    );
    await runGoldenMatrix(
      tester,
      (_) => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            row(
              'middle',
              QuantityStepper(value: 5, min: 0, max: 10, onChanged: (_) {}),
            ),
            row(
              'at min',
              QuantityStepper(value: 0, min: 0, max: 10, onChanged: (_) {}),
            ),
            row(
              'at max',
              QuantityStepper(value: 10, min: 0, max: 10, onChanged: (_) {}),
            ),
            row(
              'thousands',
              QuantityStepper(
                value: 12345,
                min: 0,
                max: 99999,
                onChanged: (_) {},
              ),
            ),
            row(
              'disabled',
              QuantityStepper(
                value: 5,
                min: 0,
                max: 10,
                enabled: false,
                onChanged: (_) {},
              ),
            ),
          ],
        ),
      ),
      goldenBaseName: 'quantitystepper_states',
      guidelines: const [],
    );
  });
}
