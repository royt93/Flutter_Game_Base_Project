import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/value_smoothing.dart';

void main() {
  test(
    'moving average keeps only the window, resets, and handles window one',
    () {
      final average = MovingAverage(3);
      expect(average.value, 0);
      expect(average.isFull, isFalse);
      expect(average.add(3), 3);
      expect(average.add(6), 4.5);
      expect(average.add(9), 6);
      expect(average.isFull, isTrue);
      expect(average.add(12), 9);
      average.reset();
      expect(average.value, 0);
      expect(average.isFull, isFalse);
      expect(average.add(-5), -5);
      final single = MovingAverage(1);
      single.add(8);
      expect(single.add(-2), -2);
    },
  );

  test('moving average has no accumulated sliding-sum error or overflow', () {
    final average = MovingAverage(4);
    for (var i = 0; i < 10000; i++) {
      average.add(1e100);
    }
    for (final v in [1.0, 2.0, 3.0, 4.0]) {
      average.add(v);
    }
    expect(average.value, 2.5);
    final huge = MovingAverage(2);
    huge.add(double.maxFinite);
    expect(huge.add(double.maxFinite), double.maxFinite);
    expect(huge.add(-double.maxFinite), 0);
  });

  test('a large window agrees with a direct sum of small integers', () {
    final average = MovingAverage(1024);
    final samples = <double>[];
    for (var i = 0; i < 2500; i++) {
      final sample = (i % 97 - 48).toDouble();
      samples.add(sample);
      if (samples.length > 1024) samples.removeAt(0);
      expect(
        average.add(sample),
        closeTo(samples.reduce((a, b) => a + b) / samples.length, 1e-12),
      );
    }
  });

  test('invalid average inputs throw without changing the window', () {
    expect(() => MovingAverage(0), throwsArgumentError);
    expect(() => MovingAverage(-1), throwsArgumentError);
    final average = MovingAverage(2)..add(3);
    for (final bad in [double.nan, double.infinity, double.negativeInfinity]) {
      expect(() => average.add(bad), throwsArgumentError);
      expect(average.value, 3);
      expect(average.isFull, isFalse);
    }
  });

  test(
    'critical damping matches the analytic solution and composes in time',
    () {
      final damp = SmoothDamp(smoothTime: 0.5);
      final result = damp.update(0, 10, 0.25);
      expect(result, closeTo(10 * (1 - 2 / exp(1)), 1e-12));
      expect(damp.velocity, closeTo(40 / exp(1), 1e-12));
      final halves = SmoothDamp(smoothTime: 0.5);
      final mid = halves.update(0, 10, 0.125);
      expect(halves.update(mid, 10, 0.125), closeTo(result, 1e-12));
      expect(halves.velocity, closeTo(damp.velocity, 1e-12));
    },
  );

  test('damping agrees with independent fine-step integration', () {
    const dt = 0.00001;
    var x = -3.0, v = 0.0;
    for (var i = 0; i < 10000; i++) {
      v += (-8 * v - 16 * (x - 7)) * dt;
      x += v * dt;
    }
    final damp = SmoothDamp(smoothTime: 0.5);
    expect(damp.update(-3, 7, 0.1), closeTo(x, 0.001));
    expect(damp.velocity, closeTo(v, 0.001));
  });

  test('damping converges without overshoot in either direction', () {
    for (final target in [-10.0, 10.0]) {
      final damp = SmoothDamp();
      var x = 0.0;
      for (var i = 0; i < 600; i++) {
        final next = damp.update(x, target, 1 / 60);
        expect(next, inInclusiveRange(min(x, target), max(x, target)));
        x = next;
      }
      expect(x, closeTo(target, 1e-10));
    }
  });

  test('changing target cannot carry momentum past the new target', () {
    final damp = SmoothDamp();
    final x = damp.update(0, 100, 0.1);
    expect(damp.update(x, x + 0.001, 0.1), x + 0.001);
    expect(damp.velocity, 0);
    damp.update(0, 100, 0.1);
    expect(damp.update(5, 5, 0.1), 5);
    expect(damp.velocity, 0);
    damp.reset();
    expect(damp.velocity, 0);
  });

  test('zero, tiny and huge elapsed times remain finite', () {
    final damp = SmoothDamp();
    damp.update(0, 10, 0.1);
    final v = damp.velocity;
    expect(damp.update(3, 10, 0), 3);
    expect(damp.velocity, v);
    expect(damp.update(3, 10, 1e-300).isFinite, isTrue);
    expect(damp.update(3, 10, double.maxFinite), 10);
    expect(damp.velocity, 0);
    expect(SmoothDamp(smoothTime: 1e-300).update(0, 10, 1), 10);
    expect(
      SmoothDamp().update(-double.maxFinite, double.maxFinite, 1e300),
      double.maxFinite,
    );
  });

  test('zero time preserves momentum even at the target', () {
    final damp = SmoothDamp()..update(0, 10, 0.1);
    final before = damp.velocity;
    expect(damp.update(5, 5, 0), 5);
    expect(damp.velocity, before);
  });

  test('tiny time at the target clears momentum', () {
    final damp = SmoothDamp(smoothTime: 1e-300)..update(0, 1, 1e-300);
    expect(damp.velocity, greaterThan(0));
    expect(damp.update(1, 1, 1e-300), 1);
    expect(damp.velocity, 0);
  });

  test('reset clears existing momentum', () {
    final damp = SmoothDamp()..update(0, 100, 0.1);
    expect(damp.velocity, greaterThan(0));
    damp.reset();
    expect(damp.velocity, 0);
    expect(damp.update(1, 3, 0.1), SmoothDamp().update(1, 3, 0.1));
  });

  test('unrepresentable steps throw without changing velocity', () {
    final damp = SmoothDamp()..update(0, 10, 0.1);
    final before = damp.velocity;
    expect(
      () => damp.update(-double.maxFinite, double.maxFinite, 0.01),
      throwsArgumentError,
    );
    expect(damp.velocity, before);
    expect(
      () => SmoothDamp(
        smoothTime: double.minPositive,
      ).update(0, 1, double.minPositive),
      throwsArgumentError,
    );
  });

  test('invalid damp inputs throw without changing velocity', () {
    for (final bad in [0.0, -1.0, double.nan, double.infinity]) {
      expect(() => SmoothDamp(smoothTime: bad), throwsArgumentError);
    }
    final damp = SmoothDamp()..update(0, 10, 0.1);
    final v = damp.velocity;
    for (final bad in [double.nan, double.infinity, double.negativeInfinity]) {
      expect(() => damp.update(bad, 1, 0.1), throwsArgumentError);
      expect(() => damp.update(1, bad, 0.1), throwsArgumentError);
      expect(() => damp.update(bad, 1, 0), throwsArgumentError);
      expect(() => damp.update(1, bad, 0), throwsArgumentError);
      expect(() => damp.update(bad, 1, 1e300), throwsArgumentError);
      expect(() => damp.update(1, bad, 1e300), throwsArgumentError);
      expect(() => damp.update(1, 2, bad), throwsArgumentError);
    }
    expect(() => damp.update(1, 2, -1), throwsArgumentError);
    expect(damp.velocity, v);
  });

  group('the non-throwing variants for game loops', () {
    test('tryAdd skips a bad sample and keeps the window intact', () {
      final average = MovingAverage(2)..add(4);
      for (final bad in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(average.tryAdd(bad), 4);
        expect(average.value, 4);
        expect(average.isFull, isFalse);
      }
      expect(average.tryAdd(8), 6);
      expect(average.isFull, isTrue);
      expect(average.value, 6);
      expect(average.tryAdd(double.nan), 6);
      expect(average.tryAdd(0), 4);
    });

    test('tryAdd agrees with add for good samples', () {
      final a = MovingAverage(3), b = MovingAverage(3);
      for (final v in [1.0, -2.5, 7.0, 1e300, -1e300, 0.1]) {
        expect(a.tryAdd(v), b.add(v));
      }
    });

    test('tryUpdate returns the current value untouched on bad input', () {
      final damp = SmoothDamp()..update(0, 10, 0.1);
      final v = damp.velocity;
      for (final bad in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(damp.tryUpdate(2, bad, 0.1), 2);
        expect(damp.tryUpdate(2, 5, bad), 2);
        expect(damp.tryUpdate(2, bad, 0), 2);
      }
      expect(damp.tryUpdate(2, 5, -0.5), 2);
      expect(damp.tryUpdate(double.nan, 5, 0.1).isNaN, isTrue);
      expect(damp.velocity, v);
    });

    test('tryUpdate agrees with update for good input', () {
      final a = SmoothDamp(smoothTime: 0.4), b = SmoothDamp(smoothTime: 0.4);
      var x = 0.0, y = 0.0;
      for (final dt in [0.016, 0.0, 0.5, 1e-9, 3.0, 0.016]) {
        x = a.tryUpdate(x, 10, dt);
        y = b.update(y, 10, dt);
        expect(x, y);
        expect(a.velocity, b.velocity);
      }
    });

    test('tryUpdate skips a step that overflows and leaves velocity alone', () {
      final damp = SmoothDamp()..update(0, 10, 0.1);
      final v = damp.velocity;
      expect(
        damp.tryUpdate(-double.maxFinite, double.maxFinite, 0.01),
        -double.maxFinite,
      );
      expect(damp.velocity, v);
    });
  });
}
