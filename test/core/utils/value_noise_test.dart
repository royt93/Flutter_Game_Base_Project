import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';
import 'package:roy_casual_kit/core/utils/value_noise.dart';

double _v(SdkResult<double> r) => (r as SdkSuccess<double>).value;

void _bad(SdkResult<double> r) {
  expect(r, isA<SdkFailure<double>>());
  expect((r as SdkFailure<double>).kind, SdkErrorKind.validation);
}

// (kind, seed, x, y, expected). Kinds: 1 noise1(x); 2 noise2(x, y);
// 3 fractal2 defaults; 4 fractal2(octaves: 3, persistence: 0.7, lacunarity: 3).
// The expected values come from a separate Python implementation of the
// documented algorithm and are frozen: a change here is a breaking change.
const _golden = <(int, int, double, double, double)>[
  (1, 0, 0.0, 0.0, 0.5545970865059644),
  (1, 0, 0.5, 0.0, 0.7677978259744123),
  (1, 0, -1.25, 0.0, 0.5986937751877122),
  (1, 0, 3.0, 0.0, 0.7631679235491902),
  (2, 0, 0.0, 0.0, 0.5545970865059644),
  (2, 0, 0.5, 0.5, 0.78223689540755),
  (2, 0, 1.25, -2.75, 0.44835930369299604),
  (2, 0, -3.0, 4.0, 0.5703753605484962),
  (3, 0, 0.3, 0.7, 0.626523483455665),
  (3, 0, 10.5, -4.2, 0.681810669347023),
  (4, 0, 2.5, 1.5, 0.40549257574507275),
  (1, 1, 0.0, 0.0, 0.18887252383865416),
  (1, 1, 0.5, 0.0, 0.5069390931166708),
  (1, 1, -1.25, 0.0, 0.5139194969669916),
  (1, 1, 3.0, 0.0, 0.6126645850017667),
  (2, 1, 0.0, 0.0, 0.18887252383865416),
  (2, 1, 0.5, 0.5, 0.5958748287521303),
  (2, 1, 1.25, -2.75, 0.31166241691630603),
  (2, 1, -3.0, 4.0, 0.40672522992827),
  (3, 1, 0.3, 0.7, 0.5222038265747537),
  (3, 1, 10.5, -4.2, 0.6342720769924421),
  (4, 1, 2.5, 1.5, 0.4941685647630882),
  (1, 12345, 0.0, 0.0, 0.8127227160148323),
  (1, 12345, 0.5, 0.0, 0.4496398012852296),
  (1, 12345, -1.25, 0.0, 0.5381563284463482),
  (1, 12345, 3.0, 0.0, 0.5160804903134704),
  (2, 12345, 0.0, 0.0, 0.8127227160148323),
  (2, 12345, 0.5, 0.5, 0.5504645394976251),
  (2, 12345, 1.25, -2.75, 0.8609237036785089),
  (2, 12345, -3.0, 4.0, 0.9317664357367903),
  (3, 12345, 0.3, 0.7, 0.4276551975255301),
  (3, 12345, 10.5, -4.2, 0.4371194330693532),
  (4, 12345, 2.5, 1.5, 0.49214189882112713),
  (1, -7, 0.0, 0.0, 0.9326332435011864),
  (1, -7, 0.5, 0.0, 0.8605733487056568),
  (1, -7, -1.25, 0.0, 0.7150088286362006),
  (1, -7, 3.0, 0.0, 0.658704960020259),
  (2, -7, 0.0, 0.0, 0.9326332435011864),
  (2, -7, 0.5, 0.5, 0.5990905748330988),
  (2, -7, 1.25, -2.75, 0.7224241836511283),
  (2, -7, -3.0, 4.0, 0.41161140450276434),
  (3, -7, 0.3, 0.7, 0.47354017469037873),
  (3, -7, 10.5, -4.2, 0.5525422583757589),
  (4, -7, 2.5, 1.5, 0.6138664188485946),
];

void main() {
  group('frozen values', () {
    for (final (kind, seed, x, y, want) in _golden) {
      test('kind $kind seed $seed at ($x, $y)', () {
        final n = ValueNoise(seed: seed);
        final got = switch (kind) {
          1 => _v(n.noise1(x)),
          2 => _v(n.noise2(x, y)),
          3 => _v(n.fractal2(x, y)),
          _ => _v(
            n.fractal2(x, y, octaves: 3, persistence: 0.7, lacunarity: 3),
          ),
        };
        expect(got, closeTo(want, 1e-12));
      });
    }
  });

  group('shape of the noise', () {
    test('always in [0, 1), for odd seeds and far points too', () {
      final rnd = Random(5);
      for (final seed in [
        0,
        1,
        -1,
        0x7fffffff,
        -0x80000000,
        1 << 40,
        -(1 << 50),
      ]) {
        final n = ValueNoise(seed: seed);
        for (var i = 0; i < 1500; i++) {
          final x = (rnd.nextDouble() - 0.5) * (i % 7 == 0 ? 3e7 : 200);
          final y = (rnd.nextDouble() - 0.5) * (i % 5 == 0 ? 3e7 : 200);
          final results = <SdkResult<double>>[
            n.noise1(x),
            n.noise2(x, y),
            n.fractal2(x, y),
            n.fractal2(x, y, octaves: 8, persistence: 1, lacunarity: 8),
          ];
          for (final r in results) {
            if (r is SdkFailure) continue; // |x| beyond 2^24 is refused
            final v = _v(r);
            expect(v >= 0 && v < 1, isTrue, reason: 'seed $seed ($x,$y): $v');
          }
        }
      }
    });

    test('same seed and point give the same number; seeds differ', () {
      final a = ValueNoise(seed: 9);
      final b = ValueNoise(seed: 9);
      final c = ValueNoise(seed: 10);
      final rnd = Random(2);
      var differ = 0;
      for (var i = 0; i < 300; i++) {
        final x = rnd.nextDouble() * 50 - 25, y = rnd.nextDouble() * 50 - 25;
        expect(_v(a.noise2(x, y)), _v(b.noise2(x, y)));
        if (_v(a.noise2(x, y)) != _v(c.noise2(x, y))) differ++;
      }
      expect(differ, greaterThan(290));
    });

    test('smooth: nearby points give nearby numbers, also across zero', () {
      final n = ValueNoise(seed: 4);
      final rnd = Random(1);
      for (var i = 0; i < 2000; i++) {
        final x = rnd.nextDouble() * 40 - 20, y = rnd.nextDouble() * 40 - 20;
        const eps = 1e-4;
        expect((_v(n.noise1(x + eps)) - _v(n.noise1(x))).abs(), lessThan(2e-4));
        expect(
          (_v(n.noise2(x + eps, y)) - _v(n.noise2(x, y))).abs(),
          lessThan(2e-4),
        );
        expect(
          (_v(n.noise2(x, y + eps)) - _v(n.noise2(x, y))).abs(),
          lessThan(2e-4),
        );
      }
      expect(
        (_v(n.noise2(-1e-9, -1e-9)) - _v(n.noise2(1e-9, 1e-9))).abs(),
        lessThan(1e-6),
      );
      expect((_v(n.noise1(-1e-9)) - _v(n.noise1(1e-9))).abs(), lessThan(1e-6));
    });

    test('halfway between two grid points is the middle of their values', () {
      final n = ValueNoise(seed: 12345);
      final a = _v(n.noise1(2));
      final b = _v(n.noise1(3));
      final mid = _v(n.noise1(2.5));
      expect(mid, closeTo((a + b) / 2, 1e-12), reason: 'smoothstep(0.5) = 0.5');
    });

    test('the average is about one half (no lean)', () {
      final n = ValueNoise(seed: 77);
      final rnd = Random(3);
      var sum = 0.0;
      const count = 20000;
      for (var i = 0; i < count; i++) {
        sum += _v(n.noise2(rnd.nextDouble() * 500, rnd.nextDouble() * 500));
      }
      expect(sum / count, closeTo(0.5, 0.02));
    });

    test('the origin is not stuck at zero for seed 0', () {
      final n = ValueNoise(seed: 0);
      expect(_v(n.noise2(0, 0)), greaterThan(0));
      expect(_v(n.noise1(0)), greaterThan(0));
    });
  });

  group('fractal2', () {
    test('one octave is plain noise2', () {
      final n = ValueNoise(seed: 3);
      for (final (x, y) in [(0.3, 0.9), (-7.7, 2.2), (100.5, -3.1)]) {
        expect(_v(n.fractal2(x, y, octaves: 1)), _v(n.noise2(x, y)));
      }
    });

    test('more octaves add finer detail (differs from fewer)', () {
      final n = ValueNoise(seed: 3);
      expect(
        _v(n.fractal2(1.3, 2.7, octaves: 2)),
        isNot(_v(n.fractal2(1.3, 2.7, octaves: 1))),
      );
      expect(
        _v(n.fractal2(1.3, 2.7, octaves: 5)),
        isNot(_v(n.fractal2(1.3, 2.7, octaves: 4))),
      );
    });

    test('layers use different random values (not a stretched copy)', () {
      final n = ValueNoise(seed: 3);
      // With persistence 1 and lacunarity 1 every layer samples the same point;
      // if layers shared their random values the result would equal noise2.
      expect(
        _v(n.fractal2(1.3, 2.7, octaves: 2, persistence: 1, lacunarity: 1)),
        isNot(closeTo(_v(n.noise2(1.3, 2.7)), 1e-9)),
      );
    });

    test('bad octave settings are ArgumentErrors, edges are fine', () {
      final n = ValueNoise(seed: 1);
      for (final o in [0, -1, 9]) {
        expect(() => n.fractal2(0, 0, octaves: o), throwsArgumentError);
      }
      for (final p in [0.0, -0.5, 1.01, double.nan, double.infinity]) {
        expect(
          () => n.fractal2(0, 0, persistence: p),
          throwsArgumentError,
          reason: 'persistence $p',
        );
      }
      for (final l in [0.99, 8.01, double.nan, double.infinity, -2.0]) {
        expect(
          () => n.fractal2(0, 0, lacunarity: l),
          throwsArgumentError,
          reason: 'lacunarity $l',
        );
      }
      expect(() => n.fractal2(0, 0, octaves: 8), returnsNormally);
      expect(() => n.fractal2(0, 0, octaves: 1), returnsNormally);
      expect(() => n.fractal2(0, 0, persistence: 1), returnsNormally);
      expect(() => n.fractal2(0, 0, lacunarity: 1), returnsNormally);
      expect(() => n.fractal2(0, 0, lacunarity: 8), returnsNormally);
    });
  });

  group('bad coordinates', () {
    final n = ValueNoise(seed: 1);
    const limit = ValueNoise.maxCoordinate;

    test('not a finite number is a validation failure', () {
      for (final v in [double.nan, double.infinity, double.negativeInfinity]) {
        _bad(n.noise1(v));
        _bad(n.noise2(v, 0));
        _bad(n.noise2(0, v));
        _bad(n.fractal2(v, 0));
        _bad(n.fractal2(0, v));
      }
    });

    test('exactly 2^24 in size is refused, just below is fine', () {
      for (final v in [limit, -limit, limit * 2, 1e300]) {
        _bad(n.noise1(v));
        _bad(n.noise2(v, 0));
        _bad(n.noise2(0, v));
        _bad(n.fractal2(v, 0));
        _bad(n.fractal2(0, v));
      }
      const ok = 16777215.5;
      for (final v in [ok, -ok]) {
        expect(n.noise1(v), isA<SdkSuccess<double>>());
        expect(n.noise2(v, v), isA<SdkSuccess<double>>());
        expect(n.fractal2(v, v), isA<SdkSuccess<double>>());
      }
    });

    test('bad octave settings are reported before bad coordinates', () {
      expect(() => n.fractal2(double.nan, 0, octaves: 0), throwsArgumentError);
    });
  });
}
