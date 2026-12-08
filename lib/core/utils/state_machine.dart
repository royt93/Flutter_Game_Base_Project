import 'sdk_result.dart';

/// One allowed move of a [StateMachine]: in state [from], [event] leads to
/// [to], provided [guard] (if any) returns true.
class StateTransition<S extends Enum, E extends Enum> {
  const StateTransition({
    required this.from,
    required this.event,
    required this.to,
    this.guard,
  });

  final S from;
  final E event;
  final S to;

  /// Extra condition, evaluated each time the event is fired in [from]. It
  /// must be a pure check: no side effects and no `fire` call.
  final bool Function()? guard;
}

/// A small finite-state machine for the LOCAL state of one thing: an enemy's
/// behavior (idle, chase, attack), a boss phase, a tutorial step.
///
/// It is not a replacement for `GameSessionController`, which stays the single
/// source of truth for the phase of the whole play session (loading, playing,
/// paused, won, lost). Use this class for the parts inside a session; do not
/// wrap or drive the session controller with it.
///
/// States and events are enums so a typo is a compile error. The transition
/// table is checked once, when the machine is built.
///
/// [fire] looks up the first transition for the current state and the event
/// whose guard passes (an unguarded one always passes), then runs, in order:
/// the `onExit` hook of the old state, the state change, the `onEnter` hook of
/// the new state. An event with no matching transition is not an error:
/// [fire] returns `false` and nothing changes, so AI code can fire events
/// freely. A transition from a state to itself runs both hooks. The initial
/// state's `onEnter` does not run at construction.
///
/// Hooks and guards must not call [fire] (a [StateError] is thrown); schedule
/// the next event after [fire] returns. If a guard or `onExit` hook throws,
/// the state is unchanged; if `onEnter` throws, the state has already moved.
/// The machine is usable again after any of these.
///
/// [toJson] and [restore] save and load the current state. [restore] sets the
/// state without running any hook, so loading a save never replays a sound or
/// a spawn; the app rebuilds whatever the state implies.
///
/// The constructor throws [ArgumentError] for an empty or duplicated [states]
/// list, an [initial] state or a transition endpoint or hook key that is not
/// in [states], or a transition that can never run because an earlier,
/// unguarded one handles the same state and event.
class StateMachine<S extends Enum, E extends Enum> {
  StateMachine({
    required List<S> states,
    required S initial,
    required List<StateTransition<S, E>> transitions,
    Map<S, void Function(S from, E event)> onEnter = const {},
    Map<S, void Function(S to, E event)> onExit = const {},
  }) : _states = List.unmodifiable(states),
       _state = initial,
       _transitions = List.unmodifiable(transitions),
       _onEnter = Map.unmodifiable(onEnter),
       _onExit = Map.unmodifiable(onExit) {
    if (_states.isEmpty) {
      throw ArgumentError.value(states, 'states', 'must not be empty');
    }
    if (_states.toSet().length != _states.length) {
      throw ArgumentError.value(states, 'states', 'must not repeat a state');
    }
    if (!_states.contains(initial)) {
      throw ArgumentError.value(initial, 'initial', 'is not in states');
    }
    final unconditional = <(S, E)>{};
    for (final t in _transitions) {
      if (!_states.contains(t.from)) {
        throw ArgumentError.value(
          t.from,
          'transitions',
          'from is not in states',
        );
      }
      if (!_states.contains(t.to)) {
        throw ArgumentError.value(t.to, 'transitions', 'to is not in states');
      }
      if (unconditional.contains((t.from, t.event))) {
        throw ArgumentError.value(
          '${t.from.name} + ${t.event.name}',
          'transitions',
          'unreachable: an earlier transition without a guard already '
              'handles it',
        );
      }
      if (t.guard == null) unconditional.add((t.from, t.event));
    }
    for (final key in [..._onEnter.keys, ..._onExit.keys]) {
      if (!_states.contains(key)) {
        throw ArgumentError.value(key, 'hooks', 'state is not in states');
      }
    }
  }

  final List<S> _states;
  final List<StateTransition<S, E>> _transitions;
  final Map<S, void Function(S from, E event)> _onEnter;
  final Map<S, void Function(S to, E event)> _onExit;
  S _state;
  bool _busy = false;

  /// The current state.
  S get state => _state;

  StateTransition<S, E>? _find(E event) {
    for (final t in _transitions) {
      if (t.from == _state && t.event == event && (t.guard?.call() ?? true)) {
        return t;
      }
    }
    return null;
  }

  /// Whether [fire] with [event] would move right now (evaluates guards).
  bool can(E event) {
    final wasBusy = _busy;
    _busy = true;
    try {
      return _find(event) != null;
    } finally {
      _busy = wasBusy;
    }
  }

  /// Applies [event]. Returns `true` if the state changed or was re-entered,
  /// `false` if no transition matched.
  bool fire(E event) {
    if (_busy) {
      throw StateError(
        'StateMachine.fire() was called from inside a guard or hook; fire the '
        'next event after fire() returns.',
      );
    }
    _busy = true;
    try {
      final t = _find(event);
      if (t == null) return false;
      final from = _state;
      _onExit[from]?.call(t.to, event);
      _state = t.to;
      _onEnter[t.to]?.call(from, event);
      return true;
    } finally {
      _busy = false;
    }
  }

  /// The current state, for saving.
  Map<String, Object?> toJson() => {'state': _state.name};

  /// Sets the state from [json] without running any hook. Never throws: a
  /// missing, wrong-typed or unknown state returns a failure and leaves the
  /// machine unchanged.
  SdkResult<void> restore(Map<String, Object?> json) {
    final name = json['state'];
    if (name is! String) {
      return const SdkFailure<void>(
        kind: SdkErrorKind.validation,
        message: 'saved state is missing or not a string',
      );
    }
    for (final s in _states) {
      if (s.name == name) {
        _state = s;
        return const SdkSuccess<void>(null);
      }
    }
    return const SdkFailure<void>(
      kind: SdkErrorKind.validation,
      message: 'saved state is not one of this machine\'s states',
    );
  }
}
