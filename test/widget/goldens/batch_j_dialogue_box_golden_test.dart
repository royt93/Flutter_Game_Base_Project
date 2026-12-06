import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/presentation/widgets/common/dialogue_box.dart';

import '../../support/golden_matrix.dart';
import 'golden_test_support.dart';

/// Linux baselines for the dialogue box with and without choices. Typing is
/// off (speed 0) so the picture is the finished state, not a timing race.
void main() {
  final previous = installGoldenTolerance(
    'batch_j_dialogue_box_golden_test.dart',
  );
  tearDownAll(() => goldenFileComparator = previous);

  final cases = <String, Widget Function()>{
    'line': () => DialogueBox(
      speaker: 'Mia',
      text: 'The bridge is out, so we take the long way around.',
      onNext: () {},
      charactersPerSecond: 0,
    ),
    'choices': () => DialogueBox(
      speaker: 'Mia',
      text: 'Which road do you want to take?',
      onNext: () {},
      choices: const ['Forest road', 'River road'],
      onChoice: (_) {},
      charactersPerSecond: 0,
    ),
  };

  for (final entry in cases.entries) {
    testWidgets('DialogueBox ${entry.key}', (tester) async {
      tester.view.physicalSize = const Size(390, 300);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await runGoldenMatrix(
        tester,
        (_) => Padding(
          padding: const EdgeInsets.all(16),
          child: Align(alignment: Alignment.topCenter, child: entry.value()),
        ),
        goldenBaseName: 'dialoguebox_${entry.key}',
        guidelines: const [],
      );
    });
  }
}
