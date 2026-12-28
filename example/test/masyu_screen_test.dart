import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';
import 'package:roy_casual_kit_example/screens/mini_game_hub_screen.dart';
import 'package:roy_casual_kit_example/screens/masyu_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/leak_tracking.dart';

const _key = 'masyu_save_v1';

Widget _wrap(Widget screen, {double scale = 1, bool rtl = false}) =>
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
          child: TickerMode(enabled: false, child: child!),
        ),
      ),
      home: screen,
    );

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(Key(key));
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pump(const Duration(milliseconds: 250));
}

Future<void> _store(Object? h, Object? v, {Object? seed = 1}) =>
    StorageService.to.setString(
      _key,
      jsonEncode({'schemaVersion': 1, 'seed': seed, 'h': h, 'v': v}),
    );

Map<String, Object?> _saved() =>
    (jsonDecode(StorageService.to.getString(_key)!) as Map)
        .cast<String, Object?>();

void main() {
  enableLeakTracking(ignoredNotDisposed: getxRouteLeaks);
  final puzzle = MasyuGenerator.generate(size: 5, seed: 1).value!;
  final h = [
    for (var i = 0; i < 20; i++)
      puzzle.solution.horizontal[GridPoint(i % 4, i ~/ 4)],
  ];
  final v = [
    for (var i = 0; i < 20; i++)
      puzzle.solution.vertical[GridPoint(i % 5, i ~/ 5)],
  ];
  final hOn = h.indexOf(true);
  final hOff = h.indexOf(false);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    Get.put(
      StorageService(await SharedPreferences.getInstance()),
      permanent: true,
    );
  });
  tearDown(Get.reset);

  testWidgets('draws exactly the circles of the puzzle, black and white', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const MasyuScreen(seed: 1)));
    await tester.pump();
    final kinds = [
      for (var i = 0; i < 25; i++) puzzle.circles[GridPoint(i % 5, i ~/ 5)],
    ];
    Iterable<BoxDecoration> circles() => tester
        .widgetList<DecoratedBox>(
          find.descendant(
            of: find.byKey(const Key('masyuBoard')),
            matching: find.byType(DecoratedBox),
          ),
        )
        .map((b) => b.decoration)
        .whereType<BoxDecoration>()
        .where((d) => d.shape == BoxShape.circle && d.border != null);
    expect(circles().length, kinds.where((k) => k != 0).length);
    expect(
      circles().where((d) => d.color == NeonTheme.ink).length,
      kinds.where((k) => k == Masyu.black).length,
    );
    expect(
      circles().where((d) => d.color == NeonTheme.card).length,
      kinds.where((k) => k == Masyu.white).length,
    );
  });

  testWidgets('toggles an edge, saves, restores and clears', (tester) async {
    await tester.pumpWidget(_wrap(const MasyuScreen(seed: 1)));
    await tester.pump();
    expect(StorageService.to.getString(_key), isNull);
    await _tap(tester, 'masyuH$hOff');
    expect((_saved()['h'] as List)[hOff], 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_wrap(const MasyuScreen(seed: 1)));
    await tester.pump();
    await _tap(tester, 'masyuV3');
    expect((_saved()['h'] as List)[hOff], 1, reason: 'restored after remount');
    expect((_saved()['v'] as List)[3], 1);
    await _tap(tester, 'masyuH$hOff');
    expect((_saved()['h'] as List)[hOff], 0);
  });

  testWidgets('check says issues first, solved after the real loop', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const MasyuScreen(seed: 1)));
    await tester.pump();
    await _tap(tester, 'masyuCheck');
    expect(find.byKey(const Key('masyuIssues')), findsOneWidget);
    for (var i = 0; i < 20; i++) {
      if (h[i]) await _tap(tester, 'masyuH$i');
      if (v[i]) await _tap(tester, 'masyuV$i');
    }
    await _tap(tester, 'masyuCheck');
    expect(find.byKey(const Key('masyuSolved')), findsOneWidget);
    expect(find.byKey(const Key('masyuIssues')), findsNothing);
    await _tap(tester, 'masyuH$hOn');
    expect(
      find.byKey(const Key('masyuSolved')),
      findsNothing,
      reason: 'edit clears the verdict',
    );
    await _tap(tester, 'masyuCheck');
    expect(find.byKey(const Key('masyuIssues')), findsOneWidget);
  });

  testWidgets('new puzzle clears the drawing and persists the seed', (
    tester,
  ) async {
    await _store(
      [for (final b in h) b ? 1 : 0],
      [for (final b in v) b ? 1 : 0],
    );
    await tester.pumpWidget(_wrap(const MasyuScreen(seed: 1)));
    await tester.pump();
    await _tap(tester, 'masyuNew');
    expect(_saved()['seed'], 1);
    expect(_saved()['h'], List.filled(20, 0));
    expect(_saved()['v'], List.filled(20, 0));
  });

  final ok = List.filled(20, 0);
  for (final bad in <(Object?, Object?, Object?)>[
    ('bad', ok, ok),
    (1, [1], ok),
    (1, ok, [1]),
    (1, List.filled(20, 2), ok),
    (1, ok, List.filled(20, null)),
    (1, 'text', ok),
    (1, null, null),
  ]) {
    testWidgets('rejects corrupt save $bad', (tester) async {
      await _store(bad.$2, bad.$3, seed: bad.$1);
      await tester.pumpWidget(_wrap(const MasyuScreen(seed: 1)));
      await tester.pump();
      await _tap(tester, 'masyuH0');
      expect(_saved()['h'], [1, ...List.filled(19, 0)]);
      expect(_saved()['v'], ok);
      expect(tester.takeException(), isNull);
    });
  }

  for (final viewport in [
    const Size(320, 568),
    const Size(568, 320),
    const Size(640, 320),
  ]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('viewport $viewport scale=$scale RTL', (tester) async {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          _wrap(const MasyuScreen(seed: 1), scale: scale, rtl: true),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        final r = tester.getRect(find.byKey(const Key('masyuBoard')));
        expect(r.left, greaterThanOrEqualTo(0));
        expect(r.right, lessThanOrEqualTo(viewport.width));
        await _tap(tester, 'masyuH$hOn');
        await _tap(tester, 'masyuCheck');
        expect(find.byKey(const Key('masyuIssues')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('every edge is reachable and big enough to tap', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_wrap(const MasyuScreen(seed: 1)));
    await tester.pump();
    for (var i = 0; i < 20; i++) {
      for (final k in ['masyuH$i', 'masyuV$i']) {
        final size = tester.getSize(find.byKey(Key(k)));
        expect(size.shortestSide, greaterThanOrEqualTo(32), reason: k);
        expect(size.longestSide, greaterThanOrEqualTo(24), reason: k);
      }
    }
  });

  testWidgets('hub opens the demo', (tester) async {
    await tester.pumpWidget(_wrap(const MiniGameHubScreen()));
    await tester.pump();
    await _tap(tester, 'hubMasyu');
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('masyuBoard')), findsOneWidget);
  });
}
