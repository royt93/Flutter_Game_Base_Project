import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/presentation/widgets/common/common_button.dart';
import 'package:roy_casual_kit/presentation/widgets/common/swipe_card_stack.dart';

import '../../support/viewport_sweep.dart';

const _top = ValueKey('swipe-card-top');
const _pickBtn = ValueKey('swipe-card-pick');
const _skipBtn = ValueKey('swipe-card-skip');
const _undoBtn = ValueKey('swipe-card-undo');

Finder _card(int i) => find.byKey(ValueKey('card-$i'));

Widget _app({
  List<int> items = const [0, 1, 2, 3, 4],
  void Function(int, SwipeDecision)? onSwiped,
  void Function(int)? onUndone,
  SwipeCardController? controller,
  bool rtl = false,
  bool reduced = false,
  bool accessible = false,
  bool showButtons = true,
  bool allowUndo = false,
  int maxVisible = 3,
  double textScale = 1,
  WidgetBuilder? emptyBuilder,
}) {
  return MaterialApp(
    home: Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: MediaQuery(
        data: MediaQueryData(
          size: const Size(400, 800),
          disableAnimations: reduced,
          accessibleNavigation: accessible,
          textScaler: TextScaler.linear(textScale),
        ),
        child: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              height: 700,
              child: SwipeCardStack<int>(
                items: items,
                controller: controller,
                maxVisible: maxVisible,
                showButtons: showButtons,
                allowUndoLast: allowUndo,
                undoLabel: allowUndo ? 'Undo' : null,
                pickLabel: 'Pick',
                skipLabel: 'Skip',
                emptyBuilder: emptyBuilder,
                onUndone: onUndone,
                onSwiped: onSwiped ?? (_, _) {},
                cardBuilder: (context, i) => Container(
                  key: ValueKey('card-$i'),
                  color: Colors.amber,
                  child: Center(child: Text('Card $i')),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('construction', () {
    test('bad parameters throw ArgumentError', () {
      Widget b(BuildContext c, int i) => const SizedBox();
      expect(
        () => SwipeCardStack<int>(
          items: const [],
          cardBuilder: b,
          onSwiped: (_, _) {},
          pickLabel: 'p',
          skipLabel: 's',
          maxVisible: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => SwipeCardStack<int>(
          items: const [],
          cardBuilder: b,
          onSwiped: (_, _) {},
          pickLabel: 'p',
          skipLabel: 's',
          maxVisible: 11,
        ),
        throwsArgumentError,
      );
      for (final t in [0.0, -1.0, 1.1, double.nan]) {
        expect(
          () => SwipeCardStack<int>(
            items: const [],
            cardBuilder: b,
            onSwiped: (_, _) {},
            pickLabel: 'p',
            skipLabel: 's',
            thresholdFraction: t,
          ),
          throwsArgumentError,
          reason: 'threshold $t',
        );
      }
      for (final v in [0.0, -5.0, double.nan, double.infinity]) {
        expect(
          () => SwipeCardStack<int>(
            items: const [],
            cardBuilder: b,
            onSwiped: (_, _) {},
            pickLabel: 'p',
            skipLabel: 's',
            flingVelocity: v,
          ),
          throwsArgumentError,
          reason: 'velocity $v',
        );
      }
      for (final label in [null, '', '  ']) {
        expect(
          () => SwipeCardStack<int>(
            items: const [],
            cardBuilder: b,
            onSwiped: (_, _) {},
            pickLabel: 'p',
            skipLabel: 's',
            allowUndoLast: true,
            undoLabel: label,
          ),
          throwsArgumentError,
          reason: 'undoLabel "$label"',
        );
      }
      expect(
        () => SwipeCardStack<int>(
          items: const [],
          cardBuilder: b,
          onSwiped: (_, _) {},
          pickLabel: 'p',
          skipLabel: 's',
          maxVisible: 10,
          thresholdFraction: 1,
        ),
        returnsNormally,
      );
    });
  });

  group('what shows', () {
    testWidgets('the top card and up to maxVisible cards', (tester) async {
      await tester.pumpWidget(_app());
      for (final i in [0, 1, 2]) {
        expect(_card(i), findsOneWidget);
      }
      expect(_card(3), findsNothing);
      await tester.pumpWidget(_app(maxVisible: 1));
      expect(_card(0), findsOneWidget);
      expect(_card(1), findsNothing);
    });

    testWidgets('lower cards peek out below the top card, smaller each level', (
      tester,
    ) async {
      await tester.pumpWidget(_app());
      final r0 = tester.getRect(_card(0));
      final r1 = tester.getRect(_card(1));
      final r2 = tester.getRect(_card(2));
      expect(r1.bottom - r0.bottom, closeTo(12, 1));
      expect(r2.bottom - r1.bottom, closeTo(12, 1));
      expect(r1.width, lessThan(r0.width));
      expect(r2.width, lessThan(r1.width));
      expect(r1.center.dx, closeTo(r0.center.dx, 0.5));
    });

    testWidgets('a deep stack never reaches the buttons', (tester) async {
      await tester.pumpWidget(
        _app(
          items: const [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11],
          maxVisible: 10,
        ),
      );
      var lowest = 0.0;
      for (var i = 0; i < 10; i++) {
        lowest = lowest < tester.getRect(_card(i)).bottom
            ? tester.getRect(_card(i)).bottom
            : lowest;
      }
      expect(_card(10), findsNothing);
      expect(
        lowest,
        lessThanOrEqualTo(tester.getRect(find.byKey(_pickBtn)).top),
      );
    });

    testWidgets('an empty list shows the empty builder, no crash', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(items: const [], emptyBuilder: (_) => const Text('All done')),
      );
      expect(find.text('All done'), findsOneWidget);
      expect(find.byKey(_top), findsNothing);
    });
  });

  group('dragging', () {
    testWidgets('past the threshold flies away and decides (end side = pick)', (
      tester,
    ) async {
      final got = <(int, SwipeDecision)>[];
      await tester.pumpWidget(_app(onSwiped: (i, d) => got.add((i, d))));
      await tester.drag(find.byKey(_top), const Offset(200, 0));
      expect(got, [(0, SwipeDecision.pick)], reason: 'called at release');
      await tester.pumpAndSettle();
      expect(_card(0), findsNothing);
      expect(_card(1), findsOneWidget);
      expect(got.length, 1);
    });

    testWidgets('the card flies off toward the side it was sent', (
      tester,
    ) async {
      for (final (rtl, dragDx, goesRight) in [
        (false, 200.0, true),
        (false, -200.0, false),
        (true, 200.0, true),
        (true, -200.0, false),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(_app(rtl: rtl, items: const [0, 1]));
        final start = tester.getCenter(_card(0)).dx;
        await tester.drag(find.byKey(_top), Offset(dragDx, 0));
        await tester.pump(); // the first frame only starts the animation
        await tester.pump(const Duration(milliseconds: 150));
        final x = tester.getCenter(_card(0)).dx;
        expect(
          goesRight ? x > start + 150 : x < start - 150,
          isTrue,
          reason: 'rtl $rtl drag $dragDx: $x vs $start',
        );
        await tester.pumpAndSettle();
      }
    });

    testWidgets('a button-sent card flies toward its own side', (tester) async {
      final c = SwipeCardController();
      await tester.pumpWidget(_app(controller: c));
      final start = tester.getCenter(_card(0)).dx;
      c.swipeSkip();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(tester.getCenter(_card(0)).dx, lessThan(start - 100));
      await tester.pumpAndSettle();
      final start1 = tester.getCenter(_card(1)).dx;
      c.swipePick();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(tester.getCenter(_card(1)).dx, greaterThan(start1 + 100));
      await tester.pumpAndSettle();
    });

    testWidgets('start side = skip', (tester) async {
      final got = <(int, SwipeDecision)>[];
      await tester.pumpWidget(_app(onSwiped: (i, d) => got.add((i, d))));
      await tester.drag(find.byKey(_top), const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(got, [(0, SwipeDecision.skip)]);
    });

    testWidgets('RTL mirrors: dragging right is skip', (tester) async {
      final got = <(int, SwipeDecision)>[];
      await tester.pumpWidget(
        _app(rtl: true, onSwiped: (i, d) => got.add((i, d))),
      );
      await tester.drag(find.byKey(_top), const Offset(200, 0));
      await tester.pumpAndSettle();
      await tester.drag(find.byKey(_top), const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(got, [(0, SwipeDecision.skip), (1, SwipeDecision.pick)]);
    });

    testWidgets('a short drag slides back and decides nothing', (tester) async {
      final got = <int>[];
      await tester.pumpWidget(_app(onSwiped: (i, _) => got.add(i)));
      final start = tester.getCenter(_card(0));
      await tester.drag(find.byKey(_top), const Offset(60, 0));
      await tester.pumpAndSettle();
      expect(got, isEmpty);
      expect(tester.getCenter(_card(0)), start);
    });

    testWidgets('the card follows the finger while dragging', (tester) async {
      await tester.pumpWidget(_app());
      final start = tester.getCenter(_card(0));
      final g = await tester.startGesture(tester.getCenter(find.byKey(_top)));
      await g.moveBy(const Offset(100, 0));
      await tester.pump();
      expect(tester.getCenter(_card(0)).dx, greaterThan(start.dx + 50));
      await g.up();
      await tester.pumpAndSettle();
    });

    testWidgets('threshold boundary uses thresholdFraction of the width', (
      tester,
    ) async {
      final got = <int>[];
      await tester.pumpWidget(_app(onSwiped: (i, _) => got.add(i)));
      // width 400, fraction 0.3 -> 120
      await tester.drag(find.byKey(_top), const Offset(100, 0));
      await tester.pumpAndSettle();
      expect(got, isEmpty);
      await tester.drag(find.byKey(_top), const Offset(140, 0));
      await tester.pumpAndSettle();
      expect(got, [0]);
    });

    testWidgets('a fast flick counts even from a short drag', (tester) async {
      final got = <int>[];
      await tester.pumpWidget(_app(onSwiped: (i, _) => got.add(i)));
      await tester.fling(find.byKey(_top), const Offset(60, 0), 1800);
      await tester.pumpAndSettle();
      expect(got, [0]);
    });

    testWidgets('a slow short drag is not a flick', (tester) async {
      final got = <int>[];
      await tester.pumpWidget(_app(onSwiped: (i, _) => got.add(i)));
      await tester.fling(find.byKey(_top), const Offset(60, 0), 200);
      await tester.pumpAndSettle();
      expect(got, isEmpty);
    });

    testWidgets('a flick against the drag direction follows the flick', (
      tester,
    ) async {
      final got = <(int, SwipeDecision)>[];
      await tester.pumpWidget(_app(onSwiped: (i, d) => got.add((i, d))));
      await tester.fling(find.byKey(_top), const Offset(-60, 0), 1800);
      await tester.pumpAndSettle();
      expect(got, [(0, SwipeDecision.skip)]);
    });

    testWidgets('the release velocity wins over where the card ended up', (
      tester,
    ) async {
      final got = <(int, SwipeDecision)>[];
      await tester.pumpWidget(_app(onSwiped: (i, d) => got.add((i, d))));
      final g = await tester.startGesture(tester.getCenter(find.byKey(_top)));
      // The test gesture stamps events at time zero unless told otherwise.
      await g.moveBy(const Offset(150, 0), timeStamp: Duration.zero);
      await g.moveBy(
        const Offset(-60, 0),
        timeStamp: const Duration(milliseconds: 30),
      );
      await g.moveBy(
        const Offset(-60, 0),
        timeStamp: const Duration(milliseconds: 40),
      );
      await g.up();
      await tester.pumpAndSettle();
      // the card was dragged right (dx 30) but flicked left at release
      expect(got, [(0, SwipeDecision.skip)]);
    });

    testWidgets('a touch cancelled before any drag does not spoil the next', (
      tester,
    ) async {
      final got = <int>[];
      await tester.pumpWidget(_app(onSwiped: (i, _) => got.add(i)));
      final g = await tester.startGesture(tester.getCenter(find.byKey(_top)));
      await g.cancel();
      await tester.pump();
      await tester.drag(find.byKey(_top), const Offset(200, 0));
      await tester.pumpAndSettle();
      expect(got, [0]);
    });

    testWidgets('a cancelled touch after a long drag snaps back, even past the '
        'threshold, and the next drag works', (tester) async {
      final got = <int>[];
      await tester.pumpWidget(_app(onSwiped: (i, _) => got.add(i)));
      final g = await tester.startGesture(tester.getCenter(find.byKey(_top)));
      await g.moveBy(const Offset(250, 0));
      await tester.pump();
      await g.cancel();
      await tester.pumpAndSettle();
      expect(got, isEmpty);
      await tester.drag(find.byKey(_top), const Offset(200, 0));
      await tester.pumpAndSettle();
      expect(got, [0]);
    });

    testWidgets('picking up a returning card continues from where it is', (
      tester,
    ) async {
      await tester.pumpWidget(_app());
      final start = tester.getCenter(_card(0)).dx;
      await tester.drag(find.byKey(_top), const Offset(80, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final partway = tester.getCenter(_card(0)).dx - start;
      expect(partway, inInclusiveRange(1, 79));
      final g = await tester.startGesture(tester.getCenter(find.byKey(_top)));
      await g.moveBy(const Offset(30, 0));
      await g.moveBy(const Offset(10, 0));
      await tester.pump();
      final held = tester.getCenter(_card(0)).dx - start;
      expect(held, lessThan(partway + 45), reason: 'no jump to the old drag');
      await g.up();
      await tester.pumpAndSettle();
    });

    testWidgets('cards underneath do not take touches', (tester) async {
      var underTaps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 700,
              child: SwipeCardStack<int>(
                items: const [0, 1],
                pickLabel: 'Pick',
                skipLabel: 'Skip',
                showButtons: false,
                onSwiped: (_, _) {},
                cardBuilder: (c, i) => i == 0
                    ? const Center(child: Text('top'))
                    : GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => underTaps++,
                        child: const SizedBox.expand(),
                      ),
              ),
            ),
          ),
        ),
      );
      await tester.tapAt(const Offset(60, 60));
      await tester.pump();
      expect(underTaps, 0);
    });

    testWidgets('vertical drags do nothing', (tester) async {
      final got = <int>[];
      await tester.pumpWidget(_app(onSwiped: (i, _) => got.add(i)));
      await tester.drag(find.byKey(_top), const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(got, isEmpty);
    });

    testWidgets('cancelling mid-drag leaves the card where it started', (
      tester,
    ) async {
      final got = <int>[];
      await tester.pumpWidget(_app(onSwiped: (i, _) => got.add(i)));
      final start = tester.getCenter(_card(0));
      final g = await tester.startGesture(tester.getCenter(find.byKey(_top)));
      await g.moveBy(const Offset(150, 0));
      await tester.pump();
      expect(tester.getCenter(_card(0)).dx, greaterThan(start.dx + 50));
      await g.cancel();
      await tester.pumpAndSettle();
      expect(got, isEmpty);
      expect(tester.getCenter(_card(0)), start);
    });

    testWidgets('grabbing a returning card picks it up where it is', (
      tester,
    ) async {
      final got = <int>[];
      await tester.pumpWidget(_app(onSwiped: (i, _) => got.add(i)));
      await tester.drag(find.byKey(_top), const Offset(80, 0));
      await tester.pump(const Duration(milliseconds: 60));
      final g = await tester.startGesture(tester.getCenter(find.byKey(_top)));
      await g.moveBy(const Offset(200, 0));
      await g.up();
      await tester.pumpAndSettle();
      expect(got, [0]);
    });

    testWidgets('swipes through every card in order', (tester) async {
      final got = <int>[];
      await tester.pumpWidget(
        _app(
          items: const [0, 1, 2],
          onSwiped: (i, _) => got.add(i),
          emptyBuilder: (_) => const Text('All done'),
        ),
      );
      for (var i = 0; i < 3; i++) {
        await tester.drag(find.byKey(_top), const Offset(200, 0));
        await tester.pumpAndSettle();
      }
      expect(got, [0, 1, 2]);
      expect(find.text('All done'), findsOneWidget);
      expect(find.byKey(_top), findsNothing);
    });
  });

  group('buttons', () {
    testWidgets('pick and skip decide the top card', (tester) async {
      final got = <(int, SwipeDecision)>[];
      await tester.pumpWidget(_app(onSwiped: (i, d) => got.add((i, d))));
      await tester.tap(find.byKey(_pickBtn));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_skipBtn));
      await tester.pumpAndSettle();
      expect(got, [(0, SwipeDecision.pick), (1, SwipeDecision.skip)]);
    });

    testWidgets('buttons are off when showButtons is false', (tester) async {
      await tester.pumpWidget(_app(showButtons: false));
      expect(find.byKey(_pickBtn), findsNothing);
      expect(find.byKey(_skipBtn), findsNothing);
    });

    testWidgets('but a screen reader always gets them', (tester) async {
      await tester.pumpWidget(_app(showButtons: false, accessible: true));
      expect(find.byKey(_pickBtn), findsOneWidget);
      expect(find.byKey(_skipBtn), findsOneWidget);
    });

    testWidgets('buttons do nothing once the cards are gone', (tester) async {
      final got = <int>[];
      await tester.pumpWidget(
        _app(items: const [0], onSwiped: (i, _) => got.add(i)),
      );
      await tester.tap(find.byKey(_pickBtn));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_pickBtn), warnIfMissed: false);
      await tester.tap(find.byKey(_skipBtn), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(got, [0]);
    });

    testWidgets('buttons look disabled while flying and when empty', (
      tester,
    ) async {
      final c = SwipeCardController();
      await tester.pumpWidget(_app(controller: c, items: const [0, 1]));
      bool enabled(Key k) =>
          tester.widget<CommonButton>(find.byKey(k)).onTap != null;
      expect([enabled(_pickBtn), enabled(_skipBtn)], [true, true]);
      c.swipePick();
      await tester.pump(const Duration(milliseconds: 50));
      expect([enabled(_pickBtn), enabled(_skipBtn)], [false, false]);
      await tester.pumpAndSettle();
      expect([enabled(_pickBtn), enabled(_skipBtn)], [true, true]);
      c.swipePick();
      await tester.pumpAndSettle();
      expect([enabled(_pickBtn), enabled(_skipBtn)], [false, false]);
    });

    testWidgets('buttons are at least 44 logical pixels tall', (tester) async {
      await tester.pumpWidget(_app(allowUndo: true));
      for (final k in [_pickBtn, _skipBtn, _undoBtn]) {
        final size = tester.getSize(find.byKey(k));
        expect(size.height, greaterThanOrEqualTo(44), reason: '$k');
        expect(size.width, greaterThanOrEqualTo(44), reason: '$k');
      }
    });
  });

  group('controller and undo', () {
    testWidgets('unattached and detached controllers return false', (
      tester,
    ) async {
      final c = SwipeCardController();
      expect(
        [c.swipePick(), c.swipeSkip(), c.undoLast(), c.canUndo],
        [false, false, false, false],
      );
      await tester.pumpWidget(_app(controller: c));
      expect(c.swipePick(), isTrue);
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      expect(
        [c.swipePick(), c.swipeSkip(), c.undoLast()],
        [false, false, false],
      );
    });

    testWidgets('swipePick and swipeSkip decide like a drag', (tester) async {
      final got = <(int, SwipeDecision)>[];
      final c = SwipeCardController();
      await tester.pumpWidget(
        _app(controller: c, onSwiped: (i, d) => got.add((i, d))),
      );
      expect(c.swipePick(), isTrue);
      await tester.pumpAndSettle();
      expect(c.swipeSkip(), isTrue);
      await tester.pumpAndSettle();
      expect(got, [(0, SwipeDecision.pick), (1, SwipeDecision.skip)]);
    });

    testWidgets('a second swipe while one is flying away is ignored', (
      tester,
    ) async {
      final got = <int>[];
      final c = SwipeCardController();
      await tester.pumpWidget(
        _app(controller: c, onSwiped: (i, _) => got.add(i)),
      );
      expect(c.swipePick(), isTrue);
      await tester.pump(const Duration(milliseconds: 50));
      expect(c.swipePick(), isFalse);
      expect(c.swipeSkip(), isFalse);
      await tester.drag(find.byKey(_top), const Offset(200, 0));
      await tester.pump(const Duration(milliseconds: 50));
      expect(got.length, 1, reason: 'a drag during the flight is ignored');
      await tester.pumpAndSettle();
      await tester.drag(find.byKey(_top), const Offset(200, 0));
      await tester.pumpAndSettle();
      expect(got.first, 0);
      expect(got.length, 2, reason: 'the drag after the flight is a new swipe');
      expect(got.last, 1);
    });

    testWidgets('swiping with no cards left returns false', (tester) async {
      final c = SwipeCardController();
      await tester.pumpWidget(_app(controller: c, items: const []));
      expect(c.swipePick(), isFalse);
    });

    testWidgets('undo takes the last swipe back once', (tester) async {
      final undone = <int>[];
      final c = SwipeCardController();
      await tester.pumpWidget(
        _app(controller: c, allowUndo: true, onUndone: undone.add),
      );
      expect(c.canUndo, isFalse);
      c.swipePick();
      await tester.pumpAndSettle();
      c.swipeSkip();
      await tester.pumpAndSettle();
      expect(c.canUndo, isTrue);
      expect(c.undoLast(), isTrue);
      await tester.pump();
      expect(undone, [1]);
      expect(_card(1), findsOneWidget);
      expect(find.byKey(_top), findsOneWidget);
      expect(c.canUndo, isFalse);
      expect(c.undoLast(), isFalse);
      expect(undone, [1]);
    });

    testWidgets('undo is refused while the card is still flying away', (
      tester,
    ) async {
      final c = SwipeCardController();
      await tester.pumpWidget(_app(controller: c, allowUndo: true));
      c.swipePick();
      await tester.pump(const Duration(milliseconds: 50));
      expect(c.canUndo, isFalse);
      expect(c.undoLast(), isFalse);
      await tester.pumpAndSettle();
      expect(c.undoLast(), isTrue);
    });

    testWidgets('without allowUndoLast there is no undo', (tester) async {
      final c = SwipeCardController();
      await tester.pumpWidget(_app(controller: c));
      c.swipePick();
      await tester.pumpAndSettle();
      expect(c.canUndo, isFalse);
      expect(c.undoLast(), isFalse);
      expect(find.byKey(_undoBtn), findsNothing);
    });

    testWidgets('the undo button works and disables itself', (tester) async {
      final undone = <int>[];
      await tester.pumpWidget(_app(allowUndo: true, onUndone: undone.add));
      await tester.tap(find.byKey(_pickBtn));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_undoBtn));
      await tester.pumpAndSettle();
      expect(undone, [0]);
      await tester.tap(find.byKey(_undoBtn), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(undone, [0]);
    });

    testWidgets('switching controller moves the attachment', (tester) async {
      final a = SwipeCardController();
      final b = SwipeCardController();
      await tester.pumpWidget(_app(controller: a));
      await tester.pumpWidget(_app(controller: b));
      expect(a.swipePick(), isFalse);
      expect(b.swipePick(), isTrue);
      await tester.pumpAndSettle();
    });
  });

  group('changing items', () {
    testWidgets('cards added at the end show up after the last one', (
      tester,
    ) async {
      final got = <int>[];
      await tester.pumpWidget(
        _app(items: const [0], onSwiped: (i, _) => got.add(i)),
      );
      await tester.drag(find.byKey(_top), const Offset(200, 0));
      await tester.pumpAndSettle();
      expect(find.byKey(_top), findsNothing);
      await tester.pumpWidget(
        _app(items: const [0, 1, 2], onSwiped: (i, _) => got.add(i)),
      );
      expect(_card(1), findsOneWidget);
      await tester.drag(find.byKey(_top), const Offset(200, 0));
      await tester.pumpAndSettle();
      expect(got, [0, 1]);
    });

    testWidgets('a rebuild during the last fly-away does not cut it short', (
      tester,
    ) async {
      final c = SwipeCardController();
      await tester.pumpWidget(_app(controller: c, items: const [0]));
      c.swipePick();
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pumpWidget(_app(controller: c, items: const [0]));
      expect(_card(0), findsOneWidget, reason: 'still flying');
      await tester.pumpAndSettle();
      expect(_card(0), findsNothing);
    });

    testWidgets('after shrinking, a longer list continues from the new end', (
      tester,
    ) async {
      final c = SwipeCardController();
      await tester.pumpWidget(_app(controller: c));
      c.swipePick();
      await tester.pumpAndSettle();
      c.swipePick();
      await tester.pumpAndSettle();
      await tester.pumpWidget(_app(controller: c, items: const [0]));
      expect(find.byKey(_top), findsNothing);
      await tester.pumpWidget(_app(controller: c, items: const [0, 1, 2, 3]));
      expect(_card(1), findsOneWidget);
      expect(_card(0), findsNothing);
    });

    testWidgets('a list shorter than the swiped count shows no card', (
      tester,
    ) async {
      final c = SwipeCardController();
      await tester.pumpWidget(_app(controller: c, allowUndo: true));
      c.swipePick();
      await tester.pumpAndSettle();
      c.swipePick();
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        _app(controller: c, allowUndo: true, items: const [0]),
      );
      expect(find.byKey(_top), findsNothing);
      expect(c.undoLast(), isFalse);
      expect(tester.takeException(), isNull);
    });
  });

  group('reduced motion', () {
    testWidgets('a swipe applies at once, with no flight', (tester) async {
      final got = <int>[];
      await tester.pumpWidget(
        _app(reduced: true, onSwiped: (i, _) => got.add(i)),
      );
      await tester.drag(find.byKey(_top), const Offset(200, 0));
      await tester.pump();
      expect(got, [0]);
      expect(_card(0), findsNothing, reason: 'gone, not flying');
      expect(tester.hasRunningAnimations, isFalse);
      expect(_card(1), findsOneWidget);
    });

    testWidgets('a short drag snaps back at once and the card is level', (
      tester,
    ) async {
      await tester.pumpWidget(_app(reduced: true));
      final start = tester.getCenter(_card(0));
      final g = await tester.startGesture(tester.getCenter(find.byKey(_top)));
      await g.moveBy(const Offset(80, 0));
      await tester.pump();
      // no tilt while dragging
      final box = tester.renderObject<RenderBox>(_card(0));
      final m = box.getTransformTo(null);
      expect(m.entry(0, 1).abs(), lessThan(1e-9));
      await g.up();
      await tester.pump();
      expect(tester.getCenter(_card(0)), start);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('buttons and controller also skip the flight', (tester) async {
      final c = SwipeCardController();
      await tester.pumpWidget(_app(reduced: true, controller: c));
      c.swipeSkip();
      await tester.pump();
      expect(_card(0), findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('normal motion tilts the card while dragging', (tester) async {
      await tester.pumpWidget(_app());
      final g = await tester.startGesture(tester.getCenter(find.byKey(_top)));
      await g.moveBy(const Offset(150, 0));
      await tester.pump();
      final m = tester.renderObject<RenderBox>(_card(0)).getTransformTo(null);
      expect(m.entry(0, 1).abs(), greaterThan(0.01));
      await g.up();
      await tester.pumpAndSettle();
    });
  });

  group('accessibility', () {
    testWidgets('the top card offers both decisions as actions', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final got = <(int, SwipeDecision)>[];
      await tester.pumpWidget(_app(onSwiped: (i, d) => got.add((i, d))));
      final node = tester.getSemantics(
        find.byKey(const ValueKey('swipe-card-semantics')),
      );
      final ids = node.getSemanticsData().customSemanticsActionIds!;
      final labels = {
        for (final id in ids) CustomSemanticsAction.getAction(id)!.label: id,
      };
      expect(labels.keys.toSet(), {'Pick', 'Skip'});
      tester.binding.performSemanticsAction(
        SemanticsActionEvent(
          type: SemanticsAction.customAction,
          nodeId: node.id,
          viewId: tester.view.viewId,
          arguments: labels['Skip'],
        ),
      );
      await tester.pumpAndSettle();
      expect(got, [(0, SwipeDecision.skip)]);
      final next = tester.getSemantics(
        find.byKey(const ValueKey('swipe-card-semantics')),
      );
      tester.binding.performSemanticsAction(
        SemanticsActionEvent(
          type: SemanticsAction.customAction,
          nodeId: next.id,
          viewId: tester.view.viewId,
          arguments: labels['Pick'],
        ),
      );
      await tester.pumpAndSettle();
      expect(got, [(0, SwipeDecision.skip), (1, SwipeDecision.pick)]);
      handle.dispose();
    });

    testWidgets('cards underneath are not in the semantics tree', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app());
      expect(find.bySemanticsLabel('Card 1'), findsNothing);
      expect(find.bySemanticsLabel('Card 0'), findsOneWidget);
      handle.dispose();
    });
  });

  group('lifecycle', () {
    testWidgets('leaving the screen mid-flight leaves no running ticker', (
      tester,
    ) async {
      final c = SwipeCardController();
      await tester.pumpWidget(_app(controller: c));
      c.swipePick();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('leaving the screen mid-drag is fine', (tester) async {
      await tester.pumpWidget(_app());
      final g = await tester.startGesture(tester.getCenter(find.byKey(_top)));
      await g.moveBy(const Offset(100, 0));
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      await g.up();
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('layout', () {
    for (final scale in [1.0, 2.0]) {
      testWidgets('viewport sweep at $scale text', (tester) async {
        await runViewportSweep(
          tester,
          () => SwipeCardStack<int>(
            items: const [0, 1, 2],
            pickLabel: 'Pick',
            skipLabel: 'Skip',
            allowUndoLast: true,
            undoLabel: 'Undo',
            onSwiped: (_, _) {},
            cardBuilder: (c, i) => Card(
              child: Center(child: Text('A fairly long card title number $i')),
            ),
          ),
          targetFinder: find.byType(SwipeCardStack<int>),
          textScale: scale,
        );
      });
    }
  });
}
