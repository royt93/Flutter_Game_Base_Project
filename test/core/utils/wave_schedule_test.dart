import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';
import 'package:roy_casual_kit/core/utils/wave_schedule.dart';

SpawnEntry _e(
  String kind, {
  int count = 3,
  int interval = 1000,
  int offset = 0,
  int jitter = 0,
}) => SpawnEntry(
  kind: kind,
  count: count,
  intervalMs: interval,
  startOffsetMs: offset,
  jitterMs: jitter,
);

WaveSchedule _sched({int seed = 1, int jitter = 0}) => WaveSchedule(
  seed: seed,
  waves: [
    Wave([_e('grunt', count: 3, interval: 1000, jitter: jitter)]),
    Wave([
      _e('grunt', count: 2, interval: 500, jitter: jitter),
      _e('brute', count: 2, interval: 1500, offset: 200, jitter: jitter),
    ]),
    Wave([_e('boss', count: 2, interval: 500, offset: 100, jitter: jitter)]),
  ],
);

List<Spawn> _runAll(WaveSchedule s, int step) {
  final out = <Spawn>[];
  var guard = 0;
  while (!s.isFinished && guard++ < 100000) {
    out.addAll(s.advance(step));
  }
  return out;
}

void main() {
  group('SpawnEntry validation', () {
    test('rejects bad values', () {
      expect(() => _e(' '), throwsArgumentError);
      expect(() => _e('a', count: 0), throwsArgumentError);
      expect(() => _e('a', count: -1), throwsArgumentError);
      expect(() => _e('a', interval: 0), throwsArgumentError);
      expect(() => _e('a', interval: -5), throwsArgumentError);
      expect(() => _e('a', offset: -1), throwsArgumentError);
      expect(() => _e('a', jitter: -1), throwsArgumentError);
    });

    test('accepts the boundary values', () {
      expect(
        () => _e('a', count: 1, interval: 1, offset: 0, jitter: 0),
        returnsNormally,
      );
    });

    test('lastSpawnMs is offset plus (count-1) intervals', () {
      expect(_e('a', count: 4, interval: 250, offset: 100).lastSpawnMs, 850);
      expect(_e('a', count: 1, interval: 250, offset: 100).lastSpawnMs, 100);
    });
  });

  group('SpawnEntry.fromJson never throws', () {
    test('a valid map', () {
      final r = SpawnEntry.fromJson({
        'kind': 'grunt',
        'count': 2,
        'intervalMs': 300,
        'startOffsetMs': 50,
        'jitterMs': 10,
      });
      final e = (r as SdkSuccess<SpawnEntry>).value;
      expect(
        [e.kind, e.count, e.intervalMs, e.startOffsetMs, e.jitterMs],
        ['grunt', 2, 300, 50, 10],
      );
    });

    test('optional fields default to zero', () {
      final r = SpawnEntry.fromJson({'kind': 'a', 'count': 1, 'intervalMs': 1});
      final e = (r as SdkSuccess<SpawnEntry>).value;
      expect([e.startOffsetMs, e.jitterMs], [0, 0]);
    });

    test('bad shapes and ranges become validation failures', () {
      for (final bad in <Object?>[
        null,
        'text',
        42,
        <String, Object?>{},
        {'kind': 3, 'count': 1, 'intervalMs': 1},
        {'kind': 'a', 'count': '1', 'intervalMs': 1},
        {'kind': 'a', 'count': 1.5, 'intervalMs': 1},
        {'kind': 'a', 'count': 1, 'intervalMs': 1, 'startOffsetMs': 'x'},
        {'kind': 'a', 'count': 0, 'intervalMs': 1},
        {'kind': 'a', 'count': 1, 'intervalMs': 0},
        {'kind': ' ', 'count': 1, 'intervalMs': 1},
        {'kind': 'a', 'count': 1, 'intervalMs': 1, 'jitterMs': -3},
      ]) {
        final r = SpawnEntry.fromJson(bad);
        expect(r, isA<SdkFailure<SpawnEntry>>(), reason: '$bad');
        expect((r as SdkFailure<SpawnEntry>).kind, SdkErrorKind.validation);
      }
    });
  });

  group('Wave and WaveSchedule validation', () {
    test('a wave needs entries and the schedule needs waves', () {
      expect(() => Wave([]), throwsArgumentError);
      expect(
        () => WaveSchedule(waves: [], seed: 1),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'waves')),
      );
    });

    test('wave duration includes the last spawn and jitter', () {
      expect(
        Wave([_e('a', count: 3, interval: 100, offset: 50)]).durationMs,
        250,
      );
      expect(
        Wave([
          _e('a', count: 3, interval: 100, offset: 50, jitter: 40),
        ]).durationMs,
        290,
      );
      expect(
        Wave([_e('a', count: 1), _e('b', count: 5, interval: 100)]).durationMs,
        400,
      );
    });

    test('entries are copied', () {
      final list = [_e('a')];
      final w = Wave(list);
      list.add(_e('b'));
      expect(w.entries, hasLength(1));
      expect(() => w.entries.add(_e('c')), throwsUnsupportedError);
    });

    test('a negative advance throws, zero does nothing', () {
      final s = _sched();
      expect(() => s.advance(-1), throwsArgumentError);
      expect(s.advance(0).map((e) => e.kind), ['grunt']);
      expect(s.advance(0), isEmpty);
    });
  });

  group('timing', () {
    test('spawns appear exactly at their time', () {
      final s = WaveSchedule(
        seed: 1,
        waves: [
          Wave([_e('a', count: 3, interval: 1000, offset: 500)]),
        ],
      );
      expect(s.advance(499), isEmpty);
      expect(s.advance(1), [const Spawn(kind: 'a', waveIndex: 0, atMs: 500)]);
      expect(s.advance(999), isEmpty);
      expect(s.advance(1), [const Spawn(kind: 'a', waveIndex: 0, atMs: 1500)]);
      expect(s.isFinished, isFalse);
      expect(s.advance(1000), [
        const Spawn(kind: 'a', waveIndex: 0, atMs: 2500),
      ]);
      expect(s.isFinished, isTrue);
    });

    test('a spawn at time zero is due on the first advance, even by 0', () {
      final s = WaveSchedule(
        seed: 1,
        waves: [
          Wave([_e('a', count: 1)]),
        ],
      );
      expect(s.advance(0), hasLength(1));
    });

    test('two kinds interleave in time order, ties by entry order', () {
      final s = WaveSchedule(
        seed: 1,
        waves: [
          Wave([
            _e('a', count: 2, interval: 100),
            _e('b', count: 2, interval: 100),
          ]),
        ],
      );
      expect(s.advance(1000).map((e) => '${e.kind}${e.atMs}'), [
        'a0',
        'b0',
        'a100',
        'b100',
      ]);
    });

    test('waves follow each other, leftover time carries over', () {
      final s = _sched();
      final spawns = s.advance(100000);
      expect(s.isFinished, isTrue);
      expect(spawns.map((e) => e.waveIndex).toList(), [
        0,
        0,
        0,
        1,
        1,
        1,
        1,
        2,
        2,
      ]);
      expect(
        spawns.where((e) => e.waveIndex == 1).map((e) => '${e.kind}${e.atMs}'),
        ['grunt0', 'grunt500', 'brute200', 'brute1700'].toList()..sort((a, b) {
          int t(String x) => int.parse(x.replaceAll(RegExp('[a-z]'), ''));
          return t(a).compareTo(t(b));
        }),
      );
    });

    test('wave n+1 starts when wave n last spawn is due, not earlier', () {
      final s = WaveSchedule(
        seed: 1,
        waves: [
          Wave([_e('a', count: 2, interval: 1000)]),
          Wave([_e('b', count: 1, interval: 1000)]),
        ],
      );
      expect(s.advance(999), [const Spawn(kind: 'a', waveIndex: 0, atMs: 0)]);
      expect(s.currentWave, 0);
      expect(s.advance(1), [
        const Spawn(kind: 'a', waveIndex: 0, atMs: 1000),
        const Spawn(kind: 'b', waveIndex: 1, atMs: 0),
      ]);
      expect(s.currentWave, 1);
      expect(s.isFinished, isTrue);
    });

    test(
      'after finishing, advance returns nothing and the wave stays last',
      () {
        final s = _sched()..advance(100000);
        expect(s.advance(5000), isEmpty);
        expect(s.currentWave, 2);
        expect(s.isFinished, isTrue);
        expect(s.waveElapsedMs, 600);
      },
    );

    test('waveElapsedMs tracks time inside the wave', () {
      final s = _sched();
      s.advance(700);
      expect(s.waveElapsedMs, 700);
      s.advance(1300);
      expect(s.currentWave, 1);
      expect(s.waveElapsedMs, 0);
    });
  });

  group('no spawn is missed or duplicated', () {
    test('every step size gives the same spawns as one big step', () {
      final reference = _sched(seed: 7, jitter: 120).advance(1 << 30);
      for (final step in [1, 7, 50, 333, 1000, 5000]) {
        expect(
          _runAll(_sched(seed: 7, jitter: 120), step),
          reference,
          reason: 'step $step',
        );
      }
    });

    test('total spawns equal the sum of counts', () {
      expect(_sched(jitter: 99).advance(1 << 30), hasLength(3 + 2 + 2 + 2));
    });

    test('spawns come out in non-decreasing time within each wave', () {
      final out = _sched(seed: 3, jitter: 300).advance(1 << 30);
      for (var w = 0; w < 3; w++) {
        final times = out
            .where((s) => s.waveIndex == w)
            .map((s) => s.atMs)
            .toList();
        expect(times, [...times]..sort());
      }
    });

    test('jitter stays within 0..jitterMs of the base time', () {
      final out = WaveSchedule(
        seed: 5,
        waves: [
          Wave([_e('a', count: 50, interval: 1000, jitter: 90)]),
        ],
      ).advance(1 << 30);
      for (var i = 0; i < out.length; i++) {
        final delta = out[i].atMs - i * 1000;
        expect(delta, inInclusiveRange(0, 90), reason: 'spawn $i');
      }
      expect(
        out.map((s) => s.atMs - out.indexOf(s) * 1000).toSet().length,
        greaterThan(1),
      );
    });
  });

  test('many ties (>32) keep entry order', () {
    final entries = [for (var i = 0; i < 40; i++) _e('k$i', count: 1)];
    final s = WaveSchedule(seed: 1, waves: [Wave(entries)]);
    expect(s.advance(10).map((e) => e.kind).toList(), [
      for (var i = 0; i < 40; i++) 'k$i',
    ]);
  });

  test('jitter is inclusive of jitterMs (0..jitterMs)', () {
    final seen = <int>{};
    for (var seed = 0; seed < 40; seed++) {
      final s = WaveSchedule(
        seed: seed,
        waves: [
          Wave([_e('a', count: 1, jitter: 1)]),
        ],
      );
      seen.add(s.advance(10).single.atMs);
    }
    expect(seen, {0, 1});
  });

  test('zero-jitter entries do not consume RNG for later waves', () {
    WaveSchedule build(int zeroCount) => WaveSchedule(
      seed: 9,
      waves: [
        Wave([_e('z', count: zeroCount, interval: 100, jitter: 0)]),
        Wave([_e('j', count: 5, interval: 500, jitter: 200)]),
      ],
    );
    final a = build(1)..advance(100);
    final b = build(10)..advance(1000);
    expect(
      a.advance(10000).where((s) => s.waveIndex == 1).toList(),
      b.advance(10000).where((s) => s.waveIndex == 1).toList(),
    );
  });

  group('seeding', () {
    test('the same seed gives the same spawns', () {
      expect(
        _sched(seed: 11, jitter: 200).advance(1 << 30),
        _sched(seed: 11, jitter: 200).advance(1 << 30),
      );
    });

    test('different seeds differ when there is jitter', () {
      expect(
        _sched(seed: 11, jitter: 200).advance(1 << 30),
        isNot(_sched(seed: 12, jitter: 200).advance(1 << 30)),
      );
    });

    test('without jitter the seed does not matter', () {
      expect(
        _sched(seed: 1).advance(1 << 30),
        _sched(seed: 99).advance(1 << 30),
      );
    });
  });

  group('nextWave', () {
    test('skips the rest of the current wave', () {
      final s = _sched();
      expect(s.advance(1000).map((e) => e.kind), ['grunt', 'grunt']);
      expect(s.nextWave(), isTrue);
      expect(s.currentWave, 1);
      expect(s.waveElapsedMs, 0);
      final rest = s.advance(1 << 30);
      expect(rest.where((e) => e.waveIndex == 0), isEmpty);
      expect(rest.where((e) => e.waveIndex == 1), hasLength(4));
    });

    test('returns false on the last wave and when finished', () {
      final s = _sched();
      s.nextWave();
      s.nextWave();
      expect(s.currentWave, 2);
      expect(s.nextWave(), isFalse);
      expect(s.currentWave, 2);
      s.advance(1 << 30);
      expect(s.nextWave(), isFalse);
    });

    test('the early skip is reproducible with the same seed', () {
      List<Spawn> run() {
        final s = _sched(seed: 4, jitter: 100);
        final out = [...s.advance(1500)];
        s.nextWave();
        out.addAll(s.advance(1 << 30));
        return out;
      }

      expect(run(), run());
    });
  });

  group('save and resume', () {
    test('resuming mid-wave gives the same remaining spawns', () {
      final a = _sched(seed: 8, jitter: 150);
      final before = a.advance(1700);
      final saved = jsonDecode(jsonEncode(a.toJson())) as Map<String, Object?>;
      final expected = a.advance(1 << 30);

      final b = _sched(seed: 8, jitter: 150);
      expect(b.restoreFrom(saved).isSuccess, isTrue);
      expect(b.advance(1 << 30), expected);
      expect(before, isNotEmpty);
    });

    test('resume works at every point of the timeline', () {
      final reference = _sched(seed: 2, jitter: 90);
      final all = reference.advance(1 << 30);
      for (var t = 0; t <= 9000; t += 250) {
        final a = _sched(seed: 2, jitter: 90);
        final head = a.advance(t);
        final b = _sched(seed: 2, jitter: 90);
        expect(
          b
              .restoreFrom(
                jsonDecode(jsonEncode(a.toJson())) as Map<String, Object?>,
              )
              .isSuccess,
          isTrue,
        );
        expect([...head, ...b.advance(1 << 30)], all, reason: 't=$t');
      }
    });

    test('a finished schedule resumes finished', () {
      final a = _sched()..advance(1 << 30);
      final b = _sched();
      expect(b.restoreFrom(a.toJson()).isSuccess, isTrue);
      expect(b.isFinished, isTrue);
      expect(b.advance(1000), isEmpty);
    });

    test('resume keeps nextWave behavior', () {
      final a = _sched(seed: 6, jitter: 50)..advance(500);
      final b = _sched(seed: 6, jitter: 50);
      b.restoreFrom(a.toJson());
      expect(b.currentWave, a.currentWave);
      expect(b.nextWave(), a.nextWave());
      expect(b.advance(1 << 30), a.advance(1 << 30));
    });

    test('toJson survives a JSON round trip', () {
      final a = _sched(seed: 6, jitter: 50)..advance(1200);
      final text = jsonEncode(a.toJson());
      expect(() => jsonDecode(text), returnsNormally);
    });

    test(
      'resuming mid-wave advances remaining time accurately and preserves RNG',
      () {
        final a = _sched(seed: 8, jitter: 150)..advance(2500);
        final b = _sched(seed: 8, jitter: 150);
        expect(
          b
              .restoreFrom(
                jsonDecode(jsonEncode(a.toJson())) as Map<String, Object?>,
              )
              .isSuccess,
          isTrue,
        );
        expect(b.waveElapsedMs, a.waveElapsedMs);
        expect(b.advance(500), a.advance(500));
        expect(b.advance(1 << 30), a.advance(1 << 30));
      },
    );

    SdkFailure<void> fail(WaveSchedule s, Map<String, Object?> j) {
      final r = s.restoreFrom(j);
      expect(r, isA<SdkFailure<void>>(), reason: '$j');
      expect((r as SdkFailure<void>).kind, SdkErrorKind.validation);
      return r;
    }

    test(
      'bad saves fail without throwing and leave the schedule unchanged',
      () {
        final good = (_sched(seed: 1)..advance(1500)).toJson();
        Map<String, Object?> with_(String k, Object? v) => {...good, k: v};
        final s = _sched(seed: 1)..advance(2500);
        expect(s.currentWave, 1);
        final untouched = jsonEncode(s.toJson());
        for (final bad in <Map<String, Object?>>[
          {},
          with_('seed', 'x'),
          with_('seed', 2),
          with_('wave', 99),
          with_('wave', -1),
          with_('wave', 'a'),
          with_('elapsedMs', -5),
          with_('elapsedMs', 1.5),
          with_('finished', 'no'),
          with_('random', 5),
          with_('random', {'algorithmVersion': 99, 'state': 1}),
          with_('random', {'algorithmVersion': 1}),
          with_('pending', 'x'),
          with_('pending', [5]),
          with_('pending', [
            {'at': -1, 'order': 0, 'kind': 'grunt'},
          ]),
          with_('pending', [
            {'at': 5, 'order': 0, 'kind': 'ghost'},
          ]),
          with_('pending', [
            {'at': 900, 'order': 1, 'kind': 'grunt'},
            {'at': 100, 'order': 0, 'kind': 'grunt'},
          ]),
          {...good, 'wave': 0, 'finished': true, 'pending': const []},
          {
            ...good,
            'wave': 2,
            'finished': true,
            'pending': [
              {'at': 100, 'order': 0, 'kind': 'boss'},
            ],
          },
        ]) {
          fail(s, bad);
          expect(jsonEncode(s.toJson()), untouched, reason: '$bad');
        }
      },
    );

    test(
      'a save for a different wave list is rejected when kinds do not match',
      () {
        final a = _sched(seed: 1)..advance(100);
        final other = WaveSchedule(
          seed: 1,
          waves: [
            Wave([_e('slime', count: 3)]),
          ],
        );
        fail(other, a.toJson());
      },
    );
  });
}
