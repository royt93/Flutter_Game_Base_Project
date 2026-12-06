import 'dart:math';

/// Picks one of several interchangeable sound files per call, never the same
/// file twice in a row when there are at least two (a footstep that repeats
/// the identical sample sounds mechanical).
///
/// Pass a seeded [Random] (for example `SeededRandom`) to reproduce a
/// sequence. The constructor throws [ArgumentError] for an empty [files]
/// list, a blank name, or a duplicated name.
class SfxVariantPicker {
  SfxVariantPicker(List<String> files, {Random? random})
    : files = List.unmodifiable(files),
      _random = random ?? Random() {
    if (files.isEmpty) {
      throw ArgumentError.value(files, 'files', 'must not be empty');
    }
    final seen = <String>{};
    for (final f in files) {
      if (f.trim().isEmpty) {
        throw ArgumentError.value(f, 'files', 'names must not be blank');
      }
      if (!seen.add(f)) {
        throw ArgumentError.value(f, 'files', 'names must be unique');
      }
    }
  }

  /// The files this picker chooses from, in the order given.
  final List<String> files;
  final Random _random;
  int? _last;

  /// Returns the next file. With one file it always returns that file.
  String next() {
    if (files.length == 1) return files.first;
    final last = _last;
    int i;
    if (last == null) {
      i = _random.nextInt(files.length);
    } else {
      // Draw among the other n-1 files so the previous one is excluded
      // without a retry loop, and each remaining file is equally likely.
      i = _random.nextInt(files.length - 1);
      if (i >= last) i++;
    }
    _last = i;
    return files[i];
  }
}
