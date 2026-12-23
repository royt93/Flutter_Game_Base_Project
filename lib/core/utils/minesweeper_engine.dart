import 'dart:typed_data';

import 'grid_pathfinding.dart';
import 'sdk_result.dart';
import 'seeded_random.dart';

/// Where a [MinesweeperEngine] game stands.
enum MinesweeperStatus { playing, won, lost }

/// What to draw for one cell of a [MinesweeperEngine].
///
/// While playing only [hidden], [flagged] and [revealed] occur. When the game
/// is lost every mine that was not flagged shows as [mine], a flag on a safe
/// cell shows as [wrongFlag], and the mine that was opened shows as
/// [exploded]. When the game is won every mine shows as [flagged].
enum MineCellView { hidden, flagged, revealed, mine, wrongFlag, exploded }

const _hidden = 0;
const _flagged = 1;
const _revealed = 2;

const _around = <(int, int)>[
  (-1, -1),
  (0, -1),
  (1, -1),
  (-1, 0),
  (1, 0),
  (-1, 1),
  (0, 1),
  (1, 1),
];

/// The rules of Minesweeper on a rectangular board, as pure Dart with no
/// drawing, timer or score: place the mines, open cells, flag, chord, win and
/// lose, save and resume.
///
/// The mines are placed on the FIRST [reveal], not at the start, so the first
/// click can never lose. That cell and the cells around it are kept free of
/// mines when the board has room for it (so the first click opens an area),
/// otherwise only the clicked cell is kept free. The same `seed`, size, mine
/// count and first cell always give the same board.
///
/// Opening a cell with no mine next to it also opens everything around it, and
/// keeps going through every such empty cell (the usual cascade). A flagged cell
/// is never opened by a cascade and does not let the cascade pass through it.
/// This is a small search written here instead of the kit's `floodFill`, because
/// `floodFill` does not step diagonally between two blocked cells, while the
/// Minesweeper rule opens all eight neighbours of an empty cell.
///
/// Flags can be placed freely (there may be more than [mineCount]);
/// [minesRemaining] is `mineCount - flagCount` and can go below zero, as in the
/// classic game. Once the game is [MinesweeperStatus.won] or
/// [MinesweeperStatus.lost], every action does nothing.
///
/// Create one with [create], which checks the settings and returns a
/// `validation` failure instead of throwing. [toJson] and [restore] save and
/// resume a game; [restore] reads untrusted data and never throws.
///
/// A cell that is not on the board is a `validation` failure for the actions
/// ([reveal], [toggleFlag], [chord]) and a [RangeError] for the readers
/// ([view], [numberAt]), like `Grid`'s `[]`.
class MinesweeperEngine {
  MinesweeperEngine._(this.width, this.height, this.mineCount, this.seed)
    : _state = Uint8List(width * height);

  /// The smallest and largest board edge.
  static const int minSize = 2;
  static const int maxSize = 50;

  /// Checks the settings and makes a new game. [width] and [height] are 2..50
  /// and [mines] is 1 up to one less than the number of cells.
  static SdkResult<MinesweeperEngine> create({
    required int width,
    required int height,
    required int mines,
    required int seed,
  }) {
    SdkResult<MinesweeperEngine> bad(String why) =>
        SdkFailure<MinesweeperEngine>(
          kind: SdkErrorKind.validation,
          message: why,
        );
    if (width < minSize ||
        width > maxSize ||
        height < minSize ||
        height > maxSize) {
      return bad('width and height must be $minSize..$maxSize');
    }
    if (mines < 1 || mines > width * height - 1) {
      return bad('mines must be 1..${width * height - 1}');
    }
    return SdkSuccess(MinesweeperEngine._(width, height, mines, seed));
  }

  final int width;
  final int height;
  final int mineCount;
  final int seed;

  final Uint8List _state;
  Uint8List? _isMine; // null until the first reveal
  Uint8List? _adjacent;
  int _revealedCount = 0;
  int _flagCount = 0;
  int? _exploded;

  int get _total => width * height;

  /// Where the game stands. Recomputed from the board, never stored.
  MinesweeperStatus get status {
    if (_exploded != null) return MinesweeperStatus.lost;
    if (_revealedCount == _total - mineCount) {
      return MinesweeperStatus.won;
    }
    return MinesweeperStatus.playing;
  }

  int get flagCount => _flagCount;

  /// `mineCount - flagCount`; negative when more flags than mines are placed.
  int get minesRemaining => mineCount - _flagCount;

  /// How many safe cells are still closed. The mine that ended a lost game
  /// does not count as an opened safe cell.
  int get safeCellsRemaining =>
      _total - mineCount - (_revealedCount - (_exploded == null ? 0 : 1));

  int? _indexOf(GridPoint p) =>
      p.x < 0 || p.y < 0 || p.x >= width || p.y >= height
      ? null
      : p.y * width + p.x;

  int _checked(GridPoint p) {
    final i = _indexOf(p);
    if (i == null) {
      throw RangeError('$p is outside a $width x $height board');
    }
    return i;
  }

  SdkFailure<T> _outside<T>(GridPoint p) => SdkFailure<T>(
    kind: SdkErrorKind.validation,
    message: '$p is outside a $width x $height board',
  );

  Iterable<int> _neighbours(int i) sync* {
    final x = i % width, y = i ~/ width;
    for (final (dx, dy) in _around) {
      final nx = x + dx, ny = y + dy;
      if (nx >= 0 && ny >= 0 && nx < width && ny < height) {
        yield ny * width + nx;
      }
    }
  }

  /// What to draw at [p]. Throws [RangeError] when [p] is not on the board.
  MineCellView view(GridPoint p) {
    final i = _checked(p);
    final mine = _isMine?[i] == 1;
    final s = status;
    switch (_state[i]) {
      case _revealed:
        return i == _exploded ? MineCellView.exploded : MineCellView.revealed;
      case _flagged:
        return s == MinesweeperStatus.lost && !mine
            ? MineCellView.wrongFlag
            : MineCellView.flagged;
      default:
        if (mine && s == MinesweeperStatus.lost) return MineCellView.mine;
        if (mine && s == MinesweeperStatus.won) return MineCellView.flagged;
        return MineCellView.hidden;
    }
  }

  /// How many mines touch [p], for a revealed safe cell; `null` for any other
  /// cell, so a closed cell never gives its answer away. Throws [RangeError]
  /// when [p] is not on the board.
  int? numberAt(GridPoint p) {
    final i = _checked(p);
    if (_state[i] != _revealed || _isMine![i] == 1) return null;
    return _adjacent![i];
  }

  void _placeMines(int firstCell) {
    // Keep the first cell and its neighbours free when the board has room.
    final safe = <int>{firstCell, ..._neighbours(firstCell)};
    if (_total - safe.length < mineCount) {
      safe
        ..clear()
        ..add(firstCell);
    }
    final candidates = [
      for (var i = 0; i < _total; i++)
        if (!safe.contains(i)) i,
    ];
    final random = SeededRandom(seed);
    for (var k = 0; k < mineCount; k++) {
      final j = k + random.nextInt(candidates.length - k);
      final t = candidates[k];
      candidates[k] = candidates[j];
      candidates[j] = t;
    }
    final mines = Uint8List(_total);
    for (var k = 0; k < mineCount; k++) {
      mines[candidates[k]] = 1;
    }
    _setMines(mines);
  }

  void _setMines(Uint8List mines) {
    _isMine = mines;
    final adjacent = Uint8List(_total);
    for (var i = 0; i < _total; i++) {
      var n = 0;
      for (final j in _neighbours(i)) {
        n += mines[j];
      }
      adjacent[i] = n;
    }
    _adjacent = adjacent;
  }

  // Opens [starts] (closed, unflagged cells) and cascades through empty cells.
  // Returns every cell newly opened, in the order they were opened.
  // Only the first mine opened counts: a chord can reach several, and the rest
  // stay closed so a lost game still has exactly one open mine.
  List<GridPoint> _open(Iterable<int> starts) {
    final opened = <int>[];
    final pending = <int>[];
    void open(int i) {
      if (_state[i] != _hidden) return;
      final mine = _isMine![i] == 1;
      if (mine && _exploded != null) return;
      _state[i] = _revealed;
      _revealedCount++;
      opened.add(i);
      if (mine) {
        _exploded = i;
      } else if (_adjacent![i] == 0) {
        pending.add(i);
      }
    }

    starts.forEach(open);
    while (pending.isNotEmpty) {
      for (final n in _neighbours(pending.removeLast())) {
        open(n);
      }
    }
    return [for (final i in opened) GridPoint(i % width, i ~/ width)];
  }

  /// Opens the cell at [p] and returns the cells that were newly opened (more
  /// than one when it starts a cascade); the list is empty when nothing
  /// happened (the cell is flagged or already open, or the game is over).
  /// Opening a mine loses the game and returns just that cell. The first call
  /// on a cell that can be opened places the mines (see the class description).
  SdkResult<List<GridPoint>> reveal(GridPoint p) {
    final i = _indexOf(p);
    if (i == null) return _outside(p);
    if (status != MinesweeperStatus.playing || _state[i] != _hidden) {
      return const SdkSuccess(<GridPoint>[]);
    }
    if (_isMine == null) _placeMines(i);
    return SdkSuccess(_open([i]));
  }

  /// Puts a flag on a closed cell or takes it off. Returns whether anything
  /// changed: `false` for an open cell or when the game is over.
  SdkResult<bool> toggleFlag(GridPoint p) {
    final i = _indexOf(p);
    if (i == null) return _outside(p);
    if (status != MinesweeperStatus.playing || _state[i] == _revealed) {
      return const SdkSuccess(false);
    }
    if (_state[i] == _flagged) {
      _state[i] = _hidden;
      _flagCount--;
    } else {
      _state[i] = _flagged;
      _flagCount++;
    }
    return const SdkSuccess(true);
  }

  /// "Chording": on an open cell whose number equals the number of flags around
  /// it, opens every closed unflagged neighbour at once and returns the cells
  /// newly opened. A wrong flag means this can open a mine and lose, exactly as
  /// in the classic game (only the first mine reached is opened). For a cell with number 0 (so no flag around it) this
  /// just opens any neighbour left closed, for example after a flag was taken
  /// off, which is always safe. Returns an empty list when the cell is not open,
  /// the flag count does not match, nothing is left to open, or the game is over.
  SdkResult<List<GridPoint>> chord(GridPoint p) {
    final i = _indexOf(p);
    if (i == null) return _outside(p);
    if (status != MinesweeperStatus.playing || _state[i] != _revealed) {
      return const SdkSuccess(<GridPoint>[]);
    }
    var flags = 0;
    for (final n in _neighbours(i)) {
      if (_state[n] == _flagged) flags++;
    }
    if (flags != _adjacent![i]) return const SdkSuccess(<GridPoint>[]);
    return SdkSuccess(_open(_neighbours(i)));
  }

  /// The game as plain JSON-ready data. `mines` is `null` until the first
  /// reveal. Cell numbers are `y * width + x`.
  Map<String, Object?> toJson() => {
    'width': width,
    'height': height,
    'mineCount': mineCount,
    'seed': seed,
    'mines': _isMine == null
        ? null
        : [
            for (var i = 0; i < _total; i++)
              if (_isMine![i] == 1) i,
          ],
    'revealed': [
      for (var i = 0; i < _total; i++)
        if (_state[i] == _revealed) i,
    ],
    'flags': [
      for (var i = 0; i < _total; i++)
        if (_state[i] == _flagged) i,
    ],
    'exploded': _exploded,
  };

  /// Resumes a saved game. The save must have the same size, mine count and
  /// seed as this engine, and must make sense: the right number of distinct
  /// mines, no cell both open and flagged, no open mine other than the one that
  /// ended the game, and no open cell before the mines exist. Anything else is
  /// a `validation` failure, changing nothing; this never throws. The status is
  /// worked out from the board, never read from the save.
  SdkResult<void> restore(Map<String, Object?> json) {
    SdkResult<void> bad(String why) =>
        SdkFailure<void>(kind: SdkErrorKind.validation, message: why);
    if (json['width'] != width ||
        json['height'] != height ||
        json['mineCount'] != mineCount ||
        json['seed'] != seed) {
      return bad('saved settings do not match this game');
    }
    List<int>? readIndexes(Object? raw) {
      if (raw is! List) return null;
      final seen = <int>{};
      for (final v in raw) {
        if (v is! int || v < 0 || v >= _total || !seen.add(v)) return null;
      }
      return raw.cast<int>();
    }

    final revealed = readIndexes(json['revealed']);
    final flags = readIndexes(json['flags']);
    if (revealed == null || flags == null) {
      return bad('saved revealed and flags must be lists of distinct cells');
    }
    final minesRaw = json['mines'];
    Uint8List? mines;
    if (minesRaw != null) {
      final list = readIndexes(minesRaw);
      if (list == null || list.length != mineCount) {
        return bad('saved mines must be $mineCount distinct cells');
      }
      mines = Uint8List(_total);
      for (final i in list) {
        mines[i] = 1;
      }
    }
    final exploded = json['exploded'];
    if (exploded != null &&
        (exploded is! int || exploded < 0 || exploded >= _total)) {
      return bad('saved exploded must be a cell or null');
    }
    // (An exploded cell with no mines is caught below: it could not be open.)
    if (mines == null && revealed.isNotEmpty) {
      return bad('cells cannot be open before the mines are placed');
    }
    final flagged = flags.toSet();
    if (revealed.any(flagged.contains)) {
      return bad('a cell cannot be both open and flagged');
    }
    for (final i in revealed) {
      if (mines![i] == 1 && i != exploded) {
        return bad('an open mine must be the one that ended the game');
      }
    }
    if (exploded != null &&
        (!revealed.contains(exploded) || mines![exploded as int] != 1)) {
      return bad('the exploded cell must be an open mine');
    }

    _state.fillRange(0, _total, _hidden);
    for (final i in revealed) {
      _state[i] = _revealed;
    }
    for (final i in flags) {
      _state[i] = _flagged;
    }
    _revealedCount = revealed.length;
    _flagCount = flags.length;
    _exploded = exploded as int?;
    _isMine = null;
    _adjacent = null;
    if (mines != null) _setMines(mines);
    return const SdkSuccess<void>(null);
  }
}
