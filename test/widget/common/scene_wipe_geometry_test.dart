import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/presentation/widgets/common/scene_wipe_geometry.dart';

// Expected values below are worked out by hand (Pythagoras / sin / cos of
// fixed angles), not by calling the code under test.
const _size = Size(200, 100);
const _center = Offset(50, 50);
// Farthest corner of _size from _center is (200, 0) or (200, 100):
// sqrt(150^2 + 50^2) = 158.113883...
const _maxRadius = 158.11388300841898;

Path _path(SceneWipeShape shape, double progress, {Size size = _size}) =>
    sceneWipePath(
      size: size,
      center: _center,
      progress: progress,
      shape: shape,
    );

// Path stores float32, so allow 1e-3 on 100-pixel-scale numbers.
void _expectRect(Rect actual, Rect expected) {
  expect(actual.left, closeTo(expected.left, 1e-3));
  expect(actual.top, closeTo(expected.top, 1e-3));
  expect(actual.right, closeTo(expected.right, 1e-3));
  expect(actual.bottom, closeTo(expected.bottom, 1e-3));
}

void main() {
  group('sceneWipeMaxRadius', () {
    test('is the distance to the farthest corner', () {
      expect(sceneWipeMaxRadius(_size, _center), closeTo(_maxRadius, 1e-9));
    });

    test('each corner can be the farthest one', () {
      // 200x100 box. From (20, 80) the top-right corner is farthest:
      // sqrt(180^2 + 80^2) = sqrt(38800); the others are closer.
      expect(
        sceneWipeMaxRadius(_size, const Offset(20, 80)),
        closeTo(196.97715603592204, 1e-9),
      );
      // From (180, 20) the bottom-left corner is farthest, same distance.
      expect(
        sceneWipeMaxRadius(_size, const Offset(180, 20)),
        closeTo(196.97715603592204, 1e-9),
      );
      // From (180, 80) the top-left corner is farthest: sqrt(180^2 + 80^2).
      expect(
        sceneWipeMaxRadius(_size, const Offset(180, 80)),
        closeTo(196.97715603592204, 1e-9),
      );
      // From (20, 20) the bottom-right corner is farthest: sqrt(180^2 + 80^2).
      expect(
        sceneWipeMaxRadius(_size, const Offset(20, 20)),
        closeTo(196.97715603592204, 1e-9),
      );
    });

    test('center on a corner gives the full diagonal', () {
      expect(
        sceneWipeMaxRadius(const Size(30, 40), Offset.zero),
        closeTo(50, 1e-9),
      );
    });

    test('center in the middle gives half the diagonal', () {
      expect(
        sceneWipeMaxRadius(const Size(60, 80), const Offset(30, 40)),
        closeTo(50, 1e-9),
      );
    });

    test('zero size and zero center is zero', () {
      expect(sceneWipeMaxRadius(Size.zero, Offset.zero), 0);
    });
  });

  group('sceneWipePath edges', () {
    test('progress <= 0 is an empty path for every shape', () {
      for (final shape in SceneWipeShape.values) {
        for (final p in [0.0, -0.5, -100.0]) {
          expect(_path(shape, p).getBounds(), Rect.zero, reason: '$shape $p');
        }
      }
    });

    test('progress >= 1 covers the whole rect for every shape', () {
      for (final shape in SceneWipeShape.values) {
        for (final p in [1.0, 1.5, 100.0]) {
          _expectRect(_path(shape, p).getBounds(), Offset.zero & _size);
        }
      }
    });

    test('fade covers the whole rect at any positive progress', () {
      for (final p in [0.001, 0.5, 0.999]) {
        _expectRect(
          _path(SceneWipeShape.fade, p).getBounds(),
          Offset.zero & _size,
        );
      }
    });

    test('zero-size viewport with the center at its origin is a point', () {
      for (final shape in SceneWipeShape.values) {
        if (shape == SceneWipeShape.fade) continue;
        final b = sceneWipePath(
          size: Size.zero,
          center: Offset.zero,
          progress: 0.5,
          shape: shape,
        ).getBounds();
        expect(b.width, 0, reason: '$shape');
        expect(b.height, 0, reason: '$shape');
      }
    });
  });

  group('iris', () {
    test('half progress is a circle of half the max radius', () {
      final r = _maxRadius * 0.5;
      _expectRect(
        _path(SceneWipeShape.iris, 0.5).getBounds(),
        Rect.fromLTRB(50 - r, 50 - r, 50 + r, 50 + r),
      );
    });

    test('grows with progress', () {
      final w25 = _path(SceneWipeShape.iris, 0.25).getBounds().width;
      final w75 = _path(SceneWipeShape.iris, 0.75).getBounds().width;
      expect(w25, closeTo(2 * _maxRadius * 0.25, 1e-3));
      expect(w75, closeTo(2 * _maxRadius * 0.75, 1e-3));
    });

    test('contains the center, not a point beyond the radius', () {
      final p = _path(SceneWipeShape.iris, 0.5);
      final r = _maxRadius * 0.5;
      expect(p.contains(_center), isTrue);
      expect(p.contains(_center + Offset(r * 0.9, 0)), isTrue);
      expect(p.contains(_center + Offset(r * 1.1, 0)), isFalse);
      // 0.8r on both axes is 1.13r away: outside the circle, inside its box.
      expect(p.contains(_center + Offset(r * 0.8, r * 0.8)), isFalse);
    });
  });

  group('diamond', () {
    test('half progress has its four points at the radius', () {
      final r = _maxRadius * 0.5;
      _expectRect(
        _path(SceneWipeShape.diamond, 0.5).getBounds(),
        Rect.fromLTRB(50 - r, 50 - r, 50 + r, 50 + r),
      );
    });

    test('is a diamond: |dx| + |dy| < r inside, > r outside', () {
      final p = _path(SceneWipeShape.diamond, 0.5);
      final r = _maxRadius * 0.5;
      expect(p.contains(_center), isTrue);
      expect(p.contains(_center + Offset(0.4 * r, 0.4 * r)), isTrue);
      expect(p.contains(_center + Offset(-0.4 * r, 0.4 * r)), isTrue);
      expect(p.contains(_center + Offset(0.6 * r, 0.6 * r)), isFalse);
      expect(p.contains(_center + Offset(-0.6 * r, -0.6 * r)), isFalse);
    });

    test('is smaller than the iris of the same progress', () {
      final iris = _path(SceneWipeShape.iris, 0.5);
      final diamond = _path(SceneWipeShape.diamond, 0.5);
      final r = _maxRadius * 0.5;
      final corner = _center + Offset(r * 0.7, r * 0.7);
      expect(iris.contains(corner), isTrue);
      expect(diamond.contains(corner), isFalse);
    });
  });

  group('star', () {
    // Outer tip radius is 2.3 * (maxRadius * t); inner vertex is 0.45 of it.
    // Tips sit at -90, -18, 54, 126, 198 degrees. So the box is:
    //   top    = cy - outer                (tip at -90)
    //   bottom = cy + outer * sin(54deg)   (tips at 54 and 126)
    //   right  = cx + outer * cos(18deg)   (tip at -18)
    //   left   = cx - outer * cos(18deg)   (tip at 198)
    // Inner vertices (0.45 * outer) never reach further than the tips.
    final sin54 = math.sin(54 * math.pi / 180);
    final cos18 = math.cos(18 * math.pi / 180);

    test('bounds follow the five tips at progress 0.2', () {
      final outer = _maxRadius * 0.2 * 2.3;
      _expectRect(
        _path(SceneWipeShape.star, 0.2).getBounds(),
        Rect.fromLTRB(
          50 - outer * cos18,
          50 - outer,
          50 + outer * cos18,
          50 + outer * sin54,
        ),
      );
    });

    test('top tip points straight up', () {
      final outer = _maxRadius * 0.2 * 2.3;
      final p = _path(SceneWipeShape.star, 0.2);
      expect(p.contains(_center + Offset(0, -outer * 0.9)), isTrue);
      expect(p.contains(_center + Offset(0, -outer * 1.05)), isFalse);
    });

    test('has notches between the tips (not a circle)', () {
      final outer = _maxRadius * 0.2 * 2.3;
      final p = _path(SceneWipeShape.star, 0.2);
      // Direction -54 degrees is an inner vertex at 0.45 * outer.
      final dir = Offset(
        math.cos(-54 * math.pi / 180),
        math.sin(-54 * math.pi / 180),
      );
      expect(p.contains(_center + dir * (outer * 0.42)), isTrue);
      expect(p.contains(_center + dir * (outer * 0.48)), isFalse);
      expect(p.contains(_center), isTrue);
    });

    test('grows with progress', () {
      final h1 = _path(SceneWipeShape.star, 0.1).getBounds().height;
      final h2 = _path(SceneWipeShape.star, 0.3).getBounds().height;
      expect(h2, closeTo(h1 * 3, 1e-3));
    });
  });
}
