import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/combo_tracker.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';

void main() {
  group('construction', () {
    test('bad settings are ArgumentErrors', () {
      expect(() => ComboTracker(windowMs: 0), throwsArgumentError);
      expect(() => ComboTracker(windowMs: -5), throwsArgumentError);
      expect(
        () => ComboTracker(windowMs: 100, maxMultiplier: 0),
        throwsArgumentError,
      );
      expect(
        () => ComboTracker(windowMs: 100, stepEvery: 0),
        throwsArgumentError,
      );
    });

    test('boundary values are accepted and start empty', () {
      final t = ComboTracker(windowMs: 1, maxMultiplier: 1, stepEvery: 1);
      expect([t.count, t.best, t.multiplier, t.lastHitMs], [0, 0, 1, null]);
    });
  });

  group('window', () {
    test('a hit exactly windowMs later continues, one ms later restarts', () {
      final a = ComboTracker(windowMs: 500)..hit(1000);
      expect(a.hit(1500), 2);
      final b = ComboTracker(windowMs: 500)..hit(1000);
      expect(b.hit(1501), 1);
    });

    test('the window is measured from the latest hit, not the first', () {
      final t = ComboTracker(windowMs: 500);
      for (var i = 0; i < 10; i++) {
        t.hit(i * 400);
      }
      expect(t.count, 10);
    });

    test('simultaneous hits count', () {
      final t = ComboTracker(windowMs: 100)
        ..hit(50)
        ..hit(50);
      expect(t.count, 2);
    });

    test('hit returns the new count and records the time', () {
      final t = ComboTracker(windowMs: 100);
      expect(t.hit(10), 1);
      expect(t.hit(60), 2);
      expect(t.lastHitMs, 60);
    });
  });

  group('multiplier', () {
    test('empty is 1, then rises one per hit by default', () {
      final t = ComboTracker(windowMs: 1000);
      expect(t.multiplier, 1);
      final seen = [for (var i = 0; i < 4; i++) (t..hit(i)).multiplier];
      expect(seen, [1, 2, 3, 4]);
    });

    test('is capped at maxMultiplier', () {
      final t = ComboTracker(windowMs: 1000, maxMultiplier: 3);
      for (var i = 0; i < 20; i++) {
        t.hit(i);
      }
      expect(t.multiplier, 3);
      expect(t.count, 20);
    });

    test('stepEvery groups hits', () {
      final t = ComboTracker(windowMs: 1000, stepEvery: 3, maxMultiplier: 9);
      final seen = [for (var i = 0; i < 9; i++) (t..hit(i)).multiplier];
      expect(seen, [1, 1, 1, 2, 2, 2, 3, 3, 3]);
    });

    test('maxMultiplier 1 always gives 1', () {
      final t = ComboTracker(windowMs: 1000, maxMultiplier: 1)
        ..hit(0)
        ..hit(1)
        ..hit(2);
      expect(t.multiplier, 1);
    });
  });

  group('miss, expire and best', () {
    test('miss clears the streak but keeps best', () {
      final t = ComboTracker(windowMs: 1000)
        ..hit(0)
        ..hit(1)
        ..hit(2)
        ..miss();
      expect([t.count, t.multiplier, t.lastHitMs, t.best], [0, 1, null, 3]);
    });

    test('a hit after a miss starts at 1 even inside the window', () {
      final t = ComboTracker(windowMs: 1000)
        ..hit(0)
        ..miss();
      expect(t.hit(5), 1);
    });

    test('expireIfIdle ends only a stale streak', () {
      final t = ComboTracker(windowMs: 100)..hit(1000);
      expect(t.expireIfIdle(1100), isFalse);
      expect(t.count, 1);
      expect(t.expireIfIdle(1101), isTrue);
      expect([t.count, t.lastHitMs, t.best], [0, null, 1]);
      expect(t.expireIfIdle(5000), isFalse);
    });

    test('best only grows', () {
      final t = ComboTracker(windowMs: 100);
      for (var i = 0; i < 5; i++) {
        t.hit(i);
      }
      t.miss();
      t.hit(1000);
      t.hit(1001);
      expect(t.best, 5);
    });

    test('a new streak that beats best raises it', () {
      final t = ComboTracker(windowMs: 100)
        ..hit(0)
        ..hit(1)
        ..miss();
      for (var i = 0; i < 4; i++) {
        t.hit(1000 + i);
      }
      expect(t.best, 4);
    });
  });

  group('time must make sense', () {
    test('negative and backwards times are ArgumentErrors', () {
      final t = ComboTracker(windowMs: 100);
      expect(() => t.hit(-1), throwsArgumentError);
      expect(() => t.expireIfIdle(-1), throwsArgumentError);
      t.hit(500);
      expect(() => t.hit(499), throwsArgumentError);
      expect(() => t.expireIfIdle(499), throwsArgumentError);
      expect(t.count, 1);
      expect(t.hit(500), 2);
    });

    test('after miss an earlier time is fine (no last hit to compare)', () {
      final t = ComboTracker(windowMs: 100)
        ..hit(500)
        ..miss();
      expect(() => t.hit(10), returnsNormally);
    });

    test('hit at time zero works', () {
      expect(ComboTracker(windowMs: 100).hit(0), 1);
    });
  });

  group('save and restore', () {
    ComboTracker make() => ComboTracker(windowMs: 300, stepEvery: 2);

    test('a round trip through JSON resumes identically', () {
      final a = make();
      for (var i = 0; i < 5; i++) {
        a.hit(i * 100);
      }
      final b = make();
      final r = b.restore(
        jsonDecode(jsonEncode(a.toJson())) as Map<String, Object?>,
      );
      expect(r.isSuccess, isTrue);
      expect([b.count, b.best, b.lastHitMs], [a.count, a.best, a.lastHitMs]);
      expect(b.hit(500), a.hit(500));
      expect(b.multiplier, a.multiplier);
    });

    test('an empty streak round trips', () {
      final a = make()
        ..hit(0)
        ..miss();
      final b = make();
      expect(b.restore(a.toJson()).isSuccess, isTrue);
      expect([b.count, b.best, b.lastHitMs], [0, 1, null]);
    });

    test('restore overwrites previous state', () {
      final b = make()
        ..hit(0)
        ..hit(1);
      expect(
        b.restore({'count': 0, 'best': 0, 'lastHitMs': null}).isSuccess,
        isTrue,
      );
      expect([b.count, b.best], [0, 0]);
    });

    test('bad saves fail with validation and change nothing', () {
      final t = make()
        ..hit(0)
        ..hit(10);
      final before = jsonEncode(t.toJson());
      final good = {'count': 2, 'best': 3, 'lastHitMs': 10};
      for (final bad in <Map<String, Object?>>[
        {},
        {...good, 'count': 'x'},
        {...good, 'best': 2.5},
        {...good, 'lastHitMs': 'x'},
        {...good, 'count': -1},
        {...good, 'count': 5},
        {...good, 'lastHitMs': -4},
        {...good, 'lastHitMs': null},
        {'count': 0, 'best': 3, 'lastHitMs': 10},
      ]) {
        final r = t.restore(bad);
        expect(r, isA<SdkFailure<void>>(), reason: '$bad');
        expect((r as SdkFailure<void>).kind, SdkErrorKind.validation);
        expect(jsonEncode(t.toJson()), before, reason: '$bad');
      }
    });

    test('a missing lastHitMs key is treated as null', () {
      final t = make();
      expect(t.restore({'count': 0, 'best': 2}).isSuccess, isTrue);
      expect(t.best, 2);
    });
  });
}
