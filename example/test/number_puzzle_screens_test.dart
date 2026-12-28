import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';
import 'package:roy_casual_kit_example/screens/futoshiki_screen.dart';
import 'package:roy_casual_kit_example/screens/kakuro_screen.dart';
import 'package:roy_casual_kit_example/screens/mini_game_hub_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/leak_tracking.dart';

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

Future<void> _store(String key, List<Object?> cells, {Object? seed = 1}) =>
    StorageService.to.setString(
      key,
      jsonEncode({'schemaVersion': 1, 'seed': seed, 'board': cells}),
    );

void main() {
  enableLeakTracking(ignoredNotDisposed: const {'ValueNotifier<String?>': 2, 'CurvedAnimation': 4});
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    Get.put(
      StorageService(await SharedPreferences.getInstance()),
      permanent: true,
    );
  });
  tearDown(Get.reset);

  for (final game in ['futo', 'kakuro']) {
    final isFuto = game == 'futo';
    final screen = isFuto
        ? const FutoshikiScreen(seed: 1)
        : const KakuroScreen(seed: 1);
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
    final fixed = start.indexWhere((v) => v != 0);
    final saveKey = '${game}_save_v1';
    String cellText(WidgetTester tester, int i) => tester
        .widget<Text>(
          find.descendant(
            of: find.byKey(Key('${game}Cell$i')),
            matching: find.byType(Text),
          ),
        )
        .data!;

    group(game, () {
      testWidgets('initial givens, editing, erase, save and restore', (
        tester,
      ) async {
        await tester.pumpWidget(_wrap(screen));
        await tester.pump();
        for (var i = 0; i < 16; i++) {
          expect(cellText(tester, i), start[i] == 0 ? '' : '${start[i]}');
        }
        await _tap(tester, '${game}Key1');
        expect(StorageService.to.getString(saveKey), isNull);
        await _tap(tester, '${game}Cell$empty');
        await _tap(tester, '${game}Key${answer[empty]}');
        expect(cellText(tester, empty), '${answer[empty]}');
        final saved = jsonDecode(StorageService.to.getString(saveKey)!) as Map;
        expect((saved['board'] as List)[empty], answer[empty]);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(_wrap(screen));
        await tester.pump();
        expect(cellText(tester, empty), '${answer[empty]}');
        await _tap(tester, '${game}Cell$empty');
        await _tap(tester, '${game}Erase');
        expect(cellText(tester, empty), '');
        if (fixed != -1) {
          await _tap(tester, '${game}Cell$fixed');
          await _tap(tester, '${game}Key1');
          expect(cellText(tester, fixed), '${start[fixed]}');
        }
      });

      testWidgets('check reports incomplete, solved, then clears on edit', (
        tester,
      ) async {
        await _store(saveKey, answer);
        await tester.pumpWidget(_wrap(screen));
        await tester.pump();
        await _tap(tester, '${game}Check');
        expect(find.byKey(Key('${game}Solved')), findsOneWidget);
        await _tap(tester, '${game}Cell$empty');
        await _tap(tester, '${game}Erase');
        expect(find.byKey(Key('${game}Solved')), findsNothing);
        await _tap(tester, '${game}Check');
        expect(find.byKey(Key('${game}Issues')), findsOneWidget);
      });

      testWidgets('new puzzle resets progress and persists seed', (
        tester,
      ) async {
        await _store(saveKey, answer);
        await tester.pumpWidget(_wrap(screen));
        await tester.pump();
        await _tap(tester, '${game}New');
        expect(cellText(tester, empty), '');
        final saved = jsonDecode(StorageService.to.getString(saveKey)!) as Map;
        expect(saved['seed'], 1);
        expect(saved['board'], start);
      });

      for (final bad in <(Object?, List<Object?>)>[
        ('bad', answer),
        (1, [1]),
        (1, List.filled(16, null)),
        (1, List.filled(16, 10)),
        (1, List.filled(16, -1)),
        if (fixed != -1) (1, List.filled(16, 0)),
      ]) {
        testWidgets('rejects corrupt save $bad', (tester) async {
          await _store(saveKey, bad.$2, seed: bad.$1);
          await tester.pumpWidget(_wrap(screen));
          await tester.pump();
          for (var i = 0; i < 16; i++) {
            expect(cellText(tester, i), start[i] == 0 ? '' : '${start[i]}');
          }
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
            await tester.pumpWidget(_wrap(screen, scale: scale, rtl: true));
            await tester.pump();
            expect(tester.takeException(), isNull);
            final r = tester.getRect(find.byKey(Key('${game}Board')));
            expect(r.left, greaterThanOrEqualTo(0));
            expect(r.right, lessThanOrEqualTo(viewport.width));
            await _tap(tester, '${game}Cell$empty');
            await _tap(tester, '${game}Key1');
            await _tap(tester, '${game}Check');
            expect(find.byKey(Key('${game}Issues')), findsOneWidget);
            expect(tester.takeException(), isNull);
          });
        }
      }

      testWidgets('hub opens demo', (tester) async {
        await tester.pumpWidget(_wrap(const MiniGameHubScreen()));
        await tester.pump();
        await _tap(tester, isFuto ? 'hubFutoshiki' : 'hubKakuro');
        await tester.pump(const Duration(seconds: 1));
        expect(find.byKey(Key('${game}Board')), findsOneWidget);
      });
    });
  }
}
