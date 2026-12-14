import 'player_progression_service.dart';
import 'utils/sdk_result.dart';

/// Builds the level table `PlayerProgressionService` needs from a formula, so
/// a game does not have to type 30 numbers by hand or write its own loop and
/// hope the result is valid.
///
/// Every builder returns an [SdkResult]: a bad parameter, or a table that
/// would be too big, is a `validation` failure and never throws or wraps
/// around. Every table that comes back is guaranteed to pass
/// [validateLevelCurve] (it is checked before returning).
///
/// `levels` counts ALL levels including the last (maximum) one. A table of
/// `levels: 5` has four levels that cost XP to leave and a fifth with
/// `xpToNext == 0`. `levels: 1` is a single maximum level. At most
/// [maxLevels] levels are allowed. Costs are whole numbers of XP; the total
/// of all of them must stay within what `PlayerProgressionService` supports
/// (about 2.1 billion).
///
/// Example: `XpCurve.exponential(levels: 5, baseXp: 100, growth: 1.5)` costs
/// 100, 150, 225 and 338 XP (337.5 rounds up) for levels 1 to 4.
abstract final class XpCurve {
  /// The most levels a generated table may have.
  static const int maxLevels = 10000;

  static const int _maxCost = 0x7fffffff;

  /// Level `n` costs `baseXp + (n - 1) * increment` XP. [baseXp] must be at
  /// least 1 and [increment] at least 0 (0 gives a flat table). With
  /// [maxXpPerLevel], no level costs more than that (and it must be at least
  /// [baseXp]).
  static SdkResult<List<LevelDefinition>> linear({
    required int levels,
    required int baseXp,
    int increment = 0,
    int? maxXpPerLevel,
  }) {
    final bad = _checkCommon(levels, baseXp, maxXpPerLevel);
    if (bad != null) return bad;
    if (increment < 0) return _fail('increment must not be negative');
    if (increment > _maxCost) return _fail('increment is too large');
    final costs = <int>[];
    for (var i = 0; i < levels - 1; i++) {
      costs.add(_cap(baseXp + i * increment, maxXpPerLevel));
    }
    return _build(costs);
  }

  /// Level `n` costs `baseXp * growth^(n - 1)` XP, rounded to the nearest whole
  /// number (halves round up). [growth] must be a finite number of at least 1
  /// (1 gives a flat table). With [maxXpPerLevel] the cost stops growing at that
  /// value. A cost above about 2.1 billion is rejected, not wrapped.
  static SdkResult<List<LevelDefinition>> exponential({
    required int levels,
    required int baseXp,
    required double growth,
    int? maxXpPerLevel,
  }) {
    final bad = _checkCommon(levels, baseXp, maxXpPerLevel);
    if (bad != null) return bad;
    if (growth.isNaN || growth.isInfinite || growth < 1) {
      return _fail('growth must be a finite number >= 1');
    }
    final costs = <int>[];
    var raw = baseXp.toDouble();
    for (var i = 0; i < levels - 1; i++) {
      final rounded = raw.roundToDouble();
      if (maxXpPerLevel != null && rounded > maxXpPerLevel) {
        costs.add(maxXpPerLevel); // the cap applies before the size check
      } else if (rounded > _maxCost) {
        return _fail('level ${i + 1} costs too much XP');
      } else {
        costs.add(rounded.toInt());
      }
      raw *= growth;
    }
    return _build(costs);
  }

  /// A table from costs you choose: [xpPerLevel] holds the XP to leave level 1,
  /// then level 2, and so on. A final maximum level is added after them, so
  /// the result has `xpPerLevel.length + 1` levels. The costs must be at least
  /// 1 and must not go down from one level to the next.
  static SdkResult<List<LevelDefinition>> fromSteps(List<int> xpPerLevel) {
    if (xpPerLevel.length + 1 > maxLevels) {
      return _fail('at most $maxLevels levels are allowed');
    }
    return _build(xpPerLevel);
  }

  static SdkFailure<List<LevelDefinition>>? _checkCommon(
    int levels,
    int baseXp,
    int? maxXpPerLevel,
  ) {
    if (levels < 1 || levels > maxLevels) {
      return _fail('levels must be between 1 and $maxLevels');
    }
    if (baseXp < 1 || baseXp > _maxCost) {
      return _fail('baseXp must be between 1 and $_maxCost');
    }
    if (maxXpPerLevel != null &&
        (maxXpPerLevel < baseXp || maxXpPerLevel > _maxCost)) {
      return _fail('maxXpPerLevel must be between baseXp and $_maxCost');
    }
    return null;
  }

  static int _cap(int cost, int? max) => max != null && cost > max ? max : cost;

  static SdkFailure<List<LevelDefinition>> _fail(String why) =>
      SdkFailure<List<LevelDefinition>>(
        kind: SdkErrorKind.validation,
        message: why,
      );

  static SdkResult<List<LevelDefinition>> _build(List<int> costs) {
    final table = <LevelDefinition>[
      for (var i = 0; i < costs.length; i++)
        LevelDefinition(level: i + 1, xpToNext: costs[i]),
      LevelDefinition(level: costs.length + 1, xpToNext: 0),
    ];
    final invalid = validateLevelCurve(table);
    if (invalid != null) {
      return SdkFailure<List<LevelDefinition>>(
        kind: invalid.kind,
        message: invalid.message,
      );
    }
    return SdkSuccess(table);
  }
}
