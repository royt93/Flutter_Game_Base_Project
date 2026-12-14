// Shared by both classes: time only moves forward. A reading earlier than the
// last one (a pause/resume glitch) is treated as no time passing, so a game
// loop is never crashed by its own clock; a negative time is a mistake.
int _forward(int nowMs, int last) {
  if (nowMs < 0) {
    throw ArgumentError.value(nowMs, 'nowMs', 'must not be negative');
  }
  return nowMs < last ? last : nowMs;
}

/// Remembers ONE button press for a short while, so a press made a moment too
/// early still counts ("jump buffering"): the player taps jump slightly before
/// landing and the jump fires on landing.
///
/// Call [press] when the button goes down and [consume] at the moment the
/// action could happen (landing, the end of an attack). [consume] returns `true`
/// once for a press made at most [windowMs] milliseconds earlier and forgets it,
/// so one press can never trigger twice. A newer press replaces the older one
/// (it restarts the window); presses are not queued. With `windowMs: 0` a press
/// only counts if consumed in the same millisecond.
///
/// Time is passed in as `nowMs` (use your game's clock, not `DateTime.now()`,
/// so pausing the game pauses the buffer). It must not be negative
/// ([ArgumentError]); a value earlier than the previous one is treated as the
/// previous one. The constructor throws [ArgumentError] for a negative window.
class InputBuffer {
  InputBuffer({required this.windowMs}) {
    if (windowMs < 0) {
      throw ArgumentError.value(windowMs, 'windowMs', 'must not be negative');
    }
  }

  /// How long a press stays valid, in milliseconds.
  final int windowMs;

  int _last = 0;
  int? _pressedAt;

  /// Records a press at [nowMs], replacing any earlier one.
  void press(int nowMs) {
    _last = _forward(nowMs, _last);
    _pressedAt = _last;
  }

  /// Whether a press is still valid at [nowMs], without using it up.
  bool has(int nowMs) {
    _last = _forward(nowMs, _last);
    final at = _pressedAt;
    if (at == null) return false;
    // Time only moves forward, so an expired press stays expired.
    return _last - at <= windowMs;
  }

  /// Uses the buffered press if it is still valid at [nowMs]. Returns `true`
  /// exactly once per press.
  bool consume(int nowMs) {
    if (!has(nowMs)) return false;
    _pressedAt = null;
    return true;
  }

  /// Forgets any buffered press (for example on death or a scene change).
  void clear() => _pressedAt = null;
}

/// "Coyote time": lets the player still jump for a short moment after walking
/// off a ledge, so a jump pressed a hair late does not feel unfair.
///
/// Tell it what the physics says: [leaveGround] when the character stops
/// standing on something, [landed] when it stands on something again. Then ask
/// [canJump], and call [consumeJump] when the jump really happens.
///
/// A jump is allowed while standing, or in the air within [graceMs]
/// milliseconds of walking off (not of jumping off). [consumeJump] uses the
/// jump up: there is no second jump, and in particular jumping from the ground
/// does not open a coyote window, until [landed] is called again. Calling
/// [leaveGround] while already in the air changes nothing (the window is not
/// refreshed). Starting in the air (`grounded: false`) allows no jump until the
/// first [landed].
///
/// Time is passed as `nowMs` from your game clock; it must not be negative
/// ([ArgumentError]) and a value earlier than the previous one counts as the
/// previous one. The constructor throws [ArgumentError] for a negative
/// [graceMs]. Combine with [InputBuffer] for the other half of a forgiving
/// jump: `if (buffer.has(now) && coyote.canJump(now))`.
class CoyoteTimer {
  CoyoteTimer({required this.graceMs, bool grounded = true})
    : _grounded = grounded {
    if (graceMs < 0) {
      throw ArgumentError.value(graceMs, 'graceMs', 'must not be negative');
    }
  }

  /// How long after walking off a ledge a jump is still allowed.
  final int graceMs;

  bool _grounded;
  bool _used = false;
  int _last = 0;
  int? _leftAt; // null: never walked off (started in the air)

  /// Whether the character is currently standing on something.
  bool get isGrounded => _grounded;

  /// Call when the character is no longer standing on something at [nowMs].
  void leaveGround(int nowMs) {
    _last = _forward(nowMs, _last);
    if (!_grounded) return;
    _grounded = false;
    _leftAt = _last;
  }

  /// Call when the character stands on something again; restores the jump.
  void landed() {
    _grounded = true;
    _used = false;
  }

  /// Whether a jump is allowed at [nowMs].
  bool canJump(int nowMs) {
    _last = _forward(nowMs, _last);
    if (_used) return false;
    final left = _leftAt;
    return _grounded || (left != null && _last - left <= graceMs);
  }

  /// Uses the jump if [canJump] at [nowMs]. Returns whether it was allowed.
  bool consumeJump(int nowMs) {
    if (!canJump(nowMs)) return false;
    _used = true;
    return true;
  }
}
