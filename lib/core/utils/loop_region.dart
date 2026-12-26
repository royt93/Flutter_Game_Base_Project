import 'seeded_random.dart';

/// Grows a connected set of cells on a `size x size` board whose outline is a
/// single simple loop: no hole and no two cells touching only at a corner.
///
/// Shared by the loop puzzle generators (Slitherlink, Masyu). Not exported.
List<bool> growLoopRegion(int size, SeededRandom random) {
  final n = size * size;
  final inside = List<bool>.filled(n, false);
  inside[random.nextInt(n)] = true;
  final target = (n * 0.6).round().clamp(2, n);
  var count = 1;
  for (var tries = 0; tries < n * 12 && count < target; tries++) {
    final c = random.nextInt(n);
    if (inside[c]) continue;
    final x = c % size, y = c ~/ size;
    final touches = [
      for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)])
        if (x + dx >= 0 &&
            y + dy >= 0 &&
            x + dx < size &&
            y + dy < size &&
            inside[(y + dy) * size + x + dx])
          1,
    ];
    if (touches.isEmpty) continue;
    inside[c] = true;
    if (hasSimpleOutline(size, inside)) {
      count++;
    } else {
      inside[c] = false;
    }
  }
  return inside;
}

/// Whether the outline of [inside] is one loop: every corner point has 0 or 2
/// outline edges and the outline is a single connected piece.
bool hasSimpleOutline(int size, List<bool> inside) {
  final w = size + 1;
  final degree = List<int>.filled(w * w, 0);
  final adjacent = List<List<int>>.generate(w * w, (_) => []);
  bool at(int a, int b) =>
      a >= 0 && b >= 0 && a < size && b < size && inside[b * size + a];
  void join(int a, int b) {
    degree[a]++;
    degree[b]++;
    adjacent[a].add(b);
    adjacent[b].add(a);
  }

  for (var y = 0; y <= size; y++) {
    for (var x = 0; x < size; x++) {
      if (at(x, y) != at(x, y - 1)) join(y * w + x, y * w + x + 1);
    }
  }
  for (var y = 0; y < size; y++) {
    for (var x = 0; x <= size; x++) {
      if (at(x, y) != at(x - 1, y)) join(y * w + x, (y + 1) * w + x);
    }
  }
  var start = -1;
  var points = 0;
  for (var i = 0; i < w * w; i++) {
    if (degree[i] == 0) continue;
    if (degree[i] != 2) return false;
    points++;
    start = i;
  }
  if (start == -1) return false;
  final seen = <int>{start};
  final stack = [start];
  while (stack.isNotEmpty) {
    for (final b in adjacent[stack.removeLast()]) {
      if (seen.add(b)) stack.add(b);
    }
  }
  return seen.length == points;
}
