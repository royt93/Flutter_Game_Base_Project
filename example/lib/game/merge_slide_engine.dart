import 'dart:math';

import 'package:roy_casual_kit/roy_casual_kit.dart';

/// Where a [MergeSlideEngine] game stands.
enum MergeStatus { playing, won, lost }

class _Snapshot {
  const _Snapshot(this.cells, this.score, this.moves);

  final List<int> cells; // never mutated after creation
  final int score;
  final int moves;
}

/// A small pure-Dart "slide and merge" puzzle on a [Grid]: every move slides
/// all tiles to one edge, equal neighbours merge into one tile of double
/// value (once per move), and a new 2 (or sometimes 4) appears. Reach [target]
/// to win; with no empty cell and no equal neighbours you lose.
///
/// Built on the kit's [Grid], [SwipeDirection] and [UndoStack] so the demo
/// screen only has to draw it. Undo is allowed even after the game ends, and
/// brings back the board, score and move count (not the random tile: the next
/// move spawns a fresh one).
///
/// [toJson] / [restore] save and resume a game. [restore] reads untrusted data,
/// rebuilds the status from the board instead of trusting a saved one, and
/// never throws; the undo history is not saved.
class MergeSlideEngine {
  MergeSlideEngine({required Random random, this.size = 4, this.target = 2048})
    : _random = random {
    if (size < 2 || size > 8) {
      throw ArgumentError.value(size, 'size', 'must be 2..8');
    }
    if (target < 8 || target > (1 << 20) || (target & (target - 1)) != 0) {
      throw ArgumentError.value(
        target,
        'target',
        'must be a power of two from 8 to ${1 << 20}',
      );
    }
    _board = Grid<int>.filled(size, size, 0);
    _spawn();
    _spawn();
    _history.push(_snapshot());
  }

  final int size;

  /// The tile value that wins the game.
  final int target;

  final Random _random;
  late final Grid<int> _board;
  final UndoStack<_Snapshot> _history = UndoStack<_Snapshot>(capacity: 50);

  int _score = 0;
  int _moves = 0;

  int get score => _score;

  /// Moves that changed the board.
  int get moves => _moves;

  /// The tile at column [x], row [y]; 0 is empty.
  int tileAt(int x, int y) => _board[GridPoint(x, y)];

  /// The biggest tile on the board (0 when empty).
  int get maxTile {
    var best = 0;
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final v = tileAt(x, y);
        if (v > best) best = v;
      }
    }
    return best;
  }

  MergeStatus get status {
    if (maxTile >= target) return MergeStatus.won;
    return _hasMove() ? MergeStatus.playing : MergeStatus.lost;
  }

  bool get canUndo => _history.canUndo;

  bool _hasMove() {
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final v = tileAt(x, y);
        if (v == 0) return true;
        if (x + 1 < size && tileAt(x + 1, y) == v) return true;
        if (y + 1 < size && tileAt(x, y + 1) == v) return true;
      }
    }
    return false;
  }

  _Snapshot _snapshot() => _Snapshot(
    List<int>.unmodifiable([
      for (var y = 0; y < size; y++)
        for (var x = 0; x < size; x++) tileAt(x, y),
    ]),
    _score,
    _moves,
  );

  void _load(_Snapshot s) {
    for (var i = 0; i < s.cells.length; i++) {
      _board[GridPoint(i % size, i ~/ size)] = s.cells[i];
    }
    _score = s.score;
    _moves = s.moves;
  }

  void _spawn() {
    final empty = <GridPoint>[
      for (var y = 0; y < size; y++)
        for (var x = 0; x < size; x++)
          if (tileAt(x, y) == 0) GridPoint(x, y),
    ];
    // After a move that changed the board there is always a gap, and a new
    // board is empty, so `empty` is never empty here.
    _board[empty[_random.nextInt(empty.length)]] = _random.nextInt(10) == 0
        ? 4
        : 2;
  }

  /// Slides every tile toward [direction]. Returns `true` when something moved
  /// (a new tile then appears); `false`, changing nothing, when the board would
  /// not change or the game is already over.
  bool slide(SwipeDirection direction) {
    if (status != MergeStatus.playing) return false;
    var gained = 0;
    var changed = false;
    for (var line = 0; line < size; line++) {
      final points = [
        for (var i = 0; i < size; i++)
          switch (direction) {
            SwipeDirection.left => GridPoint(i, line),
            SwipeDirection.right => GridPoint(size - 1 - i, line),
            SwipeDirection.up => GridPoint(line, i),
            SwipeDirection.down => GridPoint(line, size - 1 - i),
          },
      ];
      final tiles = [
        for (final p in points)
          if (_board[p] != 0) _board[p],
      ];
      final merged = <int>[];
      for (var i = 0; i < tiles.length; i++) {
        if (i + 1 < tiles.length && tiles[i] == tiles[i + 1]) {
          merged.add(tiles[i] * 2);
          gained += tiles[i] * 2;
          i++;
        } else {
          merged.add(tiles[i]);
        }
      }
      for (var i = 0; i < size; i++) {
        final v = i < merged.length ? merged[i] : 0;
        if (_board[points[i]] != v) changed = true;
        _board[points[i]] = v;
      }
    }
    if (!changed) return false;
    _score += gained;
    _moves++;
    _spawn();
    _history.push(_snapshot());
    return true;
  }

  /// Takes back the last move. Returns `false` when there is nothing to undo.
  bool undo() {
    final previous = _history.undo();
    if (previous == null) return false;
    _load(previous);
    return true;
  }

  Map<String, Object?> toJson() => {
    'size': size,
    'cells': _snapshot().cells,
    'score': _score,
    'moves': _moves,
  };

  /// Resumes a saved game. Fails with `validation`, changing nothing, for a
  /// different size, a cell that is not 0 or a power of two, a wrong-length or
  /// mistyped list, or a negative score or move count. Never throws.
  SdkResult<void> restore(Map<String, Object?> json) {
    SdkResult<void> bad(String why) =>
        SdkFailure<void>(kind: SdkErrorKind.validation, message: why);
    final cells = json['cells'];
    final score = json['score'];
    final moves = json['moves'];
    if (json['size'] != size) return bad('saved size does not match');
    if (cells is! List || cells.length != size * size) {
      return bad('saved cells must be a list of ${size * size}');
    }
    if (score is! int || score < 0 || moves is! int || moves < 0) {
      return bad('saved score and moves must be whole numbers, not negative');
    }
    final parsed = <int>[];
    for (final c in cells) {
      // The sign check matters: -2^63 passes the power-of-two trick below
      // because c - 1 wraps around.
      if (c is! int ||
          c < 0 ||
          c > (1 << 30) ||
          (c != 0 && (c & (c - 1)) != 0)) {
        return bad('a saved tile is not empty or a power of two');
      }
      if (c == 1) return bad('a saved tile of 1 is not possible');
      parsed.add(c);
    }
    _load(_Snapshot(List<int>.unmodifiable(parsed), score, moves));
    _history
      ..clear()
      ..push(_snapshot());
    return const SdkSuccess<void>(null);
  }
}
