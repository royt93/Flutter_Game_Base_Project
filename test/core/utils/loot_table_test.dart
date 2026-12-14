import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/loot_table.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';
import 'package:roy_casual_kit/core/utils/seeded_random.dart';
import 'package:roy_casual_kit/core/utils/weighted_random_pick.dart';

LootTable<String> _table([List<LootEntry<String>>? entries]) =>
    (LootTable.create(
              entries ??
                  const [
                    LootEntry(
                      id: 'a',
                      item: 'coin',
                      group: 'common',
                      weight: 9,
                    ),
                    LootEntry(id: 'b', item: 'gem', group: 'rare', weight: 1),
                    LootEntry(id: 'c', item: 'key', group: 'rare', weight: 2),
                  ],
            )
            as SdkSuccess<LootTable<String>>)
        .value;

LootResult<String> _roll(
  LootTable<String> t, {
  int slots = 3,
  bool unique = false,
  Map<String, int> minima = const {},
  int seed = 7,
}) =>
    (t.roll(
              slots: slots,
              random: SeededRandom(seed),
              unique: unique,
              minimumByGroup: minima,
            )
            as SdkSuccess<LootResult<String>>)
        .value;

List<String> _ids(LootResult<String> r) => [for (final e in r.entries) e.id];

void _bad<T>(SdkResult<T> r) {
  expect(r, isA<SdkFailure<T>>());
  expect((r as SdkFailure<T>).kind, SdkErrorKind.validation);
}

List<String> _reference(
  List<LootEntry<String>> entries,
  int slots,
  Map<String, int> minima,
  bool unique,
  Random random,
) {
  final used = <String>{};
  final output = <String>[];
  void pick(String? group) {
    final candidates = entries
        .where(
          (e) =>
              e.weight > 0 &&
              (!unique || !used.contains(e.id)) &&
              (group == null || e.group == group),
        )
        .toList();
    var remaining =
        random.nextDouble() *
        candidates.fold<double>(0, (sum, e) => sum + e.weight);
    var chosen = candidates.last;
    for (final entry in candidates) {
      remaining -= entry.weight;
      if (remaining < 0) {
        chosen = entry;
        break;
      }
    }
    used.add(chosen.id);
    output.add(chosen.id);
  }

  final ordered = minima.keys.toList()..sort();
  for (final group in ordered) {
    for (var i = 0; i < minima[group]!; i++) {
      pick(group);
    }
  }
  for (var i = output.length; i < slots; i++) {
    pick(null);
  }
  output.shuffle(random);
  return output;
}

class _NoRandom implements Random {
  @override
  bool nextBool() => throw StateError('randomness must not be consumed');
  @override
  double nextDouble() => throw StateError('randomness must not be consumed');
  @override
  int nextInt(int max) => throw StateError('randomness must not be consumed');
}

void main() {
  test(
    'blank zero quota and overflowing quota are rejected before randomness',
    () {
      final t = _table();
      _bad(t.roll(slots: 3, minimumByGroup: {' ': 0}, random: _NoRandom()));
      _bad(
        t.roll(
          slots: 3,
          minimumByGroup: {'common': 1, 'rare': 9223372036854775807},
          random: _NoRandom(),
        ),
      );
    },
  );

  test(
    'matches separate weighted subtraction reference for multiple groups',
    () {
      final config = Random(33);
      for (var run = 0; run < 400; run++) {
        final entries = [
          for (var i = 0; i < 12; i++)
            LootEntry(
              id: '$i',
              item: '$i',
              group: 'g${i % 3}',
              weight: 1.0 + config.nextInt(20),
            ),
        ];
        final minima = {for (var g = 2; g >= 0; g--) 'g$g': config.nextInt(3)};
        final unique = run.isEven;
        final slots = 6 + config.nextInt(7);
        final actual = _ids(
          _roll(
            _table(entries),
            slots: slots,
            unique: unique,
            minima: minima,
            seed: run,
          ),
        );
        expect(
          actual,
          _reference(entries, slots, minima, unique, SeededRandom(run)),
          reason: 'run $run',
        );
      }
    },
  );

  test('individual invalid weights fail even with a valid positive total', () {
    for (final weight in [-1.0, double.nan, double.infinity]) {
      _bad(
        LootTable.create([
          const LootEntry(id: 'a', item: 'a', group: 'g', weight: 10),
          LootEntry(id: 'b', item: 'b', group: 'g', weight: weight),
        ]),
      );
    }
  });

  test('table creation validates config without throwing', () {
    for (final entries in <List<LootEntry<String>>>[
      [],
      [const LootEntry(id: '', item: 'x', group: 'g', weight: 1)],
      [const LootEntry(id: ' ', item: 'x', group: 'g', weight: 1)],
      [const LootEntry(id: 'x', item: 'x', group: ' ', weight: 1)],
      [
        for (var i = 0; i < 2; i++)
          const LootEntry(id: 'x', item: 'x', group: 'g', weight: 1),
      ],
      [const LootEntry(id: 'x', item: 'x', group: 'g', weight: 0)],
      for (final w in [-1.0, double.nan, double.infinity])
        [LootEntry(id: 'x', item: 'x', group: 'g', weight: w)],
      [
        for (final id in ['x', 'y'])
          LootEntry(id: id, item: id, group: 'g', weight: 1e308),
      ],
      [
        for (var i = 0; i < 1001; i++)
          LootEntry(id: '$i', item: '$i', group: 'g', weight: 1),
      ],
    ]) {
      _bad(LootTable.create(entries));
    }
  });

  test(
    '1000 entries and zero weights alongside positive ones are accepted',
    () {
      final t = _table([
        for (var i = 0; i < 1000; i++)
          LootEntry(id: '$i', item: '$i', group: 'g', weight: i == 0 ? 1 : 0),
      ]);
      expect(t.entries, hasLength(1000));
      expect(_ids(_roll(t, slots: 100)), everyElement('0'));
      _bad(t.roll(slots: 2, unique: true, random: Random()));
    },
  );

  test('table copies inputs and result lists are immutable', () {
    final input = [const LootEntry(id: 'a', item: 'x', group: 'g', weight: 1)];
    final t = _table(input);
    input.clear();
    expect(_ids(_roll(t, slots: 2)), ['a', 'a']);
    expect(() => t.entries.clear(), throwsUnsupportedError);
    expect(() => _roll(t).entries.clear(), throwsUnsupportedError);
  });

  test('single-slot roll is exactly the existing weighted pick', () {
    final t = _table();
    final a = SeededRandom(9), b = SeededRandom(9);
    for (var i = 0; i < 100; i++) {
      final actual =
          (t.roll(slots: 1, random: a) as SdkSuccess<LootResult<String>>)
              .value
              .entries
              .single
              .id;
      final want = weightedRandomPick(['a', 'b', 'c'], [9, 1, 2], random: b);
      expect(actual, want);
    }
  });

  test('all slots are filled and replacement is the default', () {
    final t = _table(const [
      LootEntry(id: 'a', item: 'x', group: 'g', weight: 1),
    ]);
    expect(_ids(_roll(t, slots: 100)), List.filled(100, 'a'));
    expect(_ids(_roll(t, slots: 0)), isEmpty);
  });

  test('unique means unique id, not item equality', () {
    final t = _table(const [
      LootEntry(id: 'one', item: 'same', group: 'g', weight: 1),
      LootEntry(id: 'two', item: 'same', group: 'g', weight: 1),
    ]);
    expect(_ids(_roll(t, slots: 2, unique: true)).toSet(), {'one', 'two'});
  });

  test(
    'guarantees one group then fills remaining slots with global weights',
    () {
      final t = _table();
      for (var seed = 0; seed < 100; seed++) {
        final r = _roll(t, slots: 6, minima: {'rare': 2}, seed: seed);
        expect(r.entries, hasLength(6));
        expect(
          r.entries.where((e) => e.group == 'rare').length,
          greaterThanOrEqualTo(2),
        );
      }
    },
  );

  test('independent groups can each satisfy their quota without repeats', () {
    final t = _table();
    for (var seed = 0; seed < 100; seed++) {
      final r = _roll(
        t,
        unique: true,
        minima: {'rare': 2, 'common': 1},
        seed: seed,
      );
      expect(_ids(r).toSet(), {'a', 'b', 'c'});
      expect(r.entries.where((e) => e.group == 'rare'), hasLength(2));
    }
  });

  test('group quotas are independent of map insertion order', () {
    final t = _table();
    expect(
      _ids(_roll(t, minima: {'rare': 1, 'common': 1})),
      _ids(_roll(t, minima: {'common': 1, 'rare': 1})),
    );
  });

  test('final shuffle does not pin guaranteed drops at the front', () {
    final t = _table();
    final firsts = <String>{};
    for (var seed = 0; seed < 100; seed++) {
      firsts.add(
        _roll(t, slots: 2, minima: {'rare': 1}, seed: seed).entries.first.group,
      );
    }
    expect(firsts, {'common', 'rare'});
  });

  test('all invalid requests fail before consuming random values', () {
    final t = _table();
    final random = SeededRandom(9);
    final before = random.snapshot();
    for (final (slots, unique, minima) in <(int, bool, Map<String, int>)>[
      (-1, false, {}),
      (101, false, {}),
      (4, true, {}),
      (1, false, {'rare': 2}),
      (3, true, {'rare': 3}),
      (3, false, {'unknown': 1}),
      (0, false, {'rare': 1}),
      (3, false, {'rare': -1}),
      (3, false, {'rare': 3, 'common': 1}),
      (3, false, {'': 1}),
    ]) {
      _bad(
        t.roll(
          slots: slots,
          unique: unique,
          minimumByGroup: minima,
          random: random,
        ),
      );
      expect(random.snapshot().state, before.state);
    }
  });

  test('a zero-weight group cannot meet a positive quota', () {
    final t = _table(const [
      LootEntry(id: 'a', item: 'a', group: 'on', weight: 1),
      LootEntry(id: 'b', item: 'b', group: 'off', weight: 0),
    ]);
    _bad(t.roll(slots: 1, minimumByGroup: {'off': 1}, random: Random()));
    expect(_roll(t, slots: 1, minima: {'off': 0}).entries.single.id, 'a');
  });

  test('same inputs produce same outputs over multiple rolls', () {
    final t = _table();
    final a = SeededRandom(-7), b = SeededRandom(-7);
    for (var i = 0; i < 50; i++) {
      final x =
          (t.roll(slots: 3, minimumByGroup: {'rare': 1}, random: a)
                  as SdkSuccess<LootResult<String>>)
              .value;
      final y =
          (t.roll(slots: 3, minimumByGroup: {'rare': 1}, random: b)
                  as SdkSuccess<LootResult<String>>)
              .value;
      expect(_ids(x), _ids(y));
    }
  });

  test(
    'random valid single-group requests obey length, quota and uniqueness',
    () {
      final random = Random(4);
      for (var i = 0; i < 200; i++) {
        final n = 1 + random.nextInt(12);
        final t = _table([
          for (var j = 0; j < n; j++)
            LootEntry(
              id: '$j',
              item: '$j',
              group: 'g',
              weight: 1 + j.toDouble(),
            ),
        ]);
        final slots = random.nextInt(n + 1);
        final r = _roll(
          t,
          slots: slots,
          unique: true,
          minima: {'g': slots},
          seed: i,
        );
        expect(r.entries.length, slots);
        expect(_ids(r).toSet().length, slots);
      }
    },
  );
}
