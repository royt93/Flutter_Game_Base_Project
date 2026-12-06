import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/swipe_classifier.dart';

const _ms100 = Duration(milliseconds: 100);

SwipeDirection? _c(
  SwipeClassifier c,
  double dx,
  double dy, [
  Duration d = _ms100,
]) => c.classify(dx: dx, dy: dy, duration: d);

void main() {
  group('constructor validation', () {
    test('minDistance must be finite and > 0', () {
      for (final bad in [0.0, -1.0, double.nan, double.infinity]) {
        expect(() => SwipeClassifier(minDistance: bad), throwsArgumentError);
      }
    });
    test('minVelocity must be finite and >= 0', () {
      for (final bad in [-0.1, double.nan, double.infinity]) {
        expect(() => SwipeClassifier(minVelocity: bad), throwsArgumentError);
      }
      expect(() => SwipeClassifier(minVelocity: 0), returnsNormally);
    });
  });

  group('direction', () {
    final c = SwipeClassifier(minDistance: 20);

    test('the four straight directions', () {
      expect(_c(c, 100, 0), SwipeDirection.right);
      expect(_c(c, -100, 0), SwipeDirection.left);
      expect(_c(c, 0, 100), SwipeDirection.down, reason: 'positive dy is down');
      expect(_c(c, 0, -100), SwipeDirection.up);
    });

    test('a diagonal goes to the axis moved further along', () {
      expect(_c(c, 100, 40), SwipeDirection.right);
      expect(_c(c, 40, 100), SwipeDirection.down);
      expect(_c(c, -100, -99), SwipeDirection.left);
      expect(_c(c, -99, -100), SwipeDirection.up);
    });

    test(
      'a perfect diagonal resolves the same way every time (horizontal)',
      () {
        expect(_c(c, 50, 50), SwipeDirection.right);
        expect(_c(c, -50, 50), SwipeDirection.left);
        expect(_c(c, 50, -50), SwipeDirection.right);
        expect(_c(c, -50, -50), SwipeDirection.left);
        for (var i = 0; i < 20; i++) {
          expect(_c(c, 50, 50), SwipeDirection.right);
        }
      },
    );
  });

  group('distance', () {
    final c = SwipeClassifier(minDistance: 30);

    test('shorter than minDistance is not a swipe', () {
      expect(_c(c, 29, 0), isNull);
      expect(_c(c, 0, 0), isNull);
      expect(_c(c, 20, 20), isNull, reason: 'length 28.28 < 30');
    });

    test('exactly minDistance counts', () {
      expect(_c(c, 30, 0), SwipeDirection.right);
      expect(_c(c, 0, -30), SwipeDirection.up);
    });

    test('distance is the straight line, not the longer axis alone', () {
      // Each axis is under 30 but the diagonal is 35.4 >= 30.
      expect(_c(c, 25, 25), SwipeDirection.right);
    });
  });

  group('velocity', () {
    final c = SwipeClassifier(minDistance: 20, minVelocity: 200);

    test('slower than minVelocity is not a swipe', () {
      expect(_c(c, 100, 0, const Duration(seconds: 1)), isNull);
    });

    test('exactly minVelocity counts', () {
      expect(_c(c, 200, 0, const Duration(seconds: 1)), SwipeDirection.right);
    });

    test('faster passes', () {
      expect(
        _c(c, 100, 0, const Duration(milliseconds: 100)),
        SwipeDirection.right,
      );
    });

    test('a zero duration counts as instant, distance still applies', () {
      expect(_c(c, 100, 0, Duration.zero), SwipeDirection.right);
      expect(_c(c, 5, 0, Duration.zero), isNull);
    });

    test('minVelocity 0 turns the speed check off', () {
      final off = SwipeClassifier(minDistance: 20);
      expect(_c(off, 100, 0, const Duration(hours: 1)), SwipeDirection.right);
    });
  });

  group('bad input never throws and is never a swipe', () {
    final c = SwipeClassifier();
    test('NaN and infinity', () {
      for (final bad in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(_c(c, bad, 0), isNull);
        expect(_c(c, 0, bad), isNull);
        expect(_c(c, bad, bad), isNull);
      }
    });
    test('negative duration', () {
      expect(_c(c, 100, 0, const Duration(milliseconds: -5)), isNull);
    });
    test('huge but finite components do not overflow into a wrong answer', () {
      expect(_c(c, 1e308, 1e308), SwipeDirection.right);
      expect(_c(c, -1e308, 1e307), SwipeDirection.left);
    });
  });
}
