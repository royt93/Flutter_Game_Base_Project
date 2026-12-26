import 'package:flutter_test/flutter_test.dart';

import '../../tool/translation_review.dart' as review;

void main() {
  const source =
      "class Example {\n  final keys = {\n    'en': {\n      'greet': 'Hello @name',\n    },\n    'es': {\n      'greet': 'Hola @name',\n    },\n  };\n}\n";
  final maps = {
    'en': {'greet': 'Hello @name'},
    'es': {'greet': 'Hola @name'},
  };

  test(
    'CSV roundtrip handles quotes, newlines, CRLF, Unicode, commas, empty fields',
    () {
      final rows = [
        ['key', 'en', 'current', 'reviewed'],
        ['a', 'Hi, "one"\r\ntwo', '日本語\nไทย', ''],
        ['b', '', 'a,b', 'last'],
      ];
      expect(review.readCsv(review.writeCsv(rows)), rows);
      expect(review.readCsv('\ufeffa,b\r\n1,2\r\n'), [
        ['a', 'b'],
        ['1', '2'],
      ]);
    },
  );

  test('malformed CSV fails rather than silently losing data', () {
    for (final csv in ['"unterminated', 'a"b,c', '"a"b,c', 'a\rb']) {
      expect(() => review.readCsv(csv), throwsFormatException);
    }
  });

  test('export contains current English and locale strings, review blank', () {
    expect(review.readCsv(review.exportCsv(maps, 'es')), [
      ['key', 'en', 'current', 'reviewed'],
      ['greet', 'Hello @name', 'Hola @name', ''],
    ]);
    expect(() => review.exportCsv(maps, 'xx'), throwsFormatException);
  });

  test('import preserves other source, escapes Dart, keeps placeholders', () {
    final csv = review.writeCsv([
      ['key', 'en', 'current', 'reviewed'],
      ['greet', 'Hello @name', 'Hola @name', "Hola @name, \$5 \\ 'test'\nไทย"],
    ]);
    final edited = review.importCsv(source, maps, 'es', csv);
    expect(edited, contains("'en': {\n      'greet': 'Hello @name',"));
    expect(edited, contains(r"\$5 \\ \'test\'\nไทย"));
    expect(edited, endsWith('  };\n}\n'));
  });

  test('blank reviewed values leave file byte-identical', () {
    expect(
      review.importCsv(source, maps, 'es', review.exportCsv(maps, 'es')),
      source,
    );
  });

  test(
    'rejects invalid header, unknown/duplicate keys, stale source, placeholder drift',
    () {
      const header = ['key', 'en', 'current', 'reviewed'];
      final valid = ['greet', 'Hello @name', 'Hola @name', 'Hola @name!'];
      for (final rows in <List<List<String>>>[
        [
          ['wrong', 'header'],
        ],
        [
          header,
          ['missing', '', '', 'x'],
        ],
        [header, valid, valid],
        [
          header,
          ['greet', 'OLD @name', 'Hola @name', 'Hola @name!'],
        ],
        [
          header,
          ['greet', 'Hello @name', 'OLD @name', 'Hola @name!'],
        ],
        [
          header,
          ['greet', 'Hello @name', 'Hola @name', 'Hola'],
        ],
        [
          header,
          ['greet', 'Hello @name', 'Hola @name', 'Hola @other'],
        ],
        [
          header,
          ['greet', 'Hello @name', 'Hola @name', 'Hola @name @name'],
        ],
        [
          header,
          ['greet', 'Hello @name', 'Hola @name'],
        ],
      ]) {
        expect(
          () => review.importCsv(source, maps, 'es', review.writeCsv(rows)),
          throwsFormatException,
        );
      }
      expect(source, contains("'greet': 'Hola @name'"));
    },
  );

  test('supports brace placeholders and repeated placeholder multisets', () {
    final placeholders = {
      'en': {'greet': '{n} @a @a'},
      'es': {'greet': '{n} @a @a'},
    };
    final csv = review.writeCsv([
      ['key', 'en', 'current', 'reviewed'],
      ['greet', '{n} @a @a', '{n} @a @a', '@a {n} @a!'],
    ]);
    expect(
      review.importCsv(source, placeholders, 'es', csv),
      contains('@a {n} @a!'),
    );
    expect(
      () => review.importCsv(
        source,
        placeholders,
        'es',
        csv.replaceFirst('@a {n} @a!', '@a {m} @a!'),
      ),
      throwsFormatException,
    );
  });
}
