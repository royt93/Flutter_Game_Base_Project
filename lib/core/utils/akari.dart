import 'dart:typed_data';

import 'grid_pathfinding.dart';
import 'sdk_result.dart';
import 'seeded_random.dart';

/// The outcome of [Akari.solve].
class AkariSolveResult {
  const AkariSolveResult._(this.solutions, this.complete);

  /// The light placements found (`true` = a bulb), at most `maxSolutions`.
  final List<Grid<bool>> solutions;

  /// Whether the search finished within its budget (`true`) or hit `maxNodes`
  /// first (`false`).
  final bool complete;
}

/// How a player's bulbs stand against the Akari rules, from [Akari.check].
class AkariCheck {
  const AkariCheck._(this.conflicts, this.wrongClues, this.unlit);

  /// Bulbs that see another bulb along their row or column.
  final List<GridPoint> conflicts;

  /// Numbered black cells whose count of side-adjacent bulbs differs from the
  /// number.
  final List<GridPoint> wrongClues;

  /// White cells that hold no bulb and are not lit by one.
  final List<GridPoint> unlit;

  /// Whether the placement satisfies every rule.
  bool get isSolved => conflicts.isEmpty && wrongClues.isEmpty && unlit.isEmpty;
}

/// A generated Akari puzzle with its proven unique [solution].
class AkariPuzzle {
  const AkariPuzzle._(
    this.size,
    this.black,
    this.clues,
    this.solution,
    this.attempts,
  );

  /// The board side (`3..7`).
  final int size;

  /// Black (wall) cells.
  final Grid<bool> black;

  /// `-1` for white cells and for black cells without a number, otherwise
  /// `0..4` on a black cell.
  final Grid<int> clues;

  /// The one and only valid placement (`true` = a bulb).
  final Grid<bool> solution;

  /// Random layouts drawn before this unique puzzle was accepted.
  final int attempts;
}

/// Solving and checking Akari ("Light Up") boards: put bulbs on white cells so
/// every white cell is lit (a bulb lights its row and column up to the next
/// black cell), no bulb is lit by another bulb, and each numbered black cell
/// touches exactly that many bulbs by an edge.
abstract final class Akari {
  /// Smallest allowed board side.
  static const int minSize = 3;

  /// Largest allowed board side.
  static const int maxSize = 7;

  /// Maximum solutions [solve] may be asked for.
  static const int maxSolutionsLimit = 100;

  /// Maximum search nodes [solve] accepts.
  static const int maxNodesLimit = 10000000;

  static String? _problem(int size, Grid<bool> black, Grid<int> clues) {
    if (size < minSize || size > maxSize) {
      return 'board size must be $minSize..$maxSize';
    }
    if (black.width != size || black.height != size) {
      return 'the board size must be $size x $size';
    }
    if (clues.width != size || clues.height != size) {
      return 'the clue grid size must be $size x $size';
    }
    var whites = 0;
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final p = GridPoint(x, y);
        final c = clues[p];
        if (!black[p]) {
          whites++;
          if (c != -1) return 'white cells cannot carry a clue';
        } else if (c < -1 || c > 4) {
          return 'clues must be -1 or 0..4';
        }
      }
    }
    if (whites == 0) return 'the board needs at least one white cell';
    return null;
  }

  /// Finds up to [maxSolutions] (1..100) valid placements, trying at most
  /// [maxNodes] (1..10,000,000) decisions. Never throws.
  static SdkResult<AkariSolveResult> solve({
    required int size,
    required Grid<bool> black,
    required Grid<int> clues,
    int maxSolutions = 2,
    int maxNodes = 200000,
  }) {
    SdkResult<AkariSolveResult> bad(String why) => SdkFailure<AkariSolveResult>(
      kind: SdkErrorKind.validation,
      message: why,
    );
    final problem = _problem(size, black, clues);
    if (problem != null) return bad(problem);
    if (maxSolutions < 1 || maxSolutions > maxSolutionsLimit) {
      return bad('maxSolutions must be 1..$maxSolutionsLimit');
    }
    if (maxNodes < 1 || maxNodes > maxNodesLimit) {
      return bad('maxNodes must be 1..$maxNodesLimit');
    }
    final search = _Search(size, black, clues, maxSolutions, maxNodes)..dfs(0);
    return SdkSuccess(
      AkariSolveResult._([
        for (final s in search.solutions)
          Grid<bool>.generate(size, size, (p) => s[p.y * size + p.x] == 1),
      ], !search.aborted),
    );
  }

  /// Evaluates [lights] against the board. A bulb on a black cell is a
  /// validation failure. Never throws.
  static SdkResult<AkariCheck> check({
    required int size,
    required Grid<bool> black,
    required Grid<int> clues,
    required Grid<bool> lights,
  }) {
    SdkResult<AkariCheck> bad(String why) =>
        SdkFailure<AkariCheck>(kind: SdkErrorKind.validation, message: why);
    final problem = _problem(size, black, clues);
    if (problem != null) return bad(problem);
    if (lights.width != size || lights.height != size) {
      return bad('the bulb grid size must be $size x $size');
    }
    final n = size * size;
    final wall = List<bool>.generate(
      n,
      (i) => black[GridPoint(i % size, i ~/ size)],
    );
    final bulb = List<bool>.generate(
      n,
      (i) => lights[GridPoint(i % size, i ~/ size)],
    );
    for (var i = 0; i < n; i++) {
      if (bulb[i] && wall[i]) return bad('a bulb cannot sit on a black cell');
    }
    final lit = List<bool>.filled(n, false);
    final clash = List<bool>.filled(n, false);
    for (var i = 0; i < n; i++) {
      if (!bulb[i]) continue;
      lit[i] = true;
      for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        var x = i % size + dx, y = i ~/ size + dy;
        while (x >= 0 &&
            y >= 0 &&
            x < size &&
            y < size &&
            !wall[y * size + x]) {
          lit[y * size + x] = true;
          if (bulb[y * size + x]) clash[i] = true;
          x += dx;
          y += dy;
        }
      }
    }
    final wrong = <GridPoint>[];
    for (var i = 0; i < n; i++) {
      final need = clues[GridPoint(i % size, i ~/ size)];
      if (!wall[i] || need < 0) continue;
      var have = 0;
      for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final x = i % size + dx, y = i ~/ size + dy;
        if (x >= 0 && y >= 0 && x < size && y < size && bulb[y * size + x]) {
          have++;
        }
      }
      if (have != need) wrong.add(GridPoint(i % size, i ~/ size));
    }
    return SdkSuccess(
      AkariCheck._(
        [
          for (var i = 0; i < n; i++)
            if (clash[i]) GridPoint(i % size, i ~/ size),
        ],
        wrong,
        [
          for (var i = 0; i < n; i++)
            if (!wall[i] && !lit[i]) GridPoint(i % size, i ~/ size),
        ],
      ),
    );
  }
}

class _Search {
  _Search(
    this.size,
    Grid<bool> blackGrid,
    Grid<int> clueGrid,
    this.maxSolutions,
    this.maxNodes,
  ) : n = size * size,
      wall = Uint8List(size * size),
      clue = Int8List(size * size),
      state = Uint8List(size * size),
      rowSeg = Int32List(size * size),
      colSeg = Int32List(size * size) {
    for (var i = 0; i < n; i++) {
      final p = GridPoint(i % size, i ~/ size);
      wall[i] = blackGrid[p] ? 1 : 0;
      clue[i] = clueGrid[p];
    }
    for (var y = 0; y < size; y++) {
      var cur = -1;
      for (var x = 0; x < size; x++) {
        final i = y * size + x;
        if (wall[i] == 1) {
          cur = -1;
          continue;
        }
        if (cur == -1) {
          cur = rowCells.length;
          rowCells.add([]);
        }
        rowSeg[i] = cur;
        rowCells[cur].add(i);
      }
    }
    for (var x = 0; x < size; x++) {
      var cur = -1;
      for (var y = 0; y < size; y++) {
        final i = y * size + x;
        if (wall[i] == 1) {
          cur = -1;
          continue;
        }
        if (cur == -1) {
          cur = colCells.length;
          colCells.add([]);
        }
        colSeg[i] = cur;
        colCells[cur].add(i);
      }
    }
    rowLight = Uint8List(rowCells.length);
    colLight = Uint8List(colCells.length);
    for (var i = 0; i < n; i++) {
      if (wall[i] == 0) {
        whites.add(i);
      } else if (clue[i] >= 0) {
        clueCells.add(i);
      }
    }
  }

  final int size;
  final int n;
  final int maxSolutions;
  final int maxNodes;
  final Uint8List wall;
  final Int8List clue;

  /// 0 undecided, 1 bulb, 2 no bulb.
  final Uint8List state;
  final Int32List rowSeg;
  final Int32List colSeg;
  final rowCells = <List<int>>[];
  final colCells = <List<int>>[];
  late final Uint8List rowLight;
  late final Uint8List colLight;
  final whites = <int>[];
  final clueCells = <int>[];
  final solutions = <Uint8List>[];
  bool aborted = false;
  int _nodes = 0;

  bool _lit(int i) => rowLight[rowSeg[i]] > 0 || colLight[colSeg[i]] > 0;

  bool _placeable(int i) => state[i] == 0 && !_lit(i);

  bool _feasible() {
    for (final w in whites) {
      if (state[w] == 1 || _lit(w)) continue;
      var ok = false;
      for (final q in rowCells[rowSeg[w]]) {
        if (_placeable(q)) {
          ok = true;
          break;
        }
      }
      if (!ok) {
        for (final q in colCells[colSeg[w]]) {
          if (_placeable(q)) {
            ok = true;
            break;
          }
        }
      }
      if (!ok) return false;
    }
    for (final c in clueCells) {
      final x = c % size, y = c ~/ size;
      var have = 0, spare = 0;
      for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final nx = x + dx, ny = y + dy;
        if (nx < 0 || ny < 0 || nx >= size || ny >= size) continue;
        final j = ny * size + nx;
        if (wall[j] == 1) continue;
        if (state[j] == 1) {
          have++;
        } else if (_placeable(j)) {
          spare++;
        }
      }
      if (have > clue[c] || have + spare < clue[c]) return false;
    }
    return true;
  }

  /// Returns `true` to stop the whole search.
  bool dfs(int k) {
    if (k == whites.length) {
      if (!_feasible()) return false;
      solutions.add(
        Uint8List.fromList([for (var i = 0; i < n; i++) state[i] == 1 ? 1 : 0]),
      );
      return solutions.length >= maxSolutions;
    }
    final c = whites[k];
    if (!_lit(c)) {
      if (++_nodes > maxNodes) {
        aborted = true;
        return true;
      }
      state[c] = 1;
      rowLight[rowSeg[c]]++;
      colLight[colSeg[c]]++;
      final stop = _feasible() && dfs(k + 1);
      rowLight[rowSeg[c]]--;
      colLight[colSeg[c]]--;
      state[c] = 0;
      if (stop) return true;
    }
    if (++_nodes > maxNodes) {
      aborted = true;
      return true;
    }
    state[c] = 2;
    final stop = _feasible() && dfs(k + 1);
    state[c] = 0;
    return stop;
  }
}

/// Makes deterministic Akari puzzles with one proven solution.
abstract final class AkariGenerator {
  /// Most attempts [generate] accepts.
  static const int maxAttemptsLimit = 1000;

  /// Generates an [AkariPuzzle] of [size] (`3..7`) from [seed].
  ///
  /// It draws random black cells, lights every white cell with a random bulb
  /// set, numbers every black cell touching a white cell, drops numbers while
  /// [Akari.solve] still proves one solution, and keeps the layout only when
  /// it does. Bad inputs return `SdkErrorKind.validation`; running out of
  /// [maxAttempts] returns a retryable `SdkErrorKind.unknown` failure. Never
  /// throws.
  static SdkResult<AkariPuzzle> generate({
    required int size,
    required int seed,
    int maxAttempts = 200,
    int maxNodesPerCheck = 200000,
  }) {
    SdkResult<AkariPuzzle> bad(String why) =>
        SdkFailure<AkariPuzzle>(kind: SdkErrorKind.validation, message: why);
    if (size < Akari.minSize || size > Akari.maxSize) {
      return bad('board size must be ${Akari.minSize}..${Akari.maxSize}');
    }
    if (maxAttempts < 1 || maxAttempts > maxAttemptsLimit) {
      return bad('maxAttempts must be 1..$maxAttemptsLimit');
    }
    if (maxNodesPerCheck < 1 || maxNodesPerCheck > Akari.maxNodesLimit) {
      return bad('maxNodesPerCheck must be 1..${Akari.maxNodesLimit}');
    }
    final random = SeededRandom(seed);
    final n = size * size;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      final wall = List<bool>.generate(n, (_) => random.nextInt(100) < 22);
      if (!wall.contains(false)) continue;
      final bulb = _lightAll(size, wall, random);
      final clues = List<int>.filled(n, -1);
      final numbered = <int>[];
      for (var i = 0; i < n; i++) {
        if (!wall[i]) continue;
        var white = 0, have = 0;
        for (final j in _neighbours(size, i)) {
          if (wall[j]) continue;
          white++;
          if (bulb[j]) have++;
        }
        if (white == 0) continue;
        clues[i] = have;
        numbered.add(i);
      }
      if (!_unique(size, wall, clues, maxNodesPerCheck)) continue;
      for (var i = numbered.length - 1; i > 0; i--) {
        final j = random.nextInt(i + 1);
        final t = numbered[i];
        numbered[i] = numbered[j];
        numbered[j] = t;
      }
      for (final i in numbered) {
        final saved = clues[i];
        clues[i] = -1;
        if (!_unique(size, wall, clues, maxNodesPerCheck)) clues[i] = saved;
      }
      return SdkSuccess(
        AkariPuzzle._(
          size,
          Grid<bool>.generate(size, size, (p) => wall[p.y * size + p.x]),
          Grid<int>.generate(size, size, (p) => clues[p.y * size + p.x]),
          Grid<bool>.generate(size, size, (p) => bulb[p.y * size + p.x]),
          attempt,
        ),
      );
    }
    return SdkFailure<AkariPuzzle>(
      kind: SdkErrorKind.unknown,
      retryable: true,
      message:
          'no board with a single solution in $maxAttempts attempts; try '
          'another seed or more attempts',
    );
  }

  static List<int> _neighbours(int size, int i) {
    final x = i % size, y = i ~/ size;
    return [
      if (x > 0) i - 1,
      if (x < size - 1) i + 1,
      if (y > 0) i - size,
      if (y < size - 1) i + size,
    ];
  }

  static bool _unique(int size, List<bool> wall, List<int> clues, int nodes) {
    final res = Akari.solve(
      size: size,
      black: Grid<bool>.generate(size, size, (p) => wall[p.y * size + p.x]),
      clues: Grid<int>.generate(size, size, (p) => clues[p.y * size + p.x]),
      maxSolutions: 2,
      maxNodes: nodes,
    );
    if (res is! SdkSuccess<AkariSolveResult>) return false;
    return res.value.complete && res.value.solutions.length == 1;
  }

  /// Adds bulbs in random order to cells that are still dark; a bulb put on a
  /// dark cell can never see another bulb, so the result is conflict-free.
  static List<bool> _lightAll(int size, List<bool> wall, SeededRandom random) {
    final n = size * size;
    final bulb = List<bool>.filled(n, false);
    final lit = List<bool>.filled(n, false);
    final order = [
      for (var i = 0; i < n; i++)
        if (!wall[i]) i,
    ];
    for (var i = order.length - 1; i > 0; i--) {
      final j = random.nextInt(i + 1);
      final t = order[i];
      order[i] = order[j];
      order[j] = t;
    }
    for (final c in order) {
      if (lit[c]) continue;
      bulb[c] = true;
      lit[c] = true;
      for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        var x = c % size + dx, y = c ~/ size + dy;
        while (x >= 0 &&
            y >= 0 &&
            x < size &&
            y < size &&
            !wall[y * size + x]) {
          lit[y * size + x] = true;
          x += dx;
          y += dy;
        }
      }
    }
    return bulb;
  }
}
