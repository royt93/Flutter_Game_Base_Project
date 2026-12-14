import 'grid_pathfinding.dart';
import 'sdk_result.dart';
import 'seeded_random.dart';

/// A direction a word can be written in. The first four are the straight
/// ones; the last four are the diagonals. `dx` goes right and `dy` goes down.
enum WordSearchDirection {
  /// Left to right.
  right(1, 0),

  /// Top to bottom.
  down(0, 1),

  /// Right to left.
  left(-1, 0),

  /// Bottom to top.
  up(0, -1),

  /// Down and to the right.
  downRight(1, 1),

  /// Down and to the left.
  downLeft(-1, 1),

  /// Up and to the left.
  upLeft(-1, -1),

  /// Up and to the right.
  upRight(1, -1);

  const WordSearchDirection(this.dx, this.dy);

  /// Columns moved per letter: -1, 0 or 1.
  final int dx;

  /// Rows moved per letter: -1, 0 or 1.
  final int dy;
}

/// A word that [WordSearchGenerator] managed to write into the grid.
class PlacedWord {
  /// Creates a placed word. [WordSearchGenerator] makes these for you.
  const PlacedWord({
    required this.word,
    required this.start,
    required this.direction,
  });

  /// The word exactly as the caller gave it.
  final String word;

  /// The cell of the first letter.
  final GridPoint start;

  /// The direction the letters run in.
  final WordSearchDirection direction;

  /// The cell of every letter, first to last (handy to highlight a found word).
  List<GridPoint> get cells {
    final n = word.runes.length;
    return [
      for (var i = 0; i < n; i++)
        GridPoint(start.x + direction.dx * i, start.y + direction.dy * i),
    ];
  }
}

/// The result of [WordSearchGenerator.generate].
class WordSearchPuzzle {
  const WordSearchPuzzle._(this.grid, this.placed, this.skipped);

  /// The finished board: one letter (one Unicode code point) per cell.
  final Grid<String> grid;

  /// The words that were written into the board, in the order they were given.
  final List<PlacedWord> placed;

  /// The words that did not fit after every attempt, in the order they were
  /// given. The game decides what to do (try another seed, a bigger board).
  final List<String> skipped;
}

/// Builds word-search boards: writes the words into a square grid, then fills
/// every other cell with random letters.
///
/// The text is used exactly as given: no case folding, no accent stripping, no
/// normalising. Every letter is one Unicode code point, so write accented
/// letters in their composed form (`é`, not `e` plus a combining accent) in
/// both the words and the alphabet. Scripts that write without spaces (Thai,
/// Japanese) work the same way, one code point per cell.
///
/// What it does not do: it does not stop the random filler from spelling one
/// of the words a second time by accident (more likely with a short word and a
/// small alphabet), and it does not promise every word fits.
abstract final class WordSearchGenerator {
  /// Smallest board side.
  static const int minSize = 4;

  /// Largest board side.
  static const int maxSize = 30;

  /// Most words in one board.
  static const int maxWords = 100;

  /// Most letters in the alphabet.
  static const int maxAlphabet = 200;

  /// Most attempts per word that [generate] accepts.
  static const int maxAttemptsLimit = 10000;

  /// Makes a [size] x [size] board with [words] hidden in it.
  ///
  /// [alphabet] lists the letters that may appear, each once; every letter of
  /// every word must be in it, and the empty cells are filled from it.
  /// [directions] is 4 (right, down, left, up) or 8 (those plus the
  /// diagonals). A word may cross another where both have the same letter.
  ///
  /// Longer words are placed first, because they are the hardest to fit. For
  /// each word it tries up to [maxAttempts] random spots and directions (only
  /// ones that keep the word on the board) and takes the first that does not
  /// clash; a word with no spot goes to [WordSearchPuzzle.skipped]. The same
  /// arguments always give the same board.
  ///
  /// Each word needs 2 letters up to [size]; the words must be different; 1 to
  /// [maxWords] of them. A bad argument returns `SdkFailure.validation` and
  /// never throws.
  static SdkResult<WordSearchPuzzle> generate({
    required int size,
    required List<String> words,
    required String alphabet,
    required int seed,
    int directions = 8,
    int maxAttempts = 100,
  }) {
    SdkResult<WordSearchPuzzle> bad(String why) => SdkFailure<WordSearchPuzzle>(
      kind: SdkErrorKind.validation,
      message: why,
    );
    if (size < minSize || size > maxSize) {
      return bad('size must be $minSize..$maxSize');
    }
    if (directions != 4 && directions != 8) {
      return bad('directions must be 4 or 8');
    }
    if (maxAttempts < 1 || maxAttempts > maxAttemptsLimit) {
      return bad('maxAttempts must be 1..$maxAttemptsLimit');
    }
    final letters = alphabet.runes.map(String.fromCharCode).toList();
    if (letters.isEmpty || letters.length > maxAlphabet) {
      return bad('alphabet must have 1..$maxAlphabet letters');
    }
    if (letters.toSet().length != letters.length) {
      return bad('alphabet letters must all be different');
    }
    if (words.isEmpty || words.length > maxWords) {
      return bad('words must have 1..$maxWords entries');
    }
    if (words.toSet().length != words.length) {
      return bad('words must all be different');
    }
    final allowed = letters.toSet();
    final split = <List<String>>[];
    for (final w in words) {
      final cps = w.runes.map(String.fromCharCode).toList();
      if (cps.length < 2 || cps.length > size) {
        return bad('every word needs 2..$size letters');
      }
      if (cps.any((c) => !allowed.contains(c))) {
        return bad('a word has a letter that is not in the alphabet');
      }
      split.add(cps);
    }

    final random = SeededRandom(seed);
    final cells = List<String?>.filled(size * size, null);
    final order = List<int>.generate(words.length, (i) => i)
      ..sort((a, b) {
        final byLength = split[b].length.compareTo(split[a].length);
        return byLength != 0 ? byLength : a.compareTo(b);
      });
    final placedAt = List<PlacedWord?>.filled(words.length, null);

    for (final wi in order) {
      final cps = split[wi];
      final n = cps.length;
      for (var attempt = 0; attempt < maxAttempts; attempt++) {
        final dir = WordSearchDirection.values[random.nextInt(directions)];
        final x = _pickStart(random, size, n, dir.dx);
        final y = _pickStart(random, size, n, dir.dy);
        var fits = true;
        for (var k = 0; k < n && fits; k++) {
          final at = cells[(y + dir.dy * k) * size + x + dir.dx * k];
          fits = at == null || at == cps[k];
        }
        if (!fits) continue;
        for (var k = 0; k < n; k++) {
          cells[(y + dir.dy * k) * size + x + dir.dx * k] = cps[k];
        }
        placedAt[wi] = PlacedWord(
          word: words[wi],
          start: GridPoint(x, y),
          direction: dir,
        );
        break;
      }
    }

    for (var i = 0; i < cells.length; i++) {
      cells[i] ??= letters[random.nextInt(letters.length)];
    }
    return SdkSuccess(
      WordSearchPuzzle._(
        Grid<String>.generate(size, size, (p) => cells[p.y * size + p.x]!),
        [for (final p in placedAt) ?p],
        [
          for (var i = 0; i < words.length; i++)
            if (placedAt[i] == null) words[i],
        ],
      ),
    );
  }

  // First column or row so a word of [n] letters moving by [step] stays inside.
  static int _pickStart(SeededRandom random, int size, int n, int step) {
    if (step == 0) return random.nextInt(size);
    final room = size - n + 1;
    final first = step > 0 ? 0 : n - 1;
    return first + random.nextInt(room);
  }
}
