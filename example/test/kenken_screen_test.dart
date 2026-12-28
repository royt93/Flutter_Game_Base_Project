// `SemanticsFlag`/`hasFlag` are deprecated, but `flagsCollection.isSelected`
// changed type between CI's pinned Flutter and newer SDKs, so `hasFlag` is the
// one API that compiles on both (same reason as sudoku_screen_test).
// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';
import 'package:roy_casual_kit_example/screens/kenken_screen.dart';
import 'package:roy_casual_kit_example/screens/mini_game_hub_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/leak_tracking.dart';

const _key = 'kenken_save_v1';
const _n = 4;

// The screen uses the first seed from the given one that makes a puzzle.
(int, KenKenPuzzle) _generate(int from) {
  for (var s = from; ; s++) {
    final r = KenKenGenerator.generate(size: _n, seed: s);
    if (r is SdkSuccess<KenKenPuzzle>) return (s, r.value);
  }
}

final (int, KenKenPuzzle) _made = _generate(1);
final int _seed = _made.$1;
final KenKenPuzzle _puzzle = _made.$2;
final List<int> _answer = [
  for (var y = 0; y < _n; y++)
    for (var x = 0; x < _n; x++) _puzzle.solution[GridPoint(x, y)],
];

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
      home: home ?? const KenKenScreen(seed: 1),
    );

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(Key(key));
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _enter(WidgetTester tester, int cell, int value) async {
  await _tap(tester, 'kenkenCell$cell');
  await _tap(tester, value == 0 ? 'kenkenErase' : 'kenkenKey$value');
}

String _text(WidgetTester tester, int cell) => tester
    .widget<Text>(
      find
          .descendant(
            of: find.byKey(Key('kenkenCell$cell')),
            matching: find.byType(Text),
          )
          .last,
    )
    .data!;

Map<String, dynamic> _saved() =>
    jsonDecode(StorageService.to.getString(_key)!) as Map<String, dynamic>;

Future<void> _seedSave(Object? board, {Object? seed}) =>
    StorageService.to.setString(
      _key,
      jsonEncode({'seed': seed ?? _seed, 'board': board, 'schemaVersion': 1}),
    );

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

  testWidgets('a fresh game is empty with no message', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    for (var i = 0; i < _n * _n; i++) {
      expect(_text(tester, i), '');
    }
    expect(find.byKey(const Key('kenkenSolved')), findsNothing);
    expect(find.byKey(const Key('kenkenIssues')), findsNothing);
    expect(StorageService.to.getString(_key), isNull);
  });

  testWidgets('every cage shows its target once, with its sign', (
    tester,
  ) async {
    // Seed 2 has all five kinds of cage.
    final puzzle = _generate(2).$2;
    expect(
      {for (final c in puzzle.cages) c.operation},
      {...KenKenOperation.values},
    );
    await tester.pumpWidget(_wrap(home: const KenKenScreen(seed: 2)));
    await tester.pump();
    const sign = {
      KenKenOperation.given: '',
      KenKenOperation.add: '+',
      KenKenOperation.subtract: '−',
      KenKenOperation.multiply: '×',
      KenKenOperation.divide: '÷',
    };
    final labels = [
      for (final c in puzzle.cages) '${c.target}${sign[c.operation]}',
    ];
    final shown = [
      for (final t in tester.widgetList<Text>(
        find.descendant(
          of: find.byKey(const Key('kenkenBoard')),
          matching: find.byType(Text),
        ),
      ))
        if (t.data != '') t.data!,
    ];
    expect(shown..sort(), labels..sort());
  });

  testWidgets('a digit goes into the chosen cell and is saved', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _enter(tester, 5, 3);
    expect(_text(tester, 5), '3');
    expect((_saved()['board'] as List)[5], 3);
    expect(_saved()['seed'], _seed);
    await _tap(tester, 'kenkenErase');
    expect(_text(tester, 5), '');
    expect((_saved()['board'] as List)[5], 0);
  });

  testWidgets('a digit with no cell chosen, or a repeat, saves nothing', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'kenkenKey2');
    expect(StorageService.to.getString(_key), isNull);
    await _enter(tester, 0, 2);
    await StorageService.to.setString(_key, 'SENTINEL');
    await _tap(tester, 'kenkenKey2');
    expect(StorageService.to.getString(_key), 'SENTINEL');
  });

  testWidgets('Check on the finished solution says solved', (tester) async {
    await _seedSave(_answer);
    await tester.pumpWidget(_wrap());
    await tester.pump();
    expect(find.byKey(const Key('kenkenSolved')), findsNothing);
    await _tap(tester, 'kenkenCheck');
    expect(find.byKey(const Key('kenkenSolved')), findsOneWidget);
    expect(find.byKey(const Key('kenkenIssues')), findsNothing);
  });

  testWidgets('Check on a repeat reports problems and marks the cells', (
    tester,
  ) async {
    final board = List.of(_answer)..[0] = _answer[1]; // repeats in row 1
    await _seedSave(board);
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'kenkenCheck');
    expect(find.byKey(const Key('kenkenSolved')), findsNothing);
    expect(find.byKey(const Key('kenkenIssues')), findsOneWidget);
    final n = int.parse(
      tester
          .widget<Text>(find.byKey(const Key('kenkenIssues')))
          .data!
          .split(': ')
          .last,
    );
    expect(n, greaterThanOrEqualTo(2)); // both cells of the repeat
    final underlined = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byKey(const Key('kenkenBoard')),
            matching: find.byType(Text),
          ),
        )
        .where((t) => t.style?.decoration == TextDecoration.underline);
    expect(underlined, isNotEmpty);
    TextDecoration? mark(int i) => tester
        .widget<Text>(
          find
              .descendant(
                of: find.byKey(Key('kenkenCell$i')),
                matching: find.byType(Text),
              )
              .last,
        )
        .style
        ?.decoration;
    expect(mark(0), TextDecoration.underline); // the typed cell
    expect(mark(1), TextDecoration.underline); // the digit it repeats
    expect(mark(2), isNot(TextDecoration.underline)); // an untouched cell
  });

  testWidgets('a broken cage with no repeat still counts as a problem', (
    tester,
  ) async {
    // Swap two rows: every row and column still holds 1..4 once, but a cage
    // that spans them usually breaks.
    List<int>? board;
    late KenKenCheck check;
    for (var r1 = 0; r1 < _n && board == null; r1++) {
      for (var r2 = r1 + 1; r2 < _n && board == null; r2++) {
        final b = List.of(_answer);
        for (var x = 0; x < _n; x++) {
          b[r1 * _n + x] = _answer[r2 * _n + x];
          b[r2 * _n + x] = _answer[r1 * _n + x];
        }
        final r =
            KenKen.check(
                  size: _n,
                  cages: _puzzle.cages,
                  board: Grid<int>.generate(_n, _n, (p) => b[p.y * _n + p.x]),
                )
                as SdkSuccess<KenKenCheck>;
        if (r.value.conflicts.isEmpty && r.value.brokenCages.isNotEmpty) {
          board = b;
          check = r.value;
        }
      }
    }
    expect(
      board,
      isNotNull,
      reason: 'seed $_seed has a swap that breaks cages',
    );
    await _seedSave(board);
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'kenkenCheck');
    expect(
      tester.widget<Text>(find.byKey(const Key('kenkenIssues'))).data,
      'Problems: ${check.brokenCages.length}',
    );
    final broken = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byKey(const Key('kenkenBoard')),
            matching: find.byType(Text),
          ),
        )
        .where((t) => t.style?.decoration == TextDecoration.underline);
    expect(broken.length, check.brokenCages.length);
  });

  testWidgets('a repeated cell turns the conflict colour once not chosen', (
    tester,
  ) async {
    await _seedSave(List.of(_answer)..[0] = _answer[1]);
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'kenkenCheck');
    Color? colour(int i) => tester
        .widget<Material>(
          find
              .ancestor(
                of: find.byKey(Key('kenkenCell$i')),
                matching: find.byType(Material),
              )
              .first,
        )
        .color;
    expect(colour(0), NeonTheme.orange);
    await _tap(tester, 'kenkenCell0');
    expect(colour(0), NeonTheme.cyan);
  });

  testWidgets('the board reads left to right even in a right-to-left app', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(rtl: true));
    await tester.pump();
    final c0 = tester.getTopLeft(find.byKey(const Key('kenkenCell0'))).dx;
    final c1 = tester.getTopLeft(find.byKey(const Key('kenkenCell1'))).dx;
    expect(c0, lessThan(c1));
  });

  testWidgets('Check on an unfinished board is not solved', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'kenkenCheck');
    expect(find.byKey(const Key('kenkenSolved')), findsNothing);
    expect(find.byKey(const Key('kenkenIssues')), findsOneWidget);
  });

  testWidgets('the next edit clears the Check message', (tester) async {
    await _seedSave(_answer);
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'kenkenCheck');
    expect(find.byKey(const Key('kenkenSolved')), findsOneWidget);
    await _enter(tester, 0, 0);
    expect(find.byKey(const Key('kenkenSolved')), findsNothing);
    expect(find.byKey(const Key('kenkenIssues')), findsNothing);
  });

  testWidgets('a game in progress comes back after a restart', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _enter(tester, 6, 2);
    final saved = StorageService.to.getString(_key);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await tester.pumpWidget(_wrap());
    await tester.pump();
    expect(_text(tester, 6), '2');
    expect(StorageService.to.getString(_key), saved);
  });

  testWidgets('new game starts again and saves an empty board', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _enter(tester, 6, 2);
    await _tap(tester, 'kenkenNew');
    expect(_text(tester, 6), '');
    expect(_saved()['board'], List.filled(_n * _n, 0));
  });

  testWidgets('new game forgets the chosen cell and the Check message', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'kenkenCell3');
    await _tap(tester, 'kenkenCheck');
    expect(find.byKey(const Key('kenkenIssues')), findsOneWidget);
    await _tap(tester, 'kenkenNew');
    expect(find.byKey(const Key('kenkenIssues')), findsNothing);
    await _tap(tester, 'kenkenKey2'); // nothing is chosen any more
    expect(_text(tester, 3), '');
  });

  testWidgets('bad saves fall back to a fresh game', (tester) async {
    for (final bad in <(Object?, Object?)>[
      ('x', _seed),
      (List.filled(15, 1), _seed),
      (List.filled(17, 1), _seed),
      (List.filled(16, 5), _seed),
      (List.filled(16, -1), _seed),
      (List.filled(16, 'a'), _seed),
      (null, _seed),
      (List.filled(16, 1), 'one'),
      (List.filled(16, 1), null),
    ]) {
      await _seedSave(bad.$1, seed: bad.$2 ?? 'null-seed');
      await tester.pumpWidget(_wrap());
      await tester.pump();
      for (var i = 0; i < _n * _n; i++) {
        expect(_text(tester, i), '', reason: '${bad.$1}');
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
    const words = {
      KenKenOperation.given: 'given',
      KenKenOperation.add: 'sum',
      KenKenOperation.subtract: 'difference',
      KenKenOperation.multiply: 'product',
      KenKenOperation.divide: 'quotient',
    };
    final first = _puzzle.cages.firstWhere(
      (c) => c.cells.any((p) => p.x == 0 && p.y == 0),
    );
    final label =
        'Row 1, column 1: Empty, Cage: ${words[first.operation]} ${first.target}';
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
        tester.getTopLeft(find.byKey(const Key('kenkenBoard'))).dy +
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .pixels;
    final before = top();
    await _tap(tester, 'kenkenCheck');
    expect(find.byKey(const Key('kenkenIssues')), findsOneWidget);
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
      final board = tester.getRect(find.byKey(const Key('kenkenBoard')));
      expect(board.width / _n, greaterThanOrEqualTo(40), reason: '$size');
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }
  });

  testWidgets('the hub opens KenKen', (tester) async {
    await tester.pumpWidget(_wrap(home: const MiniGameHubScreen()));
    await tester.pump();
    await _tap(tester, 'hubKenKen');
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(KenKenScreen), findsOneWidget);
  });
}
