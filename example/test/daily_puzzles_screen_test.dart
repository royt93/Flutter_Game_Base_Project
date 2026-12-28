import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';
import 'package:roy_casual_kit_example/screens/daily_puzzles_screen.dart';
import 'package:roy_casual_kit_example/screens/mini_game_hub_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/leak_tracking.dart';

// 2026-12-24 UTC.
const _day = 20811;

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
      home: home ?? const DailyPuzzlesScreen(epochDay: _day),
    );

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(Key(key));
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pump(const Duration(milliseconds: 300));
}

// ---- Independent checks, written here and not shared with the kit. ----

/// Counts completions of a 9 x 9 board by plain backtracking, stopping at 2.
int _sudokuSolutions(List<int> b) {
  var count = 0;
  bool ok(int i, int v) {
    final r = i ~/ 9, c = i % 9;
    for (var k = 0; k < 9; k++) {
      if (b[r * 9 + k] == v || b[k * 9 + c] == v) return false;
    }
    final br = r ~/ 3 * 3, bc = c ~/ 3 * 3;
    for (var y = 0; y < 3; y++) {
      for (var x = 0; x < 3; x++) {
        if (b[(br + y) * 9 + bc + x] == v) return false;
      }
    }
    return true;
  }

  void go() {
    if (count > 1) return;
    final i = b.indexOf(0);
    if (i < 0) {
      count++;
      return;
    }
    for (var v = 1; v <= 9 && count < 2; v++) {
      if (ok(i, v)) {
        b[i] = v;
        go();
        b[i] = 0;
      }
    }
  }

  go();
  return count;
}

/// Every 4 x 4 Latin square that satisfies [cages], by full enumeration.
int _kenkenSolutions(List<KenKenCage> cages) {
  var count = 0;
  final g = List.filled(16, 0);
  bool cagesHold() {
    for (final c in cages) {
      final v = [for (final p in c.cells) g[p.y * 4 + p.x]];
      final ok = switch (c.operation) {
        KenKenOperation.given => v.single == c.target,
        KenKenOperation.add => v.reduce((a, b) => a + b) == c.target,
        KenKenOperation.multiply => v.reduce((a, b) => a * b) == c.target,
        KenKenOperation.subtract => (v[0] - v[1]).abs() == c.target,
        KenKenOperation.divide =>
          (v[0] >= v[1]
              ? v[0] % v[1] == 0 && v[0] ~/ v[1] == c.target
              : v[1] % v[0] == 0 && v[1] ~/ v[0] == c.target),
      };
      if (!ok) return false;
    }
    return true;
  }

  void go(int i) {
    if (i == 16) {
      if (cagesHold()) count++;
      return;
    }
    final r = i ~/ 4, c = i % 4;
    for (var v = 1; v <= 4; v++) {
      var clash = false;
      for (var k = 0; k < 4; k++) {
        if (g[r * 4 + k] == v && k != c || g[k * 4 + c] == v && k != r) {
          clash = true;
        }
      }
      if (clash) continue;
      g[i] = v;
      go(i + 1);
      g[i] = 0;
    }
    g[i] = 0;
  }

  go(0);
  return count;
}

List<int> _runs(List<bool> line) {
  final out = <int>[];
  var n = 0;
  for (final f in line) {
    if (f) {
      n++;
    } else if (n > 0) {
      out.add(n);
      n = 0;
    }
  }
  if (n > 0) out.add(n);
  return out;
}

/// Counts 5 x 5 pictures with these clues: every row that fits its row clue,
/// then keep those whose columns match.
int _nonogramPictures(List<List<int>> rows, List<List<int>> cols) {
  final perRow = [
    for (final clue in rows)
      [
        for (var m = 0; m < 32; m++)
          if (_runs([for (var x = 0; x < 5; x++) m >> x & 1 == 1]).join(',') ==
              clue.join(','))
            m,
      ],
  ];
  var count = 0;
  void go(int r, List<int> chosen) {
    if (r == 5) {
      for (var x = 0; x < 5; x++) {
        final col = [for (var y = 0; y < 5; y++) chosen[y] >> x & 1 == 1];
        if (_runs(col).join(',') != cols[x].join(',')) return;
      }
      count++;
      return;
    }
    for (final m in perRow[r]) {
      go(r + 1, [...chosen, m]);
    }
  }

  go(0, []);
  return count;
}

int _numberSolutions(
  Grid<int> givens,
  int maxDigit, {
  List<FutoshikiConstraint> constraints = const [],
  List<int>? rowSums,
  List<int>? colSums,
}) {
  final n = givens.width;
  final b = [for (var i = 0; i < n * n; i++) givens[GridPoint(i % n, i ~/ n)]];
  var count = 0;
  bool valid() {
    for (var k = 0; k < n; k++) {
      final row = [for (var x = 0; x < n; x++) b[k * n + x]];
      final col = [for (var y = 0; y < n; y++) b[y * n + k]];
      for (final (line, target) in [(row, rowSums?[k]), (col, colSums?[k])]) {
        final filled = line.where((v) => v != 0).toList();
        if (filled.toSet().length != filled.length) return false;
        final sum = line.fold(0, (a, v) => a + v);
        if (target != null &&
            (sum > target || (filled.length == n && sum != target))) {
          return false;
        }
      }
    }
    for (final c in constraints) {
      final a = b[c.greater.y * n + c.greater.x];
      final z = b[c.lesser.y * n + c.lesser.x];
      if (a != 0 && z != 0 && a <= z) return false;
    }
    return true;
  }

  void go(int i) {
    if (count >= 2) return;
    while (i < b.length && b[i] != 0) {
      i++;
    }
    if (i == b.length) {
      if (valid()) count++;
      return;
    }
    for (var d = 1; d <= maxDigit; d++) {
      b[i] = d;
      if (valid()) go(i + 1);
    }
    b[i] = 0;
  }

  go(0);
  return count;
}

/// Counts 5 x 5 Hitori shadings by walking row masks: no two shaded cells touch
/// (so a row mask has no adjacent bits and consecutive rows share no bit), then
/// repeats among unshaded cells and one connected region are checked directly.
int _hitoriSolutions(Grid<int> nums) {
  const n = 5;
  final masks = [
    for (var m = 0; m < 1 << n; m++)
      if (m & (m >> 1) == 0) m,
  ];
  var count = 0;
  final rows = List<int>.filled(n, 0);
  bool valid() {
    bool dark(int x, int y) => rows[y] >> x & 1 == 1;
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        if (dark(x, y)) continue;
        for (var k = x + 1; k < n; k++) {
          if (!dark(k, y) && nums[GridPoint(k, y)] == nums[GridPoint(x, y)]) {
            return false;
          }
        }
        for (var k = y + 1; k < n; k++) {
          if (!dark(x, k) && nums[GridPoint(x, k)] == nums[GridPoint(x, y)]) {
            return false;
          }
        }
      }
    }
    final seen = <int>{};
    final todo = <int>[];
    var open = 0;
    for (var i = 0; i < n * n; i++) {
      if (dark(i % n, i ~/ n)) continue;
      open++;
      if (todo.isEmpty && seen.isEmpty) {
        todo.add(i);
        seen.add(i);
      }
    }
    while (todo.isNotEmpty) {
      final i = todo.removeLast();
      final x = i % n, y = i ~/ n;
      for (final (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final nx = x + dx, ny = y + dy;
        if (nx < 0 || ny < 0 || nx >= n || ny >= n || dark(nx, ny)) continue;
        if (seen.add(ny * n + nx)) todo.add(ny * n + nx);
      }
    }
    return open > 0 && seen.length == open;
  }

  void walk(int y) {
    if (y == n) {
      if (valid()) count++;
      return;
    }
    for (final m in masks) {
      if (y > 0 && rows[y - 1] & m != 0) continue;
      rows[y] = m;
      walk(y + 1);
    }
  }

  walk(0);
  return count;
}

/// Counts 5 x 5 Akari placements by plain cell-by-cell backtracking: a bulb
/// may not see an earlier bulb, then every white cell must be lit and every
/// number must match at the end.
int _akariSolutions(Grid<bool> black, Grid<int> clues) {
  const n = 5;
  final wall = [
    for (var i = 0; i < n * n; i++) black[GridPoint(i % n, i ~/ n)],
  ];
  final bulb = List<bool>.filled(n * n, false);
  bool see(int a, int b) {
    if (a % n == b % n) {
      for (var y = min(a ~/ n, b ~/ n) + 1; y < max(a ~/ n, b ~/ n); y++) {
        if (wall[y * n + a % n]) return false;
      }
      return true;
    }
    if (a ~/ n == b ~/ n) {
      for (var x = min(a % n, b % n) + 1; x < max(a % n, b % n); x++) {
        if (wall[(a ~/ n) * n + x]) return false;
      }
      return true;
    }
    return false;
  }

  bool done() {
    for (var i = 0; i < n * n; i++) {
      if (wall[i]) {
        final c = clues[GridPoint(i % n, i ~/ n)];
        if (c < 0) continue;
        var have = 0;
        for (final j in [
          i - n,
          i + n,
          if (i % n > 0) i - 1,
          if (i % n < n - 1) i + 1,
        ]) {
          if (j >= 0 && j < n * n && bulb[j]) have++;
        }
        if (have != c) return false;
      } else if (!bulb[i]) {
        var lit = false;
        for (var j = 0; j < n * n && !lit; j++) {
          lit = bulb[j] && see(i, j);
        }
        if (!lit) return false;
      }
    }
    return true;
  }

  var count = 0;
  void walk(int i) {
    if (i == n * n) {
      if (done()) count++;
      return;
    }
    walk(i + 1);
    if (wall[i]) return;
    for (var j = 0; j < i; j++) {
      if (bulb[j] && see(i, j)) return;
    }
    bulb[i] = true;
    walk(i + 1);
    bulb[i] = false;
  }

  walk(0);
  return count;
}

/// Counts 4 x 4 Slitherlink loops by trying every set of inside cells (the
/// board border counts as outside): a loop is the outline of such a set when
/// every corner point has 0 or 2 outline edges and the outline is connected.
int _slitherlinkSolutions(Grid<int> clues) {
  const n = 4, w = n + 1;
  var count = 0;
  for (var mask = 1; mask < 1 << (n * n); mask++) {
    bool inside(int x, int y) =>
        x >= 0 && y >= 0 && x < n && y < n && (mask >> (y * n + x)) & 1 == 1;
    var match = true;
    for (var i = 0; i < n * n && match; i++) {
      final c = clues[GridPoint(i % n, i ~/ n)];
      if (c < 0) continue;
      final x = i % n, y = i ~/ n;
      var sides = 0;
      for (final (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        if (inside(x + dx, y + dy) != inside(x, y)) sides++;
      }
      match = sides == c;
    }
    if (!match) continue;
    final deg = List<int>.filled(w * w, 0);
    final parent = List<int>.generate(w * w, (i) => i);
    int find(int a) => parent[a] == a ? a : parent[a] = find(parent[a]);
    void join(int a, int b) {
      deg[a]++;
      deg[b]++;
      parent[find(a)] = find(b);
    }

    for (var y = 0; y <= n; y++) {
      for (var x = 0; x < n; x++) {
        if (inside(x, y) != inside(x, y - 1)) join(y * w + x, y * w + x + 1);
      }
    }
    for (var y = 0; y < n; y++) {
      for (var x = 0; x <= n; x++) {
        if (inside(x, y) != inside(x - 1, y)) join(y * w + x, (y + 1) * w + x);
      }
    }
    final roots = <int>{};
    var ok = true;
    for (var i = 0; i < w * w; i++) {
      if (deg[i] == 0) continue;
      if (deg[i] != 2) ok = false;
      roots.add(find(i));
    }
    if (ok && roots.length == 1) count++;
  }
  return count;
}

/// Counts 5 x 5 Masyu loops by trying every set of inside cells on the 4 x 4
/// cell grid whose outline joins the 5 x 5 points: the outline must be one
/// simple loop, and every circle's rule is checked from the drawn directions.
int _masyuSolutions(Grid<int> circles) {
  const n = 5, m = 4;
  var count = 0;
  for (var mask = 1; mask < 1 << (m * m); mask++) {
    bool inside(int x, int y) =>
        x >= 0 && y >= 0 && x < m && y < m && (mask >> (y * m + x)) & 1 == 1;
    // Directions drawn at point (x, y): an edge exists when the two cells it
    // separates differ.
    List<(int, int)> out(int x, int y) => [
      if (inside(x - 1, y - 1) != inside(x - 1, y)) (-1, 0),
      if (inside(x, y - 1) != inside(x, y)) (1, 0),
      if (inside(x - 1, y - 1) != inside(x, y - 1)) (0, -1),
      if (inside(x - 1, y) != inside(x, y)) (0, 1),
    ];
    var ok = true;
    var points = 0;
    final parent = List<int>.generate(n * n, (i) => i);
    int find(int a) => parent[a] == a ? a : parent[a] = find(parent[a]);
    for (var i = 0; i < n * n && ok; i++) {
      final d = out(i % n, i ~/ n);
      if (d.isEmpty) continue;
      if (d.length != 2) {
        ok = false;
        break;
      }
      points++;
      for (final (dx, dy) in d) {
        parent[find(i)] = find((i ~/ n + dy) * n + i % n + dx);
      }
    }
    if (!ok || points == 0) continue;
    if ({
          for (var i = 0; i < n * n; i++)
            if (out(i % n, i ~/ n).isNotEmpty) find(i),
        }.length !=
        1) {
      continue;
    }
    bool straight(List<(int, int)> d) =>
        d[0].$1 == -d[1].$1 && d[0].$2 == -d[1].$2;
    for (var i = 0; i < n * n && ok; i++) {
      final kind = circles[GridPoint(i % n, i ~/ n)];
      if (kind == 0) continue;
      final d = out(i % n, i ~/ n);
      if (d.length != 2) {
        ok = false;
        break;
      }
      bool through(int dx, int dy) => straight(out(i % n + dx, i ~/ n + dy));
      if (kind == 1) {
        ok = straight(d) && d.any((v) => !through(v.$1, v.$2));
      } else {
        ok = !straight(d) && d.every((v) => through(v.$1, v.$2));
      }
    }
    if (ok) count++;
  }
  return count;
}

/// Counts 5 x 5 Nurikabe shadings by choosing which cells are land: the land
/// must be exactly the numbered cells plus (sum of numbers - numbered cells)
/// others. Each choice is judged with plain flood fills.
int _nurikabeSolutions(Grid<int> clues) {
  const n = 5;
  final clue = [
    for (var i = 0; i < n * n; i++) clues[GridPoint(i % n, i ~/ n)],
  ];
  final total = clue.fold<int>(0, (a, b) => a + b);
  final forced = [
    for (var i = 0; i < n * n; i++)
      if (clue[i] > 0) i,
  ];
  final free = [
    for (var i = 0; i < n * n; i++)
      if (clue[i] == 0) i,
  ];
  final extra = total - forced.length;
  if (extra < 0 || extra > free.length) return 0;
  var count = 0;
  final land = List<bool>.filled(n * n, false);
  for (final i in forced) {
    land[i] = true;
  }
  List<int> around(int c) => [
    if (c % n > 0) c - 1,
    if (c % n < n - 1) c + 1,
    if (c ~/ n > 0) c - n,
    if (c ~/ n < n - 1) c + n,
  ];
  bool valid() {
    for (var y = 0; y + 1 < n; y++) {
      for (var x = 0; x + 1 < n; x++) {
        final i = y * n + x;
        if (!land[i] && !land[i + 1] && !land[i + n] && !land[i + n + 1]) {
          return false;
        }
      }
    }
    final seen = List<bool>.filled(n * n, false);
    var seaGroups = 0;
    for (var i = 0; i < n * n; i++) {
      if (seen[i]) continue;
      final cells = <int>[i];
      seen[i] = true;
      for (var k = 0; k < cells.length; k++) {
        for (final j in around(cells[k])) {
          if (!seen[j] && land[j] == land[i]) {
            seen[j] = true;
            cells.add(j);
          }
        }
      }
      if (!land[i]) {
        seaGroups++;
      } else {
        final numbers = [
          for (final c in cells)
            if (clue[c] > 0) clue[c],
        ];
        if (numbers.length != 1 || numbers.single != cells.length) return false;
      }
    }
    return seaGroups <= 1;
  }

  void pick(int from, int left) {
    if (left == 0) {
      if (valid()) count++;
      return;
    }
    for (var k = from; k <= free.length - left; k++) {
      land[free[k]] = true;
      pick(k + 1, left - 1);
      land[free[k]] = false;
    }
  }

  pick(0, extra);
  return count;
}

/// Counts 5 x 5 Tents and Trees placements by choosing which free cells hold
/// the tents (as many as there are trees): tents must not touch (corners
/// included), rows and columns must match, and tents must pair with
/// side-adjacent trees (every permutation is tried).
int _tentsSolutions(TentsAndTreesPuzzle p) {
  const n = 5;
  final tree = [
    for (var i = 0; i < n * n; i++) p.trees[GridPoint(i % n, i ~/ n)],
  ];
  final trees = [
    for (var i = 0; i < n * n; i++)
      if (tree[i]) i,
  ];
  final free = [
    for (var i = 0; i < n * n; i++)
      if (!tree[i]) i,
  ];
  final k = trees.length;
  var count = 0;
  final tents = <int>[];
  bool beside(int t, int r) =>
      (t % n - r % n).abs() + (t ~/ n - r ~/ n).abs() == 1;
  bool pair(int i, Set<int> used) {
    if (i == k) {
      return true;
    }
    for (final r in trees) {
      if (used.contains(r) || !beside(tents[i], r)) {
        continue;
      }
      used.add(r);
      if (pair(i + 1, used)) {
        return true;
      }
      used.remove(r);
    }
    return false;
  }

  bool valid() {
    for (var a = 0; a < k; a++) {
      for (var b = a + 1; b < k; b++) {
        if ((tents[a] % n - tents[b] % n).abs() <= 1 &&
            (tents[a] ~/ n - tents[b] ~/ n).abs() <= 1) {
          return false;
        }
      }
    }
    for (var q = 0; q < n; q++) {
      if (tents.where((t) => t ~/ n == q).length != p.rowCounts[q]) {
        return false;
      }
      if (tents.where((t) => t % n == q).length != p.columnCounts[q]) {
        return false;
      }
    }
    return pair(0, <int>{});
  }

  void pick(int from) {
    if (tents.length == k) {
      if (valid()) {
        count++;
      }
      return;
    }
    for (var i = from; i <= free.length - (k - tents.length); i++) {
      tents.add(free[i]);
      pick(i + 1);
      tents.removeLast();
    }
  }

  pick(0);
  return count;
}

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

  group('dailyPuzzles', () {
    test('the same day gives exactly the same puzzles', () {
      final a = dailyPuzzles(_day);
      final b = dailyPuzzles(_day);
      expect(
        [for (final p in a) p.fingerprint],
        [for (final p in b) p.fingerprint],
      );
      expect([for (final p in a) p.seed], [for (final p in b) p.seed]);
    });

    test('different days give different puzzles', () {
      final a = dailyPuzzles(_day), b = dailyPuzzles(_day + 1);
      for (var i = 0; i < a.length; i++) {
        expect(a[i].fingerprint, isNot(b[i].fingerprint), reason: a[i].game);
      }
    });

    test('eleven games, each seeded from its own dailySeed', () {
      final p = dailyPuzzles(_day);
      expect(
        [for (final x in p) x.game],
        [
          'sudoku',
          'kenken',
          'nonogram',
          'futoshiki',
          'kakuro',
          'hitori',
          'akari',
          'slitherlink',
          'masyu',
          'nurikabe',
          'tents',
        ],
      );
      for (final x in p) {
        // A puzzle may use a later seed when the daily one makes none, never an earlier one.
        expect(
          x.seed,
          greaterThanOrEqualTo(
            dailySeed(gameKey: 'daily_${x.game}', epochDay: _day),
          ),
        );
      }
    });

    test(
      'every puzzle is verified and has exactly one answer (independent check)',
      () {
        for (final day in [_day, _day + 1, _day + 2]) {
          final p = dailyPuzzles(day);
          expect(p.every((x) => x.verified), isTrue, reason: 'day $day');

          final sudoku =
              SudokuGenerator.generate(seed: p[0].seed, givens: 36)
                  as SdkSuccess<SudokuPuzzle>;
          final board = [
            for (var y = 0; y < 9; y++)
              for (var x = 0; x < 9; x++) sudoku.value.puzzle[GridPoint(x, y)],
          ];
          expect(_sudokuSolutions(board), 1, reason: 'sudoku day $day');

          final kenken =
              KenKenGenerator.generate(size: 4, seed: p[1].seed)
                  as SdkSuccess<KenKenPuzzle>;
          expect(
            _kenkenSolutions(kenken.value.cages),
            1,
            reason: 'kenken $day',
          );

          final nono =
              NonogramGenerator.generate(width: 5, height: 5, seed: p[2].seed)
                  as SdkSuccess<NonogramPuzzle>;
          expect(
            _nonogramPictures(nono.value.clues.rows, nono.value.clues.columns),
            1,
            reason: 'nonogram day $day',
          );
          final futo = FutoshikiGenerator.generate(
            size: 4,
            seed: p[3].seed,
          ).value!;
          expect(
            _numberSolutions(futo.givens, 4, constraints: futo.constraints),
            1,
          );
          final kakuro = KakuroGenerator.generate(
            size: 4,
            seed: p[4].seed,
          ).value!;
          expect(
            _numberSolutions(
              kakuro.givens,
              9,
              rowSums: kakuro.rowSums,
              colSums: kakuro.colSums,
            ),
            1,
          );
          final hitori = HitoriGenerator.generate(
            size: 5,
            seed: p[5].seed,
          ).value!;
          expect(_hitoriSolutions(hitori.numbers), 1, reason: 'hitori $day');
          final akari = AkariGenerator.generate(
            size: 5,
            seed: p[6].seed,
          ).value!;
          expect(
            _akariSolutions(akari.black, akari.clues),
            1,
            reason: 'akari $day',
          );
          final slither = SlitherlinkGenerator.generate(
            size: 4,
            seed: p[7].seed,
          ).value!;
          expect(
            _slitherlinkSolutions(slither.clues),
            1,
            reason: 'slitherlink $day',
          );
          final masyu = MasyuGenerator.generate(
            size: 5,
            seed: p[8].seed,
          ).value!;
          expect(_masyuSolutions(masyu.circles), 1, reason: 'masyu $day');
          final nuri = NurikabeGenerator.generate(
            size: 5,
            seed: p[9].seed,
          ).value!;
          expect(_nurikabeSolutions(nuri.clues), 1, reason: 'nurikabe $day');
          final tents = TentsAndTreesGenerator.generate(
            size: 5,
            seed: p[10].seed,
          ).value!;
          expect(_tentsSolutions(tents), 1, reason: 'tents $day');
        }
      },
    );

    test('a fingerprint is always eight hex digits', () {
      for (var day = _day; day < _day + 60; day++) {
        for (final p in dailyPuzzles(day)) {
          expect(p.fingerprint, matches(RegExp(r'^[0-9a-f]{8}$')));
        }
      }
    });

    test('negative and huge days do not throw', () {
      expect(dailyPuzzles(-5), hasLength(11));
      expect(dailyPuzzles(2000000), hasLength(11));
    });
  });

  group('screen', () {
    testWidgets('shows the date, three cards and a checked line for each', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap());
      await tester.pump();
      expect(find.text('Day 2026-12-24 (UTC)'), findsOneWidget);
      for (final g in [
        'sudoku',
        'kenken',
        'nonogram',
        'futoshiki',
        'kakuro',
        'hitori',
        'akari',
        'slitherlink',
        'masyu',
        'nurikabe',
        'tents',
      ]) {
        expect(find.byKey(Key('daily_$g')), findsOneWidget);
      }
      expect(find.text('Checked: exactly one answer'), findsNWidgets(11));
      expect(find.textContaining('Fingerprint '), findsNWidgets(11));
    });

    testWidgets('the fingerprint on screen is the one the code computes', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap());
      await tester.pump();
      for (final p in dailyPuzzles(_day)) {
        expect(find.text('Fingerprint ${p.fingerprint}'), findsOneWidget);
        expect(find.text('Seed ${p.seed}'), findsOneWidget);
      }
    });

    testWidgets('each card names its game and counts from the real puzzle', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap());
      await tester.pump();
      final p = dailyPuzzles(_day);
      final sudoku =
          (SudokuGenerator.generate(seed: p[0].seed, givens: 36)
                  as SdkSuccess<SudokuPuzzle>)
              .value;
      final kenken =
          (KenKenGenerator.generate(size: 4, seed: p[1].seed)
                  as SdkSuccess<KenKenPuzzle>)
              .value;
      final nono =
          (NonogramGenerator.generate(width: 5, height: 5, seed: p[2].seed)
                  as SdkSuccess<NonogramPuzzle>)
              .value;
      final filled = [
        for (var y = 0; y < 5; y++)
          for (var x = 0; x < 5; x++) nono.picture[GridPoint(x, y)],
      ].where((f) => f).length;
      Finder inCard(String game, String text) => find.descendant(
        of: find.byKey(Key('daily_$game')),
        matching: find.text(text),
      );
      expect(inCard('sudoku', 'Sudoku'), findsOneWidget);
      expect(inCard('sudoku', 'Clues: ${sudoku.givens}'), findsOneWidget);
      expect(inCard('kenken', 'KenKen'), findsOneWidget);
      expect(inCard('kenken', 'Cages: ${kenken.cages.length}'), findsOneWidget);
      expect(inCard('nonogram', 'Nonogram'), findsOneWidget);
      expect(inCard('nonogram', 'Filled cells: $filled'), findsOneWidget);
      final futo = FutoshikiGenerator.generate(size: 4, seed: p[3].seed).value!;
      final kakuro = KakuroGenerator.generate(size: 4, seed: p[4].seed).value!;
      final hitori = HitoriGenerator.generate(size: 5, seed: p[5].seed).value!;
      final kakuroClues = [
        for (var i = 0; i < 16; i++) kakuro.givens[GridPoint(i % 4, i ~/ 4)],
      ].where((v) => v != 0).length;
      final shaded = [
        for (var i = 0; i < 25; i++) hitori.solution[GridPoint(i % 5, i ~/ 5)],
      ].where((v) => v).length;
      expect(inCard('futoshiki', 'Futoshiki'), findsOneWidget);
      expect(
        inCard('futoshiki', 'Inequalities: ${futo.constraints.length}'),
        findsOneWidget,
      );
      expect(inCard('kakuro', 'Kakuro Lite'), findsOneWidget);
      expect(inCard('kakuro', 'Clues: $kakuroClues'), findsOneWidget);
      expect(inCard('hitori', 'Hitori'), findsOneWidget);
      expect(inCard('hitori', 'Shaded cells: $shaded'), findsOneWidget);
      final akari = AkariGenerator.generate(size: 5, seed: p[6].seed).value!;
      final bulbs = [
        for (var i = 0; i < 25; i++) akari.solution[GridPoint(i % 5, i ~/ 5)],
      ].where((v) => v).length;
      expect(inCard('akari', 'Akari'), findsOneWidget);
      expect(inCard('akari', 'Bulbs: $bulbs'), findsOneWidget);
      final slither = SlitherlinkGenerator.generate(
        size: 4,
        seed: p[7].seed,
      ).value!;
      final loop = Slitherlink.check(
        size: 4,
        clues: slither.clues,
        edges: slither.solution,
      ).value!.edgeCount;
      expect(inCard('slitherlink', 'Slitherlink'), findsOneWidget);
      expect(inCard('slitherlink', 'Loop edges: $loop'), findsOneWidget);
      final masyu = MasyuGenerator.generate(size: 5, seed: p[8].seed).value!;
      final circles = [
        for (var i = 0; i < 25; i++) masyu.circles[GridPoint(i % 5, i ~/ 5)],
      ].where((c) => c != 0).length;
      expect(inCard('masyu', 'Masyu'), findsOneWidget);
      expect(inCard('masyu', 'Circles: $circles'), findsOneWidget);
      final nuri = NurikabeGenerator.generate(size: 5, seed: p[9].seed).value!;
      final islands = [
        for (var i = 0; i < 25; i++) nuri.clues[GridPoint(i % 5, i ~/ 5)],
      ].where((c) => c != 0).length;
      expect(inCard('nurikabe', 'Nurikabe'), findsOneWidget);
      expect(inCard('nurikabe', 'Islands: $islands'), findsOneWidget);
      final tents = TentsAndTreesGenerator.generate(
        size: 5,
        seed: p[10].seed,
      ).value!;
      final trees = [
        for (var i = 0; i < 25; i++) tents.trees[GridPoint(i % 5, i ~/ 5)],
      ].where((t) => t).length;
      expect(inCard('tents', 'Tents and Trees'), findsOneWidget);
      expect(inCard('tents', 'Trees: $trees'), findsOneWidget);
    });

    testWidgets('next and previous day change the puzzles and the date', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap());
      await tester.pump();
      final today = dailyPuzzles(_day).first.fingerprint;
      await _tap(tester, 'dailyNext');
      expect(find.text('Day 2026-12-25 (UTC)'), findsOneWidget);
      expect(find.text('Fingerprint $today'), findsNothing);
      await _tap(tester, 'dailyPrev');
      expect(find.text('Day 2026-12-24 (UTC)'), findsOneWidget);
      expect(find.text('Fingerprint $today'), findsOneWidget);
      await _tap(tester, 'dailyPrev');
      expect(find.text('Day 2026-12-23 (UTC)'), findsOneWidget);
    });

    testWidgets('without an epochDay it uses the current UTC day', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(home: const DailyPuzzlesScreen()));
      await tester.pump();
      final now = epochDayUtc(DateTime.now().toUtc());
      final d = DateTime.utc(1970).add(Duration(days: now));
      final label =
          '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      expect(find.text('Day $label (UTC)'), findsOneWidget);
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
        expect(
          tester.takeException(),
          isNull,
          reason: '$size rtl $rtl x$scale',
        );
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      }
    });

    testWidgets('the hub opens the daily puzzles', (tester) async {
      await tester.pumpWidget(_wrap(home: const MiniGameHubScreen()));
      await tester.pump();
      await _tap(tester, 'hubDaily');
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(DailyPuzzlesScreen), findsOneWidget);
    });
  });
}
