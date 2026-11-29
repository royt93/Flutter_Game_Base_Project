import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/presentation/widgets/neon_dialog.dart';
import 'package:roy_casual_kit/presentation/widgets/common/settings_section_tile.dart';
import 'package:roy_casual_kit/presentation/widgets/common/toggle_switch.dart';
import 'package:roy_casual_kit/presentation/widgets/common/candy_slider.dart';
import 'package:roy_casual_kit/presentation/widgets/common/list_tile_row.dart';

import '../../support/viewport_sweep.dart';

Widget _wrap(
  Widget child, {
  TextDirection direction = TextDirection.ltr,
  double textScale = 1.0,
}) => MaterialApp(
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
    child: Directionality(textDirection: direction, child: child!),
  ),
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('settings rows survive viewport sweep at $scale text', (
      tester,
    ) async {
      await runViewportSweep(
        tester,
        () => SingleChildScrollView(
          child: SettingsSection(
            title: 'Settings',
            children: [
              SettingsSwitchTile(
                title: 'Sound',
                subtitle: 'Enable game audio',
                value: true,
                onChanged: (_) {},
              ),
              SettingsSliderTile(
                title: 'Music volume',
                valueLabel: '50%',
                value: 0.5,
                onChanged: (_) {},
              ),
              SettingsChoiceTile<String>(
                title: 'Language',
                selected: 'en',
                options: [SettingsChoiceOption(value: 'en', label: 'English')],
                onSelected: (_) {},
              ),
              SettingsDangerTile(
                title: 'Erase data',
                confirmTitle: 'Confirm erase',
                onConfirmed: () {},
              ),
            ],
          ),
        ),
        textScale: scale,
      );
    });
  }

  testWidgets('long choice lists scroll inside a small sheet', (tester) async {
    tester.view.physicalSize = const Size(568, 320);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    int? received;
    await tester.pumpWidget(
      _wrap(
        SettingsChoiceTile<int>(
          title: 'Options',
          selected: 0,
          options: [
            for (var i = 0; i < 20; i++)
              SettingsChoiceOption(value: i, label: 'Option $i'),
          ],
          onSelected: (v) => received = v,
        ),
        textScale: 2,
      ),
    );
    await tester.tap(find.text('Options'));
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    final scroll = find.descendant(
      of: sheet,
      matching: find.byType(SingleChildScrollView),
    );
    await tester.drag(scroll, const Offset(0, -5000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Option 19'));
    await tester.pumpAndSettle();
    expect(received, 19);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cancelled danger action leaves data untouched', (tester) async {
    var called = false;
    await tester.pumpWidget(
      _wrap(
        SettingsDangerTile(
          title: 'Erase',
          confirmTitle: 'Confirm',
          confirmLabel: 'Delete',
          cancelLabel: 'Cancel',
          onConfirmed: () => called = true,
        ),
      ),
    );
    await tester.tap(find.text('Erase'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is NeonDialogButton && w.action.label == 'Cancel',
      ),
    );
    await tester.pumpAndSettle();
    expect(called, isFalse);
  });

  testWidgets('switch exposes one named toggled node and one action per tap', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var calls = 0;
    await tester.pumpWidget(
      _wrap(
        SettingsSwitchTile(
          title: 'Sound',
          value: false,
          onChanged: (_) => calls++,
        ),
      ),
    );
    final node = tester.getSemantics(find.byType(CommonListTile));
    expect(node.label, 'Sound');
    expect(
      // ignore: deprecated_member_use
      node.getSemanticsData().hasFlag(SemanticsFlag.hasToggledState),
      isTrue,
    );
    await tester.tap(find.byType(CandyToggleSwitch));
    expect(calls, 1);
    semantics.dispose();
  });

  group('SettingsSection', () {
    test('rejects empty title', () {
      expect(
        () => SettingsSection(title: ' ', children: const [SizedBox()]),
        throwsArgumentError,
      );
    });

    test('rejects negative spacing', () {
      expect(
        () => SettingsSection(
          title: 'Title',
          spacing: -1,
          children: const [SizedBox()],
        ),
        throwsArgumentError,
      );
    });

    testWidgets('renders section header and children', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SettingsSection(
            title: 'Audio',
            children: const [Text('child 1'), Text('child 2')],
          ),
        ),
      );
      expect(find.text('Audio'), findsOneWidget);
      expect(find.text('child 1'), findsOneWidget);
      expect(find.text('child 2'), findsOneWidget);
    });
  });

  group('SettingsSwitchTile', () {
    test('rejects empty title', () {
      expect(
        () => SettingsSwitchTile(title: '', value: false, onChanged: (_) {}),
        throwsArgumentError,
      );
    });

    testWidgets('toggling calls onChanged with inverted value', (tester) async {
      bool? received;
      await tester.pumpWidget(
        _wrap(
          SettingsSwitchTile(
            title: 'Dark mode',
            value: false,
            onChanged: (v) => received = v,
          ),
        ),
      );
      await tester.tap(find.byType(CommonListTile));
      expect(received, isTrue);
    });

    testWidgets('disabled tile does not call onChanged', (tester) async {
      var called = false;
      await tester.pumpWidget(
        _wrap(
          SettingsSwitchTile(
            title: 'Locked',
            value: true,
            onChanged: (_) => called = true,
            enabled: false,
          ),
        ),
      );
      await tester.tap(find.byType(CommonListTile));
      expect(called, isFalse);
    });

    testWidgets('switch reflects value', (tester) async {
      await tester.pumpWidget(
        _wrap(SettingsSwitchTile(title: 'On', value: true, onChanged: (_) {})),
      );
      final toggle = tester.widget<CandyToggleSwitch>(
        find.byType(CandyToggleSwitch),
      );
      expect(toggle.value, isTrue);
    });

    testWidgets('renders correctly at 2.0x text scale without overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _wrap(
          SettingsSwitchTile(
            title: 'Very Long Setting Name',
            value: false,
            onChanged: (_) {},
          ),
          textScale: 2.0,
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders in RTL', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SettingsSwitchTile(
            title: 'RTL switch',
            value: true,
            onChanged: (_) {},
          ),
          direction: TextDirection.rtl,
        ),
      );
      expect(find.text('RTL switch'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('SettingsSliderTile', () {
    test('rejects empty title', () {
      expect(
        () => SettingsSliderTile(title: '', value: 0.5, onChanged: (_) {}),
        throwsArgumentError,
      );
    });

    test('rejects invalid range', () {
      expect(
        () => SettingsSliderTile(
          title: 'X',
          value: 0.5,
          min: 1,
          max: 0,
          onChanged: (_) {},
        ),
        throwsArgumentError,
      );
    });

    testWidgets('shows title, value label and slider', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SettingsSliderTile(
            title: 'Volume',
            valueLabel: '75%',
            value: 0.75,
            onChanged: (_) {},
          ),
        ),
      );
      expect(find.text('Volume'), findsOneWidget);
      expect(find.text('75%'), findsOneWidget);
      expect(find.byType(CandySlider), findsOneWidget);
    });
  });

  group('SettingsChoiceTile', () {
    test('rejects empty title', () {
      expect(
        () => SettingsChoiceTile<String>(
          title: '',
          options: [SettingsChoiceOption(value: 'a', label: 'A')],
          selected: 'a',
          onSelected: (_) {},
        ),
        throwsArgumentError,
      );
    });

    test('rejects empty options', () {
      expect(
        () => SettingsChoiceTile<String>(
          title: 'Lang',
          options: const [],
          selected: 'a',
          onSelected: (_) {},
        ),
        throwsArgumentError,
      );
    });

    testWidgets('opens bottom sheet with options and fires onSelected', (
      tester,
    ) async {
      String? selected;
      await tester.pumpWidget(
        _wrap(
          SettingsChoiceTile<String>(
            title: 'Language',
            options: [
              SettingsChoiceOption(value: 'en', label: 'English'),
              SettingsChoiceOption(value: 'vi', label: 'Tiếng Việt'),
            ],
            selected: 'en',
            onSelected: (v) => selected = v,
          ),
        ),
      );
      await tester.tap(find.byType(CommonListTile));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('English'), findsWidgets);
      expect(find.text('Tiếng Việt'), findsOneWidget);

      await tester.tap(find.text('Tiếng Việt'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(selected, 'vi');
    });
  });

  group('SettingsDangerTile', () {
    test('rejects empty title', () {
      expect(
        () => SettingsDangerTile(
          title: '',
          confirmTitle: 'Sure?',
          onConfirmed: () {},
        ),
        throwsArgumentError,
      );
    });

    test('rejects empty confirmTitle', () {
      expect(
        () => SettingsDangerTile(
          title: 'Delete',
          confirmTitle: '',
          onConfirmed: () {},
        ),
        throwsArgumentError,
      );
    });

    testWidgets('shows confirm dialog before firing onConfirmed', (
      tester,
    ) async {
      var confirmed = false;
      await tester.pumpWidget(
        _wrap(
          SettingsDangerTile(
            title: 'Erase data',
            confirmTitle: 'Are you sure?',
            confirmMessage: 'This cannot be undone.',
            confirmLabel: 'Delete',
            cancelLabel: 'Cancel',
            onConfirmed: () => confirmed = true,
          ),
        ),
      );
      await tester.tap(find.byType(CommonListTile));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Are you sure?'), findsOneWidget);
      expect(confirmed, isFalse);

      await tester.pumpAndSettle();
      final button = find.byWidgetPredicate(
        (w) => w is NeonDialogButton && w.action.label == 'Delete',
      );
      await tester.tap(button);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(confirmed, isTrue);
    });

    testWidgets('disabled tile does not open dialog', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SettingsDangerTile(
            title: 'Erase',
            confirmTitle: 'Sure?',
            onConfirmed: () {},
            enabled: false,
          ),
        ),
      );
      await tester.tap(find.byType(CommonListTile));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Sure?'), findsNothing);
    });
  });
}
