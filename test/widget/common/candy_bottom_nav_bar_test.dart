import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/presentation/widgets/common/candy_bottom_nav_bar.dart';

import '../../support/viewport_sweep.dart';

Widget _wrap(
  Widget child, {
  TextDirection dir = TextDirection.ltr,
  bool reducedMotion = false,
}) => MaterialApp(
  builder: (context, c) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reducedMotion),
    child: Directionality(textDirection: dir, child: c!),
  ),
  home: Scaffold(
    body: Align(alignment: Alignment.bottomCenter, child: child),
  ),
);

List<CandyBottomNavItem> _items(int n, {Map<int, int> badges = const {}}) => [
  for (var i = 0; i < n; i++)
    CandyBottomNavItem(
      icon: Icons.circle,
      label: 'Tab $i',
      badgeCount: badges[i],
    ),
];

CandyBottomNavBar _bar(
  int n, {
  int current = 0,
  ValueChanged<int>? onChanged,
  Map<int, int> badges = const {},
}) => CandyBottomNavBar(
  items: _items(n, badges: badges),
  currentIndex: current,
  onChanged: onChanged,
);

// `SemanticsData.hasFlag` is deprecated, but `flagsCollection.isSelected` changed
// its return type between the pinned Flutter and newer SDKs, so `hasFlag` is
// the one call that compiles on both (same note as hold_to_confirm_button_test).
bool _hasFlag(SemanticsNode node, SemanticsFlag flag) =>
    // ignore: deprecated_member_use
    node.getSemanticsData().hasFlag(flag);

void main() {
  group('constructor validation', () {
    test('only 3 to 5 items are allowed', () {
      for (final n in [0, 1, 2, 6, 9]) {
        expect(
          () => CandyBottomNavBar(
            items: _items(n),
            currentIndex: 0,
            onChanged: (_) {},
          ),
          throwsArgumentError,
          reason: '$n items',
        );
      }
      for (final n in [3, 4, 5]) {
        expect(() => _bar(n, onChanged: (_) {}), returnsNormally);
      }
    });
    test('currentIndex must be inside the list', () {
      for (final i in [-1, 3, 10]) {
        expect(() => _bar(3, current: i), throwsArgumentError);
      }
    });
    test('item label and badge are validated', () {
      expect(
        () => CandyBottomNavItem(icon: Icons.add, label: ' '),
        throwsArgumentError,
      );
      expect(
        () => CandyBottomNavItem(icon: Icons.add, label: 'x', badgeCount: -1),
        throwsArgumentError,
      );
      expect(
        () => CandyBottomNavItem(icon: Icons.add, label: 'x', badgeCount: 0),
        returnsNormally,
      );
    });
    test('height below the touch size is rejected', () {
      expect(
        () => CandyBottomNavBar(
          items: _items(3),
          currentIndex: 0,
          onChanged: (_) {},
          height: 40,
        ),
        throwsArgumentError,
      );
    });
  });

  group('selection', () {
    testWidgets('tapping another item reports its index', (tester) async {
      final log = <int>[];
      await tester.pumpWidget(_wrap(_bar(4, onChanged: log.add)));
      await tester.tap(find.text('Tab 2'));
      await tester.pump();
      await tester.tap(find.text('Tab 3'));
      await tester.pump();
      expect(log, [2, 3]);
    });

    testWidgets('tapping the selected item does nothing', (tester) async {
      final log = <int>[];
      await tester.pumpWidget(_wrap(_bar(3, current: 1, onChanged: log.add)));
      await tester.tap(find.text('Tab 1'));
      await tester.pump();
      expect(log, isEmpty);
    });

    testWidgets('null onChanged disables every item', (tester) async {
      await tester.pumpWidget(_wrap(_bar(3, onChanged: null)));
      await tester.tap(find.text('Tab 1'));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('selectedIcon is used only for the selected item', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          CandyBottomNavBar(
            items: [
              CandyBottomNavItem(
                icon: Icons.home_outlined,
                selectedIcon: Icons.home,
                label: 'Home',
              ),
              CandyBottomNavItem(
                icon: Icons.star_outline,
                selectedIcon: Icons.star,
                label: 'Stars',
              ),
              CandyBottomNavItem(icon: Icons.person, label: 'Me'),
            ],
            currentIndex: 0,
            onChanged: (_) {},
          ),
        ),
      );
      expect(find.byIcon(Icons.home), findsOneWidget);
      expect(find.byIcon(Icons.home_outlined), findsNothing);
      expect(find.byIcon(Icons.star_outline), findsOneWidget);
      expect(find.byIcon(Icons.star), findsNothing);
    });
  });

  group('badges', () {
    testWidgets('shows a count, caps at 99+, hides 0 and null', (tester) async {
      await tester.pumpWidget(_wrap(_bar(4, badges: {0: 5, 1: 150, 2: 0})));
      expect(find.text('5'), findsOneWidget);
      expect(find.text('99+'), findsOneWidget);
      expect(find.text('0'), findsNothing);
      expect(find.text('Tab 3'), findsOneWidget);
    });

    testWidgets('exactly 99 is not capped', (tester) async {
      await tester.pumpWidget(_wrap(_bar(3, badges: {0: 99})));
      expect(find.text('99'), findsOneWidget);
      expect(find.text('99+'), findsNothing);
    });
  });

  group('selection pill', () {
    double pillCenter(WidgetTester t) =>
        t.getCenter(find.byKey(const ValueKey('nav_pill'))).dx;

    testWidgets('sits under the selected item, over each slot', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_wrap(_bar(4, current: 0, onChanged: (_) {})));
      await tester.pump(const Duration(seconds: 1));
      expect(pillCenter(tester), closeTo(50, 1));
      await tester.pumpWidget(_wrap(_bar(4, current: 3, onChanged: (_) {})));
      await tester.pump(const Duration(seconds: 1));
      expect(pillCenter(tester), closeTo(350, 1));
    });

    testWidgets('slides when motion is on, jumps when reduced', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_wrap(_bar(4, current: 0, onChanged: (_) {})));
      await tester.pumpWidget(_wrap(_bar(4, current: 3, onChanged: (_) {})));
      await tester.pump(const Duration(milliseconds: 60));
      final mid = pillCenter(tester);
      expect(mid, greaterThan(50));
      expect(mid, lessThan(350), reason: 'still travelling');

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _wrap(_bar(4, current: 0, onChanged: (_) {}), reducedMotion: true),
      );
      await tester.pumpWidget(
        _wrap(_bar(4, current: 3, onChanged: (_) {}), reducedMotion: true),
      );
      await tester.pump();
      expect(pillCenter(tester), closeTo(350, 1), reason: 'no animation');
    });

    testWidgets('RTL mirrors the order and the pill', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _wrap(_bar(4, current: 0, onChanged: (_) {}), dir: TextDirection.rtl),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(
        pillCenter(tester),
        closeTo(350, 1),
        reason: 'first is on the right',
      );
      expect(
        tester.getCenter(find.text('Tab 0')).dx,
        greaterThan(tester.getCenter(find.text('Tab 3')).dx),
      );
    });
  });

  group('semantics', () {
    testWidgets('each item is a button; only the current one is selected', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _wrap(_bar(3, current: 1, onChanged: (_) {}, badges: {2: 12})),
      );
      SemanticsNode node(String label) =>
          tester.getSemantics(find.bySemanticsLabel(label).first);
      final a = node('Tab 0');
      final b = node('Tab 1');
      final c = node('Tab 2, 12 unread');
      expect(_hasFlag(b, SemanticsFlag.isSelected), isTrue);
      expect(_hasFlag(a, SemanticsFlag.isSelected), isFalse);
      expect(_hasFlag(c, SemanticsFlag.isSelected), isFalse);
      expect(_hasFlag(a, SemanticsFlag.isButton), isTrue);
      handle.dispose();
    });

    testWidgets('semanticLabel replaces the visible label', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _wrap(
          CandyBottomNavBar(
            items: [
              CandyBottomNavItem(
                icon: Icons.home,
                label: 'Home',
                semanticLabel: 'Home page',
              ),
              CandyBottomNavItem(icon: Icons.star, label: 'Stars'),
              CandyBottomNavItem(icon: Icons.person, label: 'Me'),
            ],
            currentIndex: 0,
            onChanged: (_) {},
          ),
        ),
      );
      expect(find.bySemanticsLabel('Home page'), findsOneWidget);
      handle.dispose();
    });
  });

  group('layout', () {
    testWidgets('every touch target is at least 48dp', (tester) async {
      await tester.pumpWidget(_wrap(_bar(5, onChanged: (_) {})));
      for (var i = 0; i < 5; i++) {
        final tile = find.ancestor(
          of: find.text('Tab $i'),
          matching: find.byType(ConstrainedBox),
        );
        final size = tester.getSize(tile.first);
        expect(size.height, greaterThanOrEqualTo(48));
        expect(size.width, greaterThanOrEqualTo(48));
      }
    });

    for (final n in [3, 5]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('viewport sweep with $n items at $scale text', (
          tester,
        ) async {
          await runViewportSweep(
            tester,
            () => Align(
              alignment: Alignment.bottomCenter,
              child: _bar(n, onChanged: (_) {}, badges: {0: 120}),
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
    }
  });
}
