import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/input_buffer.dart';

void main() {
  group('InputBuffer', () {
    test('a press is used once, within the window', () {
      final b = InputBuffer(windowMs: 100);
      b.press(1000);
      expect(b.consume(1050), isTrue);
      expect(b.consume(1051), isFalse, reason: 'one press, one use');
    });

    test('the window edge is inclusive', () {
      final b = InputBuffer(windowMs: 100);
      b.press(1000);
      expect(b.consume(1100), isTrue);
      b.press(2000);
      expect(b.consume(2101), isFalse);
    });

    test('an expired press is forgotten for good', () {
      final b = InputBuffer(windowMs: 100);
      b.press(1000);
      expect(b.has(1500), isFalse);
      expect(b.has(1000), isFalse, reason: 'earlier time counts as 1500');
      expect(b.consume(1500), isFalse);
    });

    test('nothing pressed means nothing to use', () {
      final b = InputBuffer(windowMs: 100);
      expect([b.has(0), b.consume(0)], [false, false]);
    });

    test('has does not use the press up', () {
      final b = InputBuffer(windowMs: 100);
      b.press(0);
      expect(b.has(10), isTrue);
      expect(b.has(20), isTrue);
      expect(b.consume(30), isTrue);
      expect(b.has(40), isFalse);
    });

    test('a newer press restarts the window and replaces the old one', () {
      final b = InputBuffer(windowMs: 100);
      b.press(0);
      b.press(90);
      expect(b.consume(180), isTrue, reason: '90 + 100 = 190 >= 180');
      expect(b.consume(181), isFalse, reason: 'two presses are one slot');
    });

    test('presses are not queued', () {
      final b = InputBuffer(windowMs: 1000);
      b.press(0);
      b.press(1);
      b.press(2);
      expect(b.consume(3), isTrue);
      expect(b.consume(4), isFalse);
    });

    test('window 0 only counts within the same millisecond', () {
      final b = InputBuffer(windowMs: 0);
      b.press(500);
      expect(b.consume(500), isTrue);
      b.press(600);
      expect(b.consume(601), isFalse);
    });

    test('clear forgets the press', () {
      final b = InputBuffer(windowMs: 100);
      b.press(0);
      b.clear();
      expect(b.consume(1), isFalse);
    });

    test('time going backwards counts as no time passing, never throws', () {
      final b = InputBuffer(windowMs: 100);
      b.press(1000);
      expect(b.has(500), isTrue, reason: 'treated as 1000');
      b.press(200); // earlier than the last reading: becomes 1000
      expect(b.consume(1100), isTrue, reason: 'pressed at 1000 in effect');
    });

    test('bad numbers: negative window or time are ArgumentErrors', () {
      expect(() => InputBuffer(windowMs: -1), throwsArgumentError);
      final b = InputBuffer(windowMs: 10);
      expect(() => b.press(-1), throwsArgumentError);
      expect(() => b.has(-1), throwsArgumentError);
      expect(() => b.consume(-1), throwsArgumentError);
      expect(b.consume(0), isFalse, reason: 'a failed call changes nothing');
    });

    test('matches a plain reference model (random sequences)', () {
      final rnd = Random(8);
      for (var run = 0; run < 300; run++) {
        final w = rnd.nextInt(6) * 40;
        final b = InputBuffer(windowMs: w);
        int? at;
        var t = 0;
        for (var i = 0; i < 40; i++) {
          t += rnd.nextInt(90);
          switch (rnd.nextInt(3)) {
            case 0:
              b.press(t);
              at = t;
            case 1:
              final ok = at != null && t - at <= w;
              expect(b.consume(t), ok, reason: 'run $run step $i');
              at = null;
            case 2:
              final ok = at != null && t - at <= w;
              expect(b.has(t), ok, reason: 'run $run step $i');
              if (!ok) at = null;
          }
        }
      }
    });
  });

  group('CoyoteTimer', () {
    test('standing: a jump is allowed, and only once until landing', () {
      final c = CoyoteTimer(graceMs: 100);
      expect(c.isGrounded, isTrue);
      expect(c.canJump(0), isTrue);
      expect(c.consumeJump(0), isTrue);
      expect(c.canJump(1), isFalse, reason: 'jump used');
      expect(c.consumeJump(1), isFalse);
    });

    test('walking off a ledge: still allowed within the grace, then not', () {
      final c = CoyoteTimer(graceMs: 100);
      c.leaveGround(1000);
      expect(c.isGrounded, isFalse);
      expect(c.canJump(1000), isTrue);
      expect(c.canJump(1100), isTrue, reason: 'edge inclusive');
      expect(c.canJump(1101), isFalse);
      expect(c.consumeJump(1101), isFalse);
    });

    test('a late jump in the window works once', () {
      final c = CoyoteTimer(graceMs: 100);
      c.leaveGround(0);
      expect(c.consumeJump(60), isTrue);
      expect(c.consumeJump(61), isFalse);
    });

    test('jumping from the ground does not open a coyote window', () {
      final c = CoyoteTimer(graceMs: 100);
      expect(c.consumeJump(500), isTrue);
      c.leaveGround(500); // physics notices the character left the ground
      expect(c.canJump(510), isFalse);
      expect(c.consumeJump(510), isFalse);
    });

    test('landing gives the jump back', () {
      final c = CoyoteTimer(graceMs: 100);
      c.consumeJump(0);
      c.leaveGround(0);
      c.landed();
      expect(c.isGrounded, isTrue);
      expect(c.canJump(5000), isTrue);
      expect(c.consumeJump(5000), isTrue);
    });

    test('leaving the ground again while in the air does not refresh', () {
      final c = CoyoteTimer(graceMs: 100);
      c.leaveGround(0);
      c.leaveGround(90);
      expect(c.canJump(100), isTrue);
      expect(c.canJump(101), isFalse, reason: 'measured from the first time');
    });

    test('a new fall after landing starts a new window', () {
      final c = CoyoteTimer(graceMs: 100);
      c.leaveGround(0);
      c.landed();
      c.leaveGround(1000);
      expect(c.canJump(1100), isTrue);
      expect(c.canJump(1101), isFalse);
    });

    test('starting in the air allows no jump until the first landing', () {
      final c = CoyoteTimer(graceMs: 100, grounded: false);
      expect(c.isGrounded, isFalse);
      expect(c.canJump(0), isFalse);
      expect(c.canJump(50), isFalse);
      c.landed();
      expect(c.canJump(60), isTrue);
    });

    test('grace 0: only in the same millisecond as leaving', () {
      final c = CoyoteTimer(graceMs: 0);
      c.leaveGround(300);
      expect(c.canJump(300), isTrue);
      expect(c.canJump(301), isFalse);
    });

    test('landing without a jump keeps it available; no state leaks', () {
      final c = CoyoteTimer(graceMs: 100);
      c.leaveGround(0);
      c.landed();
      c.landed();
      expect(c.consumeJump(10), isTrue);
    });

    test('time going backwards counts as no time passing', () {
      final c = CoyoteTimer(graceMs: 100);
      c.leaveGround(1000);
      expect(c.canJump(1090), isTrue);
      expect(c.canJump(100), isTrue, reason: 'treated as 1090');
      expect(c.canJump(1101), isFalse);
      expect(c.canJump(1000), isFalse, reason: 'cannot go back to 1000');
    });

    test('bad numbers: negative grace or time are ArgumentErrors', () {
      expect(() => CoyoteTimer(graceMs: -1), throwsArgumentError);
      final c = CoyoteTimer(graceMs: 10);
      expect(() => c.leaveGround(-1), throwsArgumentError);
      expect(() => c.canJump(-1), throwsArgumentError);
      expect(() => c.consumeJump(-1), throwsArgumentError);
      expect(c.canJump(0), isTrue);
    });

    test(
      'works together with an input buffer (buffered press + late ledge)',
      () {
        final buffer = InputBuffer(windowMs: 120);
        final coyote = CoyoteTimer(graceMs: 80);
        coyote.leaveGround(1000);
        buffer.press(1060);
        var jumped = false;
        if (buffer.has(1070) && coyote.canJump(1070)) {
          buffer.consume(1070);
          jumped = coyote.consumeJump(1070);
        }
        expect(jumped, isTrue);
        expect(buffer.has(1071), isFalse);
        expect(coyote.canJump(1071), isFalse);
      },
    );

    test('matches a plain reference model (random sequences)', () {
      final rnd = Random(3);
      for (var run = 0; run < 300; run++) {
        final g = rnd.nextInt(5) * 50;
        final c = CoyoteTimer(graceMs: g);
        var grounded = true, used = false;
        var left = 0, t = 0;
        for (var i = 0; i < 50; i++) {
          t += rnd.nextInt(80);
          switch (rnd.nextInt(4)) {
            case 0:
              c.leaveGround(t);
              if (grounded) {
                grounded = false;
                left = t;
              }
            case 1:
              c.landed();
              grounded = true;
              used = false;
            case 2:
              final ok = !used && (grounded || t - left <= g);
              expect(c.canJump(t), ok, reason: 'run $run step $i');
            case 3:
              final ok = !used && (grounded || t - left <= g);
              expect(c.consumeJump(t), ok, reason: 'run $run step $i');
              if (ok) used = true;
          }
        }
      }
    });
  });
}
