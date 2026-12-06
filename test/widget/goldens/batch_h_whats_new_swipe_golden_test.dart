import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/presentation/widgets/common/bottom_sheet_panel.dart';
import 'package:roy_casual_kit/presentation/widgets/common/swipe_direction_detector.dart';
import 'package:roy_casual_kit/presentation/widgets/common/whats_new_sheet.dart';

import '../../support/golden_matrix.dart';
import 'golden_test_support.dart';

/// Linux baselines for the What's new sheet (opened) and the swipe detector
/// around a visible child. Every value is fixed so the picture is stable.
void main() {
  final previous = installGoldenTolerance(
    'batch_h_whats_new_swipe_golden_test.dart',
  );
  tearDownAll(() => goldenFileComparator = previous);

  testWidgets('WhatsNewSheet content', (tester) async {
    tester.view.physicalSize = const Size(390, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await runGoldenMatrix(
      tester,
      (_) => Align(
        alignment: Alignment.bottomCenter,
        child: BottomSheetPanel(
          child: WhatsNewSheetBody(
            title: "What's new",
            closeLabel: 'Got it',
            items: [
              WhatsNewItem(
                icon: Icons.tune,
                title: 'Settings',
                description: 'Switches, sliders and pickers in one section.',
              ),
              WhatsNewItem(
                icon: Icons.add_circle_outline,
                title: 'Quantity picker',
                description: 'Tap or hold to pick an amount.',
              ),
              WhatsNewItem(
                icon: Icons.swipe,
                title: 'Swipe detector',
                description: 'Up, down, left and right.',
              ),
            ],
          ),
        ),
      ),
      goldenBaseName: 'whatsnewsheet_open',
      guidelines: const [],
    );
  });

  testWidgets('SwipeDirectionDetector around a child', (tester) async {
    tester.view.physicalSize = const Size(390, 300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await runGoldenMatrix(
      tester,
      (_) => Center(
        child: SwipeDirectionDetector(
          onSwipe: (_) {},
          child: Container(
            width: 300,
            height: 120,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.lightBlue.shade100,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Text('Swipe me in any direction'),
          ),
        ),
      ),
      goldenBaseName: 'swipedetector_child',
      guidelines: const [],
    );
  });
}
