import 'collision_shapes.dart';
import 'sdk_result.dart';

class _Entry<K> {
  _Entry(this.id, this.seq);

  final K id;
  final int seq;
  late CollisionBox box;
  // Inclusive range of grid cells the box touches.
  late int x0, y0, x1, y1;
}

/// A grid of buckets that finds the boxes near a place without comparing every
/// pair, for games with MANY moving things (hundreds of bullets, particles or
/// enemies). Each box is filed under every cell of a square grid it touches;
/// asking about an area only looks at the cells that area touches.
///
/// WHEN TO USE IT: only with MANY boxes. Measured with the Dart VM on a
/// development Mac, boxes about 10 units wide at constant density, building
/// the hash from scratch each time (comparing every pair vs the hash, per
/// full check): 100 boxes 8 vs 16 microseconds, 200 boxes 41 vs 36, 500 boxes
/// 294 vs 103, 1000 boxes 1.4 vs 0.2 milliseconds, 5000 boxes 44 vs 1.2
/// milliseconds (a 60 fps frame is 16.7). So below about 200 boxes use
/// [CollisionBox.intersects] in a plain double loop. A phone is slower in
/// absolute terms; measure your own game. A Flame game can also use Flame's
/// own broad phase.
///
/// The result is a SHORTLIST: [query] and [pairs] never miss two boxes that
/// really overlap, but they may include boxes that only share a cell without
/// overlapping, so confirm with [CollisionBox.intersects] (that is also where
/// the touching-edges rule lives). Pick a [cellSize] about as big as a typical
/// box: much smaller spreads each box over many cells, much bigger puts
/// everything in one cell.
///
/// Boxes are identified by an `id` you choose (any object with `==`/`hashCode`).
/// Results are always in the order the ids were FIRST added (moving an id with
/// [put] keeps its place), so the same calls give the same lists on every run.
///
/// Limits (so a bad box cannot use unlimited memory or time): a box (or query
/// area) may touch at most [maxCellsPerBox] cells, and its cell coordinates must
/// stay within about +/-2^30. Over the limit, [put] and [query] return a
/// `validation` failure and change nothing; they never throw. The constructor
/// throws [ArgumentError] for a [cellSize] that is not a positive finite
/// number.
///
/// Pure Dart, not thread-safe, and not for the web (cell keys are 62-bit
/// integers).
class SpatialHash<K extends Object> {
  SpatialHash({required this.cellSize}) {
    if (cellSize.isNaN || cellSize.isInfinite || cellSize <= 0) {
      throw ArgumentError.value(
        cellSize,
        'cellSize',
        'must be a positive finite number',
      );
    }
  }

  /// The side of one grid cell, in the same units as the boxes.
  final double cellSize;

  /// The most cells one box or query area may touch.
  static const int maxCellsPerBox = 10000;

  static const double _limit = 1073741824; // 2^30

  final Map<K, _Entry<K>> _entries = {};
  final Map<int, List<_Entry<K>>> _cells = {};
  int _nextSeq = 0;

  /// How many ids are stored.
  int get length => _entries.length;

  /// Whether [id] is stored.
  bool contains(K id) => _entries.containsKey(id);

  // One int per cell; both coordinates are within +/-2^30 (checked in _range).
  static int _key(int x, int y) => ((y + 0x40000000) << 31) | (x + 0x40000000);

  SdkResult<(int, int, int, int)> _range(CollisionBox box) {
    final x0 = (box.left / cellSize).floorToDouble();
    final x1 = (box.right / cellSize).floorToDouble();
    final y0 = (box.top / cellSize).floorToDouble();
    final y1 = (box.bottom / cellSize).floorToDouble();
    for (final v in [x0, x1, y0, y1]) {
      if (v.abs() >= _limit) {
        return const SdkFailure(
          kind: SdkErrorKind.validation,
          message: 'box is too far from the origin for this cellSize',
        );
      }
    }
    if ((x1 - x0 + 1) * (y1 - y0 + 1) > maxCellsPerBox) {
      return const SdkFailure(
        kind: SdkErrorKind.validation,
        message: 'box touches too many cells: use a larger cellSize',
      );
    }
    return SdkSuccess((x0.toInt(), y0.toInt(), x1.toInt(), y1.toInt()));
  }

  void _index(_Entry<K> e) {
    for (var y = e.y0; y <= e.y1; y++) {
      for (var x = e.x0; x <= e.x1; x++) {
        (_cells[_key(x, y)] ??= []).add(e);
      }
    }
  }

  void _unindex(_Entry<K> e) {
    for (var y = e.y0; y <= e.y1; y++) {
      for (var x = e.x0; x <= e.x1; x++) {
        final key = _key(x, y);
        final list = _cells[key]!;
        list.remove(e);
        if (list.isEmpty) _cells.remove(key);
      }
    }
  }

  /// Stores [box] under [id], adding the id or moving it if it is already
  /// there (a moved id keeps its place in result order). On a failure (see the
  /// limits above) nothing changes, an existing id keeps its old box.
  SdkResult<void> put(K id, CollisionBox box) {
    final range = _range(box);
    if (range is SdkFailure<(int, int, int, int)>) {
      return SdkFailure<void>(kind: range.kind, message: range.message);
    }
    final (x0, y0, x1, y1) = (range as SdkSuccess<(int, int, int, int)>).value;
    var e = _entries[id];
    if (e == null) {
      e = _Entry<K>(id, _nextSeq++);
      _entries[id] = e;
    } else {
      _unindex(e);
    }
    e
      ..box = box
      ..x0 = x0
      ..y0 = y0
      ..x1 = x1
      ..y1 = y1;
    _index(e);
    return const SdkSuccess<void>(null);
  }

  /// Removes [id]. Returns `false` when it was not stored.
  bool remove(K id) {
    final e = _entries.remove(id);
    if (e == null) return false;
    _unindex(e);
    return true;
  }

  /// Removes everything.
  void clear() {
    _entries.clear();
    _cells.clear();
  }

  /// The ids that MAY overlap [area]: every id whose box really overlaps it is
  /// included, plus possibly some that only share a cell with it. In the order
  /// the ids were first added. An [area] over the limits is a `validation`
  /// failure.
  SdkResult<List<K>> query(CollisionBox area) {
    final range = _range(area);
    if (range is SdkFailure<(int, int, int, int)>) {
      return SdkFailure<List<K>>(kind: range.kind, message: range.message);
    }
    final (x0, y0, x1, y1) = (range as SdkSuccess<(int, int, int, int)>).value;
    final found = <_Entry<K>>{};
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        final list = _cells[_key(x, y)];
        if (list != null) found.addAll(list);
      }
    }
    final sorted = found.toList()..sort((a, b) => a.seq.compareTo(b.seq));
    return SdkSuccess([for (final e in sorted) e.id]);
  }

  /// Every pair of ids whose boxes MAY overlap: all pairs that really overlap,
  /// plus possibly some that only share a cell. Each pair appears once, with
  /// the earlier-added id first, and the list is ordered by the first id then
  /// the second.
  List<(K, K)> pairs() {
    final found = <(int, int, _Entry<K>, _Entry<K>)>[];
    _cells.forEach((key, list) {
      for (var i = 0; i < list.length; i++) {
        for (var j = i + 1; j < list.length; j++) {
          final a = list[i].seq < list[j].seq ? list[i] : list[j];
          final b = identical(a, list[i]) ? list[j] : list[i];
          // Report the pair only in the first cell both boxes share, so a
          // pair that shares several cells is listed once.
          final cx = a.x0 > b.x0 ? a.x0 : b.x0;
          final cy = a.y0 > b.y0 ? a.y0 : b.y0;
          if (_key(cx, cy) == key) found.add((a.seq, b.seq, a, b));
        }
      }
    });
    found.sort((p, q) {
      final byFirst = p.$1.compareTo(q.$1);
      return byFirst != 0 ? byFirst : p.$2.compareTo(q.$2);
    });
    return [for (final (_, _, a, b) in found) (a.id, b.id)];
  }
}
