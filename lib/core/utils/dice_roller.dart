import 'dart:math';

import 'sdk_result.dart';

/// The result of one roll: each die, the modifier and the total.
class DiceRoll {
  const DiceRoll({required this.rolls, required this.modifier});

  /// The value of each die, in the order rolled.
  final List<int> rolls;

  /// The flat number added to (or subtracted from) the dice.
  final int modifier;

  /// The sum of the dice plus the modifier.
  int get total => rolls.fold(0, (a, b) => a + b) + modifier;

  @override
  String toString() => 'DiceRoll($rolls, $modifier = $total)';
}

/// A dice expression such as `2d6+3`: [count] dice with [sides] sides each,
/// plus a flat [modifier] (which may be negative).
///
/// Parse text with [DiceExpression.parse] (it never throws; a bad or too large
/// expression is a `validation` failure) or build one directly with the
/// constructor (which throws [ArgumentError] for a value out of range).
///
/// Accepted text is `[N]d<M>[+K|-K]`: `d20`, `1d8-1`, `2D6+3`, with spaces
/// allowed anywhere. N is the number of dice (default 1), M the sides. The
/// limits are [maxCount] dice, [maxSides] sides and a modifier of at most
/// [maxModifier] either way, so a string from an untrusted source (a save
/// file, a config) cannot make a roll take long. Text longer than 64
/// characters is rejected, spaces included; a space may not split a number.
///
/// [roll] takes a [Random]: with a `SeededRandom` the same seed always gives the
/// same rolls. Each die is uniform from 1 to [sides]. Not supported: keeping
/// the highest dice, exploding dice, or several terms (`1d6+1d4`).
class DiceExpression {
  DiceExpression({
    required this.count,
    required this.sides,
    this.modifier = 0,
  }) {
    if (count < 1 || count > maxCount) {
      throw ArgumentError.value(count, 'count', 'must be 1..$maxCount');
    }
    if (sides < 2 || sides > maxSides) {
      throw ArgumentError.value(sides, 'sides', 'must be 2..$maxSides');
    }
    if (modifier.abs() > maxModifier) {
      throw ArgumentError.value(
        modifier,
        'modifier',
        'must be within +/-$maxModifier',
      );
    }
  }

  /// The most dice one expression may roll.
  static const int maxCount = 100;

  /// The most sides a die may have.
  static const int maxSides = 1000;

  /// The largest modifier, positive or negative.
  static const int maxModifier = 10000;

  static final RegExp _pattern = RegExp(r'^(\d*)d(\d+)(?:([+-])(\d+))?$');

  /// Reads `2d6+3` style text. Never throws.
  static SdkResult<DiceExpression> parse(String text) {
    SdkResult<DiceExpression> bad(String why) =>
        SdkFailure<DiceExpression>(kind: SdkErrorKind.validation, message: why);
    // Reject absurdly long text before doing any work on it.
    if (text.length > 64) return bad('dice expression is too long');
    // Spaces may separate parts, but never split a number ("2d6 3" is not
    // "2d63"): a space between two digits is an error.
    if (RegExp(r'\d\s+\d').hasMatch(text)) {
      return bad('a space cannot split a number in a dice expression');
    }
    // Drop spaces and lower-case; the pattern then sees one compact form.
    final compact = text.replaceAll(RegExp(r'\s+'), '').toLowerCase();
    final m = _pattern.firstMatch(compact);
    if (m == null) return bad('not a dice expression like 2d6+3');
    final countText = m.group(1)!;
    final count = countText.isEmpty ? 1 : int.tryParse(countText);
    final sides = int.tryParse(m.group(2)!);
    final sign = m.group(3);
    final modText = m.group(4);
    final magnitude = modText == null ? 0 : int.tryParse(modText);
    if (count == null || sides == null || magnitude == null) {
      return bad('a number in the dice expression is too large');
    }
    if (count < 1 || count > maxCount) {
      return bad('number of dice must be 1..$maxCount');
    }
    if (sides < 2 || sides > maxSides) {
      return bad('number of sides must be 2..$maxSides');
    }
    if (magnitude > maxModifier) {
      return bad('modifier must be within +/-$maxModifier');
    }
    return SdkSuccess(
      DiceExpression(
        count: count,
        sides: sides,
        modifier: sign == '-' ? -magnitude : magnitude,
      ),
    );
  }

  /// How many dice are rolled.
  final int count;

  /// How many sides each die has.
  final int sides;

  /// The flat amount added to the total.
  final int modifier;

  /// The lowest possible total.
  int get min => count + modifier;

  /// The highest possible total.
  int get max => count * sides + modifier;

  /// Rolls every die with [random].
  DiceRoll roll(Random random) => DiceRoll(
    rolls: [for (var i = 0; i < count; i++) random.nextInt(sides) + 1],
    modifier: modifier,
  );

  /// The expression in a plain, standard form that [parse] reads back to an
  /// equal expression: `2d6+3`, `1d20`, `3d4-1`. A count of 1 is written out.
  @override
  String toString() {
    final mod = modifier == 0
        ? ''
        : (modifier > 0 ? '+$modifier' : '$modifier');
    return '${count}d$sides$mod';
  }

  @override
  bool operator ==(Object other) =>
      other is DiceExpression &&
      other.count == count &&
      other.sides == sides &&
      other.modifier == modifier;

  @override
  int get hashCode => Object.hash(count, sides, modifier);
}
