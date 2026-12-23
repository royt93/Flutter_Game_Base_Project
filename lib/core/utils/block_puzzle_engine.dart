import 'dart:typed_data';

import 'grid_pathfinding.dart';
import 'sdk_result.dart';
import 'seeded_random.dart';

/// Where a [BlockPuzzleEngine] game stands.
enum BlockPuzzleStatus {
  /// At least one piece in hand still fits somewhere.
  playing,

  /// No piece in hand fits anywhere. There is no winning state.
  lost,
}

/// What one [BlockPuzzleEngine.place] did. Raw numbers only: turn them into a
/// score however the game wants.
class BlockPlacement {
  const BlockPlacement._({
    required this.placedCells,
    required this.clearedRows,
    required this.clearedColumns,
    required this.clearedCells,
    required this.streak,
    required this.dealtNewHand,
  });

  /// The board cells the piece now covers (before any line was cleared).
  final List<GridPoint> placedCells;

  /// Full rows removed by this placement, ascending.
  final List<int> clearedRows;

  /// Full columns removed by this placement, ascending.
  final List<int> clearedColumns;

  /// Every cell removed, once each (a cell where a cleared row and column cross
  /// is listed once), in row-then-column reading order.
  final List<GridPoint> clearedCells;

  /// Consecutive placements, this one included, that cleared at least one line;
  /// 0 when this placement cleared nothing.
  final int streak;

  /// Whether this was the third piece of the hand, so a new hand was dealt.
  final bool dealtNewHand;

  /// How many lines (rows plus columns) were cleared.
  int get lines => clearedRows.length + clearedColumns.length;
}

/// The rules of a "place the pieces, fill lines" block puzzle on a rectangular
/// board, with no UI, score, timer or rotation.
///
/// The caller supplies the piece shapes. Each game turn shows a hand of three
/// pieces drawn at random (with replacement, from a seeded generator, so the
/// same settings and seed always deal the same hands). [place] puts a piece
/// from the hand on the board; every row and column that becomes completely
/// full is cleared at once. When all three pieces are placed, a new hand is
/// dealt. The game is lost when no piece left in the hand fits anywhere; that
/// is checked exactly, not estimated.
///
/// Pieces are not rotated and are not drawn from a shuffled bag (the draws are
/// independent), so the same shape can appear several times in a row. The
/// engine does not promise a hand can always be survived. Off-board readers
/// throw [RangeError]; [place] reports a bad move as a `validation` failure and
/// a move after the game ended as a `conflict` failure.
class BlockPuzzleEngine {
  BlockPuzzleEngine._(
    this.width,
    this.height,
    this.seed,
    this._pieces,
    this._random,
  ) : _filled = Uint8List(width * height) {
    _deal();
  }

  /// Smallest and largest board side.
  static const int minSide = 4;
  static const int maxSide = 16;

  /// Pieces in a hand.
  static const int handSize = 3;

  /// Most piece shapes, and widest/tallest shape (so at most 25 cells).
  static const int maxPieces = 32;
  static const int maxPieceSide = 5;

  /// Creates a game on a [width] x [height] board (4..16 each side) using the
  /// given shapes. Each shape is a list of cells with `x` and `y` from 0; its
  /// left column and top row must both be used (so `(0, y)` and `(x, 0)`
  /// exist), it has distinct cells, and fits in 5 x 5 and on the board.
  /// There may be 1..32 shapes. Anything else is a `validation` failure.
  static SdkResult<BlockPuzzleEngine> create({
    required int width,
    required int height,
    required List<List<GridPoint>> pieces,
    required int seed,
  }) {
    SdkResult<BlockPuzzleEngine> bad(String why) =>
        SdkFailure<BlockPuzzleEngine>(
          kind: SdkErrorKind.validation,
          message: why,
        );
    if (width < minSide ||
        width > maxSide ||
        height < minSide ||
        height > maxSide) {
      return bad('board sides must be $minSide..$maxSide');
    }
    if (pieces.isEmpty || pieces.length > maxPieces) {
      return bad('there must be 1..$maxPieces pieces');
    }
    final copies = <List<GridPoint>>[];
    for (final piece in pieces) {
      var maxX = 0, maxY = 0;
      var hasColumn0 = false, hasRow0 = false;
      final seen = <GridPoint>{};
      for (final c in piece) {
        if (c.x < 0 || c.y < 0 || c.x >= maxPieceSide || c.y >= maxPieceSide) {
          return bad(
            'piece cells must be inside $maxPieceSide x $maxPieceSide',
          );
        }
        if (!seen.add(c)) return bad('a piece cell is repeated');
        if (c.x > maxX) maxX = c.x;
        if (c.y > maxY) maxY = c.y;
        if (c.x == 0) hasColumn0 = true;
        if (c.y == 0) hasRow0 = true;
      }
      if (!hasColumn0 || !hasRow0) {
        return bad(
          'a piece must have cells in its left column and top row (so it '
          'cannot be empty)',
        );
      }
      if (maxX >= width || maxY >= height) {
        return bad('a piece is larger than the board');
      }
      copies.add(List<GridPoint>.unmodifiable(piece));
    }
    return SdkSuccess(
      BlockPuzzleEngine._(
        width,
        height,
        seed,
        List<List<GridPoint>>.unmodifiable(copies),
        SeededRandom(seed),
      ),
    );
  }

  /// Board size.
  final int width;
  final int height;

  /// The seed that fixes the sequence of hands.
  final int seed;

  final List<List<GridPoint>> _pieces;
  SeededRandom _random;
  final Uint8List _filled;
  final List<int?> _hand = List<int?>.filled(handSize, null);
  int _streak = 0;
  int _placements = 0;

  /// How many shapes the game uses.
  int get pieceCount => _pieces.length;

  /// Consecutive placements, ending with the last one, that cleared a line.
  int get streak => _streak;

  /// Pieces placed so far.
  int get placements => _placements;

  /// The cells of shape [index], read-only. Throws [RangeError] when off range.
  List<GridPoint> piece(int index) {
    RangeError.checkValidIndex(index, _pieces, 'index');
    return _pieces[index];
  }

  /// Whether the board cell at [p] is filled. Throws [RangeError] off board.
  bool isFilled(GridPoint p) => _filled[_checked(p)] == 1;

  /// The shape index in hand slot [slot] (0..2), or null when that piece is
  /// already placed. Throws [RangeError] for another slot.
  int? handPiece(int slot) {
    RangeError.checkValueInInterval(slot, 0, handSize - 1, 'slot');
    return _hand[slot];
  }

  int _checked(GridPoint p) {
    if (p.x < 0 || p.y < 0 || p.x >= width || p.y >= height) {
      throw RangeError('$p is outside a $width x $height board');
    }
    return p.y * width + p.x;
  }

  bool _fits(int piece, int ox, int oy) {
    for (final c in _pieces[piece]) {
      final x = ox + c.x, y = oy + c.y;
      if (x < 0 || y < 0 || x >= width || y >= height) return false;
      if (_filled[y * width + x] == 1) return false;
    }
    return true;
  }

  /// Whether the piece in [slot] can go with its top-left corner at [origin]:
  /// the slot has a piece, every cell is on the board and empty. False for any
  /// other slot or when the game is lost.
  bool canPlace(int slot, GridPoint origin) {
    if (slot < 0 || slot >= handSize) return false;
    final piece = _hand[slot];
    return piece != null && _fits(piece, origin.x, origin.y);
  }

  /// [BlockPuzzleStatus.lost] when no piece in hand fits anywhere.
  BlockPuzzleStatus get status {
    for (final piece in _hand) {
      if (piece == null) continue;
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          if (_fits(piece, x, y)) return BlockPuzzleStatus.playing;
        }
      }
    }
    return BlockPuzzleStatus.lost;
  }

  void _deal() {
    for (var s = 0; s < handSize; s++) {
      _hand[s] = _random.nextInt(_pieces.length);
    }
  }

  /// Places the piece in [slot] with its top-left corner at [origin]. A slot
  /// outside 0..2, an empty slot, or a piece that leaves the board or overlaps a
  /// filled cell is a `validation` failure; any move at all once the game is
  /// lost is a `conflict` failure. On success full rows and columns are cleared together,
  /// the streak is updated and, after the third piece, a new hand is dealt.
  SdkResult<BlockPlacement> place(int slot, GridPoint origin) {
    SdkResult<BlockPlacement> bad(String why, [SdkErrorKind? kind]) =>
        SdkFailure<BlockPlacement>(
          kind: kind ?? SdkErrorKind.validation,
          message: why,
        );
    if (status == BlockPuzzleStatus.lost) {
      return bad('the game is over', SdkErrorKind.conflict);
    }
    if (slot < 0 || slot >= handSize) return bad('slot must be 0..2');
    final piece = _hand[slot];
    if (piece == null) return bad('that piece is already placed');
    if (!_fits(piece, origin.x, origin.y)) {
      return bad('the piece does not fit at $origin');
    }
    final placed = <GridPoint>[];
    for (final c in _pieces[piece]) {
      final x = origin.x + c.x, y = origin.y + c.y;
      _filled[y * width + x] = 1;
      placed.add(GridPoint(x, y));
    }
    final rows = <int>[
      for (var y = 0; y < height; y++)
        if (_rowFull(y)) y,
    ];
    final cols = <int>[
      for (var x = 0; x < width; x++)
        if (_columnFull(x)) x,
    ];
    final cleared = <GridPoint>[];
    final rowSet = rows.toSet(), colSet = cols.toSet();
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (rowSet.contains(y) || colSet.contains(x)) {
          cleared.add(GridPoint(x, y));
        }
      }
    }
    for (final c in cleared) {
      _filled[c.y * width + c.x] = 0;
    }
    _streak = cleared.isEmpty ? 0 : _streak + 1;
    _placements++;
    _hand[slot] = null;
    final dealt = _hand.every((p) => p == null);
    if (dealt) _deal();
    return SdkSuccess(
      BlockPlacement._(
        placedCells: List.unmodifiable(placed),
        clearedRows: List.unmodifiable(rows),
        clearedColumns: List.unmodifiable(cols),
        clearedCells: List.unmodifiable(cleared),
        streak: _streak,
        dealtNewHand: dealt,
      ),
    );
  }

  bool _rowFull(int y) {
    for (var x = 0; x < width; x++) {
      if (_filled[y * width + x] == 0) return false;
    }
    return true;
  }

  bool _columnFull(int x) {
    for (var y = 0; y < height; y++) {
      if (_filled[y * width + x] == 0) return false;
    }
    return true;
  }

  /// The game as plain JSON-ready data. Cell numbers are `y * width + x`. The
  /// piece shapes are not saved (the caller supplies them again); only their
  /// count is, to catch a changed set.
  Map<String, Object?> toJson() => {
    'width': width,
    'height': height,
    'seed': seed,
    'pieceCount': _pieces.length,
    'cells': [
      for (var i = 0; i < _filled.length; i++)
        if (_filled[i] == 1) i,
    ],
    'hand': List<int?>.of(_hand),
    'rngState': _random.snapshot().state,
    'streak': _streak,
    'placements': _placements,
  };

  /// Resumes a saved game made with the same board size, seed and number of
  /// shapes. The save must make sense: distinct cells on the board and no full
  /// row or column (they are always cleared at once), three hand slots each
  /// empty or a valid shape, with exactly `placements % 3` of them empty, a
  /// generator state in 0..2^32-1, and a streak that is not above the
  /// placements. Anything else is
  /// a `validation` failure, changing nothing; this never throws. The status is
  /// worked out from the board, never read from the save.
  SdkResult<void> restore(Map<String, Object?> json) {
    SdkResult<void> bad(String why) =>
        SdkFailure<void>(kind: SdkErrorKind.validation, message: why);
    if (json['width'] != width ||
        json['height'] != height ||
        json['seed'] != seed ||
        json['pieceCount'] != _pieces.length) {
      return bad('saved settings do not match this game');
    }
    final rawCells = json['cells'];
    if (rawCells is! List) return bad('saved cells must be a list');
    final cells = <int>{};
    for (final v in rawCells) {
      if (v is! int || v < 0 || v >= width * height || !cells.add(v)) {
        return bad('saved cells must be distinct cells of the board');
      }
    }
    final filled = Uint8List(width * height);
    for (final i in cells) {
      filled[i] = 1;
    }
    for (var y = 0; y < height; y++) {
      var full = true;
      for (var x = 0; x < width && full; x++) {
        full = filled[y * width + x] == 1;
      }
      if (full) return bad('a full row would already have been cleared');
    }
    for (var x = 0; x < width; x++) {
      var full = true;
      for (var y = 0; y < height && full; y++) {
        full = filled[y * width + x] == 1;
      }
      if (full) return bad('a full column would already have been cleared');
    }
    final rawHand = json['hand'];
    if (rawHand is! List || rawHand.length != handSize) {
      return bad('saved hand must have $handSize slots');
    }
    final hand = <int?>[];
    for (final v in rawHand) {
      if (v == null) {
        hand.add(null);
      } else if (v is int && v >= 0 && v < _pieces.length) {
        hand.add(v);
      } else {
        return bad('a saved hand slot must be empty or a valid shape');
      }
    }
    final rng = json['rngState'];
    if (rng is! int || rng < 0 || rng > 0xFFFFFFFF) {
      return bad('saved rngState must be 0..4294967295');
    }
    final streak = json['streak'];
    final placements = json['placements'];
    if (streak is! int ||
        placements is! int ||
        streak < 0 ||
        streak > placements) {
      return bad(
        'saved streak and placements must be whole numbers, streak '
        'not above placements',
      );
    }
    // A new hand is dealt after every third piece, so a real game has exactly
    // `placements % 3` empty slots (and never three, which would be dealt).
    if (hand.where((p) => p == null).length != placements % handSize) {
      return bad('the empty hand slots do not match the placements');
    }
    _filled.setAll(0, filled);
    for (var s = 0; s < handSize; s++) {
      _hand[s] = hand[s];
    }
    _random = SeededRandom.fromSnapshot(
      RandomSnapshot(
        algorithmVersion: SeededRandom.algorithmVersion,
        state: rng,
      ),
    );
    _streak = streak;
    _placements = placements;
    return const SdkSuccess<void>(null);
  }
}
