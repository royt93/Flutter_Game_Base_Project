import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';

const _saveKey = 'hitori_save_v1';
const _size = 5;

/// A small Hitori on [HitoriGenerator] and [Hitori.check]: tap a cell to
/// shade or clear it, then press Check.
class HitoriScreen extends StatefulWidget {
  const HitoriScreen({super.key, this.seed});

  final int? seed;

  @override
  State<HitoriScreen> createState() => _HitoriScreenState();
}

class _HitoriScreenState extends State<HitoriScreen> {
  late int _seed;
  late HitoriPuzzle _puzzle;
  late List<bool> _shaded;
  late final VersionedJsonStore<Map<String, Object?>> _save;
  HitoriCheck? _report;

  (int, HitoriPuzzle) _generate(int seed) {
    for (var s = seed; ; s++) {
      final r = HitoriGenerator.generate(size: _size, seed: s);
      if (r is SdkSuccess<HitoriPuzzle>) return (s, r.value);
    }
  }

  int _newSeed() => widget.seed ?? Random().nextInt(0x7fffffff);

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
    _shaded = List<bool>.filled(_size * _size, false);
    final saved = _save.load();
    final seed = saved?['seed'];
    final board = saved?['shaded'];
    if (seed is int &&
        board is List &&
        board.length == _size * _size &&
        board.every((v) => v == 0 || v == 1)) {
      final (used, puzzle) = _generate(seed);
      if (used == seed) {
        _seed = seed;
        _puzzle = puzzle;
        _shaded = [for (final v in board) v == 1];
      }
    }
  }

  // Only the resume point would be lost on write failure.
  void _persist() => unawaited(
    _save
        .save({
          'seed': _seed,
          'shaded': [for (final s in _shaded) s ? 1 : 0],
        })
        .catchError((Object _) {}),
  );

  int _number(int i) => _puzzle.numbers[GridPoint(i % _size, i ~/ _size)];

  HitoriCheck _verdict() =>
      (Hitori.check(
                size: _size,
                numbers: _puzzle.numbers,
                shaded: Grid<bool>.generate(
                  _size,
                  _size,
                  (p) => _shaded[p.y * _size + p.x],
                ),
              )
              as SdkSuccess<HitoriCheck>)
          .value;

  void _toggle(int i) {
    setState(() {
      _shaded[i] = !_shaded[i];
      _report = null;
    });
    _persist();
  }

  void _restart() {
    final (seed, puzzle) = _generate(_newSeed());
    setState(() {
      _seed = seed;
      _puzzle = puzzle;
      _shaded = List<bool>.filled(_size * _size, false);
      _report = null;
    });
    _persist();
  }

  Widget _cell(int i, double size, Set<int> bad) {
    final x = i % _size, y = i ~/ _size;
    final shaded = _shaded[i];
    final flagged = bad.contains(i);
    final state = [
      flagged
          ? 'sudoku_conflict'.trParams({'n': '${_number(i)}'})
          : '${_number(i)}',
      if (shaded) 'hitori_shaded'.tr,
    ].join(', ');
    return Semantics(
      label: 'mine_cell'.trParams({
        'row': '${y + 1}',
        'col': '${x + 1}',
        'state': state,
      }),
      button: true,
      selected: shaded,
      onTap: () => _toggle(i),
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: Material(
          color: shaded
              ? (flagged ? NeonTheme.magenta : NeonTheme.ink)
              : (flagged ? NeonTheme.orange : NeonTheme.cardAlt),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: NeonTheme.inkSoft, width: 1.5),
          ),
          child: InkWell(
            key: Key('hitoriCell$i'),
            onTap: () => _toggle(i),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${_number(i)}',
                  style: TextStyle(
                    fontSize: size * 0.5,
                    fontWeight: FontWeight.w600,
                    color: shaded ? NeonTheme.card : NeonTheme.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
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
    final bad = <int>{
      for (final p in [
        ...?report?.duplicates,
        ...?report?.adjacentShaded,
        ...?report?.disconnected,
      ])
        p.y * _size + p.x,
    };
    final problems = report == null
        ? 0
        : report.duplicates.length +
              report.adjacentShaded.length +
              report.disconnected.length;
    return Scaffold(
      body: NeonBg(
        child: SafeArea(
          child: Column(
            children: [
              NeonAppBar(title: 'hitori_title'.tr, onBack: Get.back),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    const pad = 16.0;
                    final unit =
                        ((box.maxWidth - 2 * pad - (_size - 1) * 4) / _size)
                            .clamp(36.0, 64.0)
                            .floorToDouble();
                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(pad),
                      child: Column(
                        children: [
                          Text(
                            'hitori_help'.tr,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: NeonTheme.ink),
                          ),
                          const SizedBox(height: 12),
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              _message(
                                'hitori_solved'.tr,
                                report?.isSolved == true,
                                const Key('hitoriSolved'),
                              ),
                              _message(
                                'hitori_issues'.trParams({'n': '$problems'}),
                                report != null && !report.isSolved,
                                const Key('hitoriIssues'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Center(
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: Column(
                                key: const Key('hitoriBoard'),
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (var y = 0; y < _size; y++) ...[
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        for (var x = 0; x < _size; x++) ...[
                                          _cell(y * _size + x, unit, bad),
                                          if (x + 1 < _size)
                                            const SizedBox(width: 4),
                                        ],
                                      ],
                                    ),
                                    if (y + 1 < _size)
                                      const SizedBox(height: 4),
                                  ],
                                ],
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
                                key: const Key('hitoriCheck'),
                                label: 'hitori_check'.tr,
                                semanticLabel: 'hitori_check'.tr,
                                color: NeonTheme.teal,
                                onTap: () =>
                                    setState(() => _report = _verdict()),
                              ),
                              CommonButton(
                                key: const Key('hitoriNew'),
                                label: 'hitori_new'.tr,
                                semanticLabel: 'hitori_new'.tr,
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
