import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/presentation/widgets/common/leaderboard_list.dart';
import 'package:roy_casual_kit/presentation/widgets/common/podium_widget.dart';

import '../../support/golden_matrix.dart';
import 'golden_test_support.dart';

/// Linux baselines for the podium. The reduced-motion variant of the matrix
/// shows the finished podium; other variants are pumped to the end first so
/// the picture never depends on timing.
void main() {
  final previous = installGoldenTolerance('batch_k_podium_golden_test.dart');
  tearDownAll(() => goldenFileComparator = previous);

  LeaderboardEntry e(int r, String n, String s) =>
      LeaderboardEntry(rank: r, name: n, score: s, avatar: Text(n[0]));

  final cases = <String, List<LeaderboardEntry>>{
    'full': [
      e(1, 'Mia', '9,200'),
      e(2, 'Noor', '8,150'),
      e(3, 'Omar', '7,400'),
    ],
    'one': [e(1, 'Mia', '9,200')],
  };

  for (final entry in cases.entries) {
    testWidgets('PodiumWidget ${entry.key}', (tester) async {
      tester.view.physicalSize = const Size(390, 340);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await runGoldenMatrix(
        tester,
        (_) => Padding(
          padding: const EdgeInsets.all(16),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: PodiumWidget(entries: entry.value),
          ),
        ),
        goldenBaseName: 'podium_${entry.key}',
        afterPump: (t) => t.pump(const Duration(seconds: 2)),
        guidelines: const [],
      );
    });
  }
}
