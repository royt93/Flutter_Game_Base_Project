import 'dart:typed_data';

import 'grid_pathfinding.dart';
import 'sdk_result.dart';
import 'seeded_random.dart';

/// The outcome of [Nurikabe.solve].
class NurikabeSolveResult {
  const NurikabeSolveResult._(this.solutions, this.complete);

  /// The shadings found (`true` = sea), at most `maxSolutions` of them.
  final List<Grid<bool>> solutions;

  /// Whether the search finished within its budget (`true`) or hit `maxNodes`
  /// first (`false`).
  final bool complete;
}

/// How a player's shading stands against the Nurikabe rules, from
/// [Nurikabe.check].
class NurikabeCheck {
  const NurikabeCheck._(this.pools, this.wrongIslands, this.splitSea);

  /// Sea cells that sit in a 2x2 block made only of sea.
  final List<GridPoint> pools;

  /// Cells of every white group that does not hold exactly one number equal to
  /// its size, plus numbered cells that were shaded.
  final List<GridPoint> wrongIslands;

  /// Sea cells that are not connected to the first sea cell in reading order
  /// (empty when the sea is one piece).
  final List<GridPoint> splitSea;

  /// Whether the shading satisfies every rule.
  bool get isSolved =>
      pools.isEmpty && wrongIslands.isEmpty && splitSea.isEmpty;
}

/// A generated Nurikabe puzzle with its proven unique [solution].
class NurikabePuzzle {
  const NurikabePuzzle._(this.size, this.clues, this.solution, this.attempts);

  /// The board side (`4..7`).
  final int size;

  /// `0` for a cell without a number, otherwise the size of the island that
  /// cell belongs to.
  final Grid<int> clues;

  /// The one and only valid shading (`true` = sea).
  final Grid<bool> solution;

  /// Random layouts drawn before this unique puzzle was accepted.
  final int attempts;
}

/// Solving and checking Nurikabe boards: shade cells as "sea" so the sea is
/// one connected piece with no 2x2 block, and every group of unshaded cells (an
/// island) holds exactly one number equal to its size.
abstract final class Nurikabe {
  /// Smallest allowed board side.
  static const int minSize = 4;

  /// Largest allowed board side.
  static const int maxSize = 7;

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
    var total = 0;
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final c = clues[GridPoint(x, y)];
        if (c < 0 || c > size * size) return 'clues must be 0..${size * size}';
        total += c;
      }
    }
    if (total > size * size) return 'the numbers add up to more than the board';
    return null;
  }

  /// Finds up to [maxSolutions] (1..100) shadings that satisfy [clues],
  /// trying at most [maxNodes] (1..10,000,000) decisions. Never throws.
  static SdkResult<NurikabeSolveResult> solve({
    required int size,
    required Grid<int> clues,
    int maxSolutions = 2,
    int maxNodes = 200000,
  }) {
    SdkResult<NurikabeSolveResult> bad(String why) =>
        SdkFailure<NurikabeSolveResult>(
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
      NurikabeSolveResult._([
        for (final s in search.solutions)
          Grid<bool>.generate(size, size, (p) => s[p.y * size + p.x] == 1),
      ], !search.aborted),
    );
  }

  /// Evaluates [sea] against [clues]. Never throws.
  static SdkResult<NurikabeCheck> check({
    required int size,
    required Grid<int> clues,
    required Grid<bool> sea,
  }) {
    SdkResult<NurikabeCheck> bad(String why) =>
        SdkFailure<NurikabeCheck>(kind: SdkErrorKind.validation, message: why);
    final problem = _problem(size, clues);
    if (problem != null) return bad(problem);
    if (sea.width != size || sea.height != size) {
      return bad('the shading size must be $size x $size');
    }
    final n = size * size;
    final wet = [
      for (var i = 0; i < n; i++) sea[GridPoint(i % size, i ~/ size)],
    ];
    final clue = [
      for (var i = 0; i < n; i++) clues[GridPoint(i % size, i ~/ size)],
    ];
    final pool = List<bool>.filled(n, false);
    for (var y = 0; y + 1 < size; y++) {
      for (var x = 0; x + 1 < size; x++) {
        final i = y * size + x;
        if (wet[i] && wet[i + 1] && wet[i + size] && wet[i + size + 1]) {
          pool[i] = pool[i + 1] = pool[i + size] = pool[i + size + 1] = true;
        }
      }
    }
    // Flood every group of one colour once; white groups are judged by their
    // numbers, the sea by whether it is a single group.
    final group = List<int>.filled(n, -1);
    final members = <List<int>>[];
    for (var i = 0; i < n; i++) {
      if (group[i] != -1) continue;
      final id = members.length;
      final cells = <int>[i];
      group[i] = id;
      for (var k = 0; k < cells.length; k++) {
        final c = cells[k];
        final x = c % size, y = c ~/ size;
        for (final j in [
          if (x > 0) c - 1,
          if (x < size - 1) c + 1,
          if (y > 0) c - size,
          if (y < size - 1) c + size,
        ]) {
          if (wet[j] == wet[i] && group[j] == -1) {
            group[j] = id;
            cells.add(j);
          }
        }
      }
      members.add(cells);
    }
    final wrong = List<bool>.filled(n, false);
    final seaGroups = <int>[];
    for (var id = 0; id < members.length; id++) {
      final cells = members[id];
      if (wet[cells.first]) {
        seaGroups.add(id);
        for (final c in cells) {
          if (clue[c] > 0) wrong[c] = true;
        }
        continue;
      }
      final numbers = [
        for (final c in cells)
          if (clue[c] > 0) clue[c],
      ];
      if (numbers.length != 1 || numbers.single != cells.length) {
        for (final c in cells) {
          wrong[c] = true;
        }
      }
    }
    final split = List<bool>.filled(n, false);
    if (seaGroups.length > 1) {
      final first = seaGroups.firstWhere(
        (id) => members[id].contains(wet.indexOf(true)),
      );
      for (final id in seaGroups) {
        if (id == first) continue;
        for (final c in members[id]) {
          split[c] = true;
        }
      }
    }
    GridPoint at(int i) => GridPoint(i % size, i ~/ size);
    return SdkSuccess(
      NurikabeCheck._(
        [
          for (var i = 0; i < n; i++)
            if (pool[i]) at(i),
        ],
        [
          for (var i = 0; i < n; i++)
            if (wrong[i]) at(i),
        ],
        [
          for (var i = 0; i < n; i++)
            if (split[i]) at(i),
        ],
      ),
    );
  }
}

class _Search {
  _Search(this.size, Grid<int> clueGrid, this.maxSolutions, this.maxNodes)
    : n = size * size,
      clue = Uint8List(size * size),
      state = Uint8List(size * size) {
    for (var i = 0; i < n; i++) {
      clue[i] = clueGrid[GridPoint(i % size, i ~/ size)];
      if (clue[i] > 0) state[i] = 1;
    }
  }

  final int size;
  final int n;
  final int maxSolutions;
  final int maxNodes;
  final Uint8List clue;

  /// 0 undecided, 1 white, 2 sea.
  final Uint8List state;
  final solutions = <Uint8List>[];
  bool aborted = false;
  int _nodes = 0;

  List<int> _neighbours(int c) {
    final x = c % size, y = c ~/ size;
    return [
      if (x > 0) c - 1,
      if (x < size - 1) c + 1,
      if (y > 0) c - size,
      if (y < size - 1) c + size,
    ];
  }

  bool _pool(int c) {
    final x = c % size, y = c ~/ size;
    for (final (dx, dy) in const [(0, 0), (-1, 0), (0, -1), (-1, -1)]) {
      final ox = x + dx, oy = y + dy;
      if (ox < 0 || oy < 0 || ox + 1 >= size || oy + 1 >= size) continue;
      final i = oy * size + ox;
      if (state[i] == 2 &&
          state[i + 1] == 2 &&
          state[i + size] == 2 &&
          state[i + size + 1] == 2) {
        return true;
      }
    }
    return false;
  }

  /// Whether the decided cells can still lead to a solution. Exact once every
  /// cell is decided.
  bool _feasible() {
    // White groups: at most one number, never larger than it, and a group
    // that can no longer grow must be exactly right.
    final seen = Uint8List(n);
    var seaStart = -1;
    for (var i = 0; i < n; i++) {
      if (state[i] == 2) {
        seaStart = i;
        continue;
      }
      if (state[i] != 1 || seen[i] == 1) continue;
      var count = 0, number = 0, numbers = 0;
      var open = false;
      final stack = [i];
      seen[i] = 1;
      while (stack.isNotEmpty) {
        final c = stack.removeLast();
        count++;
        if (clue[c] > 0) {
          numbers++;
          number = clue[c];
        }
        for (final j in _neighbours(c)) {
          if (state[j] == 0) open = true;
          if (state[j] == 1 && seen[j] == 0) {
            seen[j] = 1;
            stack.add(j);
          }
        }
      }
      if (numbers > 1) return false;
      if (numbers == 1 && count > number) return false;
      if (!open && (numbers != 1 || count != number)) return false;
    }
    // Sea cells must stay joinable through sea or undecided cells.
    if (seaStart != -1) {
      final reach = Uint8List(n);
      final stack = [seaStart];
      reach[seaStart] = 1;
      var seaSeen = 0;
      while (stack.isNotEmpty) {
        final c = stack.removeLast();
        if (state[c] == 2) seaSeen++;
        for (final j in _neighbours(c)) {
          if (state[j] != 1 && reach[j] == 0) {
            reach[j] = 1;
            stack.add(j);
          }
        }
      }
      var seaTotal = 0;
      for (var i = 0; i < n; i++) {
        if (state[i] == 2) seaTotal++;
      }
      if (seaSeen != seaTotal) return false;
    }
    return true;
  }

  /// Returns `true` to stop the whole search.
  bool dfs(int i) {
    if (i == n) {
      solutions.add(
        Uint8List.fromList([for (var k = 0; k < n; k++) state[k] == 2 ? 1 : 0]),
      );
      return solutions.length >= maxSolutions;
    }
    if (state[i] != 0) return dfs(i + 1);
    const options = [1, 2];
    for (final value in options) {
      if (++_nodes > maxNodes) {
        aborted = true;
        return true;
      }
      state[i] = value;
      var ok = true;
      if (value == 2 && _pool(i)) ok = false;
      if (ok) ok = _feasible();
      final stop = ok && dfs(i + 1);
      state[i] = 0;
      if (stop) return true;
    }
    return false;
  }
}

/// Makes deterministic Nurikabe puzzles with one proven solution.
abstract final class NurikabeGenerator {
  /// Most attempts [generate] accepts.
  static const int maxAttemptsLimit = 1000;

  /// Generates a [NurikabePuzzle] of [size] (`4..7`) from [seed].
  ///
  /// It grows a random connected sea with no 2x2 block, turns every group of
  /// remaining cells into an island, puts one number on a random cell of each
  /// island, and keeps the layout only when [Nurikabe.solve] proves one
  /// shading fits. Bad inputs return `SdkErrorKind.validation`; running out of
  /// [maxAttempts] returns a retryable `SdkErrorKind.unknown` failure. Never
  /// throws.
  static SdkResult<NurikabePuzzle> generate({
    required int size,
    required int seed,
    int maxAttempts = 200,
    int maxNodesPerCheck = 200000,
  }) {
    SdkResult<NurikabePuzzle> bad(String why) =>
        SdkFailure<NurikabePuzzle>(kind: SdkErrorKind.validation, message: why);
    if (size < Nurikabe.minSize || size > Nurikabe.maxSize) {
      return bad('board size must be ${Nurikabe.minSize}..${Nurikabe.maxSize}');
    }
    if (maxAttempts < 1 || maxAttempts > maxAttemptsLimit) {
      return bad('maxAttempts must be 1..$maxAttemptsLimit');
    }
    if (maxNodesPerCheck < 1 || maxNodesPerCheck > Nurikabe.maxNodesLimit) {
      return bad('maxNodesPerCheck must be 1..${Nurikabe.maxNodesLimit}');
    }
    final random = SeededRandom(seed);
    final n = size * size;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      final sea = _sea(size, random);
      final clues = List<int>.filled(n, 0);
      final seen = List<bool>.filled(n, false);
      for (var i = 0; i < n; i++) {
        if (sea[i] || seen[i]) continue;
        final cells = <int>[i];
        seen[i] = true;
        for (var k = 0; k < cells.length; k++) {
          final c = cells[k];
          final x = c % size, y = c ~/ size;
          for (final j in [
            if (x > 0) c - 1,
            if (x < size - 1) c + 1,
            if (y > 0) c - size,
            if (y < size - 1) c + size,
          ]) {
            if (!sea[j] && !seen[j]) {
              seen[j] = true;
              cells.add(j);
            }
          }
        }
        clues[cells[random.nextInt(cells.length)]] = cells.length;
      }
      final res = Nurikabe.solve(
        size: size,
        clues: Grid<int>.generate(size, size, (p) => clues[p.y * size + p.x]),
        maxSolutions: 2,
        maxNodes: maxNodesPerCheck,
      );
      if (res is! SdkSuccess<NurikabeSolveResult>) continue;
      if (!res.value.complete || res.value.solutions.length != 1) continue;
      return SdkSuccess(
        NurikabePuzzle._(
          size,
          Grid<int>.generate(size, size, (p) => clues[p.y * size + p.x]),
          Grid<bool>.generate(size, size, (p) => sea[p.y * size + p.x]),
          attempt,
        ),
      );
    }
    return SdkFailure<NurikabePuzzle>(
      kind: SdkErrorKind.unknown,
      retryable: true,
      message:
          'no board with a single solution in $maxAttempts attempts; try '
          'another seed or more attempts',
    );
  }

  /// Grows a connected sea with no 2x2 block from a random cell.
  static List<bool> _sea(int size, SeededRandom random) {
    final n = size * size;
    final sea = List<bool>.filled(n, false);
    sea[random.nextInt(n)] = true;
    final target = (n * 0.58).round();
    var count = 1;
    for (var tries = 0; tries < n * 14 && count < target; tries++) {
      final c = random.nextInt(n);
      if (sea[c]) continue;
      final x = c % size, y = c ~/ size;
      final touches = [
        if (x > 0 && sea[c - 1]) 1,
        if (x < size - 1 && sea[c + 1]) 1,
        if (y > 0 && sea[c - size]) 1,
        if (y < size - 1 && sea[c + size]) 1,
      ];
      if (touches.isEmpty) continue;
      sea[c] = true;
      var pool = false;
      for (final (dx, dy) in const [(0, 0), (-1, 0), (0, -1), (-1, -1)]) {
        final ox = x + dx, oy = y + dy;
        if (ox < 0 || oy < 0 || ox + 1 >= size || oy + 1 >= size) continue;
        final i = oy * size + ox;
        if (sea[i] && sea[i + 1] && sea[i + size] && sea[i + size + 1]) {
          pool = true;
        }
      }
      if (pool) {
        sea[c] = false;
      } else {
        count++;
      }
    }
    return sea;
  }
}
