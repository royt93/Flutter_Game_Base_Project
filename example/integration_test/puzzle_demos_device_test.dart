import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';
import 'package:roy_casual_kit_example/main.dart' as app;
import 'package:roy_casual_kit_example/screens/block_puzzle_screen.dart';
import 'package:roy_casual_kit_example/screens/daily_puzzles_screen.dart';
import 'package:roy_casual_kit_example/screens/akari_screen.dart';
import 'package:roy_casual_kit_example/screens/futoshiki_screen.dart';
import 'package:roy_casual_kit_example/screens/hitori_screen.dart';
import 'package:roy_casual_kit_example/screens/masyu_screen.dart';
import 'package:roy_casual_kit_example/screens/nurikabe_screen.dart';
import 'package:roy_casual_kit_example/screens/tents_screen.dart';
import 'package:roy_casual_kit_example/screens/slitherlink_screen.dart';
import 'package:roy_casual_kit_example/screens/kakuro_screen.dart';
import 'package:roy_casual_kit_example/screens/kenken_screen.dart';
import 'package:roy_casual_kit_example/screens/minesweeper_screen.dart';
import 'package:roy_casual_kit_example/screens/nonogram_screen.dart';
import 'package:roy_casual_kit_example/screens/sudoku_screen.dart';
import 'package:roy_casual_kit_example/screens/word_chain_screen.dart';

/// Real-device check of the puzzle demos: open each screen, do its main move,
/// leave, open it again and see the game come back. Orientation-agnostic, so
/// run it once upright and once rotated to cover landscape:
///   flutter test integration_test/puzzle_demos_device_test.dart \
///     -d DEVICE_SERIAL --dart-define=E2E_TEST=true
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  const keys = [
    'minesweeper_save_v1',
    'block_puzzle_save_v1',
    'sudoku_save_v1',
    'nonogram_save_v1',
    'kenken_save_v1',
    'word_chain_save_v1',
    'futo_save_v1',
    'kakuro_save_v1',
    'hitori_save_v1',
    'akari_save_v1',
    'slither_save_v1',
    'masyu_save_v1',
    'nurikabe_save_v1',
    'tents_save_v1',
  ];

  Future<NavigatorState> boot(WidgetTester tester) async {
    await app.app();
    if (const bool.fromEnvironment('LANDSCAPE')) {
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
    await tester.pump(const Duration(seconds: 2));
    final v = tester.view;
    debugPrint(
      'VIEW ${v.physicalSize.width}x${v.physicalSize.height} '
      'text=${tester.platformDispatcher.textScaleFactor}',
    );
    for (final k in keys) {
      await StorageService.to.remove(k);
    }
    return tester.state<NavigatorState>(find.byType(Navigator).first);
  }

  Future<void> open(
    WidgetTester tester,
    NavigatorState nav,
    Widget screen,
  ) async {
    nav.push<void>(MaterialPageRoute(builder: (_) => screen));
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> close(WidgetTester tester, NavigatorState nav) async {
    nav.pop();
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final target = find.byKey(Key(key));
    await tester.ensureVisible(target);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(target);
    await tester.pump(const Duration(milliseconds: 400));
  }

  Map<String, dynamic> saved(String key) =>
      jsonDecode(StorageService.to.getString(key)!) as Map<String, dynamic>;

  void expectNoOverflow(WidgetTester tester, String boardKey) {
    expect(tester.takeException(), isNull);
    final view = tester.view.physicalSize / tester.view.devicePixelRatio;
    final r = tester.getRect(find.byKey(Key(boardKey)));
    expect(r.left, greaterThanOrEqualTo(-0.5), reason: '$boardKey left');
    expect(
      r.right,
      lessThanOrEqualTo(view.width + 0.5),
      reason: '$boardKey right',
    );
  }

  for (final game in ['futo', 'kakuro']) {
    testWidgets('$game: enter, restore, solve and reset on device', (
      tester,
    ) async {
      final nav = await boot(tester);
      final isFuto = game == 'futo';
      final futo = FutoshikiGenerator.generate(size: 4, seed: 1).value!;
      final kakuro = KakuroGenerator.generate(size: 4, seed: 1).value!;
      final givens = isFuto ? futo.givens : kakuro.givens;
      final solution = isFuto ? futo.solution : kakuro.solution;
      final start = [
        for (var i = 0; i < 16; i++) givens[GridPoint(i % 4, i ~/ 4)],
      ];
      final answer = [
        for (var i = 0; i < 16; i++) solution[GridPoint(i % 4, i ~/ 4)],
      ];
      final empty = start.indexOf(0);
      final Widget screen = isFuto
          ? const FutoshikiScreen(seed: 1)
          : const KakuroScreen(seed: 1);
      await open(tester, nav, screen);
      expectNoOverflow(tester, '${game}Board');
      await tapKey(tester, '${game}Cell$empty');
      await tapKey(tester, '${game}Key${answer[empty]}');
      expect(saved('${game}_save_v1')['board'][empty], answer[empty]);
      await close(tester, nav);
      await open(tester, nav, screen);
      final cell = find.byKey(Key('${game}Cell$empty'));
      expect(
        find.descendant(of: cell, matching: find.text('${answer[empty]}')),
        findsOneWidget,
      );
      for (var i = 0; i < 16; i++) {
        if (start[i] != 0 || i == empty) continue;
        await tapKey(tester, '${game}Cell$i');
        await tapKey(tester, '${game}Key${answer[i]}');
      }
      await tapKey(tester, '${game}Check');
      expect(find.byKey(Key('${game}Solved')), findsOneWidget);
      await tapKey(tester, '${game}New');
      expect(saved('${game}_save_v1')['board'], start);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('hitori: shade, restore, solve and reset on device', (
    tester,
  ) async {
    final nav = await boot(tester);
    final puzzle = HitoriGenerator.generate(size: 5, seed: 1).value!;
    final answer = [
      for (var i = 0; i < 25; i++) puzzle.solution[GridPoint(i % 5, i ~/ 5)],
    ];
    final first = answer.indexOf(true);
    await open(tester, nav, const HitoriScreen(seed: 1));
    expectNoOverflow(tester, 'hitoriBoard');
    await tapKey(tester, 'hitoriCell$first');
    expect(saved('hitori_save_v1')['shaded'][first], 1);
    await close(tester, nav);
    await open(tester, nav, const HitoriScreen(seed: 1));
    expect(saved('hitori_save_v1')['shaded'][first], 1);
    for (var i = 0; i < 25; i++) {
      if (answer[i] && i != first) await tapKey(tester, 'hitoriCell$i');
    }
    await tapKey(tester, 'hitoriCheck');
    expect(find.byKey(const Key('hitoriSolved')), findsOneWidget);
    await tapKey(tester, 'hitoriNew');
    expect(saved('hitori_save_v1')['shaded'], List.filled(25, 0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('akari: place, restore, solve and reset on device', (
    tester,
  ) async {
    final nav = await boot(tester);
    final puzzle = AkariGenerator.generate(size: 5, seed: 1).value!;
    final answer = [
      for (var i = 0; i < 25; i++) puzzle.solution[GridPoint(i % 5, i ~/ 5)],
    ];
    final first = answer.indexOf(true);
    await open(tester, nav, const AkariScreen(seed: 1));
    expectNoOverflow(tester, 'akariBoard');
    await tapKey(tester, 'akariCell$first');
    expect(saved('akari_save_v1')['bulbs'][first], 1);
    await close(tester, nav);
    await open(tester, nav, const AkariScreen(seed: 1));
    expect(saved('akari_save_v1')['bulbs'][first], 1);
    for (var i = 0; i < 25; i++) {
      if (answer[i] && i != first) await tapKey(tester, 'akariCell$i');
    }
    await tapKey(tester, 'akariCheck');
    expect(find.byKey(const Key('akariSolved')), findsOneWidget);
    await tapKey(tester, 'akariNew');
    expect(saved('akari_save_v1')['bulbs'], List.filled(25, 0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('slitherlink: draw, restore, solve and reset on device', (
    tester,
  ) async {
    final nav = await boot(tester);
    final puzzle = SlitherlinkGenerator.generate(size: 4, seed: 1).value!;
    final h = [
      for (var i = 0; i < 20; i++)
        puzzle.solution.horizontal[GridPoint(i % 4, i ~/ 4)],
    ];
    final v = [
      for (var i = 0; i < 20; i++)
        puzzle.solution.vertical[GridPoint(i % 5, i ~/ 5)],
    ];
    final first = h.indexOf(true);
    await open(tester, nav, const SlitherlinkScreen(seed: 1));
    expectNoOverflow(tester, 'slitherBoard');
    await tapKey(tester, 'slitherH$first');
    expect(saved('slither_save_v1')['h'][first], 1);
    await close(tester, nav);
    await open(tester, nav, const SlitherlinkScreen(seed: 1));
    expect(saved('slither_save_v1')['h'][first], 1);
    for (var i = 0; i < 20; i++) {
      if (h[i] && i != first) await tapKey(tester, 'slitherH$i');
      if (v[i]) await tapKey(tester, 'slitherV$i');
    }
    await tapKey(tester, 'slitherCheck');
    expect(find.byKey(const Key('slitherSolved')), findsOneWidget);
    await tapKey(tester, 'slitherNew');
    expect(saved('slither_save_v1')['h'], List.filled(20, 0));
    expect(saved('slither_save_v1')['v'], List.filled(20, 0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('masyu: draw, restore, solve and reset on device', (
    tester,
  ) async {
    final nav = await boot(tester);
    final puzzle = MasyuGenerator.generate(size: 5, seed: 1).value!;
    final h = [
      for (var i = 0; i < 20; i++)
        puzzle.solution.horizontal[GridPoint(i % 4, i ~/ 4)],
    ];
    final v = [
      for (var i = 0; i < 20; i++)
        puzzle.solution.vertical[GridPoint(i % 5, i ~/ 5)],
    ];
    final first = h.indexOf(true);
    await open(tester, nav, const MasyuScreen(seed: 1));
    expectNoOverflow(tester, 'masyuBoard');
    await tapKey(tester, 'masyuH$first');
    expect(saved('masyu_save_v1')['h'][first], 1);
    await close(tester, nav);
    await open(tester, nav, const MasyuScreen(seed: 1));
    expect(saved('masyu_save_v1')['h'][first], 1);
    for (var i = 0; i < 20; i++) {
      if (h[i] && i != first) await tapKey(tester, 'masyuH$i');
      if (v[i]) await tapKey(tester, 'masyuV$i');
    }
    await tapKey(tester, 'masyuCheck');
    expect(find.byKey(const Key('masyuSolved')), findsOneWidget);
    await tapKey(tester, 'masyuNew');
    expect(saved('masyu_save_v1')['h'], List.filled(20, 0));
    expect(saved('masyu_save_v1')['v'], List.filled(20, 0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('nurikabe: shade, restore, solve and reset on device', (
    tester,
  ) async {
    final nav = await boot(tester);
    final puzzle = NurikabeGenerator.generate(size: 5, seed: 1).value!;
    final answer = [
      for (var i = 0; i < 25; i++) puzzle.solution[GridPoint(i % 5, i ~/ 5)],
    ];
    final first = answer.indexOf(true);
    await open(tester, nav, const NurikabeScreen(seed: 1));
    expectNoOverflow(tester, 'nuriBoard');
    await tapKey(tester, 'nuriCell$first');
    expect(saved('nurikabe_save_v1')['sea'][first], 1);
    await close(tester, nav);
    await open(tester, nav, const NurikabeScreen(seed: 1));
    expect(saved('nurikabe_save_v1')['sea'][first], 1);
    for (var i = 0; i < 25; i++) {
      if (answer[i] && i != first) await tapKey(tester, 'nuriCell$i');
    }
    await tapKey(tester, 'nuriCheck');
    expect(find.byKey(const Key('nuriSolved')), findsOneWidget);
    await tapKey(tester, 'nuriNew');
    expect(saved('nurikabe_save_v1')['sea'], List.filled(25, 0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('tents: place, restore, solve and reset on device', (
    tester,
  ) async {
    final nav = await boot(tester);
    final puzzle = TentsAndTreesGenerator.generate(size: 5, seed: 1).value!;
    final answer = [
      for (var i = 0; i < 25; i++) puzzle.solution[GridPoint(i % 5, i ~/ 5)],
    ];
    final first = answer.indexOf(true);
    await open(tester, nav, const TentsScreen(seed: 1));
    expectNoOverflow(tester, 'tentsBoard');
    await tapKey(tester, 'tentsCell$first');
    expect(saved('tents_save_v1')['tents'][first], 1);
    await close(tester, nav);
    await open(tester, nav, const TentsScreen(seed: 1));
    expect(saved('tents_save_v1')['tents'][first], 1);
    for (var i = 0; i < 25; i++) {
      if (answer[i] && i != first) await tapKey(tester, 'tentsCell$i');
    }
    await tapKey(tester, 'tentsCheck');
    expect(find.byKey(const Key('tentsSolved')), findsOneWidget);
    await tapKey(tester, 'tentsNew');
    expect(saved('tents_save_v1')['tents'], List.filled(25, 0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('minesweeper: open, chord, win and restore on device', (
    tester,
  ) async {
    final nav = await boot(tester);
    await open(tester, nav, const MinesweeperScreen(seed: 1));
    expectNoOverflow(tester, 'mineBoard');

    // Open a cell, leave and come back: the opened cells are restored.
    await tapKey(tester, 'mineCell40');
    final revealed = saved('minesweeper_save_v1')['revealed'];
    expect(revealed, isNotEmpty);
    await close(tester, nav);
    await open(tester, nav, const MinesweeperScreen(seed: 1));
    expect(saved('minesweeper_save_v1')['revealed'], revealed);

    // Chord on a number with four wrong flags: it opens a mine and loses.
    final engine =
        (MinesweeperEngine.create(width: 9, height: 9, mines: 10, seed: 1)
                as SdkSuccess<MinesweeperEngine>)
            .value;
    await StorageService.to.setString(
      'minesweeper_save_v1',
      jsonEncode({
        ...engine.toJson(),
        'mines': [0, 2, 8, 18, 20, 26, 54, 56, 72, 80],
        'revealed': [10],
        'flags': [9, 11, 19, 1],
        'schemaVersion': 1,
      }),
    );
    await close(tester, nav);
    await open(tester, nav, const MinesweeperScreen(seed: 1));
    await tapKey(tester, 'mineCell10');
    expect(find.text('Mine hit!'), findsOneWidget);
    expect(saved('minesweeper_save_v1')['exploded'], isNotNull);

    // A nearly finished game: the last safe cell wins, and the win restores.
    final e =
        (MinesweeperEngine.create(width: 9, height: 9, mines: 10, seed: 1)
                as SdkSuccess<MinesweeperEngine>)
            .value
          ..reveal(const GridPoint(4, 4));
    final game = e.toJson();
    final mines = (game['mines'] as List).cast<int>().toSet();
    final last = List.generate(
      81,
      (i) => i,
    ).firstWhere((i) => !mines.contains(i));
    await StorageService.to.setString(
      'minesweeper_save_v1',
      jsonEncode({
        ...game,
        'revealed': [
          for (var i = 0; i < 81; i++)
            if (!mines.contains(i) && i != last) i,
        ],
        'schemaVersion': 1,
      }),
    );
    await close(tester, nav);
    await open(tester, nav, const MinesweeperScreen(seed: 1));
    await tapKey(tester, 'mineCell$last');
    expect(find.text('All safe cells opened!'), findsOneWidget);
    await close(tester, nav);
    await open(tester, nav, const MinesweeperScreen(seed: 1));
    expect(find.text('All safe cells opened!'), findsOneWidget);
    expectNoOverflow(tester, 'mineBoard');
  });

  testWidgets('block puzzle: pick a piece, place it, restore on device', (
    tester,
  ) async {
    final nav = await boot(tester);
    await open(tester, nav, const BlockPuzzleScreen(seed: 1));
    expectNoOverflow(tester, 'blockBoard');
    await tapKey(tester, 'blockSlot0');
    await tapKey(tester, 'blockCell0');
    final after = jsonEncode(saved('block_puzzle_save_v1'));
    await close(tester, nav);
    await open(tester, nav, const BlockPuzzleScreen(seed: 1));
    expect(jsonEncode(saved('block_puzzle_save_v1')), after);
    await tapKey(tester, 'blockRestart');
    expect(jsonEncode(saved('block_puzzle_save_v1')), isNot(after));
    expectNoOverflow(tester, 'blockBoard');
  });

  testWidgets('sudoku: enter a digit and restore on device', (tester) async {
    final nav = await boot(tester);
    await open(tester, nav, const SudokuScreen(seed: 1));
    expectNoOverflow(tester, 'sudokuBoard');
    final puzzle =
        (SudokuGenerator.generate(seed: 1, givens: 40)
                as SdkSuccess<SudokuPuzzle>)
            .value;
    final given = [
      for (var y = 0; y < 9; y++)
        for (var x = 0; x < 9; x++) puzzle.puzzle[GridPoint(x, y)],
    ];
    final answer = [
      for (var y = 0; y < 9; y++)
        for (var x = 0; x < 9; x++) puzzle.solution[GridPoint(x, y)],
    ];
    final empty = given.indexOf(0);
    await tapKey(tester, 'sudokuCell$empty');
    await tapKey(tester, 'sudokuKey${answer[empty]}');
    expect((saved('sudoku_save_v1')['board'] as List)[empty], answer[empty]);
    await close(tester, nav);
    await open(tester, nav, const SudokuScreen(seed: 1));
    expect((saved('sudoku_save_v1')['board'] as List)[empty], answer[empty]);
    // Finish a board with one cell left: solved shows.
    await StorageService.to.setString(
      'sudoku_save_v1',
      jsonEncode({
        'seed': 1,
        'board': List.of(answer)..[empty] = 0,
        'schemaVersion': 1,
      }),
    );
    await close(tester, nav);
    await open(tester, nav, const SudokuScreen(seed: 1));
    await tapKey(tester, 'sudokuCell$empty');
    await tapKey(tester, 'sudokuKey${answer[empty]}');
    expect(find.byKey(const Key('sudokuSolved')), findsOneWidget);
  });

  testWidgets('nonogram: solve the heart, random puzzle, restore on device', (
    tester,
  ) async {
    final nav = await boot(tester);
    await open(tester, nav, const NonogramScreen(seed: 7));
    expectNoOverflow(tester, 'nonoBoard');
    const heart = ['.#.#.', '#####', '#####', '.###.', '..#..'];
    for (var i = 0; i < 25; i++) {
      if (heart[i ~/ 5][i % 5] == '#') await tapKey(tester, 'nonoCell$i');
    }
    await tapKey(tester, 'nonoCheck');
    expect(find.byKey(const Key('nonoSolved')), findsOneWidget);
    await close(tester, nav);
    await open(tester, nav, const NonogramScreen(seed: 7));
    expect(
      (saved('nonogram_save_v1')['cells'] as List).where((v) => v == 1).length,
      16,
    );
    await tapKey(tester, 'nonoRandom');
    expect(saved('nonogram_save_v1')['seed'], isNotNull);
    await close(tester, nav);
    await open(tester, nav, const NonogramScreen());
    expect(saved('nonogram_save_v1')['seed'], isNotNull); // came back generated
  });

  testWidgets('kenken: check a finished board and restore on device', (
    tester,
  ) async {
    final nav = await boot(tester);
    await open(tester, nav, const KenKenScreen(seed: 1));
    expectNoOverflow(tester, 'kenkenBoard');
    await tapKey(tester, 'kenkenCell0');
    await tapKey(tester, 'kenkenKey2');
    expect((saved('kenken_save_v1')['board'] as List)[0], 2);
    await close(tester, nav);
    await open(tester, nav, const KenKenScreen(seed: 1));
    expect((saved('kenken_save_v1')['board'] as List)[0], 2);
    await tapKey(tester, 'kenkenCheck');
    expect(find.byKey(const Key('kenkenIssues')), findsOneWidget);
  });

  testWidgets('word chain: spell TEA, submit, restore on device', (
    tester,
  ) async {
    final nav = await boot(tester);
    await open(tester, nav, const WordChainScreen());
    expectNoOverflow(tester, 'wordBoard');
    for (final c in [8, 9, 6]) {
      await tapKey(tester, 'wordCell$c');
    }
    await tapKey(tester, 'wordSubmit');
    expect(find.byKey(const Key('wordAccepted')), findsOneWidget);
    await close(tester, nav);
    await open(tester, nav, const WordChainScreen());
    expect(saved('word_chain_save_v1')['found'], ['tea']);
    expect(find.text('Found: 1'), findsOneWidget);
  });

  testWidgets('daily puzzles: same day same fingerprint, next day differs', (
    tester,
  ) async {
    final nav = await boot(tester);
    await open(tester, nav, const DailyPuzzlesScreen(epochDay: 20811));
    final today = dailyPuzzles(20811).first.fingerprint;
    expect(find.text('Fingerprint $today'), findsOneWidget);
    expect(find.text('Checked: exactly one answer'), findsNWidgets(11));
    await tapKey(tester, 'dailyNext');
    expect(find.text('Fingerprint $today'), findsNothing);
    await tapKey(tester, 'dailyPrev');
    expect(find.text('Fingerprint $today'), findsOneWidget);
  });
}
