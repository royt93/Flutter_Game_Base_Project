import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';

const _saveKey = 'nurikabe_save_v1';
const _size = 5;

/// A small Nurikabe on [NurikabeGenerator] and [Nurikabe.check]: tap a cell
/// without a number to shade it as sea, then press Check.
class NurikabeScreen extends StatefulWidget {
  const NurikabeScreen({super.key, this.seed});

  final int? seed;

  @override
  State<NurikabeScreen> createState() => _NurikabeScreenState();
}

class _NurikabeScreenState extends State<NurikabeScreen> {
  late int _seed;
  late NurikabePuzzle _puzzle;
  late List<bool> _sea;
  late final VersionedJsonStore<Map<String, Object?>> _save;
  NurikabeCheck? _report;

  (int, NurikabePuzzle) _generate(int seed) {
    for (var s = seed; ; s++) {
      final r = NurikabeGenerator.generate(size: _size, seed: s);
      if (r is SdkSuccess<NurikabePuzzle>) return (s, r.value);
    }
  }

  int _newSeed() => widget.seed ?? Random().nextInt(0x7fffffff);

  static bool _numbered(NurikabePuzzle p, int i) =>
      p.clues[GridPoint(i % _size, i ~/ _size)] > 0;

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
    _sea = List<bool>.filled(_size * _size, false);
    final saved = _save.load();
    final seed = saved?['seed'];
    final board = saved?['sea'];
    if (seed is int &&
        board is List &&
        board.length == _size * _size &&
        board.every((v) => v == 0 || v == 1)) {
      final (used, puzzle) = _generate(seed);
      final cells = [for (final v in board) v == 1];
      if (used == seed &&
          [
            for (var i = 0; i < cells.length; i++)
              if (cells[i] && _numbered(puzzle, i)) i,
          ].isEmpty) {
        _seed = seed;
        _puzzle = puzzle;
        _sea = cells;
      }
    }
  }

  // Only the resume point would be lost on write failure.
  void _persist() => unawaited(
    _save
        .save({
          'seed': _seed,
          'sea': [for (final s in _sea) s ? 1 : 0],
        })
        .catchError((Object _) {}),
  );

  NurikabeCheck _verdict() =>
      (Nurikabe.check(
                size: _size,
                clues: _puzzle.clues,
                sea: Grid<bool>.generate(
                  _size,
                  _size,
                  (p) => _sea[p.y * _size + p.x],
                ),
              )
              as SdkSuccess<NurikabeCheck>)
          .value;

  void _toggle(int i) {
    if (_numbered(_puzzle, i)) return;
    setState(() {
      _sea[i] = !_sea[i];
      _report = null;
    });
    _persist();
  }

  void _restart() {
    final (seed, puzzle) = _generate(_newSeed());
    setState(() {
      _seed = seed;
      _puzzle = puzzle;
      _sea = List<bool>.filled(_size * _size, false);
      _report = null;
    });
    _persist();
  }

  Widget _cell(int i, double size, Set<int> pools, Set<int> wrong) {
    final x = i % _size, y = i ~/ _size;
    final clue = _puzzle.clues[GridPoint(x, y)];
    final sea = _sea[i];
    final flagged = pools.contains(i) || wrong.contains(i);
    final state = clue > 0 ? '$clue' : (sea ? 'nuri_sea'.tr : 'nuri_land'.tr);
    return Semantics(
      label: 'mine_cell'.trParams({
        'row': '${y + 1}',
        'col': '${x + 1}',
        'state': state,
      }),
      button: clue == 0,
      selected: sea,
      onTap: clue > 0 ? null : () => _toggle(i),
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: Material(
          color: sea
              ? (flagged ? NeonTheme.magenta : NeonTheme.ink)
              : (flagged ? NeonTheme.orange : NeonTheme.cardAlt),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: NeonTheme.inkSoft, width: 1.5),
          ),
          child: InkWell(
            key: Key('nuriCell$i'),
            onTap: clue > 0 ? null : () => _toggle(i),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  clue > 0 ? '$clue' : '',
                  style: TextStyle(
                    fontSize: size * 0.5,
                    fontWeight: FontWeight.bold,
                    color: NeonTheme.ink,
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
    final pools = {
      for (final p in [...?report?.pools]) p.y * _size + p.x,
    };
    final wrong = {
      for (final p in [...?report?.wrongIslands, ...?report?.splitSea])
        p.y * _size + p.x,
    };
    final problems = report == null
        ? 0
        : report.pools.length +
              report.wrongIslands.length +
              report.splitSea.length;
    return Scaffold(
      body: NeonBg(
        child: SafeArea(
          child: Column(
            children: [
              NeonAppBar(title: 'nuri_title'.tr, onBack: Get.back),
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
                            'nuri_help'.tr,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: NeonTheme.ink),
                          ),
                          const SizedBox(height: 12),
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              _message(
                                'nuri_solved'.tr,
                                report?.isSolved == true,
                                const Key('nuriSolved'),
                              ),
                              _message(
                                'nuri_issues'.trParams({'n': '$problems'}),
                                report != null && !report.isSolved,
                                const Key('nuriIssues'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Center(
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: Column(
                                key: const Key('nuriBoard'),
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (var y = 0; y < _size; y++) ...[
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        for (var x = 0; x < _size; x++) ...[
                                          _cell(
                                            y * _size + x,
                                            unit,
                                            pools,
                                            wrong,
                                          ),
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
                                key: const Key('nuriCheck'),
                                label: 'nuri_check'.tr,
                                semanticLabel: 'nuri_check'.tr,
                                color: NeonTheme.teal,
                                onTap: () =>
                                    setState(() => _report = _verdict()),
                              ),
                              CommonButton(
                                key: const Key('nuriNew'),
                                label: 'nuri_new'.tr,
                                semanticLabel: 'nuri_new'.tr,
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
