import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';

const _saveKey = 'slither_save_v1';
const _size = 4;
const _hCount = _size * (_size + 1);
const _dot = 12.0;
const _hit = 32.0;

/// A small Slitherlink on [SlitherlinkGenerator] and [Slitherlink.check]: tap
/// the lines between dots to draw one closed loop, then press Check.
class SlitherlinkScreen extends StatefulWidget {
  const SlitherlinkScreen({super.key, this.seed});

  final int? seed;

  @override
  State<SlitherlinkScreen> createState() => _SlitherlinkScreenState();
}

class _SlitherlinkScreenState extends State<SlitherlinkScreen> {
  late int _seed;
  late SlitherlinkPuzzle _puzzle;
  late List<bool> _h;
  late List<bool> _v;
  late final VersionedJsonStore<Map<String, Object?>> _save;
  SlitherlinkCheck? _report;

  (int, SlitherlinkPuzzle) _generate(int seed) {
    for (var s = seed; ; s++) {
      final r = SlitherlinkGenerator.generate(size: _size, seed: s);
      if (r is SdkSuccess<SlitherlinkPuzzle>) return (s, r.value);
    }
  }

  int _newSeed() => widget.seed ?? Random().nextInt(0x7fffffff);

  static List<bool> _blank(int n) => List<bool>.filled(n, false);

  static bool _bits(Object? v, int length) =>
      v is List && v.length == length && v.every((b) => b == 0 || b == 1);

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
    _h = _blank(_hCount);
    _v = _blank(_hCount);
    final saved = _save.load();
    final seed = saved?['seed'];
    final h = saved?['h'];
    final v = saved?['v'];
    if (seed is int && _bits(h, _hCount) && _bits(v, _hCount)) {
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

  SlitherlinkEdges get _edges => SlitherlinkEdges(
    Grid<bool>.generate(_size, _size + 1, (p) => _h[p.y * _size + p.x]),
    Grid<bool>.generate(_size + 1, _size, (p) => _v[p.y * (_size + 1) + p.x]),
  );

  SlitherlinkCheck _verdict() =>
      (Slitherlink.check(size: _size, clues: _puzzle.clues, edges: _edges)
              as SdkSuccess<SlitherlinkCheck>)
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
      _h = _blank(_hCount);
      _v = _blank(_hCount);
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
    final bar = horizontal ? Size(rect.width - 4, 6) : Size(6, rect.height - 4);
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
              width: bar.width,
              height: bar.height,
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

  Widget _board(double unit, Set<GridPoint> badDots, Set<GridPoint> wrong) {
    const pad = _hit / 2;
    final side = unit * _size + _hit;
    double at(int i) => pad + i * unit;
    final children = <Widget>[];
    for (var y = 0; y < _size; y++) {
      for (var x = 0; x < _size; x++) {
        final c = _puzzle.clues[GridPoint(x, y)];
        if (c < 0) continue;
        children.add(
          Positioned(
            left: at(x),
            top: at(y),
            width: unit,
            height: unit,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$c',
                  style: TextStyle(
                    fontSize: unit * 0.42,
                    fontWeight: FontWeight.bold,
                    color: wrong.contains(GridPoint(x, y))
                        ? NeonTheme.magenta
                        : NeonTheme.ink,
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }
    for (var y = 0; y <= _size; y++) {
      for (var x = 0; x < _size; x++) {
        final i = y * _size + x;
        children.add(
          _edge(
            key: Key('slitherH$i'),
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
    for (var y = 0; y < _size; y++) {
      for (var x = 0; x <= _size; x++) {
        final i = y * (_size + 1) + x;
        children.add(
          _edge(
            key: Key('slitherV$i'),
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
    for (var y = 0; y <= _size; y++) {
      for (var x = 0; x <= _size; x++) {
        children.add(
          Positioned(
            left: at(x) - _dot / 2,
            top: at(y) - _dot / 2,
            width: _dot,
            height: _dot,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: badDots.contains(GridPoint(x, y))
                      ? NeonTheme.orange
                      : NeonTheme.ink,
                ),
              ),
            ),
          ),
        );
      }
    }
    return SizedBox(
      key: const Key('slitherBoard'),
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
        : report.badVertices.length +
              report.wrongClues.length +
              (report.loopCount == 1 ? 0 : 1);
    return Scaffold(
      body: NeonBg(
        child: SafeArea(
          child: Column(
            children: [
              NeonAppBar(title: 'slither_title'.tr, onBack: Get.back),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    const pad = 16.0;
                    final unit = ((box.maxWidth - 2 * pad - _hit) / _size)
                        .clamp(44.0, 76.0)
                        .floorToDouble();
                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(pad),
                      child: Column(
                        children: [
                          Text(
                            'slither_help'.tr,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: NeonTheme.ink),
                          ),
                          const SizedBox(height: 12),
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              _message(
                                'slither_solved'.tr,
                                report?.isSolved == true,
                                const Key('slitherSolved'),
                              ),
                              _message(
                                'slither_issues'.trParams({'n': '$problems'}),
                                report != null && !report.isSolved,
                                const Key('slitherIssues'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Center(
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: _board(
                                unit,
                                {...?report?.badVertices},
                                {...?report?.wrongClues},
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
                                key: const Key('slitherCheck'),
                                label: 'slither_check'.tr,
                                semanticLabel: 'slither_check'.tr,
                                color: NeonTheme.teal,
                                onTap: () =>
                                    setState(() => _report = _verdict()),
                              ),
                              CommonButton(
                                key: const Key('slitherNew'),
                                label: 'slither_new'.tr,
                                semanticLabel: 'slither_new'.tr,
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
