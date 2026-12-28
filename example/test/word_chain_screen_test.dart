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
import 'package:roy_casual_kit_example/screens/mini_game_hub_screen.dart';
import 'package:roy_casual_kit_example/screens/word_chain_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/leak_tracking.dart';

const _key = 'word_chain_save_v1';

// The board, written out again on purpose (cell i = row i ~/ 4, column i % 4):
//   h t r e
//   c s a c
//   t e n r
//   i b a e
const _board = 'htrecsactenribae';

// Chains of cell numbers that spell a word on that board. Each was found by a
// separate brute-force search over the board, not read back from the screen.
const _tea = [8, 9, 6];
const _art = [6, 2, 1];
const _earth = [3, 6, 2, 1, 0];
const _race = [2, 6, 7, 3];
const _cane = [7, 6, 10, 9];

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
      home: home ?? const WordChainScreen(),
    );

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(Key(key));
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _chain(WidgetTester tester, List<int> cells) async {
  for (final c in cells) {
    await _tap(tester, 'wordCell$c');
  }
}

String _current(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('wordCurrent'))).data!;

List<String> _chips(WidgetTester tester) => [
  for (final c in tester.widgetList<Chip>(find.byType(Chip)))
    (c.label as Text).data!,
];

Map<String, dynamic> _saved() =>
    jsonDecode(StorageService.to.getString(_key)!) as Map<String, dynamic>;

Future<void> _seedSave(Map<String, Object?> data) => StorageService.to
    .setString(_key, jsonEncode({...data, 'schemaVersion': 1}));

Map<String, Object?> _goodSave({
  List<int> path = const [],
  List<String> found = const [],
}) => {
  'width': 4,
  'height': 4,
  'cells': _board.split(''),
  'minLength': 3,
  'directions': 8,
  'path': path,
  'found': found,
};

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

  testWidgets('the board shows the letters and nothing is found yet', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    for (var i = 0; i < 16; i++) {
      expect(
        tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(Key('wordCell$i')),
                matching: find.byType(Text),
              ),
            )
            .data,
        _board[i].toUpperCase(),
      );
    }
    expect(find.text('Found: 0'), findsOneWidget);
    expect(_chips(tester), isEmpty);
    expect(StorageService.to.getString(_key), isNull);
  });

  testWidgets('a chain of touching letters spells the word as you tap', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _chain(tester, _tea);
    expect(_current(tester), 'TEA');
    expect(_saved()['path'], _tea);
  });

  testWidgets('Submit accepts a word of the list and clears the chain', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _chain(tester, _tea);
    await _tap(tester, 'wordSubmit');
    expect(find.byKey(const Key('wordAccepted')), findsOneWidget);
    expect(_chips(tester), ['TEA']);
    expect(find.text('Found: 1'), findsOneWidget);
    expect(_current(tester), isNot('TEA'));
    expect(_saved()['found'], ['tea']);
    expect(_saved()['path'], isEmpty);
  });

  testWidgets('a longer word and a second word both count', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    for (final (cells, word) in [(_earth, 'EARTH'), (_race, 'RACE')]) {
      await _chain(tester, cells);
      await _tap(tester, 'wordSubmit');
      expect(_chips(tester), contains(word));
    }
    expect(find.text('Found: 2'), findsOneWidget);
  });

  testWidgets('a word found twice is refused the second time', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _chain(tester, _art);
    await _tap(tester, 'wordSubmit');
    await _chain(tester, _art);
    await _tap(tester, 'wordSubmit');
    expect(find.byKey(const Key('wordAgain')), findsOneWidget);
    expect(find.text('Found: 1'), findsOneWidget);
    expect(_current(tester), 'ART'); // the chain stays so it can be changed
  });

  testWidgets('letters that are not a word are refused and kept', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _chain(tester, [0, 1, 2]); // H T R
    await _tap(tester, 'wordSubmit');
    expect(find.byKey(const Key('wordUnknown')), findsOneWidget);
    expect(_current(tester), 'HTR');
    expect(find.text('Found: 0'), findsOneWidget);
  });

  testWidgets('a chain shorter than three letters is too short', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'wordSubmit'); // empty chain
    expect(find.byKey(const Key('wordShort')), findsOneWidget);
    expect(find.text('Too short: use at least 3 letters'), findsOneWidget);
    await _chain(tester, [8, 9]); // T E, a word-like start but only two
    await _tap(tester, 'wordSubmit');
    expect(find.byKey(const Key('wordShort')), findsOneWidget);
  });

  testWidgets('a letter that does not touch the last one is ignored', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _tap(tester, 'wordCell0');
    await _tap(tester, 'wordCell15'); // far corner
    expect(_current(tester), 'H');
    expect(_saved()['path'], [0]);
    await _tap(tester, 'wordCell4'); // touching
    expect(_current(tester), 'HC');
  });

  testWidgets('a refused tap or submit changes nothing and saves nothing', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _chain(tester, [0, 1, 2]); // H T R
    await _tap(tester, 'wordSubmit');
    expect(find.byKey(const Key('wordUnknown')), findsOneWidget);
    await StorageService.to.setString(_key, 'SENTINEL');
    await _tap(tester, 'wordCell15'); // does not touch R
    expect(StorageService.to.getString(_key), 'SENTINEL');
    expect(find.byKey(const Key('wordUnknown')), findsOneWidget);
    await _tap(tester, 'wordSubmit'); // refused again
    expect(StorageService.to.getString(_key), 'SENTINEL');
    await _tap(tester, 'wordCell0'); // a cell already in the chain, not last
    expect(StorageService.to.getString(_key), 'SENTINEL');
  });

  testWidgets('chosen cells are coloured', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    Color? colour(int i) => tester
        .widget<Material>(
          find
              .ancestor(
                of: find.byKey(Key('wordCell$i')),
                matching: find.byType(Material),
              )
              .first,
        )
        .color;
    expect(colour(8), NeonTheme.cardAlt);
    await _tap(tester, 'wordCell8');
    expect(colour(8), NeonTheme.cyan);
    expect(colour(9), NeonTheme.cardAlt);
    await _tap(tester, 'wordCell8'); // step back
    expect(colour(8), NeonTheme.cardAlt);
  });

  testWidgets('tapping the last letter again steps back', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _chain(tester, _tea);
    await _tap(tester, 'wordCell6');
    expect(_current(tester), 'TE');
    expect(_saved()['path'], [8, 9]);
  });

  testWidgets('Clear drops the chain but keeps the found words', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _chain(tester, _tea);
    await _tap(tester, 'wordSubmit');
    await _chain(tester, _art);
    await _tap(tester, 'wordClear');
    expect(_current(tester), isNot('ART'));
    expect(_chips(tester), ['TEA']);
    expect(_saved()['path'], isEmpty);
  });

  testWidgets('the next edit clears the result message', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _chain(tester, [0, 1, 2]);
    await _tap(tester, 'wordSubmit');
    expect(find.byKey(const Key('wordUnknown')), findsOneWidget);
    await _tap(tester, 'wordCell2'); // step back
    expect(find.byKey(const Key('wordUnknown')), findsNothing);
  });

  testWidgets('a game in progress comes back after a restart', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _chain(tester, _tea);
    await _tap(tester, 'wordSubmit');
    await _chain(tester, [6, 2]); // A R, left unfinished
    final saved = StorageService.to.getString(_key);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await tester.pumpWidget(_wrap());
    await tester.pump();
    expect(_chips(tester), ['TEA']);
    expect(_current(tester), 'AR');
    expect(StorageService.to.getString(_key), saved);
  });

  testWidgets('a good save from outside is resumed', (tester) async {
    await _seedSave(_goodSave(path: [8, 9], found: ['art', 'tea']));
    await tester.pumpWidget(_wrap());
    await tester.pump();
    expect(_chips(tester), ['ART', 'TEA']);
    expect(_current(tester), 'TE');
  });

  testWidgets('bad or foreign saves fall back to an empty game', (
    tester,
  ) async {
    final good = _goodSave();
    for (final bad in <Map<String, Object?>>[
      {...good, 'cells': List.filled(16, 'x')},
      {...good, 'width': 5},
      {...good, 'minLength': 4},
      {...good, 'directions': 4},
      {
        ...good,
        'path': [0, 15],
      }, // does not touch
      {
        ...good,
        'path': [0, 0],
      }, // repeats a cell
      {
        ...good,
        'path': [99],
      },
      {
        ...good,
        'found': ['zzz'],
      }, // not in the list
      {
        ...good,
        'found': ['tea', 'tea'],
      },
      {...good, 'found': 'tea'},
      {...good, 'path': 'x'},
      {'unrelated': true},
    ]) {
      await _seedSave(bad);
      await tester.pumpWidget(_wrap());
      await tester.pump();
      expect(_chips(tester), isEmpty, reason: '$bad');
      expect(find.text('Found: 0'), findsOneWidget, reason: '$bad');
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
    expect(find.bySemanticsLabel('Row 3, column 1: T'), findsOneWidget);
    tester.semantics.performAction(
      find.semantics.byLabel('Row 3, column 1: T'),
      SemanticsAction.tap,
    );
    await tester.pump();
    final chosen = find.bySemanticsLabel('Row 3, column 1: T, chosen');
    expect(chosen, findsOneWidget);
    expect(
      tester
          .getSemantics(chosen)
          .getSemanticsData()
          .hasFlag(SemanticsFlag.isSelected),
      isTrue,
    );
    semantics.dispose();
  });

  testWidgets('the board stays put when a letter or a message appears', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_wrap());
    await tester.pump();
    double top() =>
        tester.getTopLeft(find.byKey(const Key('wordBoard'))).dy +
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .pixels;
    final before = top();
    await _tap(tester, 'wordCell0'); // the first letter appears
    expect(top(), before);
    await _tap(tester, 'wordSubmit'); // a message appears
    expect(find.byKey(const Key('wordShort')), findsOneWidget);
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
      final board = tester.getRect(find.byKey(const Key('wordBoard')));
      expect(board.width / 4, greaterThanOrEqualTo(40), reason: '$size');
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }
  });

  testWidgets('the board reads left to right in a right-to-left app', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(rtl: true));
    await tester.pump();
    expect(
      tester.getTopLeft(find.byKey(const Key('wordCell0'))).dx,
      lessThan(tester.getTopLeft(find.byKey(const Key('wordCell1'))).dx),
    );
  });

  testWidgets('a cane chain spells CANE', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.pump();
    await _chain(tester, _cane);
    expect(_current(tester), 'CANE');
    await _tap(tester, 'wordSubmit');
    expect(_chips(tester), ['CANE']);
  });

  testWidgets('the hub opens the word chain', (tester) async {
    await tester.pumpWidget(_wrap(home: const MiniGameHubScreen()));
    await tester.pump();
    await _tap(tester, 'hubWordChain');
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(WordChainScreen), findsOneWidget);
  });
}
