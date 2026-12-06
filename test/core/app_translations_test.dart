import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/app_translations.dart';

/// Placeholders in a template string — `{name}` (the convention
/// `GameAccessibilityAnnouncer`/FEAT-99 uses for its own manual
/// interpolation) and `@name` (GetX's native `.trParams`/`.trArgs`
/// convention, used by the BUG-94 sweep keys). Normalized to a bare name
/// set so a key using either style still gets checked for en/vi parity.
Set<String> _placeholdersOf(String template) => {
  ...RegExp(r'\{([^{}]+)\}').allMatches(template).map((m) => m.group(1)!),
  ...RegExp(r'@(\w+)').allMatches(template).map((m) => m.group(1)!),
};

void main() {
  group('AppTranslations', () {
    test('mọi locale trong supported có đúng một bản dịch, và ngược lại', () {
      final keys = AppTranslations().keys;
      expect(
        AppTranslations.supported.map(AppTranslations.codeOf).toSet(),
        keys.keys.toSet(),
      );
      expect(AppTranslations.supported, hasLength(keys.length));
    });

    test('mọi locale có cùng bộ key với en (key parity)', () {
      final keys = AppTranslations().keys;
      for (final code in keys.keys) {
        expect(
          keys[code]!.keys.toSet(),
          keys['en']!.keys.toSet(),
          reason: code,
        );
      }
    });

    test('không locale nào có giá trị rỗng', () {
      final keys = AppTranslations().keys;
      for (final entry in keys.entries) {
        for (final kv in entry.value.entries) {
          expect(
            kv.value.trim(),
            isNotEmpty,
            reason: '${entry.key}.${kv.key} rỗng',
          );
        }
      }
    });

    test('back_button_label tồn tại ở cả en và vi', () {
      final keys = AppTranslations().keys;
      expect(keys['en'], contains('back_button_label'));
      expect(keys['vi'], contains('back_button_label'));
    });

    test('BUG-94: mọi key có đúng cùng bộ placeholder {name} ở cả en và vi '
        '(không lệch tên/số lượng placeholder giữa 2 bản dịch)', () {
      final keys = AppTranslations().keys;
      for (final code in keys.keys) {
        for (final key in keys['en']!.keys) {
          final enPlaceholders = _placeholdersOf(keys['en']![key]!);
          final placeholders = _placeholdersOf(keys[code]![key]!);
          expect(
            placeholders,
            enPlaceholders,
            reason:
                '$code.$key: placeholder (${placeholders.join(", ")}) '
                'phải khớp placeholder en (${enPlaceholders.join(", ")})',
          );
        }
      }
    });

    test('BUG-94: đủ key cho pause/tutorial/spotlight/level-up/game-demo '
        'sweep ở cả en và vi', () {
      final keys = AppTranslations().keys;
      const requiredKeys = [
        'pause_title',
        'pause_resume',
        'pause_restart',
        'pause_quit',
        'tutorial_got_it',
        'tutorial_skip',
        'tutorial_step_indicator',
        'level_up_banner',
        'level_up_skip',
        'game_demo_round_initial',
        'game_demo_round_error_energy',
        'game_demo_round_active',
        'game_demo_round_victory',
        'game_demo_round_victory_level_up',
        'game_demo_circle_label',
        'game_demo_hud_progress',
        'game_demo_tap_circle_progress',
        'game_demo_start_round',
        'game_demo_score_hud',
        'game_demo_achievement_unlocked',
      ];
      for (final key in requiredKeys) {
        expect(keys['en'], contains(key), reason: 'thiếu key en "$key"');
        for (final code in keys.keys) {
          expect(keys[code], contains(key), reason: 'thiếu key $code "$key"');
        }
      }
    });
  });
}
