import 'dart:typed_data';

import 'grid_pathfinding.dart';
import 'loop_region.dart';
import 'sdk_result.dart';
import 'seeded_random.dart';

/// The edges of a Masyu loop on a `size x size` board of cells; the loop runs
/// through cell centres.
///
/// [horizontal] is `size - 1` wide and `size` tall: `horizontal[(x, y)]`
/// joins cell `(x, y)` to `(x + 1, y)`. [vertical] is `size` wide and
/// `size - 1` tall: `vertical[(x, y)]` joins cell `(x, y)` to `(x, y + 1)`.
class MasyuEdges {
  /// Wraps the two edge grids.
  const MasyuEdges(this.horizontal, this.vertical);

  /// An edge set with no edge drawn. [size] must be at least 2 (a smaller
  /// grid throws `ArgumentError`, like any [Grid] constructor).
  factory MasyuEdges.empty(int size) => MasyuEdges(
    Grid<bool>.filled(size - 1, size, false),
    Grid<bool>.filled(size, size - 1, false),
  );

  /// Horizontal edges (`size - 1` wide, `size` tall).
  final Grid<bool> horizontal;

  /// Vertical edges (`size` wide, `size - 1` tall).
  final Grid<bool> vertical;
}

/// The outcome of [Masyu.solve].
class MasyuSolveResult {
  const MasyuSolveResult._(this.solutions, this.complete);

  /// The loops found, at most `maxSolutions` of them.
  final List<MasyuEdges> solutions;

  /// Whether the search finished within its budget (`true`) or hit `maxNodes`
  /// first (`false`).
  final bool complete;
}

/// How a player's drawing stands against the Masyu rules, from [Masyu.check].
class MasyuCheck {
  const MasyuCheck._(
    this.badCells,
    this.wrongCircles,
    this.loopCount,
    this.edgeCount,
  );

  /// Cells touching one edge or three or four edges; a finished loop only has
  /// cells touching none or two.
  final List<GridPoint> badCells;

  /// Circle cells whose rule is not met by the drawn edges (including a
  /// circle the loop does not pass through).
  final List<GridPoint> wrongCircles;

  /// Separate closed loops among the drawn edges (`0` when nothing is drawn or
  /// when a bad cell stops the edges forming loops).
  final int loopCount;

  /// Edges drawn.
  final int edgeCount;

  /// Whether the drawing is exactly one loop that satisfies every circle.
  bool get isSolved =>
      badCells.isEmpty && wrongCircles.isEmpty && loopCount == 1;
}

/// A generated Masyu puzzle with its proven unique [solution].
class MasyuPuzzle {
  const MasyuPuzzle._(this.size, this.circles, this.solution, this.attempts);

  /// The board side in cells (`4..6`).
  final int size;

  /// `0` no circle, [Masyu.white] or [Masyu.black].
  final Grid<int> circles;

  /// The one and only valid loop.
  final MasyuEdges solution;

  /// Random loops drawn before this unique puzzle was accepted.
  final int attempts;
}

/// Solving and checking Masyu boards: draw one closed loop through cell
/// centres. It must pass through every circle. At a white circle the loop goes
/// straight and turns in at least one of the two cells next to it along the
/// line. At a black circle the loop turns and goes straight through both
/// cells next to it.
abstract final class Masyu {
  /// Value of a white circle in a circle grid.
  static const int white = 1;

  /// Value of a black circle in a circle grid.
  static const int black = 2;

  /// Smallest allowed board side.
  static const int minSize = 4;

  /// Largest allowed board side.
  static const int maxSize = 6;

  /// Maximum solutions [solve] may be asked for.
  static const int maxSolutionsLimit = 100;

  /// Maximum search nodes [solve] accepts.
  static const int maxNodesLimit = 10000000;

  static String? _problem(int size, Grid<int> circles) {
    if (size < minSize || size > maxSize) {
      return 'board size must be $minSize..$maxSize';
    }
    if (circles.width != size || circles.height != size) {
      return 'the circle grid size must be $size x $size';
    }
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final c = circles[GridPoint(x, y)];
        if (c < 0 || c > 2) return 'circles must be 0, 1 (white) or 2 (black)';
      }
    }
    return null;
  }

  /// Finds up to [maxSolutions] (1..100) loops that satisfy [circles], trying
  /// at most [maxNodes] (1..10,000,000) decisions. Never throws.
  static SdkResult<MasyuSolveResult> solve({
    required int size,
    required Grid<int> circles,
    int maxSolutions = 2,
    int maxNodes = 200000,
  }) {
    SdkResult<MasyuSolveResult> bad(String why) => SdkFailure<MasyuSolveResult>(
      kind: SdkErrorKind.validation,
      message: why,
    );
    final problem = _problem(size, circles);
    if (problem != null) return bad(problem);
    if (maxSolutions < 1 || maxSolutions > maxSolutionsLimit) {
      return bad('maxSolutions must be 1..$maxSolutionsLimit');
    }
    if (maxNodes < 1 || maxNodes > maxNodesLimit) {
      return bad('maxNodes must be 1..$maxNodesLimit');
    }
    final search = _Search(size, circles, maxSolutions, maxNodes)..dfs(0);
    return SdkSuccess(
      MasyuSolveResult._([
        for (final s in search.solutions) search.toEdges(s),
      ], !search.aborted),
    );
  }

  /// Evaluates [edges] against [circles]. Never throws.
  static SdkResult<MasyuCheck> check({
    required int size,
    required Grid<int> circles,
    required MasyuEdges edges,
  }) {
    SdkResult<MasyuCheck> bad(String why) =>
        SdkFailure<MasyuCheck>(kind: SdkErrorKind.validation, message: why);
    final problem = _problem(size, circles);
    if (problem != null) return bad(problem);
    final h = edges.horizontal, v = edges.vertical;
    if (h.width != size - 1 || h.height != size) {
      return bad('horizontal edges must be ${size - 1} x $size');
    }
    if (v.width != size || v.height != size - 1) {
      return bad('vertical edges must be $size x ${size - 1}');
    }
    final search = _Search(size, circles, 1, 1);
    final degree = List<int>.filled(size * size, 0);
    final adjacent = List<List<int>>.generate(size * size, (_) => []);
    var count = 0;
    for (var e = 0; e < search.state.length; e++) {
      final a = search.ends[2 * e], b = search.ends[2 * e + 1];
      final on = b == a + 1
          ? h[GridPoint(a % size, a ~/ size)]
          : v[GridPoint(a % size, a ~/ size)];
      search.state[e] = on ? 1 : 2;
      if (!on) continue;
      degree[a]++;
      degree[b]++;
      adjacent[a].add(b);
      adjacent[b].add(a);
      count++;
    }
    final badCells = [
      for (var i = 0; i < size * size; i++)
        if (degree[i] == 1 || degree[i] > 2) GridPoint(i % size, i ~/ size),
    ];
    final wrong = [
      for (var i = 0; i < size * size; i++)
        if (search.circle[i] != 0 && !search.circleOk(i))
          GridPoint(i % size, i ~/ size),
    ];
    var loops = 0;
    if (badCells.isEmpty) {
      final seen = List<bool>.filled(size * size, false);
      for (var i = 0; i < size * size; i++) {
        if (degree[i] == 0 || seen[i]) continue;
        loops++;
        final stack = [i];
        seen[i] = true;
        while (stack.isNotEmpty) {
          for (final b in adjacent[stack.removeLast()]) {
            if (!seen[b]) {
              seen[b] = true;
              stack.add(b);
            }
          }
        }
      }
    }
    return SdkSuccess(MasyuCheck._(badCells, wrong, loops, count));
  }
}

/// Directions in the order left, right, up, down.
const _dx = [-1, 1, 0, 0];
const _dy = [0, 0, -1, 1];

class _Search {
  _Search(this.size, Grid<int> circleGrid, this.maxSolutions, this.maxNodes)
    : circle = Int8List(size * size) {
    final n = size * size;
    for (var i = 0; i < n; i++) {
      circle[i] = circleGrid[GridPoint(i % size, i ~/ size)];
    }
    edgeOf = Int32List(n * 4)..fillRange(0, n * 4, -1);
    // Edge order: each cell in reading order, its right edge then its down
    // edge, so a cell is complete soon after the scan passes it.
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final i = y * size + x;
        if (x < size - 1) _addEdge(i, i + 1, 1, 0);
        if (y < size - 1) _addEdge(i, i + size, 3, 2);
      }
    }
    state = Int8List(ends.length ~/ 2);
    vOn = Uint8List(n);
    vOpen = Uint8List(n);
    for (var e = 0; e < state.length; e++) {
      vOpen[ends[2 * e]]++;
      vOpen[ends[2 * e + 1]]++;
    }
    at = List<List<int>>.generate(n, (_) => []);
    for (var e = 0; e < state.length; e++) {
      at[ends[2 * e]].add(e);
      at[ends[2 * e + 1]].add(e);
    }
    for (var i = 0; i < n; i++) {
      if (circle[i] != 0) circleCells.add(i);
    }
  }

  final int size;
  final int maxSolutions;
  final int maxNodes;
  final Int8List circle;
  final ends = <int>[];

  /// `edgeOf[4 * cell + dir]` is the edge id or -1 at the border.
  late final Int32List edgeOf;
  late final Int8List state;
  late final Uint8List vOn;
  late final Uint8List vOpen;
  late final List<List<int>> at;
  final circleCells = <int>[];
  final solutions = <Uint8List>[];
  bool aborted = false;
  int _nodes = 0;
  int _onTotal = 0;

  void _addEdge(int a, int b, int dirAB, int dirBA) {
    final e = ends.length ~/ 2;
    ends
      ..add(a)
      ..add(b);
    edgeOf[4 * a + dirAB] = e;
    edgeOf[4 * b + dirBA] = e;
  }

  MasyuEdges toEdges(Uint8List s) {
    final h = Grid<bool>.filled(size - 1, size, false);
    final v = Grid<bool>.filled(size, size - 1, false);
    for (var e = 0; e < s.length; e++) {
      if (s[e] != 1) continue;
      final a = ends[2 * e], b = ends[2 * e + 1];
      if (b == a + 1) {
        h[GridPoint(a % size, a ~/ size)] = true;
      } else {
        v[GridPoint(a % size, a ~/ size)] = true;
      }
    }
    return MasyuEdges(h, v);
  }

  /// Edge from [cell] in direction [d]: 0 unknown, 1 on, 2 off (the border is
  /// off).
  int _edge(int cell, int d) {
    final e = edgeOf[4 * cell + d];
    return e < 0 ? 2 : state[e];
  }

  int _next(int cell, int d) {
    final x = cell % size + _dx[d], y = cell ~/ size + _dy[d];
    return x < 0 || y < 0 || x >= size || y >= size ? -1 : y * size + x;
  }

  /// Whether the loop could still turn at [cell]: one of its edges across the
  /// line (given by [horizontal]) is not off.
  bool _canTurn(int cell, bool horizontal) => horizontal
      ? _edge(cell, 2) != 2 || _edge(cell, 3) != 2
      : _edge(cell, 0) != 2 || _edge(cell, 1) != 2;

  bool _whiteOk(int c) {
    for (final horizontal in const [true, false]) {
      final a = horizontal ? 0 : 2, b = horizontal ? 1 : 3;
      final p = horizontal ? 2 : 0, q = horizontal ? 3 : 1;
      if (_edge(c, a) == 2 || _edge(c, b) == 2) continue;
      if (_edge(c, p) == 1 || _edge(c, q) == 1) continue;
      final na = _next(c, a), nb = _next(c, b);
      if (_canTurn(na, horizontal) || _canTurn(nb, horizontal)) return true;
    }
    return false;
  }

  /// Whether the cell next to [c] in direction [d] can still continue the
  /// line straight (a drawn cell has two edges, so a straight continuation
  /// rules out a turn).
  bool _straightOk(int c, int d) => _edge(_next(c, d), d) != 2;

  bool _blackOk(int c) {
    for (final h in const [0, 1]) {
      for (final v in const [2, 3]) {
        if (_edge(c, h) == 2 || _edge(c, v) == 2) continue;
        if (_straightOk(c, h) && _straightOk(c, v)) return true;
      }
    }
    return false;
  }

  /// Whether the rule of the circle at [c] can still be met by the edges
  /// decided so far (exact once every edge around it is decided).
  bool circleOk(int c) => circle[c] == Masyu.white ? _whiteOk(c) : _blackOk(c);

  bool _vertexOk(int v) {
    if (vOn[v] > 2) return false;
    if (vOpen[v] == 0 && vOn[v] == 1) return false;
    return true;
  }

  void _apply(int e, int value) {
    final a = ends[2 * e], b = ends[2 * e + 1];
    state[e] = value;
    vOpen[a]--;
    vOpen[b]--;
    if (value == 1) {
      vOn[a]++;
      vOn[b]++;
      _onTotal++;
    }
  }

  void _undo(int e) {
    final a = ends[2 * e], b = ends[2 * e + 1];
    final value = state[e];
    state[e] = 0;
    vOpen[a]++;
    vOpen[b]++;
    if (value == 1) {
      vOn[a]--;
      vOn[b]--;
      _onTotal--;
    }
  }

  bool _circlesOk() {
    for (final c in circleCells) {
      if (!circleOk(c)) return false;
    }
    return true;
  }

  /// Length of the loop through the drawn edge [e], or `-1` when the drawn
  /// edges through it do not close into a cycle.
  int _cycleLength(int e) {
    var length = 1;
    var prev = e;
    var cell = ends[2 * e + 1];
    final start = ends[2 * e];
    while (cell != start) {
      var next = -1;
      for (final f in at[cell]) {
        if (f != prev && state[f] == 1) {
          next = f;
          break;
        }
      }
      if (next == -1) return -1;
      length++;
      cell = ends[2 * next] == cell ? ends[2 * next + 1] : ends[2 * next];
      prev = next;
    }
    return length;
  }

  /// Returns `true` to stop the whole search.
  bool dfs(int e) {
    if (e == state.length) {
      // Every cell has 0 or 2 edges here, and a loop that closes while other
      // edges exist is pruned below, so what remains is exactly one loop.
      if (_onTotal == 0) return false;
      solutions.add(Uint8List.fromList(state));
      return solutions.length >= maxSolutions;
    }
    for (final value in const [1, 2]) {
      if (++_nodes > maxNodes) {
        aborted = true;
        return true;
      }
      _apply(e, value);
      var ok =
          _vertexOk(ends[2 * e]) && _vertexOk(ends[2 * e + 1]) && _circlesOk();
      if (ok && value == 1) {
        final len = _cycleLength(e);
        if (len != -1 && len != _onTotal) ok = false;
      }
      final stop = ok && dfs(e + 1);
      _undo(e);
      if (stop) return true;
    }
    return false;
  }
}

/// Makes deterministic Masyu puzzles with one proven solution.
abstract final class MasyuGenerator {
  /// Most attempts [generate] accepts.
  static const int maxAttemptsLimit = 1000;

  /// Generates a [MasyuPuzzle] of [size] (`4..6`) from [seed].
  ///
  /// It draws a random simple loop, marks every cell where the loop obeys a
  /// white or black circle rule, drops circles while [Masyu.solve] still
  /// proves one solution, and keeps the layout only when it does. Bad inputs
  /// return `SdkErrorKind.validation`; running out of [maxAttempts] returns a
  /// retryable `SdkErrorKind.unknown` failure. Never throws.
  static SdkResult<MasyuPuzzle> generate({
    required int size,
    required int seed,
    int maxAttempts = 200,
    int maxNodesPerCheck = 200000,
  }) {
    SdkResult<MasyuPuzzle> bad(String why) =>
        SdkFailure<MasyuPuzzle>(kind: SdkErrorKind.validation, message: why);
    if (size < Masyu.minSize || size > Masyu.maxSize) {
      return bad('board size must be ${Masyu.minSize}..${Masyu.maxSize}');
    }
    if (maxAttempts < 1 || maxAttempts > maxAttemptsLimit) {
      return bad('maxAttempts must be 1..$maxAttemptsLimit');
    }
    if (maxNodesPerCheck < 1 || maxNodesPerCheck > Masyu.maxNodesLimit) {
      return bad('maxNodesPerCheck must be 1..${Masyu.maxNodesLimit}');
    }
    final random = SeededRandom(seed);
    final n = size * size;
    final m = size - 1;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      final inside = growLoopRegion(m, random);
      bool cell(int x, int y) =>
          x >= 0 && y >= 0 && x < m && y < m && inside[y * m + x];
      final h = Grid<bool>.generate(
        m,
        size,
        (p) => cell(p.x, p.y) != cell(p.x, p.y - 1),
      );
      final v = Grid<bool>.generate(
        size,
        m,
        (p) => cell(p.x, p.y) != cell(p.x - 1, p.y),
      );
      final loop = MasyuEdges(h, v);
      final circles = List<int>.filled(n, 0);
      final candidates = <int>[];
      for (var i = 0; i < n; i++) {
        final kind = _kind(size, loop, i);
        if (kind == 0) continue;
        circles[i] = kind;
        candidates.add(i);
      }
      if (!_unique(size, circles, maxNodesPerCheck)) continue;
      for (var i = candidates.length - 1; i > 0; i--) {
        final j = random.nextInt(i + 1);
        final t = candidates[i];
        candidates[i] = candidates[j];
        candidates[j] = t;
      }
      for (final i in candidates) {
        final saved = circles[i];
        circles[i] = 0;
        if (!_unique(size, circles, maxNodesPerCheck)) circles[i] = saved;
      }
      return SdkSuccess(
        MasyuPuzzle._(
          size,
          Grid<int>.generate(size, size, (p) => circles[p.y * size + p.x]),
          loop,
          attempt,
        ),
      );
    }
    return SdkFailure<MasyuPuzzle>(
      kind: SdkErrorKind.unknown,
      retryable: true,
      message:
          'no board with a single solution in $maxAttempts attempts; try '
          'another seed or more attempts',
    );
  }

  static bool _unique(int size, List<int> circles, int nodes) {
    final res = Masyu.solve(
      size: size,
      circles: Grid<int>.generate(size, size, (p) => circles[p.y * size + p.x]),
      maxSolutions: 2,
      maxNodes: nodes,
    );
    if (res is! SdkSuccess<MasyuSolveResult>) return false;
    return res.value.complete && res.value.solutions.length == 1;
  }

  /// `Masyu.white` or `Masyu.black` when the loop through [cell] qualifies for
  /// that circle, else `0`.
  static int _kind(int size, MasyuEdges loop, int cell) {
    final x = cell % size, y = cell ~/ size;
    bool on(int cx, int cy, int d) {
      if (cx < 0 || cy < 0 || cx >= size || cy >= size) return false;
      return switch (d) {
        0 => cx > 0 && loop.horizontal[GridPoint(cx - 1, cy)],
        1 => cx < size - 1 && loop.horizontal[GridPoint(cx, cy)],
        2 => cy > 0 && loop.vertical[GridPoint(cx, cy - 1)],
        _ => cy < size - 1 && loop.vertical[GridPoint(cx, cy)],
      };
    }

    final dirs = [
      for (var d = 0; d < 4; d++)
        if (on(x, y, d)) d,
    ];
    if (dirs.isEmpty) return 0;
    final straight = dirs[0] ~/ 2 == dirs[1] ~/ 2;
    bool straightThrough(int cx, int cy, int d) => on(cx, cy, d);

    int stepX(int d) => const [-1, 1, 0, 0][d];
    int stepY(int d) => const [0, 0, -1, 1][d];
    if (straight) {
      for (final d in dirs) {
        final nx = x + stepX(d), ny = y + stepY(d);
        if (!straightThrough(nx, ny, d)) return Masyu.white;
      }
      return 0;
    }
    for (final d in dirs) {
      if (!straightThrough(x + stepX(d), y + stepY(d), d)) return 0;
    }
    return Masyu.black;
  }
}
