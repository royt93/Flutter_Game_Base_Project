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
import 'package:roy_casual_kit_example/screens/block_puzzle_screen.dart';
import 'package:roy_casual_kit_example/screens/mini_game_hub_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/leak_tracking.dart';

const _key = 'block_puzzle_save_v1';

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
      home: home ?? const BlockPuzzleScreen(seed: 1),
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

// The seven shapes of the screen: 0 single, 1 and 2 dominoes, 3 and 4 triples,
// 5 square, 6 small L. Seed 1 deals the first hand below (worked out with the
// engine's own tests, which pin the SeededRandom recipe).
BlockPuzzleEngine _engine() {
  final shapes = <List<GridPoint>>[
    [const GridPoint(0, 0)],
    [const GridPoint(0, 0), const GridPoint(1, 0)],
    [const GridPoint(0, 0), const GridPoint(0, 1)],
    [const GridPoint(0, 0), const GridPoint(1, 0), const GridPoint(2, 0)],
    [const GridPoint(0, 0), const GridPoint(0, 1), const GridPoint(0, 2)],
    [
      const GridPoint(0, 0),
      const GridPoint(1, 0),
      const GridPoint(0, 1),
      const GridPoint(1, 1),
    ],
    [const GridPoint(0, 0), const GridPoint(0, 1), const GridPoint(1, 1)],
  ];
  return (BlockPuzzleEngine.create(width: 8, height: 8, pieces: shapes, seed: 1)
          as SdkSuccess<BlockPuzzleEngine>)
      .value;
}

Future<void> _seedSave(Map<String, Object?> game) => StorageService.to
    .setString(_key, jsonEncode({...game, 'schemaVersion': 1}));

int _slotPiece(int slot) => _engine().handPiece(slot)!;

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

  testWidgets('a fresh game shows an empty board and three pieces', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    expect(find.byKey(const Key('blockBoard')), findsOneWidget);
    for (var s = 0; s < 3; s++) {
      expect(find.byKey(Key('blockSlot$s')), findsOneWidget);
    }
    expect(find.text('Line streak: 0'), findsOneWidget);
    expect(find.byKey(const Key('blockResult')), findsNothing);
  });

  testWidgets('tapping a board cell with no piece chosen does nothing', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'blockCell0');
    expect(StorageService.to.getString(_key), isNull);
  });

  testWidgets('choose a piece, place it, and the game saves and restores', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'blockSlot0');
    await _tap(tester, 'blockCell0');
    final saved = _saved();
    expect((saved['cells'] as List).isNotEmpty, isTrue);
    expect((saved['hand'] as List).where((p) => p == null).length, 1);
    expect(saved['placements'], 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await tester.pumpWidget(_wrap());
    await tester.pump();
    expect(jsonEncode(_saved()), jsonEncode(saved));
    // The restored game kept the empty slot: choosing it again changes nothing.
    final before = StorageService.to.getString(_key);
    await _tap(tester, 'blockSlot0');
    await _tap(tester, 'blockCell9');
    expect(StorageService.to.getString(_key), before);
  });

  testWidgets('a placed piece leaves its slot unselected and empty', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'blockSlot0');
    bool flag(SemanticsFlag f) => tester
        .getSemantics(find.bySemanticsLabel('Piece 1'))
        .getSemanticsData()
        .hasFlag(f);
    expect(flag(SemanticsFlag.isSelected), isTrue);
    await _tap(tester, 'blockCell0');
    expect(flag(SemanticsFlag.isSelected), isFalse);
    expect(flag(SemanticsFlag.isEnabled), isFalse);
    semantics.dispose();
  });

  testWidgets('the board stays put when the game ends', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_wrap());
    await tester.pump();
    final before = tester.getTopLeft(find.byKey(const Key('blockBoard')));
    final cells = [
      for (var i = 0; i < 64; i++)
        if (i % 9 != 0) i,
    ];
    await _seedSave(
      _engine().toJson()
        ..['cells'] = cells
        ..['hand'] = [5, 5, 5]
        ..['placements'] = 0,
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await tester.pumpWidget(_wrap());
    await tester.pump();
    expect(find.byKey(const Key('blockResult')), findsOneWidget);
    expect(tester.getTopLeft(find.byKey(const Key('blockBoard'))), before);
  });

  testWidgets('an overlapping placement is refused and not saved', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'blockSlot0');
    await _tap(tester, 'blockCell0');
    final first = StorageService.to.getString(_key);
    await _tap(tester, 'blockSlot1');
    await _tap(tester, 'blockCell0'); // already covered by the first piece
    expect(StorageService.to.getString(_key), first);
  });

  testWidgets('a full row clears and the streak shows', (tester) async {
    // Cells 0..6 of row 0 filled, hand: single, single, single, so tapping
    // cell 7 completes row 0.
    final engine = _engine();
    final json = engine.toJson()
      ..['cells'] = [0, 1, 2, 3, 4, 5, 6]
      ..['hand'] = [0, 0, 0]
      ..['placements'] = 0;
    await _seedSave(json);
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'blockSlot0');
    await _tap(tester, 'blockCell7');
    expect(find.text('Line streak: 1'), findsOneWidget);
    expect(_saved()['cells'], isEmpty);
  });

  testWidgets('no piece fits: the result is shown and play stops', (
    tester,
  ) async {
    // 8x8 filled except one cell per row/column on the diagonal: no full line
    // and nothing but a single could fit; the hand holds a square.
    final cells = [
      for (var i = 0; i < 64; i++)
        if (i % 9 != 0) i,
    ];
    final json = _engine().toJson()
      ..['cells'] = cells
      ..['hand'] = [5, 5, 5]
      ..['placements'] = 0;
    await _seedSave(json);
    await tester.pumpWidget(_wrap());
    await tester.pump();
    expect(find.text('No piece fits. Game over.'), findsOneWidget);
    final before = StorageService.to.getString(_key);
    await _tap(tester, 'blockSlot0');
    await _tap(tester, 'blockCell0');
    expect(StorageService.to.getString(_key), before);
    await _tap(tester, 'blockRestart');
    expect(find.byKey(const Key('blockResult')), findsNothing);
    expect(_saved()['cells'], isEmpty);
  });

  testWidgets('bad saves fall back to a fresh game', (tester) async {
    for (final bad in [
      {'seed': 'x'},
      {..._engine().toJson(), 'width': 5},
      {
        ..._engine().toJson(),
        'cells': [99],
      },
      {
        ..._engine().toJson(),
        'hand': [null, null, null],
      },
    ]) {
      await _seedSave(bad);
      await tester.pumpWidget(_wrap());
      await tester.pump();
      expect(find.text('Line streak: 0'), findsOneWidget);
      expect(find.byKey(const Key('blockResult')), findsNothing);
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
    expect(find.bySemanticsLabel('Piece 1'), findsOneWidget);
    tester.semantics.performAction(
      find.semantics.byLabel('Piece 1'),
      SemanticsAction.tap,
    );
    await tester.pump();
    tester.semantics.performAction(
      find.semantics.byLabel('Row 1, column 1: Empty'),
      SemanticsAction.tap,
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect((_saved()['cells'] as List).contains(0), isTrue);
    semantics.dispose();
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
      (Size(240, 700), false, 1.0),
      (Size(200, 700), false, 1.0),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(_wrap(rtl: rtl, scale: scale));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull, reason: '$size rtl $rtl x$scale');
      final board = tester.getRect(find.byKey(const Key('blockBoard')));
      expect(board.width / 8, greaterThanOrEqualTo(24), reason: '$size');
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }
  });

  testWidgets('the hub opens the block puzzle', (tester) async {
    await tester.pumpWidget(_wrap(home: const MiniGameHubScreen()));
    await tester.pump();
    await _tap(tester, 'hubBlockPuzzle');
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(BlockPuzzleScreen), findsOneWidget);
  });

  test('the first hand of seed 1 uses valid shapes', () {
    for (var s = 0; s < 3; s++) {
      expect(_slotPiece(s), inInclusiveRange(0, 6));
    }
  });
}
