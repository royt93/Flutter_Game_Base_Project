import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';

const _saveKey = 'masyu_save_v1';
const _size = 5;
const _edgeCount = _size * (_size - 1);
const _hit = 32.0;

/// A small Masyu on [MasyuGenerator] and [Masyu.check]: tap the lines between
/// cells to draw one closed loop through the circles, then press Check.
class MasyuScreen extends StatefulWidget {
  const MasyuScreen({super.key, this.seed});

  final int? seed;

  @override
  State<MasyuScreen> createState() => _MasyuScreenState();
}

class _MasyuScreenState extends State<MasyuScreen> {
  late int _seed;
  late MasyuPuzzle _puzzle;
  late List<bool> _h;
  late List<bool> _v;
  late final VersionedJsonStore<Map<String, Object?>> _save;
  MasyuCheck? _report;

  (int, MasyuPuzzle) _generate(int seed) {
    for (var s = seed; ; s++) {
      final r = MasyuGenerator.generate(size: _size, seed: s);
      if (r is SdkSuccess<MasyuPuzzle>) return (s, r.value);
    }
  }

  int _newSeed() => widget.seed ?? Random().nextInt(0x7fffffff);

  static List<bool> _blank() => List<bool>.filled(_edgeCount, false);

  static bool _bits(Object? v) =>
      v is List && v.length == _edgeCount && v.every((b) => b == 0 || b == 1);

  @override
  void initState() {
    super.initState();
    _save = VersionedJsonStore<Map<String, Object?>>(
      storage: StorageService.to,
      key: _saveKey,
      schemaVersion: 1,
      toJson: (json) => json,
      fromJson: (json) => json,
      migrate: (_, json) => json,
    );
    final (seed0, puzzle0) = _generate(_newSeed());
    _seed = seed0;
    _puzzle = puzzle0;
    _h = _blank();
    _v = _blank();
    final saved = _save.load();
    final seed = saved?['seed'];
    final h = saved?['h'];
    final v = saved?['v'];
    if (seed is int && _bits(h) && _bits(v)) {
      final (used, puzzle) = _generate(seed);
      if (used == seed) {
        _seed = seed;
        _puzzle = puzzle;
        _h = [for (final b in h as List) b == 1];
        _v = [for (final b in v as List) b == 1];
      }
    }
  }

  // Only the resume point would be lost on write failure.
  void _persist() => unawaited(
    _save
        .save({
          'seed': _seed,
          'h': [for (final b in _h) b ? 1 : 0],
          'v': [for (final b in _v) b ? 1 : 0],
        })
        .catchError((Object _) {}),
  );

  MasyuEdges get _edges => MasyuEdges(
    Grid<bool>.generate(_size - 1, _size, (p) => _h[p.y * (_size - 1) + p.x]),
    Grid<bool>.generate(_size, _size - 1, (p) => _v[p.y * _size + p.x]),
  );

  MasyuCheck _verdict() =>
      (Masyu.check(size: _size, circles: _puzzle.circles, edges: _edges)
              as SdkSuccess<MasyuCheck>)
          .value;

  void _flip(List<bool> edges, int i) {
    setState(() {
      edges[i] = !edges[i];
      _report = null;
    });
    _persist();
  }

  void _restart() {
    final (seed, puzzle) = _generate(_newSeed());
    setState(() {
      _seed = seed;
      _puzzle = puzzle;
      _h = _blank();
      _v = _blank();
      _report = null;
    });
    _persist();
  }

  Widget _edge({
    required Key key,
    required Rect rect,
    required bool horizontal,
    required int row,
    required int col,
    required bool on,
    required VoidCallback onTap,
  }) {
    return Positioned.fromRect(
      rect: rect,
      child: Semantics(
        label: 'slither_edge'.trParams({
          'dir': (horizontal ? 'slither_h' : 'slither_v').tr,
          'row': '${row + 1}',
          'col': '${col + 1}',
          'state': (on ? 'slither_on' : 'slither_off').tr,
        }),
        button: true,
        selected: on,
        onTap: onTap,
        excludeSemantics: true,
        child: InkWell(
          key: key,
          onTap: onTap,
          child: Center(
            child: Container(
              width: horizontal ? rect.width - 4 : 6,
              height: horizontal ? 6 : rect.height - 4,
              decoration: BoxDecoration(
                color: on ? NeonTheme.ink : NeonTheme.inkSoft.withAlpha(50),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _circle(double unit, int x, int y, int kind, bool wrong) {
    final d = unit * 0.5;
    final black = kind == Masyu.black;
    return Positioned(
      left: _hit / 2 + x * unit - d / 2,
      top: _hit / 2 + y * unit - d / 2,
      width: d,
      height: d,
      child: Semantics(
        label: 'masyu_circle'.trParams({
          'kind': (black ? 'masyu_black' : 'masyu_white').tr,
          'row': '${y + 1}',
          'col': '${x + 1}',
        }),
        excludeSemantics: true,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: black ? NeonTheme.ink : NeonTheme.card,
              border: Border.all(
                color: wrong ? NeonTheme.magenta : NeonTheme.ink,
                width: wrong ? 4 : 2,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _board(double unit, Set<GridPoint> badCells, Set<GridPoint> wrong) {
    final side = unit * (_size - 1) + _hit;
    double at(int i) => _hit / 2 + i * unit;
    final children = <Widget>[];
    for (var y = 0; y < _size; y++) {
      for (var x = 0; x < _size - 1; x++) {
        final i = y * (_size - 1) + x;
        children.add(
          _edge(
            key: Key('masyuH$i'),
            rect: Rect.fromLTWH(at(x) + 10, at(y) - _hit / 2, unit - 20, _hit),
            horizontal: true,
            row: y,
            col: x,
            on: _h[i],
            onTap: () => _flip(_h, i),
          ),
        );
      }
    }
    for (var y = 0; y < _size - 1; y++) {
      for (var x = 0; x < _size; x++) {
        final i = y * _size + x;
        children.add(
          _edge(
            key: Key('masyuV$i'),
            rect: Rect.fromLTWH(at(x) - _hit / 2, at(y) + 10, _hit, unit - 20),
            horizontal: false,
            row: y,
            col: x,
            on: _v[i],
            onTap: () => _flip(_v, i),
          ),
        );
      }
    }
    for (var y = 0; y < _size; y++) {
      for (var x = 0; x < _size; x++) {
        final p = GridPoint(x, y);
        final kind = _puzzle.circles[p];
        if (kind != 0) {
          children.add(_circle(unit, x, y, kind, wrong.contains(p)));
        } else {
          children.add(
            Positioned(
              left: at(x) - 5,
              top: at(y) - 5,
              width: 10,
              height: 10,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: badCells.contains(p)
                        ? NeonTheme.orange
                        : NeonTheme.ink,
                  ),
                ),
              ),
            ),
          );
        }
      }
    }
    return SizedBox(
      key: const Key('masyuBoard'),
      width: side,
      height: side,
      child: Stack(children: children),
    );
  }

  Widget _message(String text, bool visible, Key key) => Visibility(
    visible: visible,
    maintainSize: true,
    maintainAnimation: true,
    maintainState: true,
    child: Text(
      text,
      key: visible ? key : null,
      textAlign: TextAlign.center,
      style: TextStyle(color: NeonTheme.ink, fontSize: 22),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final problems = report == null
        ? 0
        : report.badCells.length +
              report.wrongCircles.length +
              (report.loopCount == 1 ? 0 : 1);
    return Scaffold(
      body: NeonBg(
        child: SafeArea(
          child: Column(
            children: [
              NeonAppBar(title: 'masyu_title'.tr, onBack: Get.back),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    const pad = 16.0;
                    final unit = ((box.maxWidth - 2 * pad - _hit) / (_size - 1))
                        .clamp(44.0, 80.0)
                        .floorToDouble();
                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(pad),
                      child: Column(
                        children: [
                          Text(
                            'masyu_help'.tr,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: NeonTheme.ink),
                          ),
                          const SizedBox(height: 12),
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              _message(
                                'masyu_solved'.tr,
                                report?.isSolved == true,
                                const Key('masyuSolved'),
                              ),
                              _message(
                                'masyu_issues'.trParams({'n': '$problems'}),
                                report != null && !report.isSolved,
                                const Key('masyuIssues'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Center(
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: _board(
                                unit,
                                {...?report?.badCells},
                                {...?report?.wrongCircles},
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              CommonButton(
                                key: const Key('masyuCheck'),
                                label: 'masyu_check'.tr,
                                semanticLabel: 'masyu_check'.tr,
                                color: NeonTheme.teal,
                                onTap: () =>
                                    setState(() => _report = _verdict()),
                              ),
                              CommonButton(
                                key: const Key('masyuNew'),
                                label: 'masyu_new'.tr,
                                semanticLabel: 'masyu_new'.tr,
                                color: NeonTheme.magenta,
                                onTap: _restart,
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
