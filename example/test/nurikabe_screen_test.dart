import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';
import 'package:roy_casual_kit_example/screens/nurikabe_screen.dart';
import 'package:roy_casual_kit_example/screens/mini_game_hub_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/leak_tracking.dart';

const _key = 'nurikabe_save_v1';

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

Future<void> _store(Object? shaded, {Object? seed = 1}) =>
    StorageService.to.setString(
      _key,
      jsonEncode({'schemaVersion': 1, 'seed': seed, 'sea': shaded}),
    );

void main() {
  enableLeakTracking(ignoredNotDisposed: getxRouteLeaks);
  final puzzle = NurikabeGenerator.generate(size: 5, seed: 1).value!;
  final answer = [
    for (var i = 0; i < 25; i++)
      puzzle.solution[GridPoint(i % 5, i ~/ 5)] ? 1 : 0,
  ];
  final dark = answer.indexOf(1);
  final numbered = [
    for (var i = 0; i < 25; i++)
      if (puzzle.clues[GridPoint(i % 5, i ~/ 5)] > 0) i,
  ];
  final light = [
    for (var i = 0; i < 25; i++)
      if (answer[i] == 0 && !numbered.contains(i)) i,
  ].first;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    Get.put(
      StorageService(await SharedPreferences.getInstance()),
      permanent: true,
    );
  });
  tearDown(Get.reset);

  testWidgets('shows the numbers, toggles, saves and restores', (tester) async {
    await tester.pumpWidget(_wrap(const NurikabeScreen(seed: 1)));
    await tester.pump();
    for (var i = 0; i < 25; i++) {
      final clue = puzzle.clues[GridPoint(i % 5, i ~/ 5)];
      final text = tester.widget<Text>(
        find.descendant(
          of: find.byKey(Key('nuriCell$i')),
          matching: find.byType(Text),
        ),
      );
      expect(text.data, clue > 0 ? '$clue' : '');
    }
    expect(StorageService.to.getString(_key), isNull);
    await _tap(tester, 'nuriCell$dark');
    var saved = jsonDecode(StorageService.to.getString(_key)!) as Map;
    expect((saved['sea'] as List)[dark], 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_wrap(const NurikabeScreen(seed: 1)));
    await tester.pump();
    await _tap(tester, 'nuriCell$dark');
    saved = jsonDecode(StorageService.to.getString(_key)!) as Map;
    expect((saved['sea'] as List)[dark], 0, reason: 'restored, then cleared');
  });

  testWidgets('a numbered cell cannot be shaded', (tester) async {
    await tester.pumpWidget(_wrap(const NurikabeScreen(seed: 1)));
    await tester.pump();
    await _tap(tester, 'nuriCell${numbered.first}');
    expect(StorageService.to.getString(_key), isNull);
    await _tap(tester, 'nuriCheck');
    expect(find.byKey(const Key('nuriIssues')), findsOneWidget);
  });

  testWidgets('check says issues first, solved after the real solution', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const NurikabeScreen(seed: 1)));
    await tester.pump();
    await _tap(tester, 'nuriCheck');
    expect(find.byKey(const Key('nuriIssues')), findsOneWidget);
    expect(find.byKey(const Key('nuriSolved')), findsNothing);
    for (var i = 0; i < 25; i++) {
      if (answer[i] == 1) await _tap(tester, 'nuriCell$i');
    }
    await _tap(tester, 'nuriCheck');
    expect(find.byKey(const Key('nuriSolved')), findsOneWidget);
    await _tap(tester, 'nuriCell$light');
    expect(
      find.byKey(const Key('nuriSolved')),
      findsNothing,
      reason: 'edit clears the verdict',
    );
    await _tap(tester, 'nuriCheck');
    expect(find.byKey(const Key('nuriIssues')), findsOneWidget);
  });

  testWidgets('new puzzle clears the shading and persists the seed', (
    tester,
  ) async {
    await _store(answer);
    await tester.pumpWidget(_wrap(const NurikabeScreen(seed: 1)));
    await tester.pump();
    await _tap(tester, 'nuriNew');
    final saved = jsonDecode(StorageService.to.getString(_key)!) as Map;
    expect(saved['seed'], 1);
    expect(saved['sea'], List.filled(25, 0));
  });

  for (final bad in <(Object?, Object?)>[
    ('bad', answer),
    (1, [1]),
    (1, List.filled(25, 2)),
    (1, List.filled(25, null)),
    (1, 'text'),
    (1, [for (var i = 0; i < 25; i++) i == numbered.first ? 1 : 0]),
  ]) {
    testWidgets('rejects corrupt save $bad', (tester) async {
      await _store(bad.$2, seed: bad.$1);
      await tester.pumpWidget(_wrap(const NurikabeScreen(seed: 1)));
      await tester.pump();
      await _tap(tester, 'nuriCell$light');
      final saved = jsonDecode(StorageService.to.getString(_key)!) as Map;
      expect(saved['sea'], [for (var i = 0; i < 25; i++) i == light ? 1 : 0]);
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
          _wrap(const NurikabeScreen(seed: 1), scale: scale, rtl: true),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        final r = tester.getRect(find.byKey(const Key('nuriBoard')));
        expect(r.left, greaterThanOrEqualTo(0));
        expect(r.right, lessThanOrEqualTo(viewport.width));
        await _tap(tester, 'nuriCell$dark');
        await _tap(tester, 'nuriCheck');
        expect(find.byKey(const Key('nuriIssues')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('hub opens the demo', (tester) async {
    await tester.pumpWidget(_wrap(const MiniGameHubScreen()));
    await tester.pump();
    await _tap(tester, 'hubNurikabe');
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('nuriBoard')), findsOneWidget);
  });
}
