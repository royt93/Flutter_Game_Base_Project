import 'grid_pathfinding.dart';
import 'sdk_result.dart';

/// What a [NonogramSolver] knows about one cell.
enum NonogramCell {
  /// Not decided: more than one picture is still possible here.
  unknown,

  /// Part of a run, in every picture that matches the clues.
  filled,

  /// Blank, in every picture that matches the clues.
  empty,
}

/// How far a [NonogramSolver] got.
enum NonogramStatus {
  /// Every cell was deduced. The picture is the only one that fits.
  solved,

  /// Line-by-line reasoning ran out with cells still unknown. The puzzle may
  /// have one solution that needs guessing, several, or (rarely) none.
  stuck,

  /// Some line cannot be laid out any more: the clues cannot all be true.
  contradiction,
}

/// The run lengths of every row and column of a nonogram (picross) board.
///
/// A line with no filled cell has an empty list. Build one with [create] from
/// numbers, or with [fromGrid] from a picture. It checks that each run is at
/// least 1 and that each line's runs and the gaps between them fit in the line;
/// it does NOT check that the rows and columns agree with each other (the sum
/// of all row runs equal to the sum of all column runs, say): that is what a
/// [NonogramStatus.contradiction] is for.
class NonogramClues {
  NonogramClues._(this.rows, this.columns);

  /// Smallest and largest side of a board.
  static const int minSide = 5;
  static const int maxSide = 30;

  /// The runs of each row, top to bottom. Read-only.
  final List<List<int>> rows;

  /// The runs of each column, left to right. Read-only.
  final List<List<int>> columns;

  /// Number of columns.
  int get width => columns.length;

  /// Number of rows.
  int get height => rows.length;

  static SdkResult<NonogramClues> _bad(String why) =>
      SdkFailure<NonogramClues>(kind: SdkErrorKind.validation, message: why);

  /// Builds clues from `rows` and `columns` (each side 5..30). Each run must be
  /// at least 1, and a line's runs plus one blank between neighbours must fit
  /// its length. The lists are copied. Anything else is a `validation` failure.
  static SdkResult<NonogramClues> create({
    required List<List<int>> rows,
    required List<List<int>> columns,
  }) {
    if (rows.length < minSide || rows.length > maxSide) {
      return _bad('rows must number $minSide..$maxSide');
    }
    if (columns.length < minSide || columns.length > maxSide) {
      return _bad('columns must number $minSide..$maxSide');
    }
    String? problem(List<List<int>> lines, int length, String name) {
      for (final line in lines) {
        var total = 0;
        for (final run in line) {
          if (run < 1) return 'every $name run must be at least 1';
          total += run;
        }
        if (line.isNotEmpty) total += line.length - 1;
        if (total > length) return 'a $name does not fit in $length cells';
      }
      return null;
    }

    final bad =
        problem(rows, columns.length, 'row') ??
        problem(columns, rows.length, 'column');
    if (bad != null) return _bad(bad);
    List<List<int>> freeze(List<List<int>> lines) => List.unmodifiable([
      for (final line in lines) List<int>.unmodifiable(line),
    ]);
    return SdkSuccess(NonogramClues._(freeze(rows), freeze(columns)));
  }

  /// The clues of a picture, `true` for a filled cell. Each side must be 5..30
  /// (otherwise a `validation` failure, as for [create]).
  static SdkResult<NonogramClues> fromGrid(Grid<bool> picture) {
    List<int> runs(bool Function(int) at, int n) {
      final out = <int>[];
      var run = 0;
      for (var i = 0; i < n; i++) {
        if (at(i)) {
          run++;
        } else if (run > 0) {
          out.add(run);
          run = 0;
        }
      }
      if (run > 0) out.add(run);
      return out;
    }

    return create(
      rows: [
        for (var y = 0; y < picture.height; y++)
          runs((x) => picture[GridPoint(x, y)], picture.width),
      ],
      columns: [
        for (var x = 0; x < picture.width; x++)
          runs((y) => picture[GridPoint(x, y)], picture.height),
      ],
    );
  }
}

/// The result of [NonogramSolver.solve].
class NonogramSolveResult {
  const NonogramSolveResult._(this.status, this.cells);

  /// How far the solver got.
  final NonogramStatus status;

  /// What is known about every cell. Fully decided when [status] is
  /// [NonogramStatus.solved]; partly decided when stuck; all unknown on a
  /// contradiction (a half-finished grid would mean nothing there).
  final Grid<NonogramCell> cells;
}

/// Solves a nonogram by reasoning about one line at a time, never by guessing.
///
/// For each row and column it works out which cells are filled (or blank) in
/// EVERY way the line's runs can still be laid out given what is already known,
/// and repeats until nothing changes. A [NonogramStatus.solved] answer is
/// therefore the only possible picture. A hard puzzle that needs a guess ends
/// as [NonogramStatus.stuck]; this solver does not search, so it cannot tell
/// such a puzzle from one with several pictures, and it never takes long (a
/// 30 x 30 board takes a few milliseconds).
abstract final class NonogramSolver {
  // Cell states while solving.
  static const int _unknown = 0, _filled = 1, _empty = 2;

  /// Solves [clues] as far as line reasoning goes.
  static NonogramSolveResult solve(NonogramClues clues) {
    final w = clues.width, h = clues.height;
    final state = List<int>.filled(w * h, _unknown);
    // The columns are worked after the rows in each pass, so they always see
    // what the rows just found; only a column change can give a row something
    // new, which is why only that sets [changed].
    var changed = true;
    while (changed) {
      changed = false;
      for (var y = 0; y < h; y++) {
        final line = [for (var x = 0; x < w; x++) state[y * w + x]];
        final next = _deduce(clues.rows[y], line);
        if (next == null) return _failed(w, h);
        for (var x = 0; x < w; x++) {
          state[y * w + x] = next[x];
        }
      }
      for (var x = 0; x < w; x++) {
        final line = [for (var y = 0; y < h; y++) state[y * w + x]];
        final next = _deduce(clues.columns[x], line);
        if (next == null) return _failed(w, h);
        for (var y = 0; y < h; y++) {
          if (next[y] != line[y]) {
            state[y * w + x] = next[y];
            changed = true;
          }
        }
      }
    }
    final cells = Grid<NonogramCell>.generate(
      w,
      h,
      (p) => switch (state[p.y * w + p.x]) {
        _filled => NonogramCell.filled,
        _empty => NonogramCell.empty,
        _ => NonogramCell.unknown,
      },
    );
    final done = !state.contains(_unknown);
    return NonogramSolveResult._(
      done ? NonogramStatus.solved : NonogramStatus.stuck,
      cells,
    );
  }

  static NonogramSolveResult _failed(int w, int h) => NonogramSolveResult._(
    NonogramStatus.contradiction,
    Grid<NonogramCell>.filled(w, h, NonogramCell.unknown),
  );

  // The line after one round of reasoning, or null when no layout of [runs]
  // fits [line] any more.
  static List<int>? _deduce(List<int> runs, List<int> line) {
    final n = line.length, k = runs.length;
    bool mayFill(int i) => line[i] != _empty;
    bool mayEmpty(int i) => line[i] != _filled;

    // f[j][i]: the first j runs can be laid out in cells 0..i-1.
    final f = List.generate(k + 1, (_) => List<bool>.filled(n + 1, false));
    f[0][0] = true;
    for (var i = 1; i <= n; i++) {
      f[0][i] = f[0][i - 1] && mayEmpty(i - 1);
    }
    for (var j = 1; j <= k; j++) {
      final len = runs[j - 1];
      for (var i = 1; i <= n; i++) {
        var ok = f[j][i - 1] && mayEmpty(i - 1);
        if (!ok && i >= len) {
          var fills = true;
          for (var c = i - len; c < i && fills; c++) {
            fills = mayFill(c);
          }
          if (fills) {
            ok = j == 1
                ? f[0][i - len]
                : i - len - 1 >= 0 &&
                      mayEmpty(i - len - 1) &&
                      f[j - 1][i - len - 1];
          }
        }
        f[j][i] = ok;
      }
    }
    // With a layout that fits, every cell below is fillable or blankable.
    if (!f[k][n]) return null;

    // g[j][x]: runs j+1..k can be laid out in cells x..n-1.
    final g = List.generate(k + 1, (_) => List<bool>.filled(n + 2, false));
    g[k][n] = true;
    for (var x = n - 1; x >= 0; x--) {
      g[k][x] = g[k][x + 1] && mayEmpty(x);
    }
    for (var j = k - 1; j >= 0; j--) {
      final len = runs[j];
      for (var x = n; x >= 0; x--) {
        var ok = x < n && g[j][x + 1] && mayEmpty(x);
        if (!ok && x + len <= n) {
          var fills = true;
          for (var c = x; c < x + len && fills; c++) {
            fills = mayFill(c);
          }
          if (fills) {
            final e = x + len;
            ok = j + 1 == k ? g[k][e] : e < n && mayEmpty(e) && g[j + 1][e + 1];
          }
        }
        g[j][x] = ok;
      }
    }

    final canFill = List<bool>.filled(n, false);
    final canEmpty = List<bool>.filled(n, false);
    for (var i = 0; i < n; i++) {
      for (var j = 0; j <= k; j++) {
        if (f[j][i] && g[j][i + 1]) {
          canEmpty[i] = true;
          break;
        }
      }
    }
    for (var j = 1; j <= k; j++) {
      final len = runs[j - 1];
      for (var s = 0; s + len <= n; s++) {
        var fills = true;
        for (var c = s; c < s + len && fills; c++) {
          fills = mayFill(c);
        }
        if (!fills) continue;
        final leftOk = s == 0 ? j == 1 : mayEmpty(s - 1) && f[j - 1][s - 1];
        final e = s + len;
        final rightOk = e == n ? j == k : mayEmpty(e) && g[j][e + 1];
        if (leftOk && rightOk) {
          for (var c = s; c < e; c++) {
            canFill[c] = true;
          }
        }
      }
    }
    final out = List<int>.of(line);
    for (var i = 0; i < n; i++) {
      if (canFill[i] && !canEmpty[i]) {
        out[i] = _filled;
      } else if (canEmpty[i] && !canFill[i]) {
        out[i] = _empty;
      }
    }
    return out;
  }
}

/// How a player's picture compares with the clues, from [NonogramChecker.check].
class NonogramCheck {
  const NonogramCheck._(this.wrongRows, this.wrongColumns);

  /// Rows whose runs differ from the clues, ascending.
  final List<int> wrongRows;

  /// Columns whose runs differ from the clues, ascending.
  final List<int> wrongColumns;

  /// Whether every row and column matches.
  bool get isSolved => wrongRows.isEmpty && wrongColumns.isEmpty;
}

/// Compares a picture with the clues line by line. It checks the RUNS, not a
/// stored answer, so a different picture that satisfies the same clues also
/// counts as solved (some puzzles have several).
abstract final class NonogramChecker {
  /// Returns the rows and columns of [picture] (`true` is filled) that do not
  /// match [clues]. A picture of another size is a `validation` failure.
  static SdkResult<NonogramCheck> check(
    NonogramClues clues,
    Grid<bool> picture,
  ) {
    if (picture.width != clues.width || picture.height != clues.height) {
      return SdkFailure<NonogramCheck>(
        kind: SdkErrorKind.validation,
        message: 'the picture size does not match the clues',
      );
    }
    bool matches(List<int> clue, bool Function(int) at, int n) {
      final got = <int>[];
      var run = 0;
      for (var i = 0; i < n; i++) {
        if (at(i)) {
          run++;
        } else if (run > 0) {
          got.add(run);
          run = 0;
        }
      }
      if (run > 0) got.add(run);
      if (got.length != clue.length) return false;
      for (var i = 0; i < got.length; i++) {
        if (got[i] != clue[i]) return false;
      }
      return true;
    }

    return SdkSuccess(
      NonogramCheck._(
        [
          for (var y = 0; y < clues.height; y++)
            if (!matches(
              clues.rows[y],
              (x) => picture[GridPoint(x, y)],
              clues.width,
            ))
              y,
        ],
        [
          for (var x = 0; x < clues.width; x++)
            if (!matches(
              clues.columns[x],
              (y) => picture[GridPoint(x, y)],
              clues.height,
            ))
              x,
        ],
      ),
    );
  }
}
