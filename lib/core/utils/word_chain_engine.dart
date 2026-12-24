import 'grid_pathfinding.dart';
import 'sdk_result.dart';

/// What [WordChainEngine.submit] decided about the chain of cells.
enum WordSubmitResult {
  /// A new word from the dictionary: it was added to the found words and the
  /// chain was cleared.
  accepted,

  /// Fewer cells chosen than the minimum, which includes an empty chain.
  tooShort,

  /// The letters are not a word of the dictionary.
  notInDictionary,

  /// The word was found before.
  alreadyFound,
}

/// The rules of a "chain neighbouring cells into words" game (Boggle style) on
/// a rectangular board, with no UI, score, timer or dictionary of its own.
///
/// The caller supplies the board (each cell a short text: one letter, or a
/// cluster such as `QU`) and the set of valid words. [select] builds a chain
/// one touching cell at a time (the 4 or 8 neighbours, never reusing a cell);
/// selecting the last cell again steps back. [submit] looks the joined text up
/// in the dictionary.
///
/// Text is compared exactly as given: no case folding, no accent stripping, no
/// normalising, so give the board and the dictionary in the same form (and
/// accents composed, one code point). The minimum length counts CELLS, not
/// letters. The engine does not search the board for words, does not check that
/// a saved found word can be built on the board (only that it is in the
/// dictionary), and gives no score.
class WordChainEngine {
  WordChainEngine._(
    this._cells,
    this.width,
    this.height,
    this._dictionary,
    this.minLength,
    this.directions,
  );

  /// Smallest and largest board side.
  static const int minSide = 2;
  static const int maxSide = 12;

  /// Most characters (code points) in one cell.
  static const int maxCellLength = 4;

  /// Smallest and largest accepted [minLength].
  static const int minMinLength = 2;
  static const int maxMinLength = 20;

  /// Most words in the dictionary.
  static const int maxDictionary = 200000;

  /// Creates a game on [board] (each side 2..12, every cell 1..4 code points)
  /// with [dictionary] (1..200,000 non-empty words). [minLength] (2..20) is the
  /// fewest cells a word may use and [directions] is 4 (up, down, left, right)
  /// or 8 (with diagonals). The board and dictionary are copied. Anything
  /// else is a `validation` failure.
  static SdkResult<WordChainEngine> create({
    required Grid<String> board,
    required Set<String> dictionary,
    int minLength = 3,
    int directions = 8,
  }) {
    SdkResult<WordChainEngine> bad(String why) => SdkFailure<WordChainEngine>(
      kind: SdkErrorKind.validation,
      message: why,
    );
    if (board.width < minSide ||
        board.width > maxSide ||
        board.height < minSide ||
        board.height > maxSide) {
      return bad('board sides must be $minSide..$maxSide');
    }
    final cells = <String>[];
    for (var y = 0; y < board.height; y++) {
      for (var x = 0; x < board.width; x++) {
        final c = board[GridPoint(x, y)];
        final n = c.runes.length;
        if (n < 1 || n > maxCellLength) {
          return bad('every cell must hold 1..$maxCellLength characters');
        }
        cells.add(c);
      }
    }
    if (minLength < minMinLength || minLength > maxMinLength) {
      return bad('minLength must be $minMinLength..$maxMinLength');
    }
    if (directions != 4 && directions != 8) {
      return bad('directions must be 4 or 8');
    }
    if (dictionary.isEmpty ||
        dictionary.length > maxDictionary ||
        dictionary.any((w) => w.isEmpty)) {
      return bad('dictionary needs 1..$maxDictionary non-empty words');
    }
    return SdkSuccess(
      WordChainEngine._(
        List<String>.unmodifiable(cells),
        board.width,
        board.height,
        Set<String>.of(dictionary),
        minLength,
        directions,
      ),
    );
  }

  /// Board size.
  final int width;
  final int height;

  /// The fewest cells a word may use.
  final int minLength;

  /// 4 or 8: how many neighbours a cell has.
  final int directions;

  final List<String> _cells;
  final Set<String> _dictionary;
  final List<int> _path = [];
  final List<String> _found = [];

  /// The text of the cell at [p]. Throws [RangeError] when off the board.
  String cellAt(GridPoint p) => _cells[_checked(p)];

  /// The cells chosen so far, in order. Read-only.
  List<GridPoint> get path => List.unmodifiable([
    for (final i in _path) GridPoint(i % width, i ~/ width),
  ]);

  /// The text of the chosen cells joined, `''` when none.
  String get word => _path.map((i) => _cells[i]).join();

  /// The words accepted so far, in the order found. Read-only.
  List<String> get foundWords => List.unmodifiable(_found);

  int _checked(GridPoint p) {
    if (p.x < 0 || p.y < 0 || p.x >= width || p.y >= height) {
      throw RangeError('$p is outside a $width x $height board');
    }
    return p.y * width + p.x;
  }

  bool _touching(int a, int b) {
    final dx = (a % width - b % width).abs();
    final dy = (a ~/ width - b ~/ width).abs();
    return directions == 8 ? dx <= 1 && dy <= 1 : dx + dy == 1;
  }

  /// Adds the cell at [p] to the chain, or steps back when [p] is the last
  /// cell. Returns whether the chain changed: `false` for a cell already used
  /// (other than the last), or one that does not touch the last cell. A cell
  /// off the board is a `validation` failure.
  SdkResult<bool> select(GridPoint p) {
    if (p.x < 0 || p.y < 0 || p.x >= width || p.y >= height) {
      return SdkFailure<bool>(
        kind: SdkErrorKind.validation,
        message: '$p is outside a $width x $height board',
      );
    }
    final i = p.y * width + p.x;
    if (_path.isNotEmpty && _path.last == i) {
      _path.removeLast();
      return const SdkSuccess(true);
    }
    if (_path.contains(i)) return const SdkSuccess(false);
    if (_path.isNotEmpty && !_touching(_path.last, i)) {
      return const SdkSuccess(false);
    }
    _path.add(i);
    return const SdkSuccess(true);
  }

  /// Drops the chain, keeping the found words.
  void clear() => _path.clear();

  /// Checks the chain as a word. Only [WordSubmitResult.accepted] changes
  /// anything (the word is added and the chain cleared); a refused chain stays
  /// so the player can change it.
  WordSubmitResult submit() {
    if (_path.length < minLength) return WordSubmitResult.tooShort;
    final w = word;
    if (_found.contains(w)) return WordSubmitResult.alreadyFound;
    if (!_dictionary.contains(w)) return WordSubmitResult.notInDictionary;
    _found.add(w);
    _path.clear();
    return WordSubmitResult.accepted;
  }

  /// The game as plain JSON-ready data: the board (to tell a save of another
  /// board apart), the settings, the chain as cell numbers (`y * width + x`)
  /// and the found words. The dictionary is not saved.
  Map<String, Object?> toJson() => {
    'width': width,
    'height': height,
    'cells': List<String>.of(_cells),
    'minLength': minLength,
    'directions': directions,
    'path': List<int>.of(_path),
    'found': List<String>.of(_found),
  };

  /// Resumes a saved game made on the same board and settings. The chain must
  /// be distinct cells of the board, each touching the one before under this
  /// game's [directions], and every found word must be a different word of the
  /// dictionary. Anything else is a `validation` failure, changing nothing; this
  /// never throws.
  SdkResult<void> restore(Map<String, Object?> json) {
    SdkResult<void> bad(String why) =>
        SdkFailure<void>(kind: SdkErrorKind.validation, message: why);
    if (json['width'] != width ||
        json['height'] != height ||
        json['minLength'] != minLength ||
        json['directions'] != directions) {
      return bad('saved settings do not match this game');
    }
    final cells = json['cells'];
    if (cells is! List ||
        cells.length != _cells.length ||
        !List.generate(
          _cells.length,
          (i) => cells[i] == _cells[i],
        ).every((same) => same)) {
      return bad('saved board does not match this game');
    }
    final rawPath = json['path'];
    if (rawPath is! List) return bad('saved path must be a list');
    final path = <int>[];
    final seen = <int>{};
    for (final v in rawPath) {
      if (v is! int || v < 0 || v >= _cells.length || !seen.add(v)) {
        return bad('saved path must be distinct cells of the board');
      }
      if (path.isNotEmpty && !_touching(path.last, v)) {
        return bad('saved path cells must touch each other');
      }
      path.add(v);
    }
    final rawFound = json['found'];
    if (rawFound is! List) {
      return bad('saved found words must be a list');
    }
    final found = <String>[];
    final foundSet = <String>{};
    for (final w in rawFound) {
      if (w is! String || !_dictionary.contains(w) || !foundSet.add(w)) {
        return bad('saved found words must be different dictionary words');
      }
      found.add(w);
    }
    _path
      ..clear()
      ..addAll(path);
    _found
      ..clear()
      ..addAll(found);
    return const SdkSuccess<void>(null);
  }
}
