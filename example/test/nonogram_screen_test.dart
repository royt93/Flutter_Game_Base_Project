import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';
import 'package:roy_casual_kit_example/screens/mini_game_hub_screen.dart';
import 'package:roy_casual_kit_example/screens/nonogram_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/leak_tracking.dart';

const _key = 'nonogram_save_v1';

// The first picture of the screen, written out again here on purpose.
const _heart = ['.#.#.', '#####', '#####', '.###.', '..#..'];
final _heartCells = [
  for (final row in _heart)
    for (var x = 0; x < 5; x++) row[x] == '#',
];

// The first seed from [from] on that makes a 5 x 5 puzzle, as the screen does.
(int, NonogramPuzzle) _generated(int from) {
  for (var s = from; ; s++) {
    final r = NonogramGenerator.generate(width: 5, height: 5, seed: s);
    if (r is SdkSuccess<NonogramPuzzle>) return (s, r.value);
  }
}

List<bool> _cellsOf(NonogramPuzzle p) => [
  for (var y = 0; y < 5; y++)
    for (var x = 0; x < 5; x++) p.picture[GridPoint(x, y)],
];

Future<void> _fill(WidgetTester tester, List<bool> cells) async {
  for (var i = 0; i < 25; i++) {
    if (cells[i]) await _tap(tester, 'nonoCell$i');
  }
}

Widget _wrap({Widget? home, bool rtl = false, double scale = 1}) =>
    GetMaterialApp(
      translations: AppTranslations(),
      locale: const Locale('en'),
      fallbackLocale: AppTranslations.fallback,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: Directionality(
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          child: child!,
        ),
      ),
      home: home ?? const NonogramScreen(),
    );

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(Key(key));
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pump(const Duration(milliseconds: 300));
}

Map<String, dynamic> _saved() =>
    jsonDecode(StorageService.to.getString(_key)!) as Map<String, dynamic>;

Future<void> _fillHeart(WidgetTester tester) async {
  for (var i = 0; i < 25; i++) {
    if (_heartCells[i]) await _tap(tester, 'nonoCell$i');
  }
}

void main() {
  enableLeakTracking(ignoredNotDisposed: getxRouteLeaks);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    Get.put(
      StorageService(await SharedPreferences.getInstance()),
      permanent: true,
    );
  });
  tearDown(Get.reset);

  testWidgets('the clues of the first picture are shown', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    // Rows: [1,1] [5] [5] [3] [1]; columns: [2] [4] [4] [4] [2]. Read back from
    // the kit so the test and the screen cannot drift apart silently.
    final clues =
        (NonogramClues.fromGrid(
                  Grid<bool>.generate(5, 5, (p) => _heartCells[p.y * 5 + p.x]),
                )
                as SdkSuccess<NonogramClues>)
            .value;
    expect(clues.rows, [
      [1, 1],
      [5],
      [5],
      [3],
      [1],
    ]);
    expect(clues.columns, [
      [2],
      [4],
      [4],
      [4],
      [2],
    ]);
    expect(find.text('5'), findsNWidgets(2)); // the two rows of five
    expect(find.text('4'), findsNWidgets(3)); // the three tall columns
    expect(find.byKey(const Key('nonoSolved')), findsNothing);
    expect(find.byKey(const Key('nonoWrong')), findsNothing);
  });

  testWidgets('a tap fills a cell, a second tap clears it', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'nonoCell6');
    expect((_saved()['cells'] as List)[6], 1);
    expect(_saved()['picture'], 0);
    await _tap(tester, 'nonoCell6');
    expect((_saved()['cells'] as List)[6], 0);
  });

  testWidgets('mark mode puts a cross, and a mode switch overwrites', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'nonoCell3');
    await _tap(tester, 'nonoMode');
    expect(
      tester.widget<CommonButton>(find.byKey(const Key('nonoMode'))).label,
      'Mode: mark blank',
    );
    await _tap(tester, 'nonoCell3'); // was filled, now marked
    expect((_saved()['cells'] as List)[3], 2);
    expect(find.text('×'), findsOneWidget);
    await _tap(tester, 'nonoCell3'); // marked again clears
    expect((_saved()['cells'] as List)[3], 0);
    await _tap(tester, 'nonoMode');
    await _tap(tester, 'nonoCell3');
    expect((_saved()['cells'] as List)[3], 1);
  });

  testWidgets('Check counts every line that does not match', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'nonoCheck');
    expect(find.text('Lines to fix: 10'), findsOneWidget);
    expect(find.byKey(const Key('nonoSolved')), findsNothing);
    // One stray cell in the top-left: it breaks row 0 and column 0 and the
    // other eight lines are still wrong, so nothing improves.
    await _tap(tester, 'nonoCell0');
    expect(find.byKey(const Key('nonoWrong')), findsNothing); // edit hides it
    await _tap(tester, 'nonoCheck');
    expect(find.text('Lines to fix: 10'), findsOneWidget);
  });

  testWidgets('the right picture is accepted, marks are not filled cells', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _fillHeart(tester);
    // Add an extra mark on a blank cell: marks never count as filled.
    await _tap(tester, 'nonoMode');
    await _tap(tester, 'nonoCell0');
    await _tap(tester, 'nonoCheck');
    expect(find.byKey(const Key('nonoSolved')), findsOneWidget);
    expect(find.byKey(const Key('nonoWrong')), findsNothing);
    // Marking filled cells instead of filling them does not solve it.
    await _tap(tester, 'nonoCell1'); // heart cell 1 is filled: now only marked
    await _tap(tester, 'nonoCheck');
    expect(find.byKey(const Key('nonoSolved')), findsNothing);
    expect(find.text('Lines to fix: 2'), findsOneWidget);
  });

  testWidgets('next picture cycles, clears the board and saves', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'nonoCell0');
    await _tap(tester, 'nonoCheck');
    await _tap(tester, 'nonoNext');
    expect(_saved()['picture'], 1);
    expect(_saved()['cells'], List.filled(25, 0));
    expect(find.byKey(const Key('nonoWrong')), findsNothing);
    await _tap(tester, 'nonoNext');
    expect(_saved()['picture'], 2);
    await _tap(tester, 'nonoNext');
    expect(_saved()['picture'], 0);
  });

  testWidgets('the second picture is solved by its own clues', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'nonoNext');
    // A plus sign: row 2 and column 2 filled.
    for (final i in [2, 7, 10, 11, 12, 13, 14, 17, 22]) {
      await _tap(tester, 'nonoCell$i');
    }
    await _tap(tester, 'nonoCheck');
    expect(find.byKey(const Key('nonoSolved')), findsOneWidget);
  });

  testWidgets('a game in progress comes back after a restart', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'nonoNext');
    await _tap(tester, 'nonoCell12');
    await _tap(tester, 'nonoMode');
    await _tap(tester, 'nonoCell0');
    final saved = StorageService.to.getString(_key);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'nonoNext'); // to prove picture 1 was restored
    expect(_saved()['picture'], 2);
    expect(saved, isNotNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await StorageService.to.setString(_key, saved!);
    await tester.pumpWidget(_wrap());
    await tester.pump();
    expect(find.text('×'), findsOneWidget);
  });

  testWidgets('bad saves fall back to an empty first picture', (tester) async {
    for (final bad in <Object?>[
      {'picture': 3, 'cells': List.filled(25, 0)},
      {'picture': -1, 'cells': List.filled(25, 0)},
      {'picture': 'x', 'cells': List.filled(25, 0)},
      {'picture': 1, 'cells': List.filled(24, 0)},
      {'picture': 1, 'cells': List.filled(26, 0)},
      {'picture': 1, 'cells': List.filled(25, 3)},
      {'picture': 1, 'cells': List.filled(25, -1)},
      {'picture': 1, 'cells': List.filled(25, 'a')},
      {'picture': 1, 'cells': null},
      {'picture': null, 'cells': List.filled(25, 0)},
    ]) {
      await StorageService.to.setString(
        _key,
        jsonEncode({...(bad as Map), 'schemaVersion': 1}),
      );
      await tester.pumpWidget(_wrap());
      await tester.pump();
      // Only the heart (picture 0) has any 4 in its clues, three of them.
      expect(find.text('4'), findsNWidgets(3), reason: '$bad');
      expect(find.text('×'), findsNothing, reason: '$bad');
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }
  });

  testWidgets('a random puzzle is solved by its own picture', (tester) async {
    final (seed, puzzle) = _generated(7);
    await tester.pumpWidget(_wrap(home: const NonogramScreen(seed: 7)));
    await tester.pump();
    await _tap(tester, 'nonoRandom');
    expect(_saved()['seed'], seed);
    expect(_saved()['cells'], List.filled(25, 0));
    await _tap(tester, 'nonoCheck'); // nothing filled: lines are wrong
    expect(find.byKey(const Key('nonoWrong')), findsOneWidget);
    await _fill(tester, _cellsOf(puzzle));
    await _tap(tester, 'nonoCheck');
    expect(find.byKey(const Key('nonoSolved')), findsOneWidget);
    expect(find.byKey(const Key('nonoWrong')), findsNothing);
  });

  testWidgets('a random puzzle shows its own clues, not the fixed ones', (
    tester,
  ) async {
    final (_, puzzle) = _generated(7);
    await tester.pumpWidget(_wrap(home: const NonogramScreen(seed: 7)));
    await tester.pump();
    await _tap(tester, 'nonoRandom');
    final shown = [
      for (final t in tester.widgetList<Text>(
        find.descendant(
          of: find.byKey(const Key('nonoBoard')),
          matching: find.byType(Text),
        ),
      ))
        if (int.tryParse(t.data ?? '') != null) t.data!,
    ]..sort();
    final expected = [
      for (final line in [...puzzle.clues.rows, ...puzzle.clues.columns])
        for (final run in line) '$run',
    ]..sort();
    expect(shown, expected);
  });

  testWidgets('a new random puzzle clears the board and the message', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(home: const NonogramScreen(seed: 7)));
    await tester.pump();
    await _tap(tester, 'nonoCell0');
    await _tap(tester, 'nonoCheck');
    expect(find.byKey(const Key('nonoWrong')), findsOneWidget);
    await _tap(tester, 'nonoRandom');
    expect(find.byKey(const Key('nonoWrong')), findsNothing);
    expect(_saved()['cells'], List.filled(25, 0));
  });

  testWidgets('a random puzzle in progress comes back after a restart', (
    tester,
  ) async {
    final (seed, puzzle) = _generated(7);
    final cells = _cellsOf(puzzle);
    await tester.pumpWidget(_wrap(home: const NonogramScreen(seed: 7)));
    await tester.pump();
    await _tap(tester, 'nonoRandom');
    await _fill(tester, cells);
    final saved = StorageService.to.getString(_key);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await tester.pumpWidget(_wrap()); // no seed: must come from the save
    await tester.pump();
    expect(StorageService.to.getString(_key), saved);
    expect(_saved()['seed'], seed);
    await _tap(tester, 'nonoCheck');
    expect(find.byKey(const Key('nonoSolved')), findsOneWidget);
  });

  testWidgets('Next picture leaves the random puzzle for a fixed one', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(home: const NonogramScreen(seed: 7)));
    await tester.pump();
    await _tap(tester, 'nonoRandom');
    await _tap(tester, 'nonoNext');
    expect(_saved()['seed'], isNull);
    expect(_saved()['picture'], 1);
    // Picture 1 (the plus sign) has the clues [1] [1] [5] [1] [1] both ways.
    expect(find.text('5'), findsNWidgets(2));
    expect(find.text('4'), findsNothing);
  });

  testWidgets('a bad seed in a save is ignored, the fixed picture stays', (
    tester,
  ) async {
    for (final seed in <Object?>['x', 1.5, null, true]) {
      await StorageService.to.setString(
        _key,
        jsonEncode({
          'picture': 0,
          'seed': seed,
          'cells': [1, ...List.filled(24, 0)],
          'schemaVersion': 1,
        }),
      );
      await tester.pumpWidget(_wrap());
      await tester.pump();
      expect(find.text('4'), findsNWidgets(3), reason: '$seed'); // the heart
      await _tap(tester, 'nonoCell1');
      expect((_saved()['cells'] as List)[0], 1, reason: 'kept: $seed');
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }
  });

  testWidgets('cells are labelled for a screen reader and can be tapped', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_wrap());
    await tester.pump();
    expect(find.bySemanticsLabel('Row 1, column 1: Empty'), findsOneWidget);
    tester.semantics.performAction(
      find.semantics.byLabel('Row 1, column 1: Empty'),
      SemanticsAction.tap,
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.bySemanticsLabel('Row 1, column 1: Filled'), findsOneWidget);
    await _tap(tester, 'nonoMode');
    await _tap(tester, 'nonoCell1');
    expect(
      find.bySemanticsLabel('Row 1, column 2: Marked blank'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('the board stays put when a message appears', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_wrap());
    await tester.pump();
    double top() =>
        tester.getTopLeft(find.byKey(const Key('nonoBoard'))).dy +
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .pixels;
    final before = top();
    await _tap(tester, 'nonoCheck');
    expect(find.byKey(const Key('nonoWrong')), findsOneWidget);
    expect(top(), before);
    await _fillHeart(tester);
    await _tap(tester, 'nonoCheck');
    expect(find.byKey(const Key('nonoSolved')), findsOneWidget);
    expect(top(), before);
  });

  testWidgets('every common screen shape lays out without overflow', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    for (final (size, rtl, scale) in const [
      (Size(320, 568), false, 1.0),
      (Size(360, 800), false, 1.0),
      (Size(360, 800), true, 2.0),
      (Size(820, 1180), false, 1.0),
      (Size(568, 320), false, 1.0),
      (Size(200, 700), false, 1.0),
      (Size(150, 700), false, 1.0),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(_wrap(rtl: rtl, scale: scale));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull, reason: '$size rtl $rtl x$scale');
      final cell = tester.getRect(find.byKey(const Key('nonoCell0')));
      expect(cell.width, greaterThanOrEqualTo(22), reason: '$size');
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }
  });

  testWidgets('clue numbers stay inside their slot at the largest text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final picture in [0, 1, 2]) {
      await tester.pumpWidget(_wrap(scale: 2));
      await tester.pump();
      for (var i = 0; i < picture; i++) {
        await _tap(tester, 'nonoNext');
      }
      final slots = find.descendant(
        of: find.byKey(const Key('nonoBoard')),
        matching: find.byType(FittedBox),
      );
      expect(slots, findsNWidgets(10));
      for (final slot in slots.evaluate()) {
        final box = tester.getRect(find.byWidget(slot.widget));
        for (final t
            in find
                .descendant(
                  of: find.byWidget(slot.widget),
                  matching: find.byType(Text),
                )
                .evaluate()) {
          final r = tester.getRect(find.byWidget(t.widget));
          expect(r.left, greaterThanOrEqualTo(box.left - 0.5));
          expect(r.right, lessThanOrEqualTo(box.right + 0.5));
          expect(r.top, greaterThanOrEqualTo(box.top - 0.5));
          expect(r.bottom, lessThanOrEqualTo(box.bottom + 0.5));
        }
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }
  });

  testWidgets('the hub opens the nonogram', (tester) async {
    await tester.pumpWidget(_wrap(home: const MiniGameHubScreen()));
    await tester.pump();
    await _tap(tester, 'hubNonogram');
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(NonogramScreen), findsOneWidget);
  });
}
