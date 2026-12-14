import 'sdk_result.dart';

const int _mask = 0xFFFFFFFF;

// A 32-bit integer hash ("lowbias32"). Dart ints are 64-bit, so a product
// that overflows 32 bits is cut back to its low 32 bits by the mask, which is
// exactly multiplication modulo 2^32.
int _mix(int h) {
  h &= _mask;
  h ^= h >> 16;
  h = (h * 0x7feb352d) & _mask;
  h ^= h >> 15;
  h = (h * 0x846ca68b) & _mask;
  h ^= h >> 16;
  return h;
}

/// Smooth "value noise": a pseudo-random number for every point of a plane,
/// where points close together get close numbers (unlike plain random numbers,
/// which jump around). Use it for terrain heights, wind sway, cloud shapes or
/// tile variety.
///
/// It puts a fixed random value on every whole-number point of the grid and
/// blends between them with a smooth curve. The result is always at least `0`
/// and below `1`, and for the same [seed] and the same point it is the SAME
/// number on every run and every device (it uses its own integer hash, not
/// `dart:math`'s `Random`, whose sequence may change between Dart versions).
/// The exact numbers are fixed by tests, so they will not change between
/// versions of this kit.
///
/// This is NOT Perlin or simplex noise and its numbers do not match any other
/// library's. Value noise is a little blockier along the grid lines than
/// gradient noise; that is fine for casual-game terrain and variation. It is
/// meant for the native platforms (Android and iOS); it has not been checked in
/// a browser.
///
/// A coordinate that is not a finite number, or whose size is 2^24 or more
/// (beyond that a double can no longer tell neighbouring whole numbers apart),
/// is a `validation` failure instead of a wrong number; these methods do not
/// throw for coordinates. [fractal2] throws [ArgumentError] for bad octave
/// settings, which are a mistake in the code.
class ValueNoise {
  const ValueNoise({required this.seed});

  /// Chooses which noise field you get. Any integer.
  final int seed;

  /// Coordinates must be strictly smaller than this in size.
  static const double maxCoordinate = 16777216; // 2^24

  /// The most layers [fractal2] may add together.
  static const int maxOctaves = 8;

  static SdkFailure<double> _bad(String why) =>
      SdkFailure<double>(kind: SdkErrorKind.validation, message: why);

  // NaN and infinity fail this comparison too, so no separate finite check.
  static bool _okCoordinate(double v) => v.abs() < maxCoordinate;

  // A value in [0, 1) at a whole-number grid point.
  double _lattice(int salt, int x, int y) {
    // The offset keeps seed 0 from landing on the hash's fixed point (0).
    var h = _mix((seed ^ (salt * 0x9e3779b1)) + 0x6a09e667);
    h = _mix(h + x * 0x85ebca6b);
    h = _mix(h + y * 0xc2b2ae35);
    return h / 4294967296.0;
  }

  static double _smooth(double t) => t * t * (3 - 2 * t);

  double _noise2(int salt, double x, double y) {
    final x0 = x.floor();
    final y0 = y.floor();
    final tx = _smooth(x - x0);
    final ty = _smooth(y - y0);
    final a = _lattice(salt, x0, y0);
    final b = _lattice(salt, x0 + 1, y0);
    final c = _lattice(salt, x0, y0 + 1);
    final d = _lattice(salt, x0 + 1, y0 + 1);
    final top = a + (b - a) * tx;
    final bottom = c + (d - c) * tx;
    return top + (bottom - top) * ty;
  }

  /// The noise value along a line, at [x]. In `[0, 1)`; at a whole number it is
  /// that grid point's random value, and it changes smoothly in between.
  SdkResult<double> noise1(double x) {
    if (!_okCoordinate(x)) return _bad('x must be finite and below 2^24');
    final x0 = x.floor();
    final t = _smooth(x - x0);
    final a = _lattice(0, x0, 0);
    final b = _lattice(0, x0 + 1, 0);
    return SdkSuccess(a + (b - a) * t);
  }

  /// The noise value on a plane, at ([x], [y]). In `[0, 1)`.
  SdkResult<double> noise2(double x, double y) {
    if (!_okCoordinate(x) || !_okCoordinate(y)) {
      return _bad('x and y must be finite and below 2^24');
    }
    return SdkSuccess(_noise2(0, x, y));
  }

  /// Several layers of [noise2] added together, each [lacunarity] times finer
  /// and [persistence] times weaker than the one before, so you get big shapes
  /// with smaller detail on top (the usual "fractal" look). The sum is divided
  /// by the total weight, so the result stays in `[0, 1)`.
  ///
  /// [octaves] is 1 to [maxOctaves]; [persistence] must be above 0 and at most
  /// 1; [lacunarity] must be from 1 to 8; otherwise [ArgumentError]. Each layer
  /// has its own random values, so layers do not line up.
  SdkResult<double> fractal2(
    double x,
    double y, {
    int octaves = 4,
    double persistence = 0.5,
    double lacunarity = 2,
  }) {
    if (octaves < 1 || octaves > maxOctaves) {
      throw ArgumentError.value(octaves, 'octaves', 'must be 1..$maxOctaves');
    }
    if (!(persistence > 0 && persistence <= 1)) {
      throw ArgumentError.value(
        persistence,
        'persistence',
        'must be above 0 and at most 1',
      );
    }
    if (!(lacunarity >= 1 && lacunarity <= 8)) {
      throw ArgumentError.value(lacunarity, 'lacunarity', 'must be 1..8');
    }
    if (!_okCoordinate(x) || !_okCoordinate(y)) {
      return _bad('x and y must be finite and below 2^24');
    }
    var sum = 0.0;
    var weight = 0.0;
    var amplitude = 1.0;
    var frequency = 1.0;
    for (var i = 0; i < octaves; i++) {
      // A finer layer's coordinates may pass the 2^24 limit (up to 2^45); they
      // stay exact whole numbers, only the fraction gets coarser, so extreme
      // coordinates with a large lacunarity look blockier.
      sum += amplitude * _noise2(i, x * frequency, y * frequency);
      weight += amplitude;
      amplitude *= persistence;
      frequency *= lacunarity;
    }
    return SdkSuccess(sum / weight);
  }
}
