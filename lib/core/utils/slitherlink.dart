import 'dart:typed_data';

import 'grid_pathfinding.dart';
import 'sdk_result.dart';
import 'seeded_random.dart';

/// The edges of a Slitherlink loop on a `size x size` board of cells.
///
/// [horizontal] is `size` wide and `size + 1` tall: `horizontal[(x, y)]` is the
/// edge on top of cell `(x, y)` (row `size` is the bottom border). [vertical]
/// is `size + 1` wide and `size` tall: `vertical[(x, y)]` is the edge on the
/// left of cell `(x, y)` (column `size` is the right border).
class SlitherlinkEdges {
  /// Wraps the two edge grids.
  const SlitherlinkEdges(this.horizontal, this.vertical);

  /// An edge set with no edge drawn. [size] must be at least 1 (a smaller
  /// grid throws `ArgumentError`, like any [Grid] constructor).
  factory SlitherlinkEdges.empty(int size) => SlitherlinkEdges(
    Grid<bool>.filled(size, size + 1, false),
    Grid<bool>.filled(size + 1, size, false),
  );

  /// Horizontal edges (`size` wide, `size + 1` tall).
  final Grid<bool> horizontal;

  /// Vertical edges (`size + 1` wide, `size` tall).
  final Grid<bool> vertical;
}

/// The outcome of [Slitherlink.solve].
class SlitherlinkSolveResult {
  const SlitherlinkSolveResult._(this.solutions, this.complete);

  /// The loops found, at most `maxSolutions` of them.
  final List<SlitherlinkEdges> solutions;

  /// Whether the search finished within its budget (`true`) or hit `maxNodes`
  /// first (`false`).
  final bool complete;
}

/// How a player's drawing stands against the Slitherlink rules, from
/// [Slitherlink.check].
class SlitherlinkCheck {
  const SlitherlinkCheck._(
    this.badVertices,
    this.wrongClues,
    this.loopCount,
    this.edgeCount,
  );

  /// Corner points (`0..size` on both axes) touching one edge or three or four
  /// edges; a finished loop only has points touching none or two.
  final List<GridPoint> badVertices;

  /// Numbered cells whose count of drawn sides differs from the number.
  final List<GridPoint> wrongClues;

  /// Separate closed loops among the drawn edges (`0` when nothing is drawn or
  /// when a bad vertex stops the edges forming loops).
  final int loopCount;

  /// Edges drawn.
  final int edgeCount;

  /// Whether the drawing is exactly one loop that satisfies every number.
  bool get isSolved =>
      badVertices.isEmpty && wrongClues.isEmpty && loopCount == 1;
}

/// A generated Slitherlink puzzle with its proven unique [solution].
class SlitherlinkPuzzle {
  const SlitherlinkPuzzle._(
    this.size,
    this.clues,
    this.solution,
    this.attempts,
  );

  /// The board side in cells (`3..6`).
  final int size;

  /// `-1` for a cell without a number, otherwise `0..4`.
  final Grid<int> clues;

  /// The one and only valid loop.
  final SlitherlinkEdges solution;

  /// Random loops drawn before this unique puzzle was accepted.
  final int attempts;
}

/// Solving and checking Slitherlink boards: draw one closed loop along the
/// grid lines so each numbered cell has exactly that many sides on the loop.
abstract final class Slitherlink {
  /// Smallest allowed board side.
  static const int minSize = 3;

  /// Largest allowed board side.
  static const int maxSize = 6;

  /// Maximum solutions [solve] may be asked for.
  static const int maxSolutionsLimit = 100;

  /// Maximum search nodes [solve] accepts.
  static const int maxNodesLimit = 10000000;

  static String? _problem(int size, Grid<int> clues) {
    if (size < minSize || size > maxSize) {
      return 'board size must be $minSize..$maxSize';
    }
    if (clues.width != size || clues.height != size) {
      return 'the clue grid size must be $size x $size';
    }
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final c = clues[GridPoint(x, y)];
        if (c < -1 || c > 4) return 'clues must be -1 or 0..4';
      }
    }
    return null;
  }

  /// Finds up to [maxSolutions] (1..100) loops that satisfy [clues], trying at
  /// most [maxNodes] (1..10,000,000) decisions. Never throws.
  static SdkResult<SlitherlinkSolveResult> solve({
    required int size,
    required Grid<int> clues,
    int maxSolutions = 2,
    int maxNodes = 200000,
  }) {
    SdkResult<SlitherlinkSolveResult> bad(String why) =>
        SdkFailure<SlitherlinkSolveResult>(
          kind: SdkErrorKind.validation,
          message: why,
        );
    final problem = _problem(size, clues);
    if (problem != null) return bad(problem);
    if (maxSolutions < 1 || maxSolutions > maxSolutionsLimit) {
      return bad('maxSolutions must be 1..$maxSolutionsLimit');
    }
    if (maxNodes < 1 || maxNodes > maxNodesLimit) {
      return bad('maxNodes must be 1..$maxNodesLimit');
    }
    final search = _Search(size, clues, maxSolutions, maxNodes)..dfs(0);
    return SdkSuccess(
      SlitherlinkSolveResult._([
        for (final s in search.solutions) search.toEdges(s),
      ], !search.aborted),
    );
  }

  /// Evaluates [edges] against [clues]. Never throws.
  static SdkResult<SlitherlinkCheck> check({
    required int size,
    required Grid<int> clues,
    required SlitherlinkEdges edges,
  }) {
    SdkResult<SlitherlinkCheck> bad(String why) => SdkFailure<SlitherlinkCheck>(
      kind: SdkErrorKind.validation,
      message: why,
    );
    final problem = _problem(size, clues);
    if (problem != null) return bad(problem);
    final h = edges.horizontal, v = edges.vertical;
    if (h.width != size || h.height != size + 1) {
      return bad('horizontal edges must be $size x ${size + 1}');
    }
    if (v.width != size + 1 || v.height != size) {
      return bad('vertical edges must be ${size + 1} x $size');
    }
    final w = size + 1;
    final degree = List<int>.filled(w * w, 0);
    final adjacent = List<List<int>>.generate(w * w, (_) => []);
    var count = 0;
    void join(int a, int b) {
      degree[a]++;
      degree[b]++;
      adjacent[a].add(b);
      adjacent[b].add(a);
      count++;
    }

    for (var y = 0; y <= size; y++) {
      for (var x = 0; x < size; x++) {
        if (h[GridPoint(x, y)]) join(y * w + x, y * w + x + 1);
      }
    }
    for (var y = 0; y < size; y++) {
      for (var x = 0; x <= size; x++) {
        if (v[GridPoint(x, y)]) join(y * w + x, (y + 1) * w + x);
      }
    }
    final badVertices = [
      for (var i = 0; i < w * w; i++)
        if (degree[i] == 1 || degree[i] > 2) GridPoint(i % w, i ~/ w),
    ];
    final wrong = <GridPoint>[];
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final need = clues[GridPoint(x, y)];
        if (need < 0) continue;
        final have =
            (h[GridPoint(x, y)] ? 1 : 0) +
            (h[GridPoint(x, y + 1)] ? 1 : 0) +
            (v[GridPoint(x, y)] ? 1 : 0) +
            (v[GridPoint(x + 1, y)] ? 1 : 0);
        if (have != need) wrong.add(GridPoint(x, y));
      }
    }
    var loops = 0;
    if (badVertices.isEmpty) {
      final seen = List<bool>.filled(w * w, false);
      for (var i = 0; i < w * w; i++) {
        if (degree[i] == 0 || seen[i]) continue;
        loops++;
        final stack = [i];
        seen[i] = true;
        while (stack.isNotEmpty) {
          final a = stack.removeLast();
          for (final b in adjacent[a]) {
            if (!seen[b]) {
              seen[b] = true;
              stack.add(b);
            }
          }
        }
      }
    }
    return SdkSuccess(SlitherlinkCheck._(badVertices, wrong, loops, count));
  }
}

class _Search {
  _Search(this.size, Grid<int> clueGrid, this.maxSolutions, this.maxNodes)
    : w = size + 1,
      clue = Int8List(size * size) {
    for (var i = 0; i < size * size; i++) {
      clue[i] = clueGrid[GridPoint(i % size, i ~/ size)];
    }
    // Edge order: scan the corner points row by row; at each point the edge to
    // the right, then the edge down.
    for (var y = 0; y <= size; y++) {
      for (var x = 0; x <= size; x++) {
        if (x < size) _addEdge(y * w + x, y * w + x + 1, x, y, x, y - 1);
        if (y < size) _addEdge(y * w + x, (y + 1) * w + x, x, y, x - 1, y);
      }
    }
    state = Int8List(ends.length ~/ 2);
    vOn = Uint8List(w * w);
    vOpen = Uint8List(w * w);
    cOn = Uint8List(size * size);
    cOpen = Uint8List(size * size);
    for (var e = 0; e < state.length; e++) {
      vOpen[ends[2 * e]]++;
      vOpen[ends[2 * e + 1]]++;
      for (final c in [cellA[e], cellB[e]]) {
        if (c >= 0) cOpen[c]++;
      }
    }
  }

  final int size;
  final int w;
  final int maxSolutions;
  final int maxNodes;
  final Int8List clue;
  final ends = <int>[];
  final cellA = <int>[];
  final cellB = <int>[];
  late final Int8List state;
  late final Uint8List vOn;
  late final Uint8List vOpen;
  late final Uint8List cOn;
  late final Uint8List cOpen;
  final solutions = <Uint8List>[];
  bool aborted = false;
  int _nodes = 0;
  int _onTotal = 0;

  void _addEdge(int a, int b, int x1, int y1, int x2, int y2) {
    ends
      ..add(a)
      ..add(b);
    cellA.add(_cell(x1, y1));
    cellB.add(_cell(x2, y2));
  }

  int _cell(int x, int y) =>
      x < 0 || y < 0 || x >= size || y >= size ? -1 : y * size + x;

  SlitherlinkEdges toEdges(Uint8List s) {
    final h = Grid<bool>.filled(size, size + 1, false);
    final v = Grid<bool>.filled(size + 1, size, false);
    for (var e = 0; e < s.length; e++) {
      if (s[e] != 1) continue;
      final a = ends[2 * e], b = ends[2 * e + 1];
      if (b == a + 1) {
        h[GridPoint(a % w, a ~/ w)] = true;
      } else {
        v[GridPoint(a % w, a ~/ w)] = true;
      }
    }
    return SlitherlinkEdges(h, v);
  }

  bool _vertexOk(int v) {
    if (vOn[v] > 2) return false;
    if (vOpen[v] == 0 && vOn[v] == 1) return false;
    return true;
  }

  bool _cellOk(int c) {
    if (c < 0 || clue[c] < 0) return true;
    return cOn[c] <= clue[c] && cOn[c] + cOpen[c] >= clue[c];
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
    for (final c in [cellA[e], cellB[e]]) {
      if (c < 0) continue;
      cOpen[c]--;
      if (value == 1) cOn[c]++;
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
    for (final c in [cellA[e], cellB[e]]) {
      if (c < 0) continue;
      cOpen[c]++;
      if (value == 1) cOn[c]--;
    }
  }

  bool _localOk(int e) =>
      _vertexOk(ends[2 * e]) &&
      _vertexOk(ends[2 * e + 1]) &&
      _cellOk(cellA[e]) &&
      _cellOk(cellB[e]);

  /// Edge ids touching each corner point, built lazily.
  late final List<List<int>> _at = () {
    final out = List<List<int>>.generate(w * w, (_) => []);
    for (var e = 0; e < ends.length ~/ 2; e++) {
      out[ends[2 * e]].add(e);
      out[ends[2 * e + 1]].add(e);
    }
    return out;
  }();

  /// Length of the loop through the drawn edge [e], or `-1` when the drawn
  /// edges through it do not close into a cycle.
  int _cycleLength(int e) {
    var length = 1;
    var prev = e;
    var at = ends[2 * e + 1];
    final start = ends[2 * e];
    while (at != start) {
      var next = -1;
      for (final f in _at[at]) {
        if (f != prev && state[f] == 1) {
          next = f;
          break;
        }
      }
      if (next == -1) return -1;
      length++;
      at = ends[2 * next] == at ? ends[2 * next + 1] : ends[2 * next];
      prev = next;
    }
    return length;
  }

  /// Returns `true` to stop the whole search.
  bool dfs(int e) {
    if (e == state.length) {
      // Every point has 0 or 2 edges here, and a loop that closes while other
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
      var ok = _localOk(e);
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

/// Makes deterministic Slitherlink puzzles with one proven solution.
abstract final class SlitherlinkGenerator {
  /// Most attempts [generate] accepts.
  static const int maxAttemptsLimit = 1000;

  /// Generates a [SlitherlinkPuzzle] of [size] (`3..6`) from [seed].
  ///
  /// It grows a random region of cells whose outline is one simple loop,
  /// numbers every cell with that loop's side count, drops numbers while
  /// [Slitherlink.solve] still proves one solution, and keeps the layout only
  /// when it does. Bad inputs return `SdkErrorKind.validation`; running out of
  /// [maxAttempts] returns a retryable `SdkErrorKind.unknown` failure. Never
  /// throws.
  static SdkResult<SlitherlinkPuzzle> generate({
    required int size,
    required int seed,
    int maxAttempts = 200,
    int maxNodesPerCheck = 200000,
  }) {
    SdkResult<SlitherlinkPuzzle> bad(String why) =>
        SdkFailure<SlitherlinkPuzzle>(
          kind: SdkErrorKind.validation,
          message: why,
        );
    if (size < Slitherlink.minSize || size > Slitherlink.maxSize) {
      return bad(
        'board size must be ${Slitherlink.minSize}..${Slitherlink.maxSize}',
      );
    }
    if (maxAttempts < 1 || maxAttempts > maxAttemptsLimit) {
      return bad('maxAttempts must be 1..$maxAttemptsLimit');
    }
    if (maxNodesPerCheck < 1 || maxNodesPerCheck > Slitherlink.maxNodesLimit) {
      return bad('maxNodesPerCheck must be 1..${Slitherlink.maxNodesLimit}');
    }
    final random = SeededRandom(seed);
    final n = size * size;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      final inside = _region(size, random);
      final clues = List<int>.generate(n, (i) => _sides(size, inside, i));
      if (!_unique(size, clues, maxNodesPerCheck)) continue;
      final order = List<int>.generate(n, (i) => i);
      for (var i = n - 1; i > 0; i--) {
        final j = random.nextInt(i + 1);
        final t = order[i];
        order[i] = order[j];
        order[j] = t;
      }
      for (final i in order) {
        final saved = clues[i];
        clues[i] = -1;
        if (!_unique(size, clues, maxNodesPerCheck)) clues[i] = saved;
      }
      return SdkSuccess(
        SlitherlinkPuzzle._(
          size,
          Grid<int>.generate(size, size, (p) => clues[p.y * size + p.x]),
          _outline(size, inside),
          attempt,
        ),
      );
    }
    return SdkFailure<SlitherlinkPuzzle>(
      kind: SdkErrorKind.unknown,
      retryable: true,
      message:
          'no board with a single solution in $maxAttempts attempts; try '
          'another seed or more attempts',
    );
  }

  static bool _unique(int size, List<int> clues, int nodes) {
    final res = Slitherlink.solve(
      size: size,
      clues: Grid<int>.generate(size, size, (p) => clues[p.y * size + p.x]),
      maxSolutions: 2,
      maxNodes: nodes,
    );
    if (res is! SdkSuccess<SlitherlinkSolveResult>) return false;
    return res.value.complete && res.value.solutions.length == 1;
  }

  /// Number of sides of cell [i] that separate it from a cell with the
  /// opposite inside/outside state (the board border counts as outside).
  static int _sides(int size, List<bool> inside, int i) {
    final x = i % size, y = i ~/ size;
    bool at(int a, int b) =>
        a >= 0 && b >= 0 && a < size && b < size && inside[b * size + a];
    final me = inside[i];
    var count = 0;
    for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      if (at(x + dx, y + dy) != me) count++;
    }
    return count;
  }

  static SlitherlinkEdges _outline(int size, List<bool> inside) {
    bool at(int a, int b) =>
        a >= 0 && b >= 0 && a < size && b < size && inside[b * size + a];
    return SlitherlinkEdges(
      Grid<bool>.generate(
        size,
        size + 1,
        (p) => at(p.x, p.y) != at(p.x, p.y - 1),
      ),
      Grid<bool>.generate(
        size + 1,
        size,
        (p) => at(p.x, p.y) != at(p.x - 1, p.y),
      ),
    );
  }

  /// Grows a connected set of cells whose outline is a single simple loop: no
  /// hole and no two cells touching only at a corner.
  static List<bool> _region(int size, SeededRandom random) {
    final n = size * size;
    final inside = List<bool>.filled(n, false);
    inside[random.nextInt(n)] = true;
    final target = (n * 0.6).round().clamp(2, n);
    var count = 1;
    for (var tries = 0; tries < n * 12 && count < target; tries++) {
      final c = random.nextInt(n);
      if (inside[c]) continue;
      final x = c % size, y = c ~/ size;
      final touches = [
        for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)])
          if (x + dx >= 0 &&
              y + dy >= 0 &&
              x + dx < size &&
              y + dy < size &&
              inside[(y + dy) * size + x + dx])
            1,
      ];
      if (touches.isEmpty) continue;
      inside[c] = true;
      if (_simple(size, inside)) {
        count++;
      } else {
        inside[c] = false;
      }
    }
    return inside;
  }

  /// Whether the outline of [inside] is one loop: every corner point has 0 or
  /// 2 outline edges and the outline is a single connected piece.
  static bool _simple(int size, List<bool> inside) {
    final w = size + 1;
    final degree = List<int>.filled(w * w, 0);
    final adjacent = List<List<int>>.generate(w * w, (_) => []);
    bool at(int a, int b) =>
        a >= 0 && b >= 0 && a < size && b < size && inside[b * size + a];
    void join(int a, int b) {
      degree[a]++;
      degree[b]++;
      adjacent[a].add(b);
      adjacent[b].add(a);
    }

    for (var y = 0; y <= size; y++) {
      for (var x = 0; x < size; x++) {
        if (at(x, y) != at(x, y - 1)) join(y * w + x, y * w + x + 1);
      }
    }
    for (var y = 0; y < size; y++) {
      for (var x = 0; x <= size; x++) {
        if (at(x, y) != at(x - 1, y)) join(y * w + x, (y + 1) * w + x);
      }
    }
    var start = -1;
    var points = 0;
    for (var i = 0; i < w * w; i++) {
      if (degree[i] == 0) continue;
      if (degree[i] != 2) return false;
      points++;
      start = i;
    }
    if (start == -1) return false;
    final seen = <int>{start};
    final stack = [start];
    while (stack.isNotEmpty) {
      for (final b in adjacent[stack.removeLast()]) {
        if (seen.add(b)) stack.add(b);
      }
    }
    return seen.length == points;
  }
}
