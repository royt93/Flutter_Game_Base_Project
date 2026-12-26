# Native translation review

Status: `es`, `pt` (Brazilian Portuguese), `id`, `th` and `ja` remain machine-written and **not native-reviewed**. CSV validation checks structure and placeholders, not meaning, tone, terminology or glyph rendering.

Run commands from the package root. The tool uses the existing Flutter test runner to load `AppTranslations` directly; no parser or new dependency is required.

## Export

```sh
flutter test tool/translation_review.dart --dart-define=ACTION=export --dart-define=LOCALE=es --dart-define=FILE=/tmp/es-review.csv
```

Repeat with `pt`, `id`, `th` and `ja`. Choose a new output path each time: export refuses to overwrite an existing file. The checked-in starting sheets are under `doc/task/evidence/LOW-07-translation-review/`.

## Review

Open CSV as UTF-8, with comma delimiters and quoted fields. Import every column as **text**, not formulas, and preserve embedded newlines. Keep `key`, `en` and `current` unchanged. A native speaker enters an approved replacement into `reviewed`; blank means leave unchanged. Do not delete or rename placeholders such as `@n`, `@count` or `{name}`, or change how many times each occurs.

Ask reviewers to check meaning against `en`, natural casual-game terminology, tone and button length. Test screens with Thai and Japanese on the selected physical device after edits; this package's font does not cover those scripts, so system fallback fonts matter. Record reviewer, date, locale, keys reviewed and device evidence separately. A blank sheet or successful tool run is not review evidence.

## Import

Use a clean, backed-up working tree and do not edit translation source concurrently. Keep an unchanged copy of the returned CSV.

```sh
flutter test tool/translation_review.dart --dart-define=ACTION=import --dart-define=LOCALE=es --dart-define=FILE=/tmp/es-reviewed.csv
dart format lib/core/app_translations.dart
flutter test test/core/app_translations_test.dart
```

Import validates all rows before writing. Unknown or duplicate keys, malformed CSV, stale English/current text, whitespace-only translations and placeholder changes reject the entire import. Blank `reviewed` cells leave source unchanged. An accepted import writes a temporary file then renames it over source, replacing only the selected locale's map. It escapes Dart interpolation, quotes, backslashes and line breaks.

The importer deliberately targets the current flat locale maps with their fixed indentation; if that source structure changes, update the block locator and tests before importing. It does not parse or execute arbitrary Dart source. Imported changes reformat that locale's map; run `dart format` and review the diff before committing. No network or credentials are used.
