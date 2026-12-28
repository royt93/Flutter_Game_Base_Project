import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';
import 'package:roy_casual_kit_example/screens/minesweeper_screen.dart';
import 'package:roy_casual_kit_example/screens/mini_game_hub_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/leak_tracking.dart';

const _key = 'minesweeper_save_v1';
MinesweeperEngine _engine() =>
    (MinesweeperEngine.create(width: 9, height: 9, mines: 10, seed: 1)
            as SdkSuccess<MinesweeperEngine>)
        .value;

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
      home: home ?? const MinesweeperScreen(seed: 1),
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

Future<void> _seedSave(Map<String, Object?> game) => StorageService.to
    .setString(_key, jsonEncode({...game, 'schemaVersion': 1}));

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

  testWidgets('fresh board and mode toggle flag without placing mines', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    expect(find.byKey(const Key('mineBoard')), findsOneWidget);
    expect(find.text('Mines remaining: 10'), findsOneWidget);
    expect(find.byKey(const Key('mineResult')), findsNothing);
    await _tap(tester, 'mineFlagMode');
    await _tap(tester, 'mineCell0');
    expect(_saved()['flags'], [0]);
    expect(_saved()['mines'], isNull);
    expect(find.text('Mines remaining: 9'), findsOneWidget);
    await _tap(tester, 'mineCell0');
    expect(_saved()['flags'], isEmpty);
  });

  testWidgets('opening persists, remount restores, restart clears', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'mineCell40');
    final saved = _saved();
    expect(saved['revealed'], isNotEmpty);
    expect((saved['mines'] as List).contains(40), isFalse);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'mineFlagMode');
    // Toggling a mode cannot change the restored board.
    expect(_saved()['revealed'], saved['revealed']);
    await _tap(tester, 'mineRestart');
    expect(_saved()['revealed'], isEmpty);
    expect(_saved()['mines'], isNull);
    expect(
      tester.widget<CommonButton>(find.byKey(const Key('mineFlagMode'))).label,
      'Mode: open',
    );
  });

  testWidgets('tapping an open number chords and persists loss', (
    tester,
  ) async {
    final game = _engine().toJson();
    await _seedSave({
      ...game,
      'mines': [0, 2, 8, 18, 20, 26, 54, 56, 72, 80],
      'revealed': [10],
      'flags': [9, 11, 19, 1],
    });
    // Cell 10 touches mines 0, 2, 18, 20: four deliberately wrong flags.
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'mineCell10');
    expect(find.text('Mine hit!'), findsOneWidget);
    expect(_saved()['exploded'], isNotNull);
    final before = jsonEncode(_saved());
    await _tap(tester, 'mineCell20');
    expect(jsonEncode(_saved()), before);
  });

  testWidgets('a nearly won save can finish and restore as won', (
    tester,
  ) async {
    final e = _engine();
    e.reveal(const GridPoint(4, 4));
    final game = e.toJson();
    final mines = (game['mines'] as List).cast<int>().toSet();
    final last = List.generate(
      81,
      (i) => i,
    ).firstWhere((i) => !mines.contains(i));
    await _seedSave({
      ...game,
      'revealed': [
        for (var i = 0; i < 81; i++)
          if (!mines.contains(i) && i != last) i,
      ],
    });
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'mineCell$last');
    expect(find.text('All safe cells opened!'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await tester.pumpWidget(_wrap());
    await tester.pump();
    expect(find.text('All safe cells opened!'), findsOneWidget);
  });

  testWidgets('malformed settings and invalid saves fall back safely', (
    tester,
  ) async {
    for (final bad in [
      {'seed': 'not an integer'},
      {..._engine().toJson(), 'width': 5},
      {
        ..._engine().toJson(),
        'revealed': [100],
      },
    ]) {
      await _seedSave(bad);
      await tester.pumpWidget(_wrap());
      await tester.pump();
      expect(find.text('Mines remaining: 10'), findsOneWidget);
      expect(find.byKey(const Key('mineResult')), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }
  });

  testWidgets('cell semantics identify position and state', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_wrap());
    await tester.pump();
    final cell = find.bySemanticsLabel('Row 1, column 1: Hidden');
    expect(cell, findsOneWidget);
    final node = tester.getSemantics(cell);
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    tester.semantics.performAction(
      find.semantics.byLabel('Row 1, column 1: Hidden'),
      SemanticsAction.tap,
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect((_saved()['revealed'] as List).contains(0), isTrue);
    semantics.dispose();
  });

  testWidgets(
    'small landscape with RTL and large text scrolls without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(568, 320);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(_wrap(rtl: true, scale: 2));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      await _tap(tester, 'mineCell80');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('the whole board fits the width on every screen shape', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    for (final size in const [
      Size(320, 568),
      Size(360, 800),
      Size(411, 891),
      Size(600, 960),
      Size(820, 1180),
      Size(568, 320),
      Size(896, 414),
      Size(1280, 800),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(_wrap());
      await tester.pump(const Duration(milliseconds: 300));
      final board = tester.getRect(find.byKey(const Key('mineBoard')));
      final reason = '$size board $board';
      expect(board.left, greaterThanOrEqualTo(0), reason: reason);
      expect(board.right, lessThanOrEqualTo(size.width), reason: reason);
      final cell = board.width / 9;
      expect(cell, inInclusiveRange(24, 48), reason: reason);
      expect(tester.takeException(), isNull, reason: reason);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }
  });

  testWidgets('the board stays put when the result line appears', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_wrap());
    await tester.pump();
    final before = tester.getTopLeft(find.byKey(const Key('mineBoard')));
    final e = _engine();
    e.reveal(const GridPoint(4, 4));
    final game = e.toJson();
    final mine = (game['mines'] as List).cast<int>().first;
    await _tap(tester, 'mineCell${mine == 40 ? 0 : 40}');
    await _tap(tester, 'mineRestart');
    await _seedSave({
      ...game,
      'revealed': [mine],
      'exploded': mine,
    });
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await tester.pumpWidget(_wrap());
    await tester.pump();
    expect(find.byKey(const Key('mineResult')), findsOneWidget);
    expect(tester.getTopLeft(find.byKey(const Key('mineBoard'))), before);
  });

  testWidgets('a very narrow window keeps cells tappable and scrolls', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    for (final size in const [
      Size(240, 800),
      Size(200, 700),
      Size(300, 200),
      Size(360, 200),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(_wrap());
      await tester.pump(const Duration(milliseconds: 300));
      final board = tester.getRect(find.byKey(const Key('mineBoard')));
      final reason = '$size board $board';
      expect(tester.takeException(), isNull, reason: reason);
      // A cell is never smaller than 24, however narrow the window.
      expect(board.width / 9, greaterThanOrEqualTo(24), reason: reason);
      // The controls must stay usable: not squeezed beside the board.
      final button = tester.getRect(find.byKey(const Key('mineFlagMode')));
      expect(button.width, greaterThanOrEqualTo(120), reason: reason);
      expect(button.top, lessThan(board.top), reason: reason);
      // A board wider than the window can be scrolled sideways to reach the
      // last column.
      if (board.right > size.width) {
        await tester.ensureVisible(find.byKey(const Key('mineBoard')));
        await tester.pump();
        await tester.drag(
          find.byKey(const Key('mineBoard')),
          Offset(-(board.right - size.width + 40), 0),
        );
        await tester.pump();
        expect(
          tester.getRect(find.byKey(const Key('mineBoard'))).right,
          lessThanOrEqualTo(size.width + 0.5),
          reason: '$reason after scrolling',
        );
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }
  });

  testWidgets('taps that change nothing do not write the save again', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'mineCell40');
    await StorageService.to.setString(_key, 'SENTINEL');
    // An open cell chords, but with no flags it cannot match: nothing changes.
    await _tap(tester, 'mineCell40');
    expect(StorageService.to.getString(_key), 'SENTINEL');
    await _tap(tester, 'mineFlagMode');
    await _tap(tester, 'mineCell40'); // flagging an open cell does nothing
    expect(StorageService.to.getString(_key), 'SENTINEL');
  });

  testWidgets('the board stays put for either message at the largest text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    double top() =>
        tester.getTopLeft(find.byKey(const Key('mineBoard'))).dy +
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .pixels;
    await tester.pumpWidget(_wrap(scale: 2));
    await tester.pump();
    final before = top();
    // A won game: every safe cell open.
    final e = _engine()..reveal(const GridPoint(4, 4));
    final game = e.toJson();
    final mines = (game['mines'] as List).cast<int>().toSet();
    await _seedSave({
      ...game,
      'revealed': [
        for (var i = 0; i < 81; i++)
          if (!mines.contains(i)) i,
      ],
    });
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await tester.pumpWidget(_wrap(scale: 2));
    await tester.pump();
    expect(find.text('All safe cells opened!'), findsOneWidget);
    expect(top(), before);
    // A lost game.
    final mine = mines.first;
    await _seedSave({
      ...game,
      'revealed': [mine],
      'exploded': mine,
    });
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await tester.pumpWidget(_wrap(scale: 2));
    await tester.pump();
    expect(find.text('Mine hit!'), findsOneWidget);
    expect(top(), before);
  });

  testWidgets('hub opens minesweeper', (tester) async {
    await tester.pumpWidget(_wrap(home: const MiniGameHubScreen()));
    await tester.pump();
    await _tap(tester, 'hubMinesweeper');
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(MinesweeperScreen), findsOneWidget);
  });
}
