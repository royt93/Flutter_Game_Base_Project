import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/grid_pathfinding.dart';
import 'package:roy_casual_kit/core/utils/kenken.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';

// Worked out separately in Python from the documented algorithm and the
// SeededRandom recipe: a seeded Latin square, a seeded split into cages, and the
// first attempt whose puzzle has exactly one solution.
const _pinned =
    r'''{"cases":[{"n":3,"seed":1,"attempts":1,"solution":["123","312","231"],"cages":[["add",7,[[1,0],[2,0],[2,1]]],["divide",3,[[1,1],[0,1]]],["multiply",6,[[0,2],[1,2],[2,2]]],["given",1,[[0,0]]]]},{"n":4,"seed":2,"attempts":1,"solution":["3214","1342","4123","2431"],"cages":[["multiply",24,[[2,3],[2,2],[1,3]]],["given",2,[[1,0]]],["add",9,[[3,0],[3,1],[3,2]]],["subtract",2,[[0,0],[0,1]]],["divide",4,[[2,0],[2,1]]],["given",3,[[1,1]]],["given",1,[[3,3]]],["add",7,[[0,2],[1,2],[0,3]]]]},{"n":5,"seed":7,"attempts":1,"solution":["43512","31254","54123","25341","12435"],"cages":[["add",8,[[3,2],[2,2],[3,1]]],["divide",2,[[4,0],[3,0]]],["subtract",2,[[0,2],[0,1]]],["add",10,[[1,3],[0,3],[2,3]]],["multiply",12,[[4,2],[4,1]]],["add",6,[[2,4],[1,4]]],["add",12,[[3,4],[4,4],[3,3]]],["given",1,[[4,3]]],["subtract",1,[[0,0],[1,0]]],["add",5,[[1,2],[1,1]]],["given",2,[[2,1]]],["given",5,[[2,0]]],["given",1,[[0,4]]]]},{"n":6,"seed":-3,"attempts":1,"solution":["512436","423165","351642","136254","645321","264513"],"cages":[["add",8,[[0,5],[0,4]]],["subtract",3,[[4,1],[4,0]]],["add",9,[[2,1],[2,2],[1,2]]],["divide",2,[[2,0],[3,0]]],["multiply",12,[[1,3],[1,4]]],["subtract",5,[[3,2],[3,1]]],["add",13,[[2,3],[3,3],[2,4]]],["multiply",8,[[0,1],[1,1]]],["add",9,[[4,3],[4,2]]],["multiply",8,[[5,3],[5,2]]],["divide",3,[[5,5],[5,4]]],["divide",3,[[0,2],[0,3]]],["multiply",120,[[1,5],[2,5],[3,5]]],["multiply",6,[[4,4],[3,4]]],["multiply",30,[[5,0],[5,1]]],["given",1,[[4,5]]],["subtract",4,[[1,0],[0,0]]]]},{"n":4,"seed":123456789,"attempts":1,"solution":["3142","4321","1234","2413"],"cages":[["divide",3,[[2,2],[2,3]]],["multiply",8,[[1,3],[0,3]]],["divide",2,[[1,2],[0,2]]],["subtract",2,[[3,0],[2,0]]],["add",8,[[3,1],[3,2],[3,3]]],["multiply",3,[[1,1],[1,0]]],["given",3,[[0,0]]],["given",4,[[0,1]]],["given",2,[[2,1]]]]},{"n":5,"seed":42,"attempts":1,"solution":["52341","13524","34152","25413","41235"],"cages":[["add",10,[[4,3],[4,4],[4,2]]],["multiply",16,[[4,0],[4,1],[3,0]]],["multiply",12,[[3,4],[3,3],[2,3]]],["add",6,[[0,4],[0,3]]],["add",7,[[0,0],[1,0]]],["subtract",2,[[0,1],[0,2]]],["given",3,[[1,1]]],["multiply",2,[[1,4],[2,4]]],["multiply",10,[[3,1],[2,1],[2,2]]],["multiply",20,[[1,3],[1,2]]],["given",5,[[3,2]]],["given",3,[[2,0]]]]},{"n":6,"seed":99,"attempts":1,"solution":["325641","532164","214536","163452","456213","641325"],"cages":[["subtract",1,[[1,5],[1,4]]],["subtract",3,[[0,4],[0,3]]],["subtract",2,[[5,4],[5,5]]],["given",1,[[2,5]]],["add",11,[[2,0],[3,0]]],["multiply",12,[[2,3],[3,3]]],["add",5,[[4,4],[4,5],[3,4]]],["subtract",5,[[1,3],[1,2]]],["given",6,[[4,1]]],["given",6,[[2,4]]],["given",3,[[0,0]]],["multiply",18,[[4,2],[5,2]]],["given",3,[[3,5]]],["multiply",4,[[5,1],[5,0]]],["given",5,[[3,2]]],["add",6,[[2,2],[2,1]]],["add",7,[[5,3],[4,3]]],["multiply",15,[[0,1],[1,1]]],["given",2,[[1,0]]],["given",2,[[0,2]]],["given",6,[[0,5]]],["given",4,[[4,0]]],["given",1,[[3,1]]]]},{"n":4,"seed":1,"attempts":3,"solution":["1234","2341","4123","3412"],"cages":[["multiply",24,[[1,0],[1,1],[2,1]]],["add",9,[[0,1],[0,2],[0,3]]],["add",5,[[3,0],[3,1]]],["multiply",8,[[3,3],[2,3],[1,3]]],["given",3,[[2,0]]],["add",6,[[1,2],[2,2],[3,2]]],["given",1,[[0,0]]]]},{"n":4,"seed":6,"attempts":8,"solution":["2143","3412","1234","4321"],"cages":[["given",1,[[2,1]]],["add",3,[[0,2],[1,2]]],["add",8,[[2,0],[3,0],[1,0]]],["multiply",24,[[0,0],[0,1],[1,1]]],["add",8,[[2,3],[1,3],[2,2]]],["multiply",8,[[3,2],[3,3],[3,1]]],["given",4,[[0,3]]]]}],"multi":[[1,3],[6,8],[15,3]]}''';

KenKenOperation _op(String name) =>
    KenKenOperation.values.firstWhere((o) => o.name == name);

KenKenCage _cage(KenKenOperation op, int target, List<(int, int)> cells) =>
    KenKenCage(
      cells: [for (final (x, y) in cells) GridPoint(x, y)],
      operation: op,
      target: target,
    );

SdkResult<KenKenSolveResult> _solve(
  int size,
  List<KenKenCage> cages, {
  int maxSolutions = 2,
  int maxNodes = 200000,
}) => KenKen.solve(
  size: size,
  cages: cages,
  maxSolutions: maxSolutions,
  maxNodes: maxNodes,
);

SdkResult<KenKenCheck> _check(int size, List<KenKenCage> cages, Grid<int> g) =>
    KenKen.check(size: size, cages: cages, board: g);

Grid<int> _grid(List<String> rows) => Grid<int>.generate(
  rows.first.length,
  rows.length,
  (p) => int.parse(rows[p.y][p.x]),
);

List<String> _rows(Grid<int> g) => [
  for (var y = 0; y < g.height; y++)
    [for (var x = 0; x < g.width; x++) g[GridPoint(x, y)]].join(),
];

void _invalid(SdkResult<Object?> r, [String? why]) {
  expect(r, isA<SdkFailure<Object?>>());
  final f = r as SdkFailure<Object?>;
  expect(f.kind, SdkErrorKind.validation);
  if (why != null) expect(f.message, contains(why));
}

bool _holds(KenKenCage c, List<int> v) {
  switch (c.operation) {
    case KenKenOperation.given:
      return v.single == c.target;
    case KenKenOperation.add:
      return v.reduce((a, b) => a + b) == c.target;
    case KenKenOperation.multiply:
      return v.reduce((a, b) => a * b) == c.target;
    case KenKenOperation.subtract:
      return (v[0] - v[1]).abs() == c.target;
    case KenKenOperation.divide:
      final hi = max(v[0], v[1]), lo = min(v[0], v[1]);
      return hi % lo == 0 && hi ~/ lo == c.target;
  }
}

// Every Latin square of the given order, by plain recursion.
List<List<int>> _latinSquares(int n) {
  final out = <List<int>>[];
  final g = List<int>.filled(n * n, 0);
  void go(int i) {
    if (i == n * n) {
      out.add(List.of(g));
      return;
    }
    final x = i % n, y = i ~/ n;
    for (var d = 1; d <= n; d++) {
      var clash = false;
      for (var k = 0; k < x && !clash; k++) {
        clash = g[y * n + k] == d;
      }
      for (var k = 0; k < y && !clash; k++) {
        clash = g[k * n + x] == d;
      }
      if (clash) continue;
      g[i] = d;
      go(i + 1);
      g[i] = 0;
    }
  }

  go(0);
  return out;
}

final _squares = {3: _latinSquares(3), 4: _latinSquares(4)};

// The solutions found by trying every Latin square against the cages.
List<List<int>> _bruteForce(int n, List<KenKenCage> cages) => [
  for (final sq in _squares[n]!)
    if (cages.every(
      (c) => _holds(c, [for (final p in c.cells) sq[p.y * n + p.x]]),
    ))
      sq,
];

// A random split of an n x n board into connected cages. Most targets come
// from a real Latin square (so there is at least one solution and often
// several); some are replaced by a random value (so there may be none).
List<KenKenCage> _randomCages(int n, Random random) {
  final square = _squares[n]![random.nextInt(_squares[n]!.length)];
  final own = List<int>.filled(n * n, -1);
  final groups = <List<int>>[];
  final order = List<int>.generate(n * n, (i) => i)..shuffle(random);
  for (final start in order) {
    if (own[start] != -1) continue;
    final cells = [start];
    own[start] = groups.length;
    final size = 1 + random.nextInt(3);
    while (cells.length < size) {
      final cand = <int>{};
      for (final c in cells) {
        final x = c % n, y = c ~/ n;
        for (final (dx, dy) in const [(0, -1), (1, 0), (0, 1), (-1, 0)]) {
          final nx = x + dx, ny = y + dy;
          if (nx >= 0 &&
              ny >= 0 &&
              nx < n &&
              ny < n &&
              own[ny * n + nx] == -1) {
            cand.add(ny * n + nx);
          }
        }
      }
      if (cand.isEmpty) break;
      final pick = (cand.toList()..sort())[random.nextInt(cand.length)];
      cells.add(pick);
      own[pick] = groups.length;
    }
    groups.add(cells);
  }
  return [
    for (final cells in groups)
      () {
        final pts = [for (final c in cells) GridPoint(c % n, c ~/ n)];
        final values = [for (final c in cells) square[c]];
        if (cells.length == 1) {
          return KenKenCage(
            cells: pts,
            operation: KenKenOperation.given,
            target: random.nextInt(8) == 0
                ? 1 + random.nextInt(n)
                : values.single,
          );
        }
        final ops = cells.length == 2
            ? KenKenOperation.values.skip(1).toList()
            : [KenKenOperation.add, KenKenOperation.multiply];
        final op = ops[random.nextInt(ops.length)];
        final hi = values.reduce(max), lo = values.reduce(min);
        var target = switch (op) {
          KenKenOperation.add => values.reduce((a, b) => a + b),
          KenKenOperation.multiply => values.reduce((a, b) => a * b),
          KenKenOperation.subtract => hi - lo,
          _ => hi % lo == 0 ? hi ~/ lo : 2,
        };
        // Some cages get a made-up target within the allowed range.
        if (random.nextInt(8) == 0) {
          target = switch (op) {
            KenKenOperation.subtract => 1 + random.nextInt(n - 1),
            KenKenOperation.divide => 2 + random.nextInt(n - 1),
            _ => 1 + random.nextInt(n * n * 2),
          };
        }
        return KenKenCage(cells: pts, operation: op, target: target);
      }(),
  ];
}

List<KenKenCage> _fromPinned(List<dynamic> raw) => [
  for (final c in raw)
    _cage(_op(c[0] as String), c[1] as int, [
      for (final p in c[2] as List) ((p as List)[0] as int, p[1] as int),
    ]),
];

void main() {
  final pinned = (jsonDecode(_pinned) as Map<String, dynamic>)['cases'] as List;

  group('cage rules', () {
    // A valid 3 x 3 board to bend: one cage of every kind.
    List<KenKenCage> base() => [
      _cage(KenKenOperation.given, 1, [(0, 0)]),
      _cage(KenKenOperation.add, 7, [(1, 0), (2, 0), (2, 1)]),
      _cage(KenKenOperation.divide, 3, [(1, 1), (0, 1)]),
      _cage(KenKenOperation.multiply, 6, [(0, 2), (1, 2), (2, 2)]),
    ];

    test('the base board is accepted and has the known solution', () {
      final r = (_solve(3, base()) as SdkSuccess<KenKenSolveResult>).value;
      expect(r.complete, isTrue);
      expect(r.solutions.map(_rows), [
        ['123', '312', '231'],
      ]);
    });

    test('board size is 3..6', () {
      _invalid(_solve(2, base()), 'size');
      _invalid(_solve(7, base()), 'size');
      _invalid(_solve(0, base()), 'size');
      for (final ok in [3, 4, 5, 6]) {
        final cages = [
          for (var y = 0; y < ok; y++)
            for (var x = 0; x < ok; x++)
              _cage(KenKenOperation.given, 1, [(x, y)]),
        ];
        expect(_solve(ok, cages).isSuccess, isTrue, reason: '$ok');
      }
    });

    test('every cell must be in exactly one cage', () {
      _invalid(_solve(3, base().sublist(0, 3)), 'cover');
      _invalid(_solve(3, const []), 'cover');
      final overlap = [
        ...base(),
        _cage(KenKenOperation.given, 1, [(0, 0)]),
      ];
      _invalid(_solve(3, overlap), 'more than one');
    });

    test('cells must be on the board and not repeated in a cage', () {
      for (final (x, y) in [(3, 0), (0, 3), (-1, 0), (0, -1)]) {
        final cages = [
          ...base().sublist(0, 3),
          _cage(KenKenOperation.multiply, 6, [(0, 2), (1, 2), (x, y)]),
        ];
        _invalid(_solve(3, cages), 'board');
      }
      final twice = [
        ...base().sublist(0, 3),
        _cage(KenKenOperation.multiply, 6, [(0, 2), (1, 2), (1, 2)]),
      ];
      _invalid(_solve(3, twice), 'twice');
    });

    test('a cage must be connected through shared sides', () {
      final apart = [
        _cage(KenKenOperation.add, 3, [(0, 0), (2, 0)]),
        _cage(KenKenOperation.given, 1, [(1, 0)]),
        for (var y = 1; y < 3; y++)
          for (var x = 0; x < 3; x++) _cage(KenKenOperation.given, 1, [(x, y)]),
      ];
      _invalid(_solve(3, apart), 'connected');
      final diagonal = [
        _cage(KenKenOperation.add, 3, [(0, 0), (1, 1)]),
        _cage(KenKenOperation.given, 1, [(1, 0)]),
        _cage(KenKenOperation.given, 1, [(2, 0)]),
        _cage(KenKenOperation.given, 1, [(0, 1)]),
        for (var x = 2; x < 3; x++) _cage(KenKenOperation.given, 1, [(x, 1)]),
        for (var x = 0; x < 3; x++) _cage(KenKenOperation.given, 1, [(x, 2)]),
      ];
      _invalid(_solve(3, diagonal), 'connected');
    });

    test('cell counts per operation', () {
      List<KenKenCage> withFirst(KenKenCage c, List<(int, int)> rest) => [
        c,
        for (final (x, y) in rest) _cage(KenKenOperation.given, 1, [(x, y)]),
      ];
      final fill = [
        (1, 0), (2, 0), (0, 1), (1, 1), (2, 1), (0, 2), (1, 2), (2, 2), //
      ];
      // given: exactly one cell
      _invalid(
        _solve(
          3,
          withFirst(
            _cage(KenKenOperation.given, 1, [(0, 0), (1, 0)]),
            fill.sublist(1),
          ),
        ),
        'given',
      );
      // add and multiply: at least two cells (one cell is a given)
      _invalid(
        _solve(3, withFirst(_cage(KenKenOperation.add, 1, [(0, 0)]), fill)),
        'cells',
      );
      _invalid(
        _solve(
          3,
          withFirst(_cage(KenKenOperation.multiply, 1, [(0, 0)]), fill),
        ),
        'cells',
      );
      // subtract and divide: exactly two cells
      _invalid(
        _solve(
          3,
          withFirst(
            _cage(KenKenOperation.subtract, 1, [(0, 0), (1, 0), (2, 0)]),
            fill.sublist(2),
          ),
        ),
        'two cells',
      );
      _invalid(
        _solve(3, withFirst(_cage(KenKenOperation.divide, 2, [(0, 0)]), fill)),
        'two cells',
      );
      _invalid(
        _solve(
          3,
          withFirst(
            _cage(KenKenOperation.divide, 2, [(0, 0), (1, 0), (2, 0)]),
            fill.sublist(2),
          ),
        ),
        'two cells',
      );
      expect(
        _solve(
          3,
          withFirst(
            _cage(KenKenOperation.subtract, 1, [(0, 0), (1, 0)]),
            fill.sublist(1),
          ),
        ).isSuccess,
        isTrue,
      );
    });

    test('targets must be possible values', () {
      KenKenCage g(int t) => _cage(KenKenOperation.given, t, [(0, 0)]);
      List<KenKenCage> board(KenKenCage first) => [
        first,
        for (var i = 1; i < 9; i++)
          _cage(KenKenOperation.given, 1, [(i % 3, i ~/ 3)]),
      ];
      for (final t in [0, 4, -1]) {
        _invalid(_solve(3, board(g(t))), 'target');
      }
      for (final t in [1, 3]) {
        expect(_solve(3, board(g(t))).isSuccess, isTrue);
      }
      KenKenCage two(KenKenOperation op, int t) =>
          _cage(op, t, [(0, 0), (1, 0)]);
      List<KenKenCage> pair(KenKenCage c) => [
        c,
        for (var i = 2; i < 9; i++)
          _cage(KenKenOperation.given, 1, [(i % 3, i ~/ 3)]),
      ];
      for (final t in [0, 3, -1]) {
        _invalid(_solve(3, pair(two(KenKenOperation.subtract, t))), 'target');
      }
      for (final t in [1, 2]) {
        expect(
          _solve(3, pair(two(KenKenOperation.subtract, t))).isSuccess,
          isTrue,
        );
      }
      for (final t in [1, 4, 0]) {
        _invalid(_solve(3, pair(two(KenKenOperation.divide, t))), 'target');
      }
      for (final t in [2, 3]) {
        expect(
          _solve(3, pair(two(KenKenOperation.divide, t))).isSuccess,
          isTrue,
        );
      }
      for (final op in [KenKenOperation.add, KenKenOperation.multiply]) {
        _invalid(_solve(3, pair(two(op, 0))), 'target');
        _invalid(_solve(3, pair(two(op, 100001))), 'target');
        expect(_solve(3, pair(two(op, 100000))).isSuccess, isTrue);
        expect(_solve(3, pair(two(op, 1))).isSuccess, isTrue);
      }
    });

    test('a cage may hold at most eight cells', () {
      List<KenKenCage> shaped(int len) => [
        _cage(KenKenOperation.add, 3, [
          for (var x = 0; x < len; x++) (x % 6, x ~/ 6),
        ]),
        for (var y = 0; y < 6; y++)
          for (var x = 0; x < 6; x++)
            if (y * 6 + x >= len) _cage(KenKenOperation.given, 1, [(x, y)]),
      ];
      expect(_solve(6, shaped(8)).isSuccess, isTrue);
      _invalid(_solve(6, shaped(9)), 'cells');
    });

    test('the node budget is exact: 21 digits tried finish the base board', () {
      // 21 is the number of digits the search tries on this board, worked out
      // separately in Python.
      final done =
          (_solve(3, base(), maxNodes: 21) as SdkSuccess<KenKenSolveResult>)
              .value;
      expect(done.complete, isTrue);
      expect(done.solutions.length, 1);
      final short =
          (_solve(3, base(), maxNodes: 20) as SdkSuccess<KenKenSolveResult>)
              .value;
      expect(short.complete, isFalse);
    });

    test('solve limits', () {
      _invalid(_solve(3, base(), maxSolutions: 0), 'maxSolutions');
      _invalid(_solve(3, base(), maxSolutions: 101), 'maxSolutions');
      _invalid(_solve(3, base(), maxNodes: 0), 'maxNodes');
      _invalid(_solve(3, base(), maxNodes: 10000001), 'maxNodes');
      expect(_solve(3, base(), maxSolutions: 100).isSuccess, isTrue);
      expect(_solve(3, base(), maxNodes: 10000000).isSuccess, isTrue);
      expect(_solve(3, base(), maxSolutions: 1, maxNodes: 1).isSuccess, isTrue);
    });
  });

  group('solve against brute force', () {
    test('random cages on 3 x 3 and 4 x 4 boards', () {
      var zero = 0, one = 0, many = 0;
      for (var i = 0; i < 220; i++) {
        final n = i.isEven ? 3 : 4;
        final cages = _randomCages(n, Random(i));
        final want = _bruteForce(n, cages);
        final r =
            (_solve(n, cages, maxSolutions: 100)
                    as SdkSuccess<KenKenSolveResult>)
                .value;
        expect(r.complete, isTrue, reason: 'case $i');
        expect(r.solutions.map(_rows).toSet(), {
          for (final sq in want)
            [
              for (var y = 0; y < n; y++)
                [for (var x = 0; x < n; x++) sq[y * n + x]].join(),
            ],
        }, reason: 'case $i');
        expect(r.solutions.length, want.length, reason: 'case $i');
        if (want.isEmpty) zero++;
        if (want.length == 1) one++;
        if (want.length > 1) many++;
      }
      expect(zero, greaterThan(10));
      expect(one, greaterThan(10));
      expect(many, greaterThan(10));
    });

    test('maxSolutions stops the search and a tiny budget is reported', () {
      // Each half row adds to 5 (a 1 and a 4, or a 2 and a 3): many squares fit.
      final cages = [
        for (var y = 0; y < 4; y++)
          for (var x = 0; x < 4; x += 2)
            _cage(KenKenOperation.add, 5, [(x, y), (x + 1, y)]),
      ];
      expect(_bruteForce(4, cages).length, greaterThan(3));
      final few =
          (_solve(4, cages, maxSolutions: 3) as SdkSuccess<KenKenSolveResult>)
              .value;
      expect(few.solutions.length, 3);
      expect(few.complete, isTrue);
      final starved =
          (_solve(4, cages, maxNodes: 4) as SdkSuccess<KenKenSolveResult>)
              .value;
      expect(starved.complete, isFalse);
    });
  });

  group('check', () {
    final cages = [
      _cage(KenKenOperation.add, 7, [(1, 0), (2, 0), (2, 1)]),
      _cage(KenKenOperation.divide, 3, [(1, 1), (0, 1)]),
      _cage(KenKenOperation.multiply, 6, [(0, 2), (1, 2), (2, 2)]),
      _cage(KenKenOperation.given, 1, [(0, 0)]),
    ];
    final solution = _grid(['123', '312', '231']);

    test('the solution passes, an empty board has nothing wrong yet', () {
      final ok = (_check(3, cages, solution) as SdkSuccess<KenKenCheck>).value;
      expect(ok.conflicts, isEmpty);
      expect(ok.brokenCages, isEmpty);
      expect(ok.isSolved, isTrue);
      final blank =
          (_check(3, cages, Grid<int>.filled(3, 3, 0))
                  as SdkSuccess<KenKenCheck>)
              .value;
      expect(blank.conflicts, isEmpty);
      expect(blank.brokenCages, isEmpty);
      expect(blank.isSolved, isFalse);
    });

    test('repeats in a row or a column are conflicts, in reading order', () {
      final g = _grid(['123', '312', '231']);
      g[const GridPoint(2, 2)] = 3; // row 2 now 2,3,3 and column 2 is 3,2,3
      final r = (_check(3, cages, g) as SdkSuccess<KenKenCheck>).value;
      expect(r.conflicts, [
        const GridPoint(2, 0),
        const GridPoint(1, 2),
        const GridPoint(2, 2),
      ]);
      expect(r.isSolved, isFalse);
    });

    test(
      'a finished cage that breaks its rule is listed, an unfinished is not',
      () {
        final g = _grid(['123', '312', '231']);
        g[const GridPoint(0, 0)] = 2; // the given 1 is now 2
        var r = (_check(3, cages, g) as SdkSuccess<KenKenCheck>).value;
        expect(r.brokenCages, contains(3));
        // Unfinish the divide cage: it is no longer judged.
        g[const GridPoint(0, 0)] = 1;
        g[const GridPoint(0, 1)] = 0;
        r = (_check(3, cages, g) as SdkSuccess<KenKenCheck>).value;
        expect(r.brokenCages, isEmpty);
        // Wrong divide: 3 and 3 cannot be (also a conflict in the row).
        g[const GridPoint(0, 1)] = 2;
        r = (_check(3, cages, g) as SdkSuccess<KenKenCheck>).value;
        expect(r.brokenCages, [1]);
      },
    );

    test('each operation is judged by its own rule', () {
      // Subtract is the absolute difference, divide needs an exact quotient.
      final sub = [
        _cage(KenKenOperation.subtract, 1, [(0, 0), (1, 0)]),
        for (var i = 2; i < 9; i++)
          _cage(KenKenOperation.given, 1, [(i % 3, i ~/ 3)]),
      ];
      List<int> broken(List<KenKenCage> cs, Grid<int> g) =>
          (_check(3, cs, g) as SdkSuccess<KenKenCheck>).value.brokenCages;
      final g = Grid<int>.filled(3, 3, 0);
      g[const GridPoint(0, 0)] = 3;
      g[const GridPoint(1, 0)] = 2;
      expect(broken(sub, g), isEmpty); // 3 - 2 = 1
      g[const GridPoint(0, 0)] = 2;
      g[const GridPoint(1, 0)] = 3;
      expect(broken(sub, g), isEmpty); // |2 - 3| = 1 either way round
      g[const GridPoint(1, 0)] = 1;
      expect(broken(sub, g), isEmpty); // 2 - 1 = 1
      g[const GridPoint(1, 0)] = 3;
      g[const GridPoint(0, 0)] = 1;
      expect(broken(sub, g), [0]); // |1 - 3| = 2
      final div = [
        _cage(KenKenOperation.divide, 3, [(0, 0), (1, 0)]),
        for (var i = 2; i < 9; i++)
          _cage(KenKenOperation.given, 1, [(i % 3, i ~/ 3)]),
      ];
      g[const GridPoint(0, 0)] = 3;
      g[const GridPoint(1, 0)] = 1;
      expect(broken(div, g), isEmpty); // 3 / 1
      g[const GridPoint(0, 0)] = 1;
      g[const GridPoint(1, 0)] = 3;
      expect(broken(div, g), isEmpty); // 3 / 1 the other way round
      g[const GridPoint(0, 0)] = 2;
      g[const GridPoint(1, 0)] = 3;
      expect(broken(div, g), [0]); // 3 / 2 is not exact
    });

    test('a quotient with a remainder does not count as division', () {
      // 5 / 2 has quotient 2 but is not exact; 4 / 2 is.
      List<KenKenCage> board() => [
        _cage(KenKenOperation.divide, 2, [(0, 0), (1, 0)]),
        for (var i = 2; i < 25; i++)
          _cage(KenKenOperation.given, 1, [(i % 5, i ~/ 5)]),
      ];
      final g = Grid<int>.filled(5, 5, 0)
        ..[const GridPoint(0, 0)] = 5
        ..[const GridPoint(1, 0)] = 2;
      expect(
        (KenKen.check(size: 5, cages: board(), board: g)
                as SdkSuccess<KenKenCheck>)
            .value
            .brokenCages,
        [0],
      );
      g[const GridPoint(0, 0)] = 4;
      expect(
        (KenKen.check(size: 5, cages: board(), board: g)
                as SdkSuccess<KenKenCheck>)
            .value
            .brokenCages,
        isEmpty,
      );
    });

    test('bad boards are validation failures', () {
      _invalid(_check(3, cages, Grid<int>.filled(4, 3, 0)), 'size');
      _invalid(_check(3, cages, Grid<int>.filled(3, 4, 0)), 'size');
      _invalid(_check(3, cages, Grid<int>.filled(3, 3, 4)), '0..3');
      _invalid(_check(3, cages, Grid<int>.filled(3, 3, -1)), '0..3');
      _invalid(_check(2, cages, Grid<int>.filled(3, 3, 0)), 'size');
      _invalid(_check(3, cages.sublist(1), solution), 'cover');
    });
  });

  group('generate', () {
    SdkResult<KenKenPuzzle> gen(
      int n,
      int seed, {
      int attempts = 100,
      int nodes = 200000,
    }) => KenKenGenerator.generate(
      size: n,
      seed: seed,
      maxAttempts: attempts,
      maxNodesPerCheck: nodes,
    );

    test('puzzles match an independent computation of the algorithm', () {
      for (final c in pinned) {
        final n = c['n'] as int, seed = c['seed'] as int;
        final p = (gen(n, seed) as SdkSuccess<KenKenPuzzle>).value;
        expect(p.size, n, reason: 'seed $seed');
        expect(
          _rows(p.solution),
          (c['solution'] as List).cast<String>(),
          reason: 'seed $seed',
        );
        expect(p.attempts, c['attempts'], reason: 'seed $seed');
        final want = _fromPinned(c['cages'] as List);
        expect(p.cages.length, want.length, reason: 'seed $seed');
        for (var i = 0; i < want.length; i++) {
          expect(
            p.cages[i].operation,
            want[i].operation,
            reason: 'seed $seed cage $i',
          );
          expect(
            p.cages[i].target,
            want[i].target,
            reason: 'seed $seed cage $i',
          );
          expect(p.cages[i].cells, want[i].cells, reason: 'seed $seed cage $i');
        }
      }
    });

    test('too few attempts, or a starved search, is a retryable failure', () {
      // Seed 1 on 4 x 4 needs three attempts; seed 6 needs eight.
      for (final (seed, need) in [(1, 3), (6, 8)]) {
        final r = gen(4, seed, attempts: need - 1);
        expect(r, isA<SdkFailure<KenKenPuzzle>>());
        final f = r as SdkFailure<KenKenPuzzle>;
        expect(f.kind, isNot(SdkErrorKind.validation));
        expect(f.retryable, isTrue);
        expect(f.message, contains('attempts'));
        expect(gen(4, seed, attempts: need).isSuccess, isTrue);
      }
      // A budget of one node can never prove a 5 x 5 puzzle unique.
      final starved = gen(5, 7, nodes: 1);
      expect(starved, isA<SdkFailure<KenKenPuzzle>>());
      expect((starved as SdkFailure<KenKenPuzzle>).retryable, isTrue);
    });

    test('every puzzle has exactly one solution, the stored one', () {
      for (var seed = 0; seed < 40; seed++) {
        for (final n in [3, 4, 5, 6]) {
          final p = (gen(n, seed) as SdkSuccess<KenKenPuzzle>).value;
          final tag = 'n $n seed $seed';
          final solved =
              (_check(n, p.cages, p.solution) as SdkSuccess<KenKenCheck>).value;
          expect(solved.isSolved, isTrue, reason: tag);
          final r = (_solve(n, p.cages) as SdkSuccess<KenKenSolveResult>).value;
          expect(r.complete, isTrue, reason: tag);
          expect(r.solutions.length, 1, reason: tag);
          expect(_rows(r.solutions.single), _rows(p.solution), reason: tag);
          if (n <= 4) {
            final all = _bruteForce(n, p.cages);
            expect(all.length, 1, reason: tag);
          }
          expect(p.attempts, greaterThanOrEqualTo(1), reason: tag);
        }
      }
    });

    test('cages follow the operation rules and cover the board', () {
      for (var seed = 0; seed < 30; seed++) {
        final p = (gen(5, seed) as SdkSuccess<KenKenPuzzle>).value;
        final seen = <GridPoint>{};
        for (final c in p.cages) {
          expect(c.cells.length, inInclusiveRange(1, 3));
          expect(c.operation == KenKenOperation.given, c.cells.length == 1);
          if (c.cells.length > 2) {
            expect(
              c.operation == KenKenOperation.add ||
                  c.operation == KenKenOperation.multiply,
              isTrue,
            );
          }
          for (final cell in c.cells) {
            expect(seen.add(cell), isTrue);
          }
        }
        expect(seen.length, 25);
      }
    });

    test('the same arguments give the same puzzle, other seeds differ', () {
      String key(int seed) {
        final p = (gen(5, seed) as SdkSuccess<KenKenPuzzle>).value;
        return '${_rows(p.solution)} ${[for (final c in p.cages) '${c.operation.name}${c.target}${c.cells}']}';
      }

      expect(key(11), key(11));
      expect({for (var s = 0; s < 8; s++) key(s)}.length, 8);
    });

    test('no search budget ever yields a puzzle with several solutions', () {
      // A check that runs out of budget after seeing one solution proves
      // nothing, so it must not count as unique.
      for (final n in [3, 4]) {
        for (var seed = 0; seed < 4; seed++) {
          for (var budget = 1; budget <= 120; budget++) {
            final r = gen(n, seed, attempts: 5, nodes: budget);
            if (r is SdkSuccess<KenKenPuzzle>) {
              expect(
                _bruteForce(n, r.value.cages).length,
                1,
                reason: 'n $n seed $seed budget $budget',
              );
            }
          }
        }
      }
    });

    test('the arguments are checked', () {
      for (final bad in [2, 7, 0, -1]) {
        _invalid(gen(bad, 1), 'size');
      }
      _invalid(gen(4, 1, attempts: 0), 'maxAttempts');
      _invalid(gen(4, 1, attempts: 1001), 'maxAttempts');
      _invalid(gen(4, 1, nodes: 0), 'maxNodesPerCheck');
      _invalid(gen(4, 1, nodes: 10000001), 'maxNodesPerCheck');
      for (final s in [0, -1, 1 << 40]) {
        expect(gen(4, s).isSuccess, isTrue);
      }
      expect(gen(4, 2, attempts: 1000, nodes: 10000000).isSuccess, isTrue);
    });
  });
}
