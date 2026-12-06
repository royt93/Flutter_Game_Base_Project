import 'package:flutter/widgets.dart';

import '../../../core/utils/swipe_classifier.dart';

/// Calls [onSwipe] with the direction of a quick finger swipe over [child]:
/// up, down, left or right (for a puzzle that slides tiles, a runner that
/// changes lane, a grid game that moves a piece).
///
/// Directions are screen directions: [SwipeDirection.left] is toward the left
/// edge in every language, so right-to-left layouts do not flip them. A
/// diagonal goes to the axis moved further along; a movement shorter than
/// [minDistance] or slower than [minVelocity] is ignored (see
/// [SwipeClassifier]). One touch gives at most one call, when the finger lifts.
///
/// It reads raw pointer events instead of joining the gesture arena, so it does
/// not take taps or scrolling away from [child] or from a scroll view around
/// it: a list inside still scrolls, a button inside still taps, and the swipe
/// is reported on top. If the swipe should be ignored while a parent scrolls,
/// the app can check its own scroll state in [onSwipe]. It is not a replacement
/// for the system back gesture: a swipe that starts at the screen edge may be
/// taken by the operating system before it reaches this widget.
///
/// Only the first finger is tracked: a second finger touching down cancels the
/// swipe so a pinch is never read as one, and a cancelled touch gives no call.
/// With [enabled] false, nothing is reported. The constructor throws
/// [ArgumentError] for the same bad [minDistance] / [minVelocity] values as
/// [SwipeClassifier].
class SwipeDirectionDetector extends StatefulWidget {
  SwipeDirectionDetector({
    super.key,
    required this.onSwipe,
    required this.child,
    this.minDistance = 24,
    this.minVelocity = 0,
    this.enabled = true,
    this.behavior = HitTestBehavior.translucent,
  }) {
    // Validates by building the same classifier the state will use.
    SwipeClassifier(minDistance: minDistance, minVelocity: minVelocity);
  }

  final ValueChanged<SwipeDirection> onSwipe;
  final Widget child;
  final double minDistance;
  final double minVelocity;
  final bool enabled;

  /// How the detector takes part in hit testing; translucent (default) lets
  /// the child and anything behind it still receive the touch.
  final HitTestBehavior behavior;

  @override
  State<SwipeDirectionDetector> createState() => _SwipeDirectionDetectorState();
}

class _SwipeDirectionDetectorState extends State<SwipeDirectionDetector> {
  int? _pointer;
  Offset _start = Offset.zero;
  Duration _startTime = Duration.zero;
  bool _cancelled = false;

  SwipeClassifier get _classifier => SwipeClassifier(
    minDistance: widget.minDistance,
    minVelocity: widget.minVelocity,
  );

  void _down(PointerDownEvent e) {
    if (!widget.enabled) return;
    if (_pointer != null) {
      // A second finger: this is not a swipe.
      _cancelled = true;
      return;
    }
    _pointer = e.pointer;
    _start = e.position;
    _startTime = e.timeStamp;
    _cancelled = false;
  }

  // Flutter keeps routing a finger's events to a widget that was removed while
  // the finger was down, so [mounted] is checked before reporting.
  void _up(PointerUpEvent e) {
    if (e.pointer != _pointer) return;
    final cancelled = _cancelled;
    final delta = e.position - _start;
    final elapsed = e.timeStamp - _startTime;
    _reset();
    if (cancelled || !widget.enabled || !mounted) return;
    final direction = _classifier.classify(
      dx: delta.dx,
      dy: delta.dy,
      duration: elapsed,
    );
    if (direction != null) widget.onSwipe(direction);
  }

  void _cancel(PointerCancelEvent e) {
    if (e.pointer == _pointer) _reset();
  }

  void _reset() {
    _pointer = null;
    _cancelled = false;
  }

  @override
  void didUpdateWidget(SwipeDirectionDetector old) {
    super.didUpdateWidget(old);
    if (!widget.enabled) _reset();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: widget.behavior,
      onPointerDown: _down,
      onPointerUp: _up,
      onPointerCancel: _cancel,
      child: widget.child,
    );
  }
}
