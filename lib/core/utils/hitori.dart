import 'dart:typed_data';

import 'grid_pathfinding.dart';
import 'sdk_result.dart';
import 'seeded_random.dart';

/// The outcome of [Hitori.solve].
class HitoriSolveResult {
  const HitoriSolveResult._(this.solutions, this.complete);

  /// The shadings found (`true` = shaded), at most `maxSolutions` of them.
  final List<Grid<bool>> solutions;

  /// Whether the search finished within its budget (`true`) or hit `maxNodes`
  /// first (`false`).
  final bool complete;
}

/// How a player's shading stands against the Hitori rules, from
/// [Hitori.check].
class HitoriCheck {
  const HitoriCheck._(this.duplicates, this.adjacentShaded, this.disconnected);

  /// Unshaded cells that share their number with another unshaded cell of the
  /// same row or column.
  final List<GridPoint> duplicates;

  /// Shaded cells that touch another shaded cell above, below, left or right.
  final List<GridPoint> adjacentShaded;

  /// Unshaded cells outside the region reached from the first unshaded cell in
  /// row-major order (empty when the unshaded cells form one region).
  final List<GridPoint> disconnected;

  /// Whether the shading satisfies every rule.
  bool get isSolved =>
      duplicates.isEmpty && adjacentShaded.isEmpty && disconnected.isEmpty;
}

/// A generated Hitori puzzle with its proven unique [solution].
class HitoriPuzzle {
  const HitoriPuzzle._(this.size, this.numbers, this.solution, this.attempts);

  /// The board side (`3..7`).
  final int size;

  /// The printed numbers, each `1..size`.
  final Grid<int> numbers;

  /// The one and only valid shading (`true` = shaded).
  final Grid<bool> solution;

  /// Random layouts drawn before this unique puzzle was accepted.
  final int attempts;
}

/// Solving and checking Hitori boards: shade cells so no number repeats among
/// the unshaded cells of a row or column, no two shaded cells touch by an
/// edge, and the unshaded cells form one connected region.
abstract final class Hitori {
  /// Smallest allowed board side.
  static const int minSize = 3;

  /// Largest allowed board side.
  static const int maxSize = 7;

  /// Maximum solutions [solve] may be asked for.
  static const int maxSolutionsLimit = 100;

  /// Maximum search nodes [solve] accepts.
  static const int maxNodesLimit = 10000000;

  static String? _problem(int size, Grid<int> numbers) {
    if (size < minSize || size > maxSize) {
      return 'board size must be $minSize..$maxSize';
    }
    if (numbers.width != size || numbers.height != size) {
      return 'the board size must be $size x $size';
    }
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final v = numbers[GridPoint(x, y)];
        if (v < 1 || v > size) return 'numbers must be 1..$size';
      }
    }
    return null;
  }

  /// Finds up to [maxSolutions] (1..100) valid shadings of [numbers], trying
  /// at most [maxNodes] (1..10,000,000) decisions. Never throws.
  static SdkResult<HitoriSolveResult> solve({
    required int size,
    required Grid<int> numbers,
    int maxSolutions = 2,
    int maxNodes = 200000,
  }) {
    SdkResult<HitoriSolveResult> bad(String why) =>
        SdkFailure<HitoriSolveResult>(
          kind: SdkErrorKind.validation,
          message: why,
        );
    final problem = _problem(size, numbers);
    if (problem != null) return bad(problem);
    if (maxSolutions < 1 || maxSolutions > maxSolutionsLimit) {
      return bad('maxSolutions must be 1..$maxSolutionsLimit');
    }
    if (maxNodes < 1 || maxNodes > maxNodesLimit) {
      return bad('maxNodes must be 1..$maxNodesLimit');
    }
    final search = _Search(size, numbers, maxSolutions, maxNodes)..dfs(0);
    return SdkSuccess(
      HitoriSolveResult._([
        for (final s in search.solutions)
          Grid<bool>.generate(size, size, (p) => s[p.y * size + p.x] == 1),
      ], !search.aborted),
    );
  }

  /// Evaluates [shaded] against [numbers]. Never throws.
  static SdkResult<HitoriCheck> check({
    required int size,
    required Grid<int> numbers,
    required Grid<bool> shaded,
  }) {
    SdkResult<HitoriCheck> bad(String why) =>
        SdkFailure<HitoriCheck>(kind: SdkErrorKind.validation, message: why);
    final problem = _problem(size, numbers);
    if (problem != null) return bad(problem);
    if (shaded.width != size || shaded.height != size) {
      return bad('the shading size must be $size x $size');
    }
    final n = size * size;
    final dark = List<bool>.generate(
      n,
      (i) => shaded[GridPoint(i % size, i ~/ size)],
    );
    final num = List<int>.generate(
      n,
      (i) => numbers[GridPoint(i % size, i ~/ size)],
    );
    final clash = List<bool>.filled(n, false);
    for (var i = 0; i < n; i++) {
      if (dark[i]) continue;
      for (var j = i + 1; j < n; j++) {
        if (dark[j] || num[j] != num[i]) continue;
        if (i % size == j % size || i ~/ size == j ~/ size) {
          clash[i] = clash[j] = true;
        }
      }
    }
    bool touches(int i) {
      final x = i % size, y = i ~/ size;
      return (x > 0 && dark[i - 1]) ||
          (x < size - 1 && dark[i + 1]) ||
          (y > 0 && dark[i - size]) ||
          (y < size - 1 && dark[i + size]);
    }

    final seen = List<bool>.filled(n, false);
    final start = dark.indexOf(false);
    if (start >= 0) {
      final stack = [start];
      seen[start] = true;
      while (stack.isNotEmpty) {
        final i = stack.removeLast();
        final x = i % size, y = i ~/ size;
        for (final j in [
          if (x > 0) i - 1,
          if (x < size - 1) i + 1,
          if (y > 0) i - size,
          if (y < size - 1) i + size,
        ]) {
          if (!dark[j] && !seen[j]) {
            seen[j] = true;
            stack.add(j);
          }
        }
      }
    }
    return SdkSuccess(
      HitoriCheck._(
        [
          for (var i = 0; i < n; i++)
            if (clash[i]) GridPoint(i % size, i ~/ size),
        ],
        [
          for (var i = 0; i < n; i++)
            if (dark[i] && touches(i)) GridPoint(i % size, i ~/ size),
        ],
        [
          for (var i = 0; i < n; i++)
            if (!dark[i] && !seen[i]) GridPoint(i % size, i ~/ size),
        ],
      ),
    );
  }
}

class _Search {
  _Search(this.size, Grid<int> numbers, this.maxSolutions, this.maxNodes)
    : num = Uint8List(size * size),
      dark = Uint8List(size * size),
      rowUsed = Uint16List(size),
      colUsed = Uint16List(size) {
    for (var i = 0; i < num.length; i++) {
      num[i] = numbers[GridPoint(i % size, i ~/ size)];
    }
  }

  final int size;
  final int maxSolutions;
  final int maxNodes;
  final Uint8List num;
  final Uint8List dark;
  final Uint16List rowUsed;
  final Uint16List colUsed;
  final solutions = <Uint8List>[];
  bool aborted = false;
  int _nodes = 0;

  /// Returns `true` to stop the whole search.
  bool dfs(int i) {
    if (i == num.length) {
      if (!_connected()) return false;
      solutions.add(Uint8List.fromList(dark));
      return solutions.length >= maxSolutions;
    }
    final x = i % size, y = i ~/ size;
    final bit = 1 << num[i];
    if ((rowUsed[y] & bit) == 0 && (colUsed[x] & bit) == 0) {
      if (++_nodes > maxNodes) {
        aborted = true;
        return true;
      }
      rowUsed[y] |= bit;
      colUsed[x] |= bit;
      final stop = dfs(i + 1);
      rowUsed[y] &= ~bit;
      colUsed[x] &= ~bit;
      if (stop) return true;
    }
    if ((x == 0 || dark[i - 1] == 0) && (y == 0 || dark[i - size] == 0)) {
      if (++_nodes > maxNodes) {
        aborted = true;
        return true;
      }
      dark[i] = 1;
      final stop = dfs(i + 1);
      dark[i] = 0;
      if (stop) return true;
    }
    return false;
  }

  bool _connected() {
    final n = num.length;
    final start = dark.indexOf(0);
    if (start < 0) return false;
    final seen = Uint8List(n);
    final stack = [start];
    seen[start] = 1;
    var reached = 1;
    while (stack.isNotEmpty) {
      final i = stack.removeLast();
      final x = i % size, y = i ~/ size;
      for (final j in [
        if (x > 0) i - 1,
        if (x < size - 1) i + 1,
        if (y > 0) i - size,
        if (y < size - 1) i + size,
      ]) {
        if (dark[j] == 0 && seen[j] == 0) {
          seen[j] = 1;
          reached++;
          stack.add(j);
        }
      }
    }
    var open = 0;
    for (var i = 0; i < n; i++) {
      if (dark[i] == 0) open++;
    }
    return reached == open;
  }
}

/// Makes deterministic Hitori puzzles with one proven solution.
abstract final class HitoriGenerator {
  /// Most attempts [generate] accepts.
  static const int maxAttemptsLimit = 1000;

  /// Generates a [HitoriPuzzle] of [size] (`3..7`) from [seed].
  ///
  /// It draws a random valid shading, fills the unshaded cells with numbers
  /// that never repeat in a row or column, gives every shaded cell a number
  /// copied from its row or column, then keeps the layout only when
  /// [Hitori.solve] proves it has one solution. Bad inputs return
  /// `SdkErrorKind.validation`; running out of [maxAttempts] returns a
  /// retryable `SdkErrorKind.unknown` failure. Never throws.
  static SdkResult<HitoriPuzzle> generate({
    required int size,
    required int seed,
    int maxAttempts = 200,
    int maxNodesPerCheck = 200000,
  }) {
    SdkResult<HitoriPuzzle> bad(String why) =>
        SdkFailure<HitoriPuzzle>(kind: SdkErrorKind.validation, message: why);
    if (size < Hitori.minSize || size > Hitori.maxSize) {
      return bad('board size must be ${Hitori.minSize}..${Hitori.maxSize}');
    }
    if (maxAttempts < 1 || maxAttempts > maxAttemptsLimit) {
      return bad('maxAttempts must be 1..$maxAttemptsLimit');
    }
    if (maxNodesPerCheck < 1 || maxNodesPerCheck > Hitori.maxNodesLimit) {
      return bad('maxNodesPerCheck must be 1..${Hitori.maxNodesLimit}');
    }
    final random = SeededRandom(seed);
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      final dark = _shading(size, random);
      final nums = _fill(size, dark, random);
      if (nums == null) continue;
      final numbers = Grid<int>.generate(
        size,
        size,
        (p) => nums[p.y * size + p.x],
      );
      final res = Hitori.solve(
        size: size,
        numbers: numbers,
        maxSolutions: 2,
        maxNodes: maxNodesPerCheck,
      );
      if (res is! SdkSuccess<HitoriSolveResult>) continue;
      if (!res.value.complete || res.value.solutions.length != 1) continue;
      return SdkSuccess(
        HitoriPuzzle._(
          size,
          numbers,
          Grid<bool>.generate(size, size, (p) => dark[p.y * size + p.x]),
          attempt,
        ),
      );
    }
    return SdkFailure<HitoriPuzzle>(
      kind: SdkErrorKind.unknown,
      retryable: true,
      message:
          'no board with a single solution in $maxAttempts attempts; try '
          'another seed or more attempts',
    );
  }

  static List<bool> _shading(int size, SeededRandom random) {
    final n = size * size;
    final dark = List<bool>.filled(n, false);
    final order = List<int>.generate(n, (i) => i);
    for (var i = n - 1; i > 0; i--) {
      final j = random.nextInt(i + 1);
      final t = order[i];
      order[i] = order[j];
      order[j] = t;
    }
    final target = (n * 0.28).round();
    var count = 0;
    for (final i in order) {
      if (count >= target) break;
      final x = i % size, y = i ~/ size;
      if ((x > 0 && dark[i - 1]) ||
          (x < size - 1 && dark[i + 1]) ||
          (y > 0 && dark[i - size]) ||
          (y < size - 1 && dark[i + size])) {
        continue;
      }
      dark[i] = true;
      if (_connected(size, dark)) {
        count++;
      } else {
        dark[i] = false;
      }
    }
    return dark;
  }

  static bool _connected(int size, List<bool> dark) {
    final n = size * size;
    final start = dark.indexOf(false);
    if (start < 0) return false;
    final seen = List<bool>.filled(n, false);
    final stack = [start];
    seen[start] = true;
    var reached = 1;
    while (stack.isNotEmpty) {
      final i = stack.removeLast();
      final x = i % size, y = i ~/ size;
      for (final j in [
        if (x > 0) i - 1,
        if (x < size - 1) i + 1,
        if (y > 0) i - size,
        if (y < size - 1) i + size,
      ]) {
        if (!dark[j] && !seen[j]) {
          seen[j] = true;
          reached++;
          stack.add(j);
        }
      }
    }
    return reached == dark.where((d) => !d).length;
  }

  static List<int>? _fill(int size, List<bool> dark, SeededRandom random) {
    final n = size * size;
    final g = List<int>.filled(n, 0);
    bool fill(int i) {
      if (i == n) return true;
      if (dark[i]) return fill(i + 1);
      final x = i % size, y = i ~/ size;
      final used = <int>{
        for (var k = 0; k < x; k++)
          if (!dark[y * size + k]) g[y * size + k],
        for (var k = 0; k < y; k++)
          if (!dark[k * size + x]) g[k * size + x],
      };
      final options = [
        for (var d = 1; d <= size; d++)
          if (!used.contains(d)) d,
      ];
      for (var k = options.length - 1; k > 0; k--) {
        final j = random.nextInt(k + 1);
        final t = options[k];
        options[k] = options[j];
        options[j] = t;
      }
      for (final d in options) {
        g[i] = d;
        if (fill(i + 1)) return true;
      }
      g[i] = 0;
      return false;
    }

    if (!fill(0)) return null;
    for (var i = 0; i < n; i++) {
      if (!dark[i]) continue;
      final x = i % size, y = i ~/ size;
      final copies = <int>[
        for (var k = 0; k < size; k++)
          if (k != x && !dark[y * size + k]) g[y * size + k],
        for (var k = 0; k < size; k++)
          if (k != y && !dark[k * size + x]) g[k * size + x],
      ];
      if (copies.isEmpty) return null;
      g[i] = copies[random.nextInt(copies.length)];
    }
    return g;
  }
}
