import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/presentation/widgets/common/dialogue_box.dart';

import '../../support/viewport_sweep.dart';

Widget _wrap(
  Widget child, {
  TextDirection dir = TextDirection.ltr,
  bool reduceMotion = false,
  double textScale = 1,
}) => MaterialApp(
  builder: (context, c) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      disableAnimations: reduceMotion,
      textScaler: TextScaler.linear(textScale),
    ),
    child: Directionality(textDirection: dir, child: c!),
  ),
  home: Scaffold(
    body: Padding(padding: const EdgeInsets.all(16), child: child),
  ),
);

String _shown(WidgetTester t) =>
    t.widget<Text>(find.byKey(const ValueKey('dialogueText'))).data!;

void main() {
  group('constructor validation', () {
    test('blank text, bad speed, bad choices throw ArgumentError', () {
      void next() {}
      expect(() => DialogueBox(text: '  ', onNext: next), throwsArgumentError);
      expect(
        () => DialogueBox(text: 'Hi', onNext: next, charactersPerSecond: -1),
        throwsArgumentError,
      );
      expect(
        () => DialogueBox(
          text: 'Hi',
          onNext: next,
          choices: const ['a', 'b', 'c', 'd', 'e'],
          onChoice: (_) {},
        ),
        throwsArgumentError,
      );
      expect(
        () => DialogueBox(
          text: 'Hi',
          onNext: next,
          choices: const ['a', ' '],
          onChoice: (_) {},
        ),
        throwsArgumentError,
      );
      expect(
        () => DialogueBox(
          text: 'Hi',
          onNext: next,
          choices: const ['a', 'a'],
          onChoice: (_) {},
        ),
        throwsArgumentError,
      );
      expect(
        () => DialogueBox(text: 'Hi', onNext: next, choices: const ['a']),
        throwsArgumentError,
      );
    });

    test('0 to 4 choices and speed 0 are accepted', () {
      void next() {}
      for (var n = 0; n <= 4; n++) {
        expect(
          () => DialogueBox(
            text: 'Hi',
            onNext: next,
            choices: [for (var i = 0; i < n; i++) 'c$i'],
            onChoice: n == 0 ? null : (_) {},
            charactersPerSecond: 0,
          ),
          returnsNormally,
        );
      }
    });
  });

  group('typing', () {
    testWidgets('text appears gradually at charactersPerSecond', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          DialogueBox(
            text: 'abcdefghij',
            onNext: () {},
            charactersPerSecond: 10,
          ),
        ),
      );
      expect(_shown(tester), '');
      await tester.pump(const Duration(milliseconds: 500));
      expect(_shown(tester).length, inInclusiveRange(4, 5));
      await tester.pump(const Duration(milliseconds: 700));
      expect(_shown(tester), 'abcdefghij');
    });

    testWidgets('first tap shows the whole line, second tap calls onNext', (
      tester,
    ) async {
      var next = 0;
      await tester.pumpWidget(
        _wrap(
          DialogueBox(
            text: 'Hello there, traveller',
            onNext: () => next++,
            charactersPerSecond: 5,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.byKey(const ValueKey('dialogueText')));
      await tester.pump();
      expect(_shown(tester), 'Hello there, traveller');
      expect(next, 0);
      await tester.tap(find.byKey(const ValueKey('dialogueText')));
      await tester.pump();
      expect(next, 1);
    });

    testWidgets('speed 0 shows the whole line at once', (tester) async {
      await tester.pumpWidget(
        _wrap(
          DialogueBox(text: 'Instant', onNext: () {}, charactersPerSecond: 0),
        ),
      );
      expect(_shown(tester), 'Instant');
    });

    testWidgets('reduced motion shows the whole line at once', (tester) async {
      await tester.pumpWidget(
        _wrap(DialogueBox(text: 'Instant', onNext: () {}), reduceMotion: true),
      );
      expect(_shown(tester), 'Instant');
    });

    testWidgets('a new text restarts the reveal', (tester) async {
      Widget build(String t) =>
          _wrap(DialogueBox(text: t, onNext: () {}, charactersPerSecond: 10));
      await tester.pumpWidget(build('first line'));
      await tester.pump(const Duration(seconds: 2));
      expect(_shown(tester), 'first line');
      await tester.pumpWidget(build('second line'));
      expect(_shown(tester), '');
      await tester.pump(const Duration(seconds: 2));
      expect(_shown(tester), 'second line');
    });

    testWidgets('never cuts an emoji or combined letter in half', (
      tester,
    ) async {
      const text = 'a👨‍👩‍👧béc🇻🇳';
      await tester.pumpWidget(
        _wrap(DialogueBox(text: text, onNext: () {}, charactersPerSecond: 8)),
      );
      final allowed = {
        for (var i = 0; i <= text.characters.length; i++)
          text.characters.take(i).toString(),
      };
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(allowed, contains(_shown(tester)));
      }
      expect(_shown(tester), text);
    });

    testWidgets('disposing mid-typing leaves no pending timer', (tester) async {
      await tester.pumpWidget(
        _wrap(
          DialogueBox(
            text: 'a long line that is still typing',
            onNext: () {},
            charactersPerSecond: 3,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpWidget(const SizedBox());
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('choices', () {
    testWidgets('buttons appear only after the line is complete', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          DialogueBox(
            text: 'Choose wisely',
            onNext: () {},
            choices: const ['Yes', 'No'],
            onChoice: (_) {},
            charactersPerSecond: 5,
          ),
        ),
      );
      expect(find.byKey(const ValueKey('dialogueChoice0')), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      expect(find.byKey(const ValueKey('dialogueChoice0')), findsOneWidget);
      expect(find.byKey(const ValueKey('dialogueChoice1')), findsOneWidget);
      expect(find.byKey(const ValueKey('dialogueChoice2')), findsNothing);
    });

    testWidgets('onChoice gets the tapped index', (tester) async {
      final picked = <int>[];
      await tester.pumpWidget(
        _wrap(
          DialogueBox(
            text: 'Pick',
            onNext: () {},
            choices: const ['A', 'B', 'C'],
            onChoice: picked.add,
            charactersPerSecond: 0,
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('dialogueChoice2')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('dialogueChoice0')));
      await tester.pump();
      expect(picked, [2, 0]);
    });

    testWidgets('tapping the box after the line does not call onNext', (
      tester,
    ) async {
      var next = 0;
      await tester.pumpWidget(
        _wrap(
          DialogueBox(
            text: 'Pick one',
            onNext: () => next++,
            choices: const ['A', 'B'],
            onChoice: (_) {},
            charactersPerSecond: 0,
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('dialogueText')));
      await tester.pump();
      expect(next, 0);
    });

    testWidgets('tapping the box while typing shows the full line', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          DialogueBox(
            text: 'Pick one please',
            onNext: () {},
            choices: const ['A'],
            onChoice: (_) {},
            charactersPerSecond: 2,
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('dialogueText')));
      await tester.pump();
      expect(_shown(tester), 'Pick one please');
    });
  });

  group('semantics', () {
    testWidgets('speaker and the whole line are read once, not per letter', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _wrap(
          DialogueBox(
            speaker: 'Mia',
            text: 'Welcome home',
            onNext: () {},
            charactersPerSecond: 2,
          ),
        ),
      );
      expect(find.bySemanticsLabel('Mia: Welcome home'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.bySemanticsLabel('Mia: Welcome home'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('screen-reader tap action behaves like a tap', (tester) async {
      final handle = tester.ensureSemantics();
      var next = 0;
      await tester.pumpWidget(
        _wrap(
          DialogueBox(
            text: 'Hello',
            onNext: () => next++,
            charactersPerSecond: 0,
          ),
        ),
      );
      tester.semantics.tap(find.semantics.byLabel('Hello'));
      await tester.pump();
      expect(next, 1);
      handle.dispose();
    });

    testWidgets('choice buttons are reachable by label', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _wrap(
          DialogueBox(
            text: 'Pick',
            onNext: () {},
            choices: const ['Yes', 'No'],
            onChoice: (_) {},
            charactersPerSecond: 0,
          ),
        ),
      );
      expect(find.bySemanticsLabel('Yes'), findsWidgets);
      expect(find.bySemanticsLabel('No'), findsWidgets);
      final node = tester.getSemantics(find.bySemanticsLabel('Pick'));
      // ignore: deprecated_member_use
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      handle.dispose();
    });
  });

  group('layout', () {
    testWidgets('RTL aligns the box content to the right', (tester) async {
      await tester.pumpWidget(
        _wrap(
          DialogueBox(
            speaker: 'Mia',
            text: 'Hello',
            onNext: () {},
            charactersPerSecond: 0,
          ),
          dir: TextDirection.rtl,
        ),
      );
      expect(
        tester.getTopRight(find.text('Mia')).dx,
        greaterThan(tester.getTopLeft(find.text('Mia')).dx),
      );
      expect(
        tester.getCenter(find.text('Mia')).dx,
        greaterThan(tester.getSize(find.byType(Scaffold)).width / 2),
      );
    });

    testWidgets('a very long line scrolls inside the box at 2x text', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _wrap(
          DialogueBox(
            text: List.filled(60, 'overflowing words').join(' '),
            onNext: () {},
            choices: const ['One', 'Two', 'Three', 'Four'],
            onChoice: (_) {},
            charactersPerSecond: 0,
          ),
          textScale: 2,
        ),
      );
      expect(tester.takeException(), isNull);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('viewport sweep at $scale text', (tester) async {
        await runViewportSweep(
          tester,
          () => DialogueBox(
            speaker: 'Mia',
            text: 'The bridge is out, so we take the long way around.',
            onNext: () {},
            choices: const ['Follow her', 'Stay here'],
            onChoice: (_) {},
            charactersPerSecond: 0,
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
