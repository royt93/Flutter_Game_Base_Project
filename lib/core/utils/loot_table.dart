import 'dart:math';

import 'sdk_result.dart';
import 'weighted_random_pick.dart';

/// One configured drop. [id] identifies an entry for sampling without repeats;
/// entries may carry equal [item] values under different ids. Each entry has
/// exactly one [group], so group guarantees cannot compete for the same entry.
/// Validation happens in [LootTable.create], not in this data constructor.
class LootEntry<T> {
  const LootEntry({
    required this.id,
    required this.item,
    required this.group,
    required this.weight,
  });

  final String id;
  final T item;
  final String group;
  final double weight;
}

/// The drops of one successful roll, in shuffled order. [entries] is immutable;
/// the table does not copy or mutate the caller's item payloads.
class LootResult<T> {
  LootResult._(List<LootEntry<T>> entries)
    : entries = List.unmodifiable(entries);

  final List<LootEntry<T>> entries;
}

/// A weighted multi-drop table with per-roll group guarantees and optional
/// sampling without replacement. It composes [weightedRandomPick]; it does not
/// implement historical pity (use `PityTable` for guarantees across rolls).
///
/// Each entry belongs to one group. A roll first draws each group's required
/// minimum with weights restricted to that group, then fills remaining slots
/// from all entries with global weights. Finally it shuffles the output so
/// guaranteed drops do not always appear first. This is NOT the distribution
/// obtained by globally drawing and rejecting results until constraints pass.
///
/// Groups are processed in sorted string order, independent of map insertion
/// order. Entry order remains significant for seeded draws. Pass `SeededRandom`
/// for reproducible rolls. Zero-weight entries never drop; all positive weights
/// must sum to a finite number. [create] and [roll] return validation failures
/// for invalid configurations before consuming randomness. Caller-supplied
/// `Random` implementations must obey the standard Random contract.
class LootTable<T> {
  LootTable._(this.entries);

  /// At most this many entries may be configured.
  static const int maxEntries = 1000;

  /// At most this many slots may be requested per roll.
  static const int maxSlots = 100;

  /// A snapshot of the configured entries, including zero-weight entries.
  final List<LootEntry<T>> entries;

  /// Validates a runtime configuration. Ids must be unique and non-blank,
  /// groups non-blank, weights finite and non-negative, with a finite positive
  /// total. Invalid inputs return `SdkFailure.validation`, never throw.
  static SdkResult<LootTable<T>> create<T>(List<LootEntry<T>> entries) {
    if (entries.isEmpty || entries.length > maxEntries) {
      return _bad('entry count must be 1..$maxEntries');
    }
    final ids = <String>{};
    var total = 0.0;
    for (final entry in entries) {
      if (entry.id.trim().isEmpty || !ids.add(entry.id)) {
        return _bad('entry ids must be unique and non-blank');
      }
      if (entry.group.trim().isEmpty) return _bad('group must not be blank');
      if (!entry.weight.isFinite || entry.weight < 0) {
        return _bad('weight must be finite and non-negative');
      }
      total += entry.weight;
    }
    if (!total.isFinite || total <= 0) {
      return _bad('weights must sum to a finite positive total');
    }
    return SdkSuccess(LootTable<T>._(List.unmodifiable(entries)));
  }

  /// Draws [slots] entries, satisfying [minimumByGroup] before filling the
  /// rest. With [unique], each id may appear once; otherwise entries may
  /// repeat, including to satisfy a group's minimum. Unknown groups with a
  /// zero minimum are harmless. Negative minima, impossible positive minima,
  /// an excessive total quota, or too few positive-weight entries for a unique
  /// roll are validation failures. No rejection/retry loop is used.
  SdkResult<LootResult<T>> roll({
    required int slots,
    required Random random,
    bool unique = false,
    Map<String, int> minimumByGroup = const {},
  }) {
    if (slots < 0 || slots > maxSlots) {
      return _bad('slots must be 0..$maxSlots');
    }
    final available = [
      for (final e in entries)
        if (e.weight > 0) e,
    ];
    if (unique && slots > available.length) {
      return _bad('not enough positive-weight entries for a unique roll');
    }
    var reserved = 0;
    for (final quota in minimumByGroup.entries) {
      if (quota.key.trim().isEmpty || quota.value < 0 || quota.value > slots) {
        return _bad('group minima must be non-blank and within 0..slots');
      }
      reserved += quota.value;
      if (reserved > slots) return _bad('group minima exceed slot count');
      if (quota.value == 0) continue;
      final count = available.where((e) => e.group == quota.key).length;
      if (count == 0 || (unique && quota.value > count)) {
        return _bad('group minimum cannot be satisfied: ${quota.key}');
      }
    }
    final selected = <LootEntry<T>>[];
    void draw(List<LootEntry<T>> pool) {
      final entry = weightedRandomPick(pool, [
        for (final e in pool) e.weight,
      ], random: random);
      selected.add(entry);
      if (unique) {
        available.remove(entry);
        if (!identical(pool, available)) pool.remove(entry);
      }
    }

    final groups = minimumByGroup.keys.toList()..sort();
    for (final group in groups) {
      final minimum = minimumByGroup[group]!;
      if (minimum == 0) continue;
      final pool = available.where((e) => e.group == group).toList();
      for (var i = 0; i < minimum; i++) {
        draw(pool);
      }
    }
    while (selected.length < slots) {
      draw(available);
    }
    selected.shuffle(random);
    return SdkSuccess(LootResult<T>._(selected));
  }
}

SdkFailure<T> _bad<T>(String message) =>
    SdkFailure<T>(kind: SdkErrorKind.validation, message: message);
