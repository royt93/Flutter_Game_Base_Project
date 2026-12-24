import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';

const _saveKey = 'kenken_save_v1';
const _size = 4;

/// A small KenKen on [KenKenGenerator] and [KenKen.check]: pick a cell, press a
/// digit, then press Check. The screen only draws and routes taps; the puzzle,
/// its one solution and the verdict come from the kit.
class KenKenScreen extends StatefulWidget {
  const KenKenScreen({super.key, this.seed});

  final int? seed;

  @override
  State<KenKenScreen> createState() => _KenKenScreenState();
}

class _KenKenScreenState extends State<KenKenScreen> {
  late int _seed;
  late KenKenPuzzle _puzzle;
  late List<int> _cells;
  late final VersionedJsonStore<Map<String, Object?>> _save;
  int? _selected;
  KenKenCheck? _report; // null before Check and after any edit

  // The first seed from [seed] on that makes a puzzle (practically the first).
  (int, KenKenPuzzle) _generate(int seed) {
    for (var s = seed; ; s++) {
      final r = KenKenGenerator.generate(size: _size, seed: s);
      if (r is SdkSuccess<KenKenPuzzle>) return (s, r.value);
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
    _cells = List.filled(_size * _size, 0);
    final saved = _save.load();
    final seed = saved?['seed'];
    final board = saved?['board'];
    if (seed is int &&
        board is List &&
        board.length == _size * _size &&
        board.every((v) => v is int && v >= 0 && v <= _size)) {
      final (used, puzzle) = _generate(seed);
      // Only a save of exactly this puzzle is resumed.
      if (used == seed) {
        _seed = seed;
        _puzzle = puzzle;
        _cells = board.cast<int>().toList();
      }
    }
  }

  // A failed write only loses the resume point, so it is not worth crashing for.
  void _persist() => unawaited(
    _save.save({'seed': _seed, 'board': _cells}).catchError((Object _) {}),
  );

  Grid<int> get _grid =>
      Grid<int>.generate(_size, _size, (p) => _cells[p.y * _size + p.x]);

  KenKenCheck _verdict() =>
      (KenKen.check(size: _size, cages: _puzzle.cages, board: _grid)
              as SdkSuccess<KenKenCheck>)
          .value;

  void _enter(int value) {
    final i = _selected;
    if (i == null || _cells[i] == value) return;
    setState(() {
      _cells[i] = value;
      _report = null;
    });
    _persist();
  }

  void _restart() {
    final (seed, puzzle) = _generate(_newSeed());
    setState(() {
      _seed = seed;
      _puzzle = puzzle;
      _cells = List.filled(_size * _size, 0);
      _selected = null;
      _report = null;
    });
    _persist();
  }

  int _cageIndexOf(int cell) => _puzzle.cages.indexWhere(
    (c) => c.cells.any((p) => p.y * _size + p.x == cell),
  );

  String _symbol(KenKenOperation op) => switch (op) {
    KenKenOperation.given => '',
    KenKenOperation.add => '+',
    KenKenOperation.subtract => '−',
    KenKenOperation.multiply => '×',
    KenKenOperation.divide => '÷',
  };

  Widget _cell(int i, double size, Set<int> conflicts, Set<int> brokenCages) {
    final x = i % _size, y = i ~/ _size;
    final cageIndex = _cageIndexOf(i);
    final cage = _puzzle.cages[cageIndex];
    bool sameCage(int nx, int ny) =>
        nx >= 0 &&
        ny >= 0 &&
        nx < _size &&
        ny < _size &&
        _cageIndexOf(ny * _size + nx) == cageIndex;
    BorderSide side(bool same) => same
        ? BorderSide(color: NeonTheme.inkSoft.withAlpha(60), width: 0.5)
        : BorderSide(color: NeonTheme.ink, width: 3);
    final isFirst = cage.cells.map((p) => p.y * _size + p.x).reduce(min) == i;
    final value = _cells[i];
    final selected = _selected == i;
    final conflict = conflicts.contains(i);
    final broken = brokenCages.contains(cageIndex);
    final cageText = 'kenken_cage'.trParams({
      'op': 'kenken_op_${cage.operation.name}'.tr,
      'target': '${cage.target}',
    });
    final valueText = value == 0 ? 'sudoku_empty'.tr : '$value';
    final state = [
      conflict ? 'sudoku_conflict'.trParams({'n': valueText}) : valueText,
      cageText,
    ].join(', ');
    return Semantics(
      label: 'mine_cell'.trParams({
        'row': '${y + 1}',
        'col': '${x + 1}',
        'state': state,
      }),
      button: true,
      selected: selected,
      onTap: () => setState(() => _selected = i),
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: Material(
          color: selected
              ? NeonTheme.cyan
              : (conflict ? NeonTheme.orange : NeonTheme.cardAlt),
          child: InkWell(
            key: Key('kenkenCell$i'),
            onTap: () => setState(() => _selected = i),
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  top: side(sameCage(x, y - 1)),
                  bottom: side(sameCage(x, y + 1)),
                  left: side(sameCage(x - 1, y)),
                  right: side(sameCage(x + 1, y)),
                ),
              ),
              child: Stack(
                children: [
                  if (isFirst)
                    Positioned(
                      left: 4,
                      top: 2,
                      child: Text(
                        '${cage.target}${_symbol(cage.operation)}',
                        style: TextStyle(
                          fontSize: size * 0.22,
                          fontWeight: FontWeight.bold,
                          decoration: broken ? TextDecoration.underline : null,
                          color: broken ? NeonTheme.magenta : NeonTheme.ink,
                        ),
                      ),
                    ),
                  Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        value == 0 ? '' : '$value',
                        style: TextStyle(
                          fontSize: size * 0.5,
                          fontWeight: FontWeight.w600,
                          decoration: conflict
                              ? TextDecoration.underline
                              : null,
                          color: NeonTheme.ink,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _key(String key, String label, VoidCallback onTap) => Semantics(
    label: label,
    button: true,
    onTap: onTap,
    excludeSemantics: true,
    child: SizedBox(
      width: 48,
      height: 48,
      child: Material(
        color: NeonTheme.teal,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          key: Key(key),
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Center(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    ),
  );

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
        : report.conflicts.length + report.brokenCages.length;
    final conflicts = {
      for (final p in report?.conflicts ?? const <GridPoint>[])
        p.y * _size + p.x,
    };
    final broken = {...?report?.brokenCages};
    return Scaffold(
      body: NeonBg(
        child: SafeArea(
          child: Column(
            children: [
              NeonAppBar(title: 'kenken_title'.tr, onBack: Get.back),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    const pad = 16.0;
                    final size = ((box.maxWidth - 2 * pad) / _size)
                        .clamp(40.0, 76.0)
                        .floorToDouble();
                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(pad),
                      child: Column(
                        children: [
                          Text(
                            'kenken_help'.tr,
                            style: TextStyle(color: NeonTheme.ink),
                          ),
                          const SizedBox(height: 12),
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              _message(
                                'kenken_solved'.tr,
                                report?.isSolved ?? false,
                                const Key('kenkenSolved'),
                              ),
                              _message(
                                'kenken_issues'.trParams({'n': '$problems'}),
                                report != null && !report.isSolved,
                                const Key('kenkenIssues'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Center(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: Column(
                                  key: const Key('kenkenBoard'),
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    for (var y = 0; y < _size; y++)
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          for (var x = 0; x < _size; x++)
                                            _cell(
                                              y * _size + x,
                                              size,
                                              conflicts,
                                              broken,
                                            ),
                                        ],
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              for (var d = 1; d <= _size; d++)
                                _key('kenkenKey$d', '$d', () => _enter(d)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            alignment: WrapAlignment.center,
                            children: [
                              CommonButton(
                                key: const Key('kenkenErase'),
                                label: 'sudoku_erase'.tr,
                                color: NeonTheme.cyan,
                                onTap: () => _enter(0),
                              ),
                              CommonButton(
                                key: const Key('kenkenCheck'),
                                label: 'nono_check'.tr,
                                color: NeonTheme.magenta,
                                onTap: () =>
                                    setState(() => _report = _verdict()),
                              ),
                              CommonButton(
                                key: const Key('kenkenNew'),
                                label: 'merge_new_game'.tr,
                                color: NeonTheme.teal,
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
