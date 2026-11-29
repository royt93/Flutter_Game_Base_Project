import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/presentation/widgets/common/settings_section_tile.dart';

import '../../support/golden_matrix.dart';
import 'golden_test_support.dart';

void main() {
  final previous = installGoldenTolerance(
    'settings_section_tile_golden_test.dart',
  );
  tearDownAll(() => goldenFileComparator = previous);

  testWidgets('settings section and row states', (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await runGoldenMatrix(
      tester,
      (_) => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: SettingsSection(
          title: 'Preferences',
          children: [
            SettingsSwitchTile(title: 'Sound', value: true, onChanged: (_) {}),
            SettingsSwitchTile(
              title: 'Unavailable',
              value: false,
              onChanged: null,
            ),
            SettingsSliderTile(
              title: 'Music volume',
              subtitle: 'Adjust background music',
              value: 0.5,
              valueLabel: '50%',
              onChanged: (_) {},
            ),
            SettingsChoiceTile<String>(
              title: 'Language',
              subtitle: 'English',
              selected: 'en',
              options: [SettingsChoiceOption(value: 'en', label: 'English')],
              onSelected: (_) {},
            ),
            SettingsDangerTile(
              title: 'Erase save',
              subtitle: 'Confirmation required',
              confirmTitle: 'Erase save?',
              onConfirmed: () {},
            ),
          ],
        ),
      ),
      goldenBaseName: 'settingssection_rows',
      guidelines: const [],
    );
  });
}
