import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/sfx_variant_picker.dart';

void main() {
  group('validation', () {
    test('empty, blank and duplicate names throw ArgumentError', () {
      expect(() => SfxVariantPicker([]), throwsArgumentError);
      expect(() => SfxVariantPicker(['a', ' ']), throwsArgumentError);
      expect(() => SfxVariantPicker(['a', 'a']), throwsArgumentError);
    });

    test('files list is a defensive, unmodifiable copy', () {
      final src = ['a', 'b'];
      final picker = SfxVariantPicker(src);
      src.add('c');
      expect(picker.files, ['a', 'b']);
      expect(() => picker.files.add('x'), throwsUnsupportedError);
    });
  });

  group('picking', () {
    test('a single file is always returned', () {
      final picker = SfxVariantPicker(['only.mp3']);
      for (var i = 0; i < 20; i++) {
        expect(picker.next(), 'only.mp3');
      }
    });

    for (final n in [2, 3, 5]) {
      test('never repeats the previous file with $n files', () {
        final files = [for (var i = 0; i < n; i++) 'f$i.mp3'];
        final picker = SfxVariantPicker(files, random: Random(7));
        String? prev;
        for (var i = 0; i < 2000; i++) {
          final f = picker.next();
          expect(f, isNot(prev), reason: 'draw $i');
          prev = f;
        }
      });

      test(
        'every file is reachable with $n files, including as first pick',
        () {
          final files = [for (var i = 0; i < n; i++) 'f$i.mp3'];
          final seen = <String>{};
          final firsts = <String>{};
          for (var seed = 0; seed < 200; seed++) {
            final picker = SfxVariantPicker(files, random: Random(seed));
            firsts.add(picker.next());
            for (var i = 0; i < 20; i++) {
              seen.add(picker.next());
            }
          }
          expect(seen, files.toSet());
          expect(firsts, files.toSet());
        },
      );
    }

    test('same seed reproduces the same sequence', () {
      List<String> run(int seed) {
        final p = SfxVariantPicker(['a', 'b', 'c', 'd'], random: Random(seed));
        return [for (var i = 0; i < 30; i++) p.next()];
      }

      expect(run(42), run(42));
      expect(run(42), isNot(run(43)));
    });

    test('two files strictly alternate', () {
      final p = SfxVariantPicker(['a', 'b'], random: Random(1));
      final first = p.next();
      final other = first == 'a' ? 'b' : 'a';
      expect([p.next(), p.next(), p.next()], [other, first, other]);
    });
  });
}
