import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';
import 'package:roy_casual_kit_example/screens/merge_slide_screen.dart';
import 'package:roy_casual_kit_example/screens/mini_game_hub_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/leak_tracking.dart';

const _saveKey = 'merge_slide_save_v1';

Widget _wrap({int target = 2048, int seed = 1, Widget? home}) => GetMaterialApp(
  translations: AppTranslations(),
  locale: const Locale('en'),
  fallbackLocale: AppTranslations.fallback,
  home: home ?? MergeSlideScreen(random: math.Random(seed), target: target),
);

// NeonBg runs a ticker that never settles, so pumps are bounded.
Future<void> _settle(WidgetTester tester) =>
    tester.pump(const Duration(milliseconds: 300));

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await _settle(tester);
}

Map<String, Object?> _saved() =>
    jsonDecode(StorageService.to.getString(_saveKey)!) as Map<String, Object?>;

// The tiles as drawn: each number with where it sits (to the nearest pixel,
// since scrolling the page moves things by fractions), in reading order.
List<String> _board(WidgetTester tester) {
  final texts = tester.widgetList<Text>(
    find.descendant(
      of: find.byKey(const Key('mergeBoard')),
      matching: find.byType(Text),
    ),
  );
  // Relative to the board: scrolling the page must not look like a change.
  final origin = tester.getTopLeft(find.byKey(const Key('mergeBoard')));
  final out = <(String, Offset)>[];
  for (final t in texts) {
    out.add((t.data!, tester.getCenter(find.byWidget(t)) - origin));
  }
  out.sort((a, b) {
    final byRow = a.$2.dy.compareTo(b.$2.dy);
    return byRow != 0 ? byRow : a.$2.dx.compareTo(b.$2.dx);
  });
  return [for (final (v, at) in out) '$v@${at.dx.round()},${at.dy.round()}'];
}

Future<void> _seed(
  List<int> cells, {
  int score = 0,
  int moves = 0,
  int best = 0,
  int runId = 0,
}) => StorageService.to.setString(
  _saveKey,
  jsonEncode({
    'schemaVersion': 1,
    'game': {'size': 4, 'cells': cells, 'score': score, 'moves': moves},
    'best': best,
    'runId': runId,
  }),
);

GameSessionPhase _phase() =>
    Get.find<GameSessionController>().snapshot.value.phase;

bool _enabled(WidgetTester tester, String key) =>
    tester.widget<CommonButton>(find.byKey(Key(key))).onTap != null;

// One move short of a loss whatever tile spawns: sliding the bottom row left
// leaves a single gap at the bottom right, between a 32 and a 64.
final _almostLost = <int>[2, 4, 2, 4, 4, 2, 4, 2, 2, 4, 2, 64, 8, 0, 16, 32];

void main() {
  enableLeakTracking(ignoredNotDisposed: getxRouteLeaks);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    Get.put(
      StorageService(await SharedPreferences.getInstance()),
      permanent: true,
    );
    Get.put(EconomyWallet(storage: StorageService.to), permanent: true);
    Get.put(LocalScoreboardService(capacity: 20), permanent: true);
  });

  tearDown(Get.reset);

  testWidgets('a fresh game shows the board, score zero and no result', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await _settle(tester);
    expect(find.byKey(const Key('mergeBoard')), findsOneWidget);
    expect(find.text('Score 0'), findsOneWidget);
    expect(find.text('Moves 0'), findsOneWidget);
    expect(find.byKey(const Key('mergeResult')), findsNothing);
    final undo = tester.widget<CommonButton>(
      find.byKey(const Key('mergeUndo')),
    );
    expect(undo.onTap, isNull, reason: 'nothing to undo yet');
  });

  testWidgets('the arrow buttons play, update the HUD and save the game', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await _settle(tester);
    var moved = 0;
    for (final k in ['mergeLeft', 'mergeUp', 'mergeDown', 'mergeRight']) {
      await _tap(tester, k);
      if (find.text('Moves ${moved + 1}').evaluate().isNotEmpty) moved++;
    }
    expect(moved, greaterThan(0));
    expect(find.text('Moves $moved'), findsOneWidget);
    expect(_saved()['game'], isA<Map>());
    expect(((_saved()['game'] as Map)['moves']), moved);
  });

  testWidgets('a swipe on the board slides like the arrows', (tester) async {
    await tester.pumpWidget(_wrap());
    await _settle(tester);
    final board = find.byKey(const Key('mergeBoard'));
    var played = false;
    for (final offset in [
      const Offset(-150, 0),
      const Offset(150, 0),
      const Offset(0, -150),
      const Offset(0, 150),
    ]) {
      await tester.fling(board, offset, 1500);
      await _settle(tester);
      if (find.text('Moves 0').evaluate().isEmpty) {
        played = true;
        break;
      }
    }
    expect(played, isTrue);
  });

  testWidgets('undo takes the last move back and then disables itself', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await _settle(tester);
    final start = _board(tester);
    for (final k in ['mergeLeft', 'mergeUp', 'mergeRight', 'mergeDown']) {
      await _tap(tester, k);
      if (find.text('Moves 1').evaluate().isNotEmpty) break;
    }
    expect(find.text('Moves 1'), findsOneWidget);
    await _tap(tester, 'mergeUndo');
    expect(find.text('Moves 0'), findsOneWidget);
    expect(_board(tester), start);
    final undo = tester.widget<CommonButton>(
      find.byKey(const Key('mergeUndo')),
    );
    expect(undo.onTap, isNull);
  });

  testWidgets('new game starts again and bumps the run', (tester) async {
    await tester.pumpWidget(_wrap());
    await _settle(tester);
    for (final k in ['mergeLeft', 'mergeUp', 'mergeRight', 'mergeDown']) {
      await _tap(tester, k);
    }
    await _tap(tester, 'mergeNewGame');
    expect(find.text('Moves 0'), findsOneWidget);
    expect(find.text('Score 0'), findsOneWidget);
    expect(_saved()['runId'], 1);
    expect(((_saved()['game'] as Map)['moves']), 0);
  });

  testWidgets('winning pays the coins once and shows the result', (
    tester,
  ) async {
    // Two 4s side by side: one slide makes the 8 that wins at target 8.
    await StorageService.to.setString(
      _saveKey,
      jsonEncode({
        'schemaVersion': 1,
        'game': {
          'size': 4,
          'cells': [4, 4, ...List.filled(14, 0)],
          'score': 0,
          'moves': 0,
        },
        'best': 0,
        'runId': 3,
      }),
    );
    await tester.pumpWidget(_wrap(target: 8));
    await _settle(tester);
    final wallet = EconomyWallet.maybe!;
    expect(wallet.balanceOf('coins'), 0);
    await _tap(tester, 'mergeLeft');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('mergeResult')), findsOneWidget);
    expect(find.text('You made 8!'), findsOneWidget);
    expect(wallet.balanceOf('coins'), 25);
    expect(LocalScoreboardService.maybe!.topN(5).length, 1);
    // The finished game is refused further moves and does not pay twice.
    await _tap(tester, 'mergeRight');
    expect(wallet.balanceOf('coins'), 25);
  });

  testWidgets('undoing a win reopens the game; the same win pays only once', (
    tester,
  ) async {
    await StorageService.to.setString(
      _saveKey,
      jsonEncode({
        'schemaVersion': 1,
        'game': {
          'size': 4,
          'cells': [4, 4, ...List.filled(14, 0)],
          'score': 0,
          'moves': 0,
        },
        'best': 0,
        'runId': 5,
      }),
    );
    await tester.pumpWidget(_wrap(target: 8));
    await _settle(tester);
    await _tap(tester, 'mergeLeft');
    expect(EconomyWallet.maybe!.balanceOf('coins'), 25);
    await _tap(tester, 'mergeUndo');
    expect(find.byKey(const Key('mergeResult')), findsNothing);
    await _tap(tester, 'mergeLeft');
    expect(find.byKey(const Key('mergeResult')), findsOneWidget);
    expect(
      EconomyWallet.maybe!.balanceOf('coins'),
      25,
      reason: 'same run id, same transaction',
    );
  });

  testWidgets('a lost game shows the message and pays nothing', (tester) async {
    await StorageService.to.setString(
      _saveKey,
      jsonEncode({
        'schemaVersion': 1,
        'game': {
          'size': 4,
          'cells': [2, 4, 2, 4, 4, 2, 4, 2, 2, 4, 2, 4, 4, 2, 4, 2],
          'score': 40,
          'moves': 9,
        },
        'best': 40,
        'runId': 0,
      }),
    );
    await tester.pumpWidget(_wrap());
    await _settle(tester);
    expect(find.text('No moves left'), findsOneWidget);
    expect(EconomyWallet.maybe!.balanceOf('coins'), 0);
    await _tap(tester, 'mergeLeft');
    expect(find.text('Moves 9'), findsOneWidget, reason: 'no move possible');
    await _tap(tester, 'mergeNewGame');
    expect(find.byKey(const Key('mergeResult')), findsNothing);
  });

  testWidgets('a saved game resumes, with its best score', (tester) async {
    await StorageService.to.setString(
      _saveKey,
      jsonEncode({
        'schemaVersion': 1,
        'game': {
          'size': 4,
          'cells': [8, 4, ...List.filled(14, 0)],
          'score': 12,
          'moves': 3,
        },
        'best': 99,
        'runId': 2,
      }),
    );
    await tester.pumpWidget(_wrap());
    await _settle(tester);
    expect(find.text('Score 12'), findsOneWidget);
    expect(find.text('Moves 3'), findsOneWidget);
    expect(find.text('Best 99'), findsOneWidget);
    expect(find.text('8'), findsOneWidget);
  });

  testWidgets('a corrupt save falls back to a fresh game, no crash', (
    tester,
  ) async {
    for (final bad in [
      'not json at all',
      jsonEncode({'schemaVersion': 1, 'game': 'x', 'best': 'y', 'runId': -4}),
      jsonEncode({
        'schemaVersion': 1,
        'game': {
          'size': 4,
          'cells': [3, ...List.filled(15, 0)],
          'score': 0,
          'moves': 0,
        },
      }),
      jsonEncode({
        'schemaVersion': 1,
        'game': {
          'size': 5,
          'cells': List.filled(25, 0),
          'score': 0,
          'moves': 0,
        },
      }),
    ]) {
      await StorageService.to.setString(_saveKey, bad);
      await tester.pumpWidget(_wrap());
      await _settle(tester);
      expect(tester.takeException(), isNull, reason: bad);
      expect(find.text('Moves 0'), findsOneWidget, reason: bad);
      expect(find.text('Score 0'), findsOneWidget, reason: bad);
      await tester.pumpWidget(const SizedBox());
      Get.delete<GameSessionController>();
    }
  });

  testWidgets('pause freezes the board; resume lets you play again', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await _settle(tester);
    await _tap(tester, 'mergeLeft');
    await _tap(tester, 'mergeUp');
    await _tap(tester, 'mergeRight');
    await _tap(tester, 'mergeDown');
    await _tap(tester, 'mergePause');
    expect(find.text('Paused'), findsOneWidget);
    final session = Get.find<GameSessionController>();
    expect(session.snapshot.value.phase, GameSessionPhase.paused);
    final frozen = _board(tester);
    await tester.fling(
      find.byKey(const Key('mergeBoard')),
      const Offset(-150, 0),
      1500,
    );
    await _settle(tester);
    expect(_board(tester), frozen, reason: 'swipes are ignored while paused');
    session.resume(GamePauseReason.user);
    await _settle(tester);
    expect(session.snapshot.value.phase, GameSessionPhase.playing);
  });

  testWidgets('the first move starts the session; the end wins or loses it', (
    tester,
  ) async {
    await StorageService.to.setString(
      _saveKey,
      jsonEncode({
        'schemaVersion': 1,
        'game': {
          'size': 4,
          'cells': [4, 4, ...List.filled(14, 0)],
          'score': 0,
          'moves': 0,
        },
        'best': 0,
        'runId': 0,
      }),
    );
    await tester.pumpWidget(_wrap(target: 8));
    await _settle(tester);
    final session = Get.find<GameSessionController>();
    expect(session.snapshot.value.phase, GameSessionPhase.ready);
    await _tap(tester, 'mergeLeft');
    await tester.pump(const Duration(milliseconds: 300));
    expect(session.snapshot.value.phase, GameSessionPhase.won);
  });

  testWidgets('leaving the screen removes the session hook and is clean', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await _settle(tester);
    expect(Get.isRegistered<GameSessionController>(), isTrue);
    await tester.pumpWidget(const SizedBox());
    expect(Get.isRegistered<GameSessionController>(), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the mini-game hub opens the game', (tester) async {
    await tester.pumpWidget(_wrap(home: const MiniGameHubScreen()));
    await _settle(tester);
    await tester.ensureVisible(find.byKey(const Key('hubMergeSlide')));
    await tester.tap(find.byKey(const Key('hubMergeSlide')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key('mergeBoard')), findsOneWidget);
  });

  testWidgets('every control has a name for a screen reader', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_wrap());
    await _settle(tester);
    for (final label in [
      'Slide left',
      'Slide right',
      'Slide up',
      'Slide down',
    ]) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }
    expect(
      find.bySemanticsLabel(RegExp('Board, biggest tile')),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('the best score and run number are read from the save', (
    tester,
  ) async {
    await _seed([2, 2, ...List.filled(14, 0)], best: 99, runId: 3);
    await tester.pumpWidget(_wrap());
    await _settle(tester);
    expect(find.text('Best 99'), findsOneWidget);
    await _tap(tester, 'mergeLeft');
    expect(find.text('Score 4'), findsOneWidget);
    expect(find.text('Best 99'), findsOneWidget, reason: 'a lower score');
    await _tap(tester, 'mergeNewGame');
    expect(_saved()['runId'], 4);
    expect(_saved()['best'], 99);
  });

  testWidgets('a better score becomes the best and is saved', (tester) async {
    await _seed([2, 2, ...List.filled(14, 0)], best: 3);
    await tester.pumpWidget(_wrap());
    await _settle(tester);
    await _tap(tester, 'mergeLeft');
    expect(find.text('Score 4'), findsOneWidget);
    expect(find.text('Best 4'), findsOneWidget);
    expect(_saved()['best'], 4);
  });

  testWidgets('a negative best or run number in the save is ignored', (
    tester,
  ) async {
    await _seed([2, ...List.filled(15, 0)], best: -1, runId: -1);
    await tester.pumpWidget(_wrap());
    await _settle(tester);
    expect(find.text('Best 0'), findsOneWidget);
    await _tap(tester, 'mergeNewGame');
    expect(_saved()['runId'], 1);
  });

  testWidgets(
    'a game that ends on a move: no coins, listed once, session lost',
    (tester) async {
      await _seed(_almostLost);
      await tester.pumpWidget(_wrap());
      await _settle(tester);
      expect(_phase(), GameSessionPhase.ready);
      await _tap(tester, 'mergeLeft');
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('No moves left'), findsOneWidget);
      expect(EconomyWallet.maybe!.balanceOf('coins'), 0);
      expect(LocalScoreboardService.maybe!.topN(5).length, 1);
      expect(_phase(), GameSessionPhase.lost);
    },
  );

  testWidgets('a game restored already over starts with a finished session', (
    tester,
  ) async {
    await _seed(
      [2, 4, 2, 4, 4, 2, 4, 2, 2, 4, 2, 4, 4, 2, 4, 2],
      score: 10,
      moves: 4,
    );
    await tester.pumpWidget(_wrap());
    await _settle(tester);
    expect(_phase(), GameSessionPhase.lost);
    expect(
      LocalScoreboardService.maybe!.topN(5),
      isEmpty,
      reason: 'nothing was played this time',
    );
  });

  testWidgets('winning twice in two runs pays twice, undo does not repay', (
    tester,
  ) async {
    await _seed([4, 4, ...List.filled(14, 0)], runId: 7);
    await tester.pumpWidget(_wrap(target: 8));
    await _settle(tester);
    final wallet = EconomyWallet.maybe!;
    await _tap(tester, 'mergeLeft');
    expect(wallet.balanceOf('coins'), 25);
    await _tap(tester, 'mergeNewGame');
    expect(_phase(), GameSessionPhase.ready);
    // Play the new run (seeded) until the 8 appears or the game is lost.
    var guard = 0;
    while (find.byKey(const Key('mergeResult')).evaluate().isEmpty &&
        guard++ < 300) {
      for (final k in ['mergeLeft', 'mergeDown', 'mergeRight', 'mergeUp']) {
        await _tap(tester, k);
      }
    }
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('mergeResult')), findsOneWidget);
    final won = find.text('You made 8!').evaluate().isNotEmpty;
    expect(
      wallet.balanceOf('coins'),
      won ? 50 : 25,
      reason: 'a second win in a new run pays again; a loss pays nothing',
    );
    expect(won, isTrue, reason: 'this seed reaches 8 (keeps the test sharp)');
  });

  testWidgets('undoing a win puts the session back in play', (tester) async {
    await _seed([4, 4, ...List.filled(14, 0)], moves: 5, runId: 1);
    await tester.pumpWidget(_wrap(target: 8));
    await _settle(tester);
    await _tap(tester, 'mergeLeft');
    await tester.pump(const Duration(milliseconds: 300));
    expect(_phase(), GameSessionPhase.won);
    await _tap(tester, 'mergeUndo');
    expect(_phase(), GameSessionPhase.playing, reason: '5 moves already made');
    expect(find.byKey(const Key('mergeResult')), findsNothing);
    expect(((_saved()['game'] as Map)['moves']), 5);
  });

  testWidgets('undoing a win on the very first move is back to ready', (
    tester,
  ) async {
    await _seed([4, 4, ...List.filled(14, 0)], runId: 1);
    await tester.pumpWidget(_wrap(target: 8));
    await _settle(tester);
    await _tap(tester, 'mergeLeft');
    await tester.pump(const Duration(milliseconds: 300));
    await _tap(tester, 'mergeUndo');
    expect(_phase(), GameSessionPhase.ready);
  });

  testWidgets('new game after a win resets the session', (tester) async {
    await _seed([4, 4, ...List.filled(14, 0)]);
    await tester.pumpWidget(_wrap(target: 8));
    await _settle(tester);
    await _tap(tester, 'mergeLeft');
    await tester.pump(const Duration(milliseconds: 300));
    expect(_phase(), GameSessionPhase.won);
    await _tap(tester, 'mergeNewGame');
    expect(_phase(), GameSessionPhase.ready);
    expect(find.byKey(const Key('mergeResult')), findsNothing);
  });

  testWidgets('pause does nothing before the first move', (tester) async {
    await tester.pumpWidget(_wrap());
    await _settle(tester);
    await _tap(tester, 'mergePause');
    expect(find.text('Paused'), findsNothing);
    expect(_phase(), GameSessionPhase.ready);
  });

  testWidgets('while paused the controls are off; resume turns them on', (
    tester,
  ) async {
    await _seed([2, 2, 4, ...List.filled(13, 0)]);
    await tester.pumpWidget(_wrap());
    await _settle(tester);
    await _tap(tester, 'mergeLeft');
    expect(_phase(), GameSessionPhase.playing);
    await _tap(tester, 'mergePause');
    expect(_phase(), GameSessionPhase.paused);
    for (final k in [
      'mergeLeft',
      'mergeRight',
      'mergeUp',
      'mergeDown',
      'mergeUndo',
      'mergeNewGame',
    ]) {
      expect(_enabled(tester, k), isFalse, reason: k);
    }
    Get.find<GameSessionController>().resume(GamePauseReason.user);
    await _settle(tester);
    for (final k in [
      'mergeLeft',
      'mergeRight',
      'mergeUp',
      'mergeDown',
      'mergeUndo',
      'mergeNewGame',
    ]) {
      expect(_enabled(tester, k), isTrue, reason: k);
    }
  });

  testWidgets('Restart in the pause menu begins a new run', (tester) async {
    await _seed([2, 2, 4, ...List.filled(13, 0)], runId: 2);
    await tester.pumpWidget(_wrap());
    await _settle(tester);
    await _tap(tester, 'mergeLeft');
    await _tap(tester, 'mergePause');
    // The panel scales in; its buttons take taps only after that finishes.
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Paused'), findsOneWidget);
    await tester.tap(
      find
          .descendant(
            of: find.byType(PauseOverlay),
            matching: find.ancestor(
              of: find.text('Restart'),
              matching: find.byType(CommonButton),
            ),
          )
          .first,
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Moves 0'), findsOneWidget);
    expect(_phase(), GameSessionPhase.ready);
    expect(_saved()['runId'], 3);
  });

  testWidgets('the board label names the biggest tile', (tester) async {
    final handle = tester.ensureSemantics();
    await _seed([8, 2, ...List.filled(14, 0)]);
    await tester.pumpWidget(_wrap());
    await _settle(tester);
    expect(
      find.bySemanticsLabel(RegExp('Board, biggest tile 8')),
      findsOneWidget,
    );
    handle.dispose();
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('fits a small landscape phone at $scale text', (tester) async {
      tester.view.physicalSize = const Size(568, 320);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: const Size(568, 320),
            textScaler: TextScaler.linear(scale),
          ),
          child: _wrap(),
        ),
      );
      await _settle(tester);
      expect(tester.takeException(), isNull);
    });
  }
}
