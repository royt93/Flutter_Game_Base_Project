import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';
import 'package:roy_casual_kit/presentation/widgets/common/candy_radio_group.dart';
import 'package:roy_casual_kit/presentation/widgets/common/feedback_sheet.dart';

import '../../support/golden_matrix.dart';
import 'golden_test_support.dart';

/// Linux baselines for the feedback form: empty, and with diagnostics blocked
/// by the app (switch disabled with a reason).
void main() {
  final previous = installGoldenTolerance(
    'batch_l_feedback_sheet_golden_test.dart',
  );
  tearDownAll(() => goldenFileComparator = previous);

  const categories = [
    CandyRadioOption(value: 'bug', label: 'Bug'),
    CandyRadioOption(value: 'idea', label: 'Idea'),
  ];
  Future<SdkResult<void>> ok(FeedbackSubmission _) async =>
      const SdkSuccess<void>(null);

  final cases = <String, Widget Function()>{
    'empty': () => FeedbackSheet(categories: categories, onSubmit: ok),
    'blocked': () => FeedbackSheet(
      categories: categories,
      onSubmit: ok,
      diagnosticsBuilder: () async => {},
      diagnosticsAllowed: false,
      diagnosticsBlockedReason: 'Turn on diagnostics sharing in Settings first',
    ),
  };

  // The matrix's locale-vi case has no MaterialLocalizations, which a
  // TextField asserts on; text-field widgets skip just that case.
  final withoutLocaleVi = [
    for (final c in defaultGoldenMatrix())
      if (c.name != 'locale-vi') c,
  ];

  for (final entry in cases.entries) {
    testWidgets('FeedbackSheet ${entry.key}', (tester) async {
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await runGoldenMatrix(
        tester,
        (_) => Padding(
          padding: const EdgeInsets.all(16),
          child: Align(alignment: Alignment.topCenter, child: entry.value()),
        ),
        goldenBaseName: 'feedbacksheet_${entry.key}',
        matrix: withoutLocaleVi,
        guidelines: const [],
      );
    });
  }
}
