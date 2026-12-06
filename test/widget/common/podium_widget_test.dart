import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/presentation/widgets/common/leaderboard_list.dart';
import 'package:roy_casual_kit/presentation/widgets/common/podium_widget.dart';

import '../../support/viewport_sweep.dart';

Widget _wrap(
  Widget child, {
  TextDirection dir = TextDirection.ltr,
  bool reduceMotion = false,
  double textScale = 1,
}) => MaterialApp(
  builder: (context, c) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      disableAnimations: reduceMotion,
      textScaler: TextScaler.linear(textScale),
    ),
    child: Directionality(textDirection: dir, child: c!),
  ),
  home: Scaffold(
    body: Padding(padding: const EdgeInsets.all(16), child: child),
  ),
);

LeaderboardEntry _e(int rank, String name, String score) => LeaderboardEntry(
  rank: rank,
  name: name,
  score: score,
  avatar: Text(name.substring(0, 1)),
);

final _three = [
  _e(1, 'Mia', '900'),
  _e(2, 'Noor', '800'),
  _e(3, 'Omar', '700'),
];

double _blockHeight(WidgetTester t, int place) => t
    .getSize(
      find
          .ancestor(of: find.text('$place'), matching: find.byType(Container))
          .first,
    )
    .height;

void main() {
  group('entries', () {
    for (final n in [0, 1, 2]) {
      testWidgets('$n entries render without throwing', (tester) async {
        await tester.pumpWidget(
          _wrap(
            PodiumWidget(entries: _three.take(n).toList()),
            reduceMotion: true,
          ),
        );
        expect(tester.takeException(), isNull);
        for (final e in _three.take(n)) {
          expect(find.text(e.name), findsOneWidget);
        }
        for (final e in _three.skip(n)) {
          expect(find.text(e.name), findsNothing);
        }
        // Empty places show a dash.
        expect(find.text('-'), findsNWidgets(3 - n));
      });
    }

    testWidgets('only the first three of more entries are shown', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          PodiumWidget(entries: [..._three, _e(4, 'Pia', '600')]),
          reduceMotion: true,
        ),
      );
      expect(find.text('Pia'), findsNothing);
      expect(find.text('Omar'), findsOneWidget);
    });

    testWidgets('visual order is 2nd, 1st, 3rd (left to right)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(PodiumWidget(entries: _three), reduceMotion: true),
      );
      final mia = tester.getCenter(find.text('Mia')).dx;
      final noor = tester.getCenter(find.text('Noor')).dx;
      final omar = tester.getCenter(find.text('Omar')).dx;
      expect(noor, lessThan(mia));
      expect(mia, lessThan(omar));
    });

    testWidgets('equal scores keep the input order (no re-sorting)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          PodiumWidget(
            entries: [
              _e(1, 'Zed', '500'),
              _e(2, 'Amy', '500'),
              _e(3, 'Bo', '500'),
            ],
          ),
          reduceMotion: true,
        ),
      );
      expect(
        tester.getCenter(find.text('Zed')).dx,
        greaterThan(tester.getCenter(find.text('Amy')).dx),
      );
      expect(
        tester.getCenter(find.text('Zed')).dx,
        lessThan(tester.getCenter(find.text('Bo')).dx),
      );
    });

    testWidgets('block heights are 1st > 2nd > 3rd', (tester) async {
      await tester.pumpWidget(
        _wrap(PodiumWidget(entries: _three), reduceMotion: true),
      );
      expect(_blockHeight(tester, 1), greaterThan(_blockHeight(tester, 2)));
      expect(_blockHeight(tester, 2), greaterThan(_blockHeight(tester, 3)));
    });

    testWidgets('a very long name is truncated to one line', (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _wrap(
          PodiumWidget(
            entries: [
              _e(1, 'An extraordinarily long player name indeed', '9,999,999'),
              _e(2, 'Another unreasonably long contestant name', '8,888,888'),
              _e(3, 'Third place with a very long name too', '7,777,777'),
            ],
          ),
          reduceMotion: true,
        ),
      );
      expect(tester.takeException(), isNull);
      for (final t in tester.widgetList<Text>(find.byType(Text))) {
        if (t.data != null && t.data!.length > 10) {
          expect(t.maxLines, 1);
          expect(t.overflow, TextOverflow.ellipsis);
        }
      }
    });
  });

  group('motion', () {
    testWidgets('blocks rise over time, finished at the end', (tester) async {
      await tester.pumpWidget(_wrap(PodiumWidget(entries: _three)));
      final start = tester.getSize(find.byType(PodiumWidget)).height;
      await tester.pump(const Duration(milliseconds: 200));
      final mid = tester.getSize(find.byType(PodiumWidget)).height;
      await tester.pumpAndSettle();
      final end = tester.getSize(find.byType(PodiumWidget)).height;
      expect(mid, greaterThan(start));
      expect(end, greaterThan(mid));
    });

    testWidgets('reduced motion shows the finished podium immediately', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(PodiumWidget(entries: _three), reduceMotion: true),
      );
      final first = tester.getSize(find.byType(PodiumWidget)).height;
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(PodiumWidget)).height, first);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('disposing mid-animation leaves nothing running', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(PodiumWidget(entries: _three)));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpWidget(const SizedBox());
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('winner glow', () {
    // Only the podium blocks are rounded on top and filled with a place
    // colour; avatar rings and panels also have shadows, so match on shape.
    int glowing(WidgetTester t) =>
        t.widgetList<Container>(find.byType(Container)).where((c) {
          final d = c.decoration;
          return d is BoxDecoration &&
              d.borderRadius ==
                  const BorderRadius.vertical(top: Radius.circular(12)) &&
              (d.boxShadow?.isNotEmpty ?? false);
        }).length;

    testWidgets('only the filled first-place block glows, once finished', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(PodiumWidget(entries: _three)));
      await tester.pump(const Duration(milliseconds: 300));
      expect(glowing(tester), 0, reason: 'no glow while rising');
      await tester.pumpAndSettle();
      expect(glowing(tester), 1);
    });

    testWidgets('an empty first place does not glow', (tester) async {
      await tester.pumpWidget(
        _wrap(PodiumWidget(entries: const []), reduceMotion: true),
      );
      expect(glowing(tester), 0);
    });
  });

  group('semantics', () {
    testWidgets('one item per filled place, announced in rank order', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _wrap(PodiumWidget(entries: _three), reduceMotion: true),
      );
      for (final label in [
        'Rank 1, Mia, 900',
        'Rank 2, Noor, 800',
        'Rank 3, Omar, 700',
      ]) {
        expect(find.bySemanticsLabel(label), findsOneWidget);
      }
      final order = [
        for (final p in [1, 2, 3])
          tester
              .getSemantics(find.bySemanticsLabel(RegExp('^Rank $p,')))
              .sortKey,
      ];
      expect(order[0]!.compareTo(order[1]!), lessThan(0));
      expect(order[1]!.compareTo(order[2]!), lessThan(0));
      handle.dispose();
    });

    testWidgets('empty places say nothing', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _wrap(PodiumWidget(entries: [_three.first]), reduceMotion: true),
      );
      expect(find.bySemanticsLabel(RegExp(r'^Rank \d')), findsOneWidget);
      expect(find.bySemanticsLabel('-'), findsNothing);
      handle.dispose();
    });
  });

  group('RTL and layout', () {
    testWidgets('RTL mirrors the left/right places, 1st stays centered', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          PodiumWidget(entries: _three),
          dir: TextDirection.rtl,
          reduceMotion: true,
        ),
      );
      final mia = tester.getCenter(find.text('Mia')).dx;
      final noor = tester.getCenter(find.text('Noor')).dx;
      final omar = tester.getCenter(find.text('Omar')).dx;
      expect(noor, greaterThan(mia));
      expect(mia, greaterThan(omar));
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('viewport sweep at $scale text', (tester) async {
        await runViewportSweep(
          tester,
          () => PodiumWidget(entries: _three),
          viewports: const [
            ViewportCase('320x480', Size(320, 480)),
            ViewportCase('568x320-landscape', Size(568, 320)),
            ViewportCase('640x320-landscape', Size(640, 320)),
          ],
          textScale: scale,
        );
      });
    }
  });
}
