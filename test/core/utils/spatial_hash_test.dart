import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/collision_shapes.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';
import 'package:roy_casual_kit/core/utils/spatial_hash.dart';

CollisionBox _b(double l, double t, double r, double b) =>
    CollisionBox(l, t, r, b);

void _ok(SdkResult<void> r) => expect(r, isA<SdkSuccess<void>>());

void _fails(SdkResult<Object?> r) {
  expect(r, isA<SdkFailure<Object?>>());
  expect((r as SdkFailure<Object?>).kind, SdkErrorKind.validation);
}

List<K> _q<K extends Object>(SpatialHash<K> h, CollisionBox a) =>
    (h.query(a) as SdkSuccess<List<K>>).value;

// Independent cell range of a box, for checking the shortlist from outside.
(int, int, int, int) _cells(CollisionBox b, double cs) => (
  (b.left / cs).floor(),
  (b.top / cs).floor(),
  (b.right / cs).floor(),
  (b.bottom / cs).floor(),
);

bool _cellsOverlap(CollisionBox a, CollisionBox b, double cs) {
  final p = _cells(a, cs);
  final q = _cells(b, cs);
  return p.$1 <= q.$3 && q.$1 <= p.$3 && p.$2 <= q.$4 && q.$2 <= p.$4;
}

void main() {
  group('constructor', () {
    test('cellSize must be positive and finite', () {
      for (final bad in [0.0, -1.0, double.nan, double.infinity]) {
        expect(() => SpatialHash<int>(cellSize: bad), throwsArgumentError);
      }
      expect(() => SpatialHash<int>(cellSize: 0.001), returnsNormally);
    });
  });

  group('storing', () {
    test('put, contains, length, remove, clear', () {
      final h = SpatialHash<String>(cellSize: 10);
      expect([h.length, h.contains('a')], [0, false]);
      _ok(h.put('a', _b(0, 0, 5, 5)));
      _ok(h.put('b', _b(20, 20, 25, 25)));
      expect([h.length, h.contains('a'), h.contains('b')], [2, true, true]);
      expect(h.remove('a'), isTrue);
      expect(h.remove('a'), isFalse);
      expect([h.length, h.contains('a')], [1, false]);
      h.clear();
      expect([h.length, h.contains('b')], [0, false]);
      expect(h.pairs(), isEmpty);
    });

    test('clear leaves no ghosts behind in queries or pairs', () {
      final h = SpatialHash<String>(cellSize: 10);
      _ok(h.put('a', _b(0, 0, 5, 5)));
      _ok(h.put('b', _b(1, 1, 6, 6)));
      h.clear();
      expect(_q(h, _b(0, 0, 9, 9)), isEmpty);
      expect(h.pairs(), isEmpty);
      _ok(h.put('c', _b(0, 0, 5, 5)));
      expect(_q(h, _b(0, 0, 9, 9)), ['c']);
      expect(h.pairs(), isEmpty);
    });

    test('putting an id again moves it (no duplicate)', () {
      final h = SpatialHash<String>(cellSize: 10);
      _ok(h.put('a', _b(0, 0, 5, 5)));
      _ok(h.put('a', _b(100, 100, 105, 105)));
      expect(h.length, 1);
      expect(_q(h, _b(0, 0, 5, 5)), isEmpty);
      expect(_q(h, _b(100, 100, 105, 105)), ['a']);
    });

    test('removed ids are gone from queries and pairs', () {
      final h = SpatialHash<int>(cellSize: 10);
      _ok(h.put(1, _b(0, 0, 5, 5)));
      _ok(h.put(2, _b(1, 1, 6, 6)));
      expect(h.pairs(), [(1, 2)]);
      h.remove(2);
      expect(h.pairs(), isEmpty);
      expect(_q(h, _b(0, 0, 5, 5)), [1]);
    });
  });

  group('query', () {
    test('finds overlapping boxes, not far ones', () {
      final h = SpatialHash<String>(cellSize: 10);
      _ok(h.put('near', _b(2, 2, 8, 8)));
      _ok(h.put('far', _b(200, 200, 208, 208)));
      expect(_q(h, _b(0, 0, 5, 5)), ['near']);
      expect(_q(h, _b(500, 500, 510, 510)), isEmpty);
    });

    test('a box spanning many cells is found from any of them', () {
      final h = SpatialHash<String>(cellSize: 10);
      _ok(h.put('long', _b(0, 0, 95, 5)));
      for (final x in [0.0, 25.0, 50.0, 94.0]) {
        expect(_q(h, _b(x, 0, x + 1, 1)), ['long'], reason: 'x $x');
      }
    });

    test('results come in the order ids were first added', () {
      final h = SpatialHash<String>(cellSize: 10);
      for (final id in ['c', 'a', 'b']) {
        _ok(h.put(id, _b(0, 0, 5, 5)));
      }
      expect(_q(h, _b(0, 0, 5, 5)), ['c', 'a', 'b']);
      _ok(h.put('c', _b(1, 1, 4, 4))); // moving keeps the place
      expect(_q(h, _b(0, 0, 5, 5)), ['c', 'a', 'b']);
      h.remove('c');
      _ok(h.put('c', _b(0, 0, 5, 5))); // re-adding goes to the end
      expect(_q(h, _b(0, 0, 5, 5)), ['a', 'b', 'c']);
    });

    test('negative coordinates work and are not mixed up with positive', () {
      final h = SpatialHash<String>(cellSize: 10);
      _ok(h.put('neg', _b(-15, -15, -5, -5)));
      _ok(h.put('pos', _b(5, 5, 15, 15)));
      expect(_q(h, _b(-12, -12, -8, -8)), ['neg']);
      expect(_q(h, _b(6, 6, 9, 9)), ['pos']);
      expect(h.pairs(), isEmpty);
    });

    test('zero-size boxes are stored and found by the cell they sit in', () {
      final h = SpatialHash<String>(cellSize: 10);
      _ok(h.put('dot', _b(5, 5, 5, 5)));
      expect(_q(h, _b(0, 0, 9, 9)), ['dot']);
    });
  });

  group('pairs', () {
    test('each pair once, earlier id first, even across many shared cells', () {
      final h = SpatialHash<String>(cellSize: 5);
      _ok(h.put('b', _b(0, 0, 50, 50)));
      _ok(h.put('a', _b(10, 10, 40, 40)));
      _ok(h.put('c', _b(100, 100, 101, 101)));
      expect(h.pairs(), [('b', 'a')]);
    });

    test('ordered by first id then second', () {
      final h = SpatialHash<int>(cellSize: 100);
      for (final id in [3, 1, 2]) {
        _ok(h.put(id, _b(0, 0, 5, 5)));
      }
      expect(h.pairs(), [(3, 1), (3, 2), (1, 2)]);
    });

    test('empty and single id give no pairs', () {
      final h = SpatialHash<int>(cellSize: 10);
      expect(h.pairs(), isEmpty);
      _ok(h.put(1, _b(0, 0, 5, 5)));
      expect(h.pairs(), isEmpty);
    });
  });

  group('against brute force (random layouts)', () {
    test('never misses a real overlap, never invents a far pair', () {
      final rnd = Random(2024);
      for (var run = 0; run < 150; run++) {
        final cs = [0.5, 3.0, 8.0, 16.0, 64.0, 1000.0][rnd.nextInt(6)];
        final world = [20.0, 100.0, 400.0][rnd.nextInt(3)];
        final n = rnd.nextInt(40);
        final h = SpatialHash<int>(cellSize: cs);
        final boxes = <int, CollisionBox>{};
        for (var i = 0; i < n; i++) {
          final x = rnd.nextDouble() * world - world / 2;
          final y = rnd.nextDouble() * world - world / 2;
          final w = rnd.nextInt(8) == 0 ? 0.0 : rnd.nextDouble() * 15;
          final hh = rnd.nextDouble() * 15;
          final box = CollisionBox(x, y, x + w, y + hh);
          if (h.put(i, box) is SdkSuccess) boxes[i] = box;
        }
        final cand = h.pairs();
        expect(cand.toSet().length, cand.length, reason: 'run $run: dupes');
        final candSet = cand.toSet();
        final ids = boxes.keys.toList();
        for (var i = 0; i < ids.length; i++) {
          for (var j = i + 1; j < ids.length; j++) {
            final a = ids[i], b = ids[j];
            if (boxes[a]!.intersects(boxes[b]!)) {
              expect(
                candSet.contains((a, b)),
                isTrue,
                reason: 'run $run: missed $a,$b (cell $cs)',
              );
            }
          }
        }
        for (final (a, b) in cand) {
          expect(a < b, isTrue, reason: 'earlier id first');
          expect(
            _cellsOverlap(boxes[a]!, boxes[b]!, cs),
            isTrue,
            reason: 'run $run: $a,$b share no cell',
          );
        }
        final sortedOk = [...cand]
          ..sort(
            (p, q) =>
                p.$1 != q.$1 ? p.$1.compareTo(q.$1) : p.$2.compareTo(q.$2),
          );
        expect(cand, sortedOk);
        // Queries.
        for (var k = 0; k < 5; k++) {
          final x = rnd.nextDouble() * world - world / 2;
          final y = rnd.nextDouble() * world - world / 2;
          final area = CollisionBox(
            x,
            y,
            x + rnd.nextDouble() * 30,
            y + rnd.nextDouble() * 30,
          );
          final got = _q(h, area);
          expect(got.toSet().length, got.length);
          for (final e in boxes.entries) {
            if (e.value.intersects(area)) {
              expect(
                got,
                contains(e.key),
                reason: 'run $run: query missed ${e.key}',
              );
            }
          }
          for (final id in got) {
            expect(
              _cellsOverlap(boxes[id]!, area, cs),
              isTrue,
              reason: 'run $run: query invented $id',
            );
          }
          expect(got, [...got]..sort(), reason: 'first-added order');
        }
      }
    });

    test('stays right through random puts, moves and removes', () {
      final rnd = Random(9);
      for (var run = 0; run < 60; run++) {
        final cs = [4.0, 16.0][rnd.nextInt(2)];
        final h = SpatialHash<int>(cellSize: cs);
        final model = <int, CollisionBox>{};
        for (var step = 0; step < 80; step++) {
          final id = rnd.nextInt(12);
          if (rnd.nextInt(4) == 0) {
            expect(h.remove(id), model.remove(id) != null);
          } else {
            final x = rnd.nextDouble() * 100 - 50;
            final y = rnd.nextDouble() * 100 - 50;
            final box = CollisionBox(
              x,
              y,
              x + rnd.nextDouble() * 20,
              y + rnd.nextDouble() * 20,
            );
            _ok(h.put(id, box));
            model[id] = box;
          }
          expect(h.length, model.length);
          final ids = model.keys.toList()..sort();
          final cand = h.pairs().toSet();
          for (var i = 0; i < ids.length; i++) {
            for (var j = i + 1; j < ids.length; j++) {
              final a = ids[i], b = ids[j];
              final real = model[a]!.intersects(model[b]!);
              final listed = cand.contains((a, b)) || cand.contains((b, a));
              if (real) expect(listed, isTrue, reason: 'run $run step $step');
              if (listed) {
                expect(
                  _cellsOverlap(model[a]!, model[b]!, cs),
                  isTrue,
                  reason: 'stale cell entry: run $run step $step',
                );
              }
            }
          }
        }
      }
    });

    test('the same calls always give the same lists', () {
      List<(int, int)> build() {
        final rnd = Random(3);
        final h = SpatialHash<int>(cellSize: 10);
        for (var i = 0; i < 60; i++) {
          final x = rnd.nextDouble() * 80, y = rnd.nextDouble() * 80;
          _ok(h.put(i, _b(x, y, x + 12, y + 12)));
        }
        return h.pairs();
      }

      expect(build(), build());
    });
  });

  group('limits', () {
    test('a box over maxCellsPerBox fails and changes nothing', () {
      final h = SpatialHash<String>(cellSize: 1);
      _ok(h.put('ok', _b(0.1, 0.1, 99.5, 99.5))); // 100 x 100 = 10000 cells
      _fails(h.put('wide', _b(0.1, 0.1, 100.5, 99.5))); // 101 x 100
      _fails(h.put('tall', _b(0.1, 0.1, 99.5, 100.5)));
      expect(h.contains('wide'), isFalse);
      expect(h.length, 1);
    });

    test('a failed move keeps the old box', () {
      final h = SpatialHash<String>(cellSize: 1);
      _ok(h.put('a', _b(0.1, 0.1, 2, 2)));
      _fails(h.put('a', _b(0, 0, 5000, 5000)));
      expect(_q(h, _b(0.2, 0.2, 1, 1)), ['a']);
      expect(_q(h, _b(4000, 4000, 4001, 4001)), isEmpty);
    });

    test('a query area over the limit fails', () {
      final h = SpatialHash<String>(cellSize: 1);
      _ok(h.put('a', _b(0, 0, 1, 1)));
      _fails(h.query(_b(0, 0, 5000, 5000)));
      expect(
        h.query(_b(0.1, 0.1, 99.5, 99.5)),
        isA<SdkSuccess<List<String>>>(),
      );
    });

    test('far-away boxes fail at exactly +/-2^30 cells', () {
      final h = SpatialHash<String>(cellSize: 1);
      const lim = 1073741824.0;
      _ok(h.put('edge+', _b(lim - 2, 0, lim - 1 + 0.5, 1)));
      _ok(h.put('edge-', _b(-lim + 1, 0, -lim + 2, 1)));
      _fails(h.put('over+', _b(lim - 1, 0, lim, 1)));
      _fails(h.put('over-', _b(-lim, 0, -lim + 1, 1)));
      _fails(h.put('overy+', _b(0, lim, 1, lim + 1)));
      _fails(h.put('overy-', _b(0, -lim - 1, 1, -lim)));
      _fails(h.put('huge', _b(0, 0, 1e300, 1)));
      _fails(h.query(_b(lim, 0, lim + 1, 1)));
      expect(h.length, 2);
    });

    test('a tiny cell size with a normal box fails instead of hanging', () {
      final h = SpatialHash<String>(cellSize: 1e-9);
      _fails(h.put('a', _b(0, 0, 10, 10)));
    });
  });
}
