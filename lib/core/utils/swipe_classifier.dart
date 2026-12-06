import 'dart:math' as math;

/// The four directions a swipe can be classified as. Directions are in screen
/// terms: [left] is toward the left edge of the screen in every layout
/// direction (it does not flip in right-to-left languages).
enum SwipeDirection { up, down, left, right }

/// Turns a finger movement into a [SwipeDirection], or null when it was too
/// short or too slow to count as a swipe. Pure Dart: no Flutter import, so it
/// can be unit-tested and reused outside a widget.
///
/// A swipe goes to the axis it moved furthest along, so a diagonal always
/// resolves to one direction. When both axes moved exactly the same distance
/// the result is horizontal ([SwipeDirection.left] or [SwipeDirection.right]),
/// so the same input always gives the same answer.
///
/// [minDistance] is the shortest travel (logical pixels, straight line) that
/// counts. [minVelocity] is the slowest average speed (logical pixels per
/// second) that counts; 0 turns the speed check off. The constructor throws
/// [ArgumentError] when [minDistance] is not a positive finite number or
/// [minVelocity] is negative or not finite.
class SwipeClassifier {
  SwipeClassifier({this.minDistance = 24, this.minVelocity = 0}) {
    if (!minDistance.isFinite || minDistance <= 0) {
      throw ArgumentError.value(
        minDistance,
        'minDistance',
        'must be finite and > 0',
      );
    }
    if (!minVelocity.isFinite || minVelocity < 0) {
      throw ArgumentError.value(
        minVelocity,
        'minVelocity',
        'must be finite and >= 0',
      );
    }
  }

  final double minDistance;
  final double minVelocity;

  /// Classifies a movement of ([dx], [dy]) logical pixels that took [duration].
  /// Screen coordinates: positive [dy] is down, positive [dx] is right.
  ///
  /// Returns null for a movement that is shorter than [minDistance], slower
  /// than [minVelocity], has a NaN or infinite component, or a negative
  /// [duration]. A zero [duration] counts as infinitely fast, so only the
  /// distance is checked. Never throws.
  SwipeDirection? classify({
    required double dx,
    required double dy,
    required Duration duration,
  }) {
    if (!dx.isFinite || !dy.isFinite || duration.isNegative) return null;
    // hypot-style scaling so a huge component cannot overflow when squared.
    final big = math.max(dx.abs(), dy.abs());
    final distance = big == 0
        ? 0.0
        : big *
              math.sqrt(
                math.pow(dx.abs() / big, 2) + math.pow(dy.abs() / big, 2),
              );
    if (!distance.isFinite || distance < minDistance) return null;
    if (minVelocity > 0) {
      final seconds = duration.inMicroseconds / Duration.microsecondsPerSecond;
      if (seconds > 0 && distance / seconds < minVelocity) return null;
    }
    if (dx.abs() >= dy.abs()) {
      return dx < 0 ? SwipeDirection.left : SwipeDirection.right;
    }
    return dy < 0 ? SwipeDirection.up : SwipeDirection.down;
  }
}
