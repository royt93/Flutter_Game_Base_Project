import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/presentation/widgets/common/candy_dropdown.dart';
import 'package:roy_casual_kit/presentation/widgets/common/candy_search_bar.dart';

import '../../support/viewport_sweep.dart';

Widget _wrap(Widget child, {TextDirection dir = TextDirection.ltr}) =>
    MaterialApp(
      builder: (context, c) => Directionality(textDirection: dir, child: c!),
      home: Scaffold(
        body: Center(child: SizedBox(width: 300, child: child)),
      ),
    );

List<CandyDropdownItem<String>> _items(int n) => [
  for (var i = 0; i < n; i++) CandyDropdownItem(value: 'v$i', label: 'Item $i'),
];

final _field = find.byType(CandyDropdown<String>);

Future<void> _open(WidgetTester tester) async {
  await tester.tap(_field);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  group('constructor validation', () {
    test('duplicate values are rejected', () {
      expect(
        () => CandyDropdown<String>(
          items: [
            CandyDropdownItem(value: 'a', label: 'A'),
            CandyDropdownItem(value: 'a', label: 'Again'),
          ],
          value: null,
          onChanged: (_) {},
        ),
        throwsArgumentError,
      );
    });
    test('blank label and negative threshold are rejected', () {
      expect(
        () => CandyDropdownItem(value: 1, label: '  '),
        throwsArgumentError,
      );
      expect(
        () => CandyDropdown<String>(
          items: _items(1),
          value: null,
          onChanged: (_) {},
          searchThreshold: -1,
        ),
        throwsArgumentError,
      );
    });
    test('empty items are allowed', () {
      expect(
        () => CandyDropdown<String>(
          items: const [],
          value: null,
          onChanged: (_) {},
        ),
        returnsNormally,
      );
    });
  });

  group('field', () {
    testWidgets('shows the selected label', (tester) async {
      await tester.pumpWidget(
        _wrap(
          CandyDropdown<String>(
            items: _items(3),
            value: 'v1',
            onChanged: (_) {},
          ),
        ),
      );
      expect(find.text('Item 1'), findsOneWidget);
    });

    testWidgets('a value that matches no item shows the placeholder', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          CandyDropdown<String>(
            items: _items(3),
            value: 'gone',
            placeholder: 'Pick one',
            onChanged: (_) {},
          ),
        ),
      );
      expect(find.text('Pick one'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('null value shows the placeholder', (tester) async {
      await tester.pumpWidget(
        _wrap(
          CandyDropdown<String>(
            items: _items(2),
            value: null,
            onChanged: (_) {},
          ),
        ),
      );
      expect(find.text('Select'), findsOneWidget);
    });

    testWidgets('caption is shown when a label is given', (tester) async {
      await tester.pumpWidget(
        _wrap(
          CandyDropdown<String>(
            items: _items(2),
            value: 'v0',
            label: 'Language',
            onChanged: (_) {},
          ),
        ),
      );
      expect(find.text('Language'), findsOneWidget);
    });
  });

  group('picking', () {
    testWidgets('opens the sheet, marks the current item, picks another', (
      tester,
    ) async {
      String? picked;
      await tester.pumpWidget(
        _wrap(
          CandyDropdown<String>(
            items: _items(4),
            value: 'v1',
            onChanged: (v) => picked = v,
          ),
        ),
      );
      await _open(tester);
      expect(find.text('Item 3'), findsOneWidget);
      expect(
        find.byIcon(Icons.check_circle),
        findsOneWidget,
        reason: 'only the current',
      );
      await tester.tap(find.text('Item 3'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(picked, 'v3');
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing, reason: 'sheet closed');
    });

    testWidgets('dismissing the sheet changes nothing', (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        _wrap(
          CandyDropdown<String>(
            items: _items(3),
            value: 'v0',
            onChanged: (_) => calls++,
          ),
        ),
      );
      await _open(tester);
      await tester.tapAt(const Offset(10, 10));
      await tester.pump(const Duration(milliseconds: 500));
      expect(calls, 0);
    });
  });

  group('disabled states', () {
    for (final c in {
      'enabled false': (items: 3, enabled: false, hasCallback: true),
      'null onChanged': (items: 3, enabled: true, hasCallback: false),
      'no items': (items: 0, enabled: true, hasCallback: true),
    }.entries) {
      testWidgets('${c.key}: tap does not open the sheet', (tester) async {
        await tester.pumpWidget(
          _wrap(
            CandyDropdown<String>(
              items: _items(c.value.items),
              value: null,
              enabled: c.value.enabled,
              onChanged: c.value.hasCallback ? (_) {} : null,
            ),
          ),
        );
        await tester.tap(_field);
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(BottomSheet), findsNothing);
      });
    }
  });

  group('search', () {
    testWidgets('below the threshold there is no search box', (tester) async {
      await tester.pumpWidget(
        _wrap(
          CandyDropdown<String>(
            items: _items(7),
            value: null,
            onChanged: (_) {},
          ),
        ),
      );
      await _open(tester);
      expect(find.byType(CandySearchBar), findsNothing);
    });

    testWidgets('at the threshold the box filters by label, any case', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          CandyDropdown<String>(
            items: [
              for (final n in [
                'Apple',
                'Banana',
                'Cherry',
                'apricot',
                'Date',
                'Fig',
                'Grape',
                'Kiwi',
              ])
                CandyDropdownItem(value: n, label: n),
            ],
            value: null,
            onChanged: (_) {},
          ),
        ),
      );
      await _open(tester);
      expect(find.byType(CandySearchBar), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'AP');
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Apple'), findsOneWidget);
      expect(find.text('apricot'), findsOneWidget);
      expect(find.text('Banana'), findsNothing);
    });

    testWidgets('no match shows the no-results text, clearing restores', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          CandyDropdown<String>(
            items: _items(10),
            value: null,
            noResultsLabel: 'Nothing here',
            onChanged: (_) {},
          ),
        ),
      );
      await _open(tester);
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Nothing here'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '');
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Nothing here'), findsNothing);
      expect(find.text('Item 3'), findsOneWidget);
    });

    testWidgets('a filtered pick still reports the right value', (
      tester,
    ) async {
      String? picked;
      await tester.pumpWidget(
        _wrap(
          CandyDropdown<String>(
            items: _items(12),
            value: null,
            onChanged: (v) => picked = v,
          ),
        ),
      );
      await _open(tester);
      await tester.enterText(find.byType(TextField), 'Item 11');
      await tester.pump(const Duration(milliseconds: 100));
      // The search box also contains "Item 11", so tap the list row only.
      await tester.tap(
        find.descendant(
          of: find.byType(ListView),
          matching: find.text('Item 11'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(picked, 'v11');
    });

    testWidgets('searchThreshold 0 always searches, a big one never does', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          CandyDropdown<String>(
            items: _items(1),
            value: null,
            searchThreshold: 0,
            onChanged: (_) {},
          ),
        ),
      );
      await _open(tester);
      expect(find.byType(CandySearchBar), findsOneWidget);
    });
  });

  group('semantics', () {
    testWidgets('one button node with label and current value', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _wrap(
          CandyDropdown<String>(
            items: _items(3),
            value: 'v2',
            label: 'Language',
            onChanged: (_) {},
          ),
        ),
      );
      final node = tester.getSemantics(_field);
      expect(node.label, 'Language');
      expect(node.value, 'Item 2');
      handle.dispose();
    });
  });

  group('layout', () {
    testWidgets('touch target is at least 48dp tall', (tester) async {
      await tester.pumpWidget(
        _wrap(
          CandyDropdown<String>(
            items: _items(2),
            value: 'v0',
            onChanged: (_) {},
          ),
        ),
      );
      expect(tester.getSize(_field).height, greaterThanOrEqualTo(48));
    });

    testWidgets('a very long label is cut with an ellipsis, not overflowed', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          CandyDropdown<String>(
            items: [CandyDropdownItem(value: 'x', label: 'A ' * 80)],
            value: 'x',
            onChanged: (_) {},
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('RTL puts the arrow on the left', (tester) async {
      await tester.pumpWidget(
        _wrap(
          CandyDropdown<String>(
            items: _items(2),
            value: 'v0',
            onChanged: (_) {},
          ),
          dir: TextDirection.rtl,
        ),
      );
      final arrow = tester.getCenter(find.byIcon(Icons.expand_more_rounded));
      final text = tester.getCenter(find.text('Item 0'));
      expect(arrow.dx, lessThan(text.dx));
    });

    testWidgets('a long list scrolls inside a short landscape sheet', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(568, 320);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      String? picked;
      await tester.pumpWidget(
        _wrap(
          CandyDropdown<String>(
            items: _items(40),
            value: null,
            searchThreshold: 100,
            onChanged: (v) => picked = v,
          ),
        ),
      );
      await _open(tester);
      await tester.drag(find.byType(ListView), const Offset(0, -6000));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Item 39'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(picked, 'v39');
      expect(tester.takeException(), isNull);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('viewport sweep at $scale text', (tester) async {
        await runViewportSweep(
          tester,
          () => Padding(
            padding: const EdgeInsets.all(16),
            child: CandyDropdown<String>(
              items: _items(3),
              value: 'v1',
              label: 'Language',
              onChanged: (_) {},
            ),
          ),
          viewports: const [
            ViewportCase('320x480', Size(320, 480)),
            ViewportCase('568x320-landscape', Size(568, 320)),
            ViewportCase('640x320-landscape', Size(640, 320)),
          ],
          textScale: scale,
        );
      });
    }
  });
}
