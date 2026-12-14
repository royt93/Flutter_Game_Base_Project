import 'dart:math' as math;

/// The arithmetic mean of the last [window] finite samples; zero when empty.
/// Recomputes from the current window rather than retaining a sliding sum, so
/// old rounding errors disappear when their samples leave. Each update costs
/// O(window) time and storage is O(window).
class MovingAverage {
  /// Creates a window of at least one sample; otherwise throws [ArgumentError].
  MovingAverage(this.window) {
    if (window < 1) {
      throw ArgumentError.value(window, 'window', 'must be positive');
    }
  }

  /// Maximum number of retained samples.
  final int window;
  final List<double> _samples = [];
  int _next = 0;
  double _value = 0;

  /// Mean of the retained samples, or zero when empty.
  double get value => _value;

  /// Whether [window] samples have been collected since construction or reset.
  bool get isFull => _samples.length == window;

  /// Adds a finite sample and returns the new mean. NaN and infinity throw
  /// [ArgumentError] without changing the window. Scaling avoids sum overflow.
  double add(double sample) {
    if (!sample.isFinite) {
      throw ArgumentError.value(sample, 'sample', 'must be finite');
    }
    if (_samples.length < window) {
      _samples.add(sample);
    } else {
      _samples[_next] = sample;
    }
    _next = (_next + 1) % window;
    var scale = 0.0;
    for (final x in _samples) {
      scale = math.max(scale, x.abs());
    }
    var sum = 0.0, correction = 0.0;
    if (scale != 0) {
      for (final x in _samples) {
        final term = (x / scale) / _samples.length - correction;
        final next = sum + term;
        correction = (next - sum) - term;
        sum = next;
      }
    }
    _value = sum.clamp(-1.0, 1.0) * scale;
    return _value;
  }

  /// Discards all samples.
  void reset() {
    _samples.clear();
    _next = 0;
    _value = 0;
  }
}

/// A scalar critically damped spring with retained velocity and no ticker.
/// Uses the analytic solution with angular frequency `2 / smoothTime`, so
/// splitting an elapsed interval preserves the result for a fixed target
/// unless the no-overshoot clamp intervenes. Use separate instances for axes.
class SmoothDamp {
  /// Creates a spring with a positive, finite response time in seconds.
  /// Invalid values throw [ArgumentError]. This is not a deadline to arrive.
  SmoothDamp({this.smoothTime = 0.3}) {
    if (!smoothTime.isFinite || smoothTime <= 0) {
      throw ArgumentError.value(
        smoothTime,
        'smoothTime',
        'must be positive and finite',
      );
    }
  }

  /// Response time in seconds.
  final double smoothTime;
  double _velocity = 0;

  /// Current velocity in units per second.
  double get velocity => _velocity;

  /// Advances by finite, nonnegative [deltaSeconds]. Inputs must be finite;
  /// invalid inputs or unrepresentable intermediate results throw
  /// [ArgumentError] without changing velocity. Zero elapsed time changes
  /// nothing. Large elapsed times converge to [target] without iteration.
  /// Momentum is cleared if it would leave the interval between [current]
  /// and [target], including when the caller changes the target.
  double update(double current, double target, double deltaSeconds) {
    if (!current.isFinite ||
        !target.isFinite ||
        !deltaSeconds.isFinite ||
        deltaSeconds < 0) {
      throw ArgumentError(
        'current and target must be finite; deltaSeconds must be finite and nonnegative',
      );
    }
    if (deltaSeconds == 0) return current;
    final q = 2 * (deltaSeconds / smoothTime);
    final decay = math.exp(-q);
    // Avoid infinity times zero once the exponential underflows.
    if (decay == 0) {
      _velocity = 0;
      return target;
    }
    final weight = (1 + q) * decay;
    final next =
        current * weight +
        target * (1 - weight) +
        _velocity * (deltaSeconds * decay);
    final nextVelocity =
        _velocity * ((1 - q) * decay) +
        ((target - current) * (q * decay)) * (2 / smoothTime);
    if (!next.isFinite || !nextVelocity.isFinite) {
      throw ArgumentError('spring step exceeds finite double range');
    }
    final bounded = next
        .clamp(math.min(current, target), math.max(current, target))
        .toDouble();
    _velocity = bounded == next ? nextVelocity : 0;
    return bounded;
  }

  /// Clears momentum without changing any external value.
  void reset() => _velocity = 0;
}
