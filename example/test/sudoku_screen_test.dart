// `SemanticsFlag`/`hasFlag` are deprecated, but `flagsCollection.isSelected`
// changed type between CI's pinned Flutter and newer SDKs, so `hasFlag` is the
// one API that compiles on both (same reason as widget_showcase_screen_test).
// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';
import 'package:roy_casual_kit_example/screens/mini_game_hub_screen.dart';
import 'package:roy_casual_kit_example/screens/sudoku_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/leak_tracking.dart';

const _key = 'sudoku_save_v1';

final SudokuPuzzle _puzzle =
    (SudokuGenerator.generate(seed: 1, givens: 40) as SdkSuccess<SudokuPuzzle>)
        .value;

List<int> _flat(Grid<int> g) => [
  for (var y = 0; y < 9; y++)
    for (var x = 0; x < 9; x++) g[GridPoint(x, y)],
];

final List<int> _given = _flat(_puzzle.puzzle);
final List<int> _answer = _flat(_puzzle.solution);
final int _firstEmpty = _given.indexOf(0);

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
      home: home ?? const SudokuScreen(seed: 1),
    );

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(Key(key));
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pump(const Duration(milliseconds: 300));
}

String _text(WidgetTester tester, int cell) => tester
    .widget<Text>(
      find.descendant(
        of: find.byKey(Key('sudokuCell$cell')),
        matching: find.byType(Text),
      ),
    )
    .data!;

Map<String, dynamic> _saved() =>
    jsonDecode(StorageService.to.getString(_key)!) as Map<String, dynamic>;

Future<void> _seedSave(Object? board, {Object? seed = 1}) =>
    StorageService.to.setString(
      _key,
      jsonEncode({'seed': seed, 'board': board, 'schemaVersion': 1}),
    );

// The digit a cell must NOT hold: one that repeats in its row.
int _clashDigit(int cell) {
  final row = cell ~/ 9;
  for (var x = 0; x < 9; x++) {
    final v = _given[row * 9 + x];
    if (v != 0 && v != _answer[cell]) return v;
  }
  throw StateError('no clash digit');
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

  testWidgets('a fresh game shows the given digits and no conflicts', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    expect(_given.where((v) => v != 0).length, 40);
    for (var i = 0; i < 81; i++) {
      expect(_text(tester, i), _given[i] == 0 ? '' : '${_given[i]}');
    }
    expect(find.text('Conflicts: 0'), findsOneWidget);
    expect(find.byKey(const Key('sudokuSolved')), findsNothing);
  });

  testWidgets('a digit goes into the chosen cell and is saved', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'sudokuCell$_firstEmpty');
    await _tap(tester, 'sudokuKey${_answer[_firstEmpty]}');
    expect(_text(tester, _firstEmpty), '${_answer[_firstEmpty]}');
    expect((_saved()['board'] as List)[_firstEmpty], _answer[_firstEmpty]);
    expect(_saved()['seed'], 1);
    await _tap(tester, 'sudokuErase');
    expect(_text(tester, _firstEmpty), '');
    expect((_saved()['board'] as List)[_firstEmpty], 0);
  });

  testWidgets('pressing the digit a cell already holds does not save again', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'sudokuCell$_firstEmpty');
    await _tap(tester, 'sudokuKey${_answer[_firstEmpty]}');
    await StorageService.to.setString(_key, 'SENTINEL');
    await _tap(tester, 'sudokuKey${_answer[_firstEmpty]}');
    expect(StorageService.to.getString(_key), 'SENTINEL');
    await _tap(tester, 'sudokuErase');
    expect(StorageService.to.getString(_key), isNot('SENTINEL'));
  });

  testWidgets('new game forgets which cell was chosen', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'sudokuCell$_firstEmpty');
    await _tap(tester, 'sudokuKey${_answer[_firstEmpty]}');
    await _tap(tester, 'sudokuNew'); // same seed, same puzzle, empty cell again
    await _tap(tester, 'sudokuKey${_answer[_firstEmpty]}');
    expect(_text(tester, _firstEmpty), '');
  });

  testWidgets('a digit with no cell chosen, or on a given cell, does nothing', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'sudokuKey5');
    expect(StorageService.to.getString(_key), isNull);
    final given = _given.indexWhere((v) => v != 0);
    await _tap(tester, 'sudokuCell$given');
    await _tap(tester, 'sudokuKey${_given[given] % 9 + 1}');
    expect(_text(tester, given), '${_given[given]}');
    expect(StorageService.to.getString(_key), isNull);
  });

  testWidgets('a repeated digit is counted as a conflict', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'sudokuCell$_firstEmpty');
    await _tap(tester, 'sudokuKey${_clashDigit(_firstEmpty)}');
    // The typed cell and at least the given cell it repeats.
    expect(find.text('Conflicts: 0'), findsNothing);
    expect(find.textContaining('Conflicts: '), findsOneWidget);
  });

  testWidgets('a conflicting cell shows it by colour, underline and label', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_wrap());
    await tester.pump();
    final digit = _clashDigit(_firstEmpty);
    await _tap(tester, 'sudokuCell$_firstEmpty');
    await _tap(tester, 'sudokuKey$digit');
    final text = tester.widget<Text>(
      find.descendant(
        of: find.byKey(Key('sudokuCell$_firstEmpty')),
        matching: find.byType(Text),
      ),
    );
    expect(text.style!.decoration, TextDecoration.underline);
    final material = tester.widget<Material>(
      find
          .ancestor(
            of: find.byKey(Key('sudokuCell$_firstEmpty')),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(material.color, NeonTheme.cyan); // still the chosen cell
    final y = _firstEmpty ~/ 9 + 1, x = _firstEmpty % 9 + 1;
    expect(
      find.bySemanticsLabel('Row $y, column $x: $digit, conflict'),
      findsOneWidget,
    );
    // Choose another cell: the conflicting one now shows the conflict colour.
    final other = _given.indexWhere((v) => v != 0);
    await _tap(tester, 'sudokuCell$other');
    final marked = tester.widget<Material>(
      find
          .ancestor(
            of: find.byKey(Key('sudokuCell$_firstEmpty')),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(marked.color, NeonTheme.orange);
    semantics.dispose();
  });

  testWidgets('the hint fills in a cell with its right digit', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'sudokuHint');
    final board = _saved()['board'] as List;
    final changed = [
      for (var i = 0; i < 81; i++)
        if (board[i] != _given[i]) i,
    ];
    expect(changed.length, 1);
    expect(board[changed.single], _answer[changed.single]);
    expect(find.byKey(const Key('sudokuNoHint')), findsNothing);
    // The cell it filled in is the chosen one, so the player sees where.
    final semantics = tester.ensureSemantics();
    final y = changed.single ~/ 9 + 1, x = changed.single % 9 + 1;
    expect(
      tester
          .getSemantics(
            find.bySemanticsLabel(
              'Row $y, column $x: ${_answer[changed.single]}',
            ),
          )
          .getSemanticsData()
          .hasFlag(SemanticsFlag.isSelected),
      isTrue,
    );
    semantics.dispose();
  });

  testWidgets('no hint is reported for a board with a conflict', (
    tester,
  ) async {
    final board = List.of(_given)..[_firstEmpty] = _clashDigit(_firstEmpty);
    await _seedSave(board);
    await tester.pumpWidget(_wrap());
    await tester.pump();
    final before = StorageService.to.getString(_key);
    await _tap(tester, 'sudokuHint');
    expect(find.byKey(const Key('sudokuNoHint')), findsOneWidget);
    expect(StorageService.to.getString(_key), before);
    // The next entry clears the message.
    await _tap(tester, 'sudokuCell$_firstEmpty');
    await _tap(tester, 'sudokuErase');
    expect(find.byKey(const Key('sudokuNoHint')), findsNothing);
  });

  testWidgets('finishing the last cell shows solved and locks the board', (
    tester,
  ) async {
    final board = List.of(_answer)..[_firstEmpty] = 0;
    await _seedSave(board);
    await tester.pumpWidget(_wrap());
    await tester.pump();
    expect(find.byKey(const Key('sudokuSolved')), findsNothing);
    await _tap(tester, 'sudokuCell$_firstEmpty');
    await _tap(tester, 'sudokuKey${_answer[_firstEmpty]}');
    expect(find.byKey(const Key('sudokuSolved')), findsOneWidget);
    final saved = StorageService.to.getString(_key);
    await _tap(tester, 'sudokuErase'); // locked once solved
    expect(StorageService.to.getString(_key), saved);
    await _tap(tester, 'sudokuHint');
    expect(StorageService.to.getString(_key), saved);
    expect(find.byKey(const Key('sudokuNoHint')), findsNothing);
  });

  testWidgets('a game in progress comes back after a restart', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'sudokuCell$_firstEmpty');
    await _tap(tester, 'sudokuKey${_answer[_firstEmpty]}');
    final saved = StorageService.to.getString(_key);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await tester.pumpWidget(_wrap());
    await tester.pump();
    expect(_text(tester, _firstEmpty), '${_answer[_firstEmpty]}');
    expect(StorageService.to.getString(_key), saved);
  });

  testWidgets('new game starts again and saves', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'sudokuCell$_firstEmpty');
    await _tap(tester, 'sudokuKey${_answer[_firstEmpty]}');
    await _tap(tester, 'sudokuNew');
    expect(_text(tester, _firstEmpty), '');
    expect(_saved()['board'], _given);
  });

  testWidgets('bad saves fall back to a fresh game', (tester) async {
    final wrongGiven = List.of(_given);
    final g = _given.indexWhere((v) => v != 0);
    wrongGiven[g] = _given[g] % 9 + 1;
    for (final bad in <(Object?, Object?)>[
      ('x', 1),
      (List.filled(80, 0), 1),
      (List.filled(81, 10), 1),
      (List.filled(81, -1), 1),
      (List.filled(81, 'a'), 1),
      (wrongGiven, 1),
      (List.of(_given)..[_firstEmpty] = -1, 1),
      (List.of(_given)..[_firstEmpty] = 10, 1),
      ([..._given, 0], 1),
      (_given.sublist(0, 80), 1),
      (null, 1),
      (_given, 'one'),
      (_given, null),
    ]) {
      await _seedSave(bad.$1, seed: bad.$2);
      await tester.pumpWidget(_wrap());
      await tester.pump();
      for (var i = 0; i < 81; i++) {
        expect(_text(tester, i), _given[i] == 0 ? '' : '${_given[i]}');
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }
  });

  testWidgets('cells are labelled for a screen reader and can be chosen', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_wrap());
    await tester.pump();
    final y = _firstEmpty ~/ 9 + 1, x = _firstEmpty % 9 + 1;
    final label = 'Row $y, column $x: Empty';
    expect(find.bySemanticsLabel(label), findsOneWidget);
    tester.semantics.performAction(
      find.semantics.byLabel(label),
      SemanticsAction.tap,
    );
    await tester.pump();
    expect(
      tester
          .getSemantics(find.bySemanticsLabel(label))
          .getSemanticsData()
          .hasFlag(SemanticsFlag.isSelected),
      isTrue,
    );
    await _tap(tester, 'sudokuKey${_answer[_firstEmpty]}');
    expect(
      find.bySemanticsLabel('Row $y, column $x: ${_answer[_firstEmpty]}'),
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
    // Where the board sits in the page, whatever the page is scrolled to.
    double top() =>
        tester.getTopLeft(find.byKey(const Key('sudokuBoard'))).dy +
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .pixels;
    final before = top();
    final board = List.of(_given)..[_firstEmpty] = _clashDigit(_firstEmpty);
    await _seedSave(board);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'sudokuHint');
    expect(find.byKey(const Key('sudokuNoHint')), findsOneWidget);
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
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(_wrap(rtl: rtl, scale: scale));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull, reason: '$size rtl $rtl x$scale');
      final board = tester.getRect(find.byKey(const Key('sudokuBoard')));
      expect((board.width - 6) / 9, greaterThanOrEqualTo(24), reason: '$size');
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }
  });

  testWidgets('the hub opens sudoku', (tester) async {
    await tester.pumpWidget(_wrap(home: const MiniGameHubScreen()));
    await tester.pump();
    await _tap(tester, 'hubSudoku');
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SudokuScreen), findsOneWidget);
  });
}
