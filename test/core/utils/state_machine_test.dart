import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';
import 'package:roy_casual_kit/core/utils/state_machine.dart';

enum _S { idle, chase, attack, dead }

enum _E { seen, lost, close, hit, die }

typedef _T = StateTransition<_S, _E>;

StateMachine<_S, _E> _machine({
  List<_T>? transitions,
  _S initial = _S.idle,
  Map<_S, void Function(_S, _E)> onEnter = const {},
  Map<_S, void Function(_S, _E)> onExit = const {},
  List<_S> states = _S.values,
}) => StateMachine<_S, _E>(
  states: states,
  initial: initial,
  transitions:
      transitions ??
      const [
        _T(from: _S.idle, event: _E.seen, to: _S.chase),
        _T(from: _S.chase, event: _E.lost, to: _S.idle),
        _T(from: _S.chase, event: _E.close, to: _S.attack),
        _T(from: _S.attack, event: _E.lost, to: _S.chase),
        _T(from: _S.attack, event: _E.die, to: _S.dead),
      ],
  onEnter: onEnter,
  onExit: onExit,
);

void main() {
  group('construction is validated', () {
    const two = [_T(from: _S.idle, event: _E.seen, to: _S.chase)];

    Matcher argError(String part) => throwsA(
      isA<ArgumentError>().having(
        (e) => e.toString(),
        'message',
        contains(part),
      ),
    );

    test('empty and repeated states', () {
      expect(
        () => _machine(states: const [], transitions: const []),
        argError('must not be empty'),
      );
      expect(
        () => _machine(
          states: const [_S.idle, _S.idle, _S.chase],
          transitions: two,
        ),
        argError('must not repeat'),
      );
    });

    test('initial state must be listed', () {
      expect(
        () => _machine(
          states: const [_S.idle, _S.chase],
          initial: _S.dead,
          transitions: two,
        ),
        argError('is not in states'),
      );
    });

    test('transition endpoints must be listed', () {
      expect(
        () => _machine(
          states: const [_S.idle, _S.chase],
          transitions: const [_T(from: _S.idle, event: _E.seen, to: _S.dead)],
        ),
        throwsArgumentError,
      );
      expect(
        () => _machine(
          states: const [_S.idle, _S.chase],
          transitions: const [_T(from: _S.dead, event: _E.seen, to: _S.idle)],
        ),
        throwsArgumentError,
      );
    });

    test('hooks for unknown states are rejected', () {
      expect(
        () => _machine(
          states: const [_S.idle, _S.chase],
          transitions: const [_T(from: _S.idle, event: _E.seen, to: _S.chase)],
          onEnter: {_S.dead: (_, _) {}},
        ),
        throwsArgumentError,
      );
      expect(
        () => _machine(
          states: const [_S.idle, _S.chase],
          transitions: const [_T(from: _S.idle, event: _E.seen, to: _S.chase)],
          onExit: {_S.dead: (_, _) {}},
        ),
        throwsArgumentError,
      );
    });

    test('a transition shadowed by an unguarded one is rejected', () {
      expect(
        () => _machine(
          transitions: const [
            _T(from: _S.idle, event: _E.seen, to: _S.chase),
            _T(from: _S.idle, event: _E.seen, to: _S.attack),
          ],
        ),
        throwsArgumentError,
      );
    });

    test('guarded fallbacks are allowed, in any order', () {
      expect(
        () => _machine(
          transitions: [
            _T(from: _S.idle, event: _E.seen, to: _S.chase, guard: () => false),
            const _T(from: _S.idle, event: _E.seen, to: _S.attack),
          ],
        ),
        returnsNormally,
      );
    });
  });

  group('firing events', () {
    test('starts in the initial state without running any hook', () {
      var entered = 0;
      final m = _machine(
        initial: _S.chase,
        onEnter: {_S.chase: (_, _) => entered++},
      );
      expect(m.state, _S.chase);
      expect(entered, 0);
    });

    test('a valid event moves and returns true', () {
      final m = _machine();
      expect(m.fire(_E.seen), isTrue);
      expect(m.state, _S.chase);
      expect(m.fire(_E.close), isTrue);
      expect(m.state, _S.attack);
    });

    test('an event with no transition changes nothing and returns false', () {
      final m = _machine();
      expect(m.fire(_E.close), isFalse);
      expect(m.state, _S.idle);
      expect(m.fire(_E.hit), isFalse);
    });

    test('a transition only applies from its own state', () {
      final m = _machine(initial: _S.attack);
      expect(m.fire(_E.seen), isFalse);
      expect(m.state, _S.attack);
    });

    test('fire still works after can()', () {
      final m = _machine();
      expect(m.can(_E.seen), isTrue);
      expect(m.fire(_E.seen), isTrue);
      expect(m.can(_E.close), isTrue);
      expect(m.fire(_E.close), isTrue);
    });

    test('can() with a guard that fires an event throws', () {
      late StateMachine<_S, _E> m;
      m = _machine(
        transitions: [
          _T(
            from: _S.idle,
            event: _E.seen,
            to: _S.chase,
            guard: () {
              m.fire(_E.hit);
              return true;
            },
          ),
        ],
      );
      expect(() => m.can(_E.seen), throwsStateError);
      expect(m.state, _S.idle);
    });

    test('can() reports without moving', () {
      final m = _machine();
      expect(m.can(_E.seen), isTrue);
      expect(m.can(_E.close), isFalse);
      expect(m.state, _S.idle);
    });
  });

  group('hooks', () {
    test('order is onExit(old), state change, onEnter(new)', () {
      final log = <String>[];
      late StateMachine<_S, _E> m;
      m = _machine(
        onExit: {
          _S.idle: (to, e) => log.add(
            'exit idle -> ${to.name} ${e.name} state=${m.state.name}',
          ),
        },
        onEnter: {
          _S.chase: (from, e) => log.add(
            'enter chase <- ${from.name} ${e.name} state=${m.state.name}',
          ),
        },
      );
      m.fire(_E.seen);
      expect(log, [
        'exit idle -> chase seen state=idle',
        'enter chase <- idle seen state=chase',
      ]);
    });

    test('hooks of other states do not run', () {
      final log = <String>[];
      final m = _machine(
        onEnter: {
          _S.attack: (_, _) => log.add('attack'),
          _S.idle: (_, _) => log.add('idle'),
        },
        onExit: {_S.chase: (_, _) => log.add('exit chase')},
      );
      m.fire(_E.seen);
      expect(log, isEmpty);
    });

    test('hooks do not run when no transition matches', () {
      var calls = 0;
      final m = _machine(
        onExit: {_S.idle: (_, _) => calls++},
        onEnter: {_S.idle: (_, _) => calls++},
      );
      m.fire(_E.close);
      expect(calls, 0);
    });

    test('a self transition runs exit then enter', () {
      final log = <String>[];
      final m = _machine(
        transitions: const [_T(from: _S.idle, event: _E.hit, to: _S.idle)],
        onExit: {_S.idle: (_, _) => log.add('exit')},
        onEnter: {_S.idle: (_, _) => log.add('enter')},
      );
      expect(m.fire(_E.hit), isTrue);
      expect(log, ['exit', 'enter']);
    });

    test('firing from inside a hook throws and the machine recovers', () {
      late StateMachine<_S, _E> m;
      Object? thrown;
      m = _machine(
        onEnter: {
          _S.chase: (_, _) {
            try {
              m.fire(_E.close);
            } catch (e) {
              thrown = e;
            }
          },
        },
      );
      m.fire(_E.seen);
      expect(thrown, isA<StateError>());
      expect(m.state, _S.chase);
      expect(m.fire(_E.close), isTrue);
      expect(m.state, _S.attack);
    });

    test('firing from inside a guard throws', () {
      late StateMachine<_S, _E> m;
      m = _machine(
        transitions: [
          _T(
            from: _S.idle,
            event: _E.seen,
            to: _S.chase,
            guard: () {
              m.fire(_E.hit);
              return true;
            },
          ),
        ],
      );
      expect(() => m.fire(_E.seen), throwsStateError);
      expect(m.state, _S.idle);
    });

    test('an onExit hook that throws leaves the state unchanged', () {
      final m = _machine(onExit: {_S.idle: (_, _) => throw StateError('x')});
      expect(() => m.fire(_E.seen), throwsStateError);
      expect(m.state, _S.idle);
    });

    test(
      'an onEnter hook that throws has already moved, machine still works',
      () {
        final m = _machine(
          onEnter: {_S.chase: (_, _) => throw StateError('x')},
        );
        expect(() => m.fire(_E.seen), throwsStateError);
        expect(m.state, _S.chase);
        expect(m.fire(_E.close), isTrue);
      },
    );

    test('can() inside a hook is allowed and does not break fire()', () {
      late StateMachine<_S, _E> m;
      var canClose = false;
      m = _machine(onEnter: {_S.chase: (_, _) => canClose = m.can(_E.close)});
      m.fire(_E.seen);
      expect(canClose, isTrue);
      expect(m.fire(_E.close), isTrue);
    });
  });

  group('guards', () {
    test('a failing guard blocks the move', () {
      final m = _machine(
        transitions: [
          _T(from: _S.idle, event: _E.seen, to: _S.chase, guard: () => false),
        ],
      );
      expect(m.fire(_E.seen), isFalse);
      expect(m.state, _S.idle);
      expect(m.can(_E.seen), isFalse);
    });

    test('a passing guard allows it', () {
      final m = _machine(
        transitions: [
          _T(from: _S.idle, event: _E.seen, to: _S.chase, guard: () => true),
        ],
      );
      expect(m.fire(_E.seen), isTrue);
    });

    test('the guard is evaluated on every fire, not once', () {
      var open = false;
      final m = _machine(
        transitions: [
          _T(from: _S.idle, event: _E.seen, to: _S.chase, guard: () => open),
        ],
      );
      expect(m.fire(_E.seen), isFalse);
      open = true;
      expect(m.fire(_E.seen), isTrue);
    });

    test('the first transition whose guard passes wins', () {
      final m = _machine(
        transitions: [
          _T(from: _S.idle, event: _E.seen, to: _S.chase, guard: () => false),
          _T(from: _S.idle, event: _E.seen, to: _S.attack, guard: () => true),
          const _T(from: _S.idle, event: _E.seen, to: _S.dead),
        ],
      );
      m.fire(_E.seen);
      expect(m.state, _S.attack);
    });

    test('guards of other states and events are not evaluated', () {
      var calls = 0;
      final m = _machine(
        transitions: [
          _T(
            from: _S.chase,
            event: _E.seen,
            to: _S.idle,
            guard: () {
              calls++;
              return true;
            },
          ),
          _T(
            from: _S.idle,
            event: _E.lost,
            to: _S.idle,
            guard: () {
              calls++;
              return true;
            },
          ),
          const _T(from: _S.idle, event: _E.seen, to: _S.chase),
        ],
      );
      m.fire(_E.seen);
      expect(calls, 0);
    });
  });

  group('save and restore', () {
    test('toJson holds the state name', () {
      final m = _machine()..fire(_E.seen);
      expect(m.toJson(), {'state': 'chase'});
    });

    test('restore sets the state and runs no hook', () {
      var calls = 0;
      final m = _machine(
        onEnter: {_S.attack: (_, _) => calls++},
        onExit: {_S.idle: (_, _) => calls++},
      );
      final result = m.restore({'state': 'attack'});
      expect(result.isSuccess, isTrue);
      expect(m.state, _S.attack);
      expect(calls, 0);
    });

    test('a round trip reproduces the state', () {
      final a = _machine()
        ..fire(_E.seen)
        ..fire(_E.close);
      final b = _machine();
      expect(b.restore(a.toJson()).isSuccess, isTrue);
      expect(b.state, a.state);
      expect(b.fire(_E.die), isTrue);
      expect(b.state, _S.dead);
    });

    test('bad input fails without throwing and keeps the state', () {
      final m = _machine()..fire(_E.seen);
      final cases = <Map<String, Object?>, String>{
        {}: 'missing',
        {'state': 3}: 'not a string',
        {'state': null}: 'missing',
        {'state': 'flying'}: 'not one of',
        {'state': 'Chase'}: 'not one of',
      };
      for (final entry in cases.entries) {
        final r = m.restore(entry.key);
        expect(r, isA<SdkFailure<void>>(), reason: '${entry.key}');
        final failure = r as SdkFailure<void>;
        expect(failure.kind, SdkErrorKind.validation);
        expect(failure.message, contains(entry.value), reason: '${entry.key}');
        expect(m.state, _S.chase);
      }
    });

    test('a state not in this machine is rejected even if the enum has it', () {
      final m = _machine(
        states: const [_S.idle, _S.chase],
        transitions: const [_T(from: _S.idle, event: _E.seen, to: _S.chase)],
      );
      expect(m.restore({'state': 'dead'}), isA<SdkFailure<void>>());
      expect(m.state, _S.idle);
    });
  });
}
