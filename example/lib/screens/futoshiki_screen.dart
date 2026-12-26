import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';

const _saveKey = 'futo_save_v1';
const _size = 4;

/// A small Futoshiki on [FutoshikiGenerator] and [Futoshiki.check]: pick a
/// cell, enter 1..4, then press Check.
class FutoshikiScreen extends StatefulWidget {
  const FutoshikiScreen({super.key, this.seed});

  final int? seed;

  @override
  State<FutoshikiScreen> createState() => _FutoshikiScreenState();
}

class _FutoshikiScreenState extends State<FutoshikiScreen> {
  late int _seed;
  late FutoshikiPuzzle _puzzle;
  late List<int> _cells;
  late final VersionedJsonStore<Map<String, Object?>> _save;
  int? _selected;
  FutoshikiCheck? _report;

  (int, FutoshikiPuzzle) _generate(int seed) {
    for (var s = seed; ; s++) {
      final r = FutoshikiGenerator.generate(size: _size, seed: s);
      if (r is SdkSuccess<FutoshikiPuzzle>) return (s, r.value);
    }
  }

  int _newSeed() => widget.seed ?? Random().nextInt(0x7fffffff);

  List<int> _flatGivens(FutoshikiPuzzle puzzle) => [
    for (var y = 0; y < _size; y++)
      for (var x = 0; x < _size; x++) puzzle.givens[GridPoint(x, y)],
  ];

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
    _cells = _flatGivens(puzzle0);
    final saved = _save.load();
    final seed = saved?['seed'];
    final board = saved?['board'];
    if (seed is int &&
        board is List &&
        board.length == _size * _size &&
        board.every((v) => v is int && v >= 0 && v <= _size)) {
      final (used, puzzle) = _generate(seed);
      final givens = _flatGivens(puzzle);
      var ok = used == seed;
      for (var i = 0; ok && i < givens.length; i++) {
        if (givens[i] != 0 && board[i] != givens[i]) ok = false;
      }
      if (ok) {
        _seed = seed;
        _puzzle = puzzle;
        _cells = board.cast<int>().toList();
      }
    }
  }

  // Only the resume point would be lost on write failure.
  void _persist() => unawaited(
    _save.save({'seed': _seed, 'board': _cells}).catchError((Object _) {}),
  );

  bool _isGiven(int i) => _puzzle.givens[GridPoint(i % _size, i ~/ _size)] != 0;

  Grid<int> get _grid =>
      Grid<int>.generate(_size, _size, (p) => _cells[p.y * _size + p.x]);

  FutoshikiCheck _verdict() =>
      (Futoshiki.check(
                size: _size,
                givens: _puzzle.givens,
                constraints: _puzzle.constraints,
                board: _grid,
              )
              as SdkSuccess<FutoshikiCheck>)
          .value;

  void _enter(int value) {
    final i = _selected;
    if (i == null || _isGiven(i) || _cells[i] == value) return;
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
      _cells = _flatGivens(puzzle);
      _selected = null;
      _report = null;
    });
    _persist();
  }

  ({String symbol, bool broken})? _signBetween(
    GridPoint a,
    GridPoint b,
    Set<int> brokenIndexes,
  ) {
    final horizontal = a.y == b.y;
    for (var k = 0; k < _puzzle.constraints.length; k++) {
      final c = _puzzle.constraints[k];
      if (c.greater == a && c.lesser == b) {
        return (
          symbol: horizontal ? '>' : 'v',
          broken: brokenIndexes.contains(k),
        );
      }
      if (c.greater == b && c.lesser == a) {
        return (
          symbol: horizontal ? '<' : '^',
          broken: brokenIndexes.contains(k),
        );
      }
    }
    return null;
  }

  Widget _cell(int i, double size, Set<int> conflicts) {
    final x = i % _size, y = i ~/ _size;
    final given = _isGiven(i);
    final value = _cells[i];
    final selected = _selected == i;
    final conflict = conflicts.contains(i);
    final valueText = value == 0 ? 'sudoku_empty'.tr : '$value';
    final state = [
      conflict ? 'sudoku_conflict'.trParams({'n': valueText}) : valueText,
      if (given) 'sudoku_given'.tr,
    ].join(', ');
    return Semantics(
      label: 'mine_cell'.trParams({
        'row': '${y + 1}',
        'col': '${x + 1}',
        'state': state,
      }),
      button: true,
      selected: selected,
      onTap: given ? null : () => setState(() => _selected = i),
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: Material(
          color: selected
              ? NeonTheme.cyan
              : (conflict
                    ? NeonTheme.orange
                    : (given ? NeonTheme.card : NeonTheme.cardAlt)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: selected ? NeonTheme.ink : NeonTheme.inkSoft,
              width: selected ? 2.5 : 1.5,
            ),
          ),
          child: InkWell(
            key: Key('futoCell$i'),
            onTap: given ? null : () => setState(() => _selected = i),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value == 0 ? '' : '$value',
                  style: TextStyle(
                    fontSize: size * 0.5,
                    fontWeight: given ? FontWeight.bold : FontWeight.w600,
                    decoration: conflict ? TextDecoration.underline : null,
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

  Widget _signBox(
    ({String symbol, bool broken})? sign,
    double width,
    double height,
  ) => SizedBox(
    width: width,
    height: height,
    child: Center(
      child: sign == null
          ? null
          : Text(
              sign.symbol,
              style: TextStyle(
                fontSize: min(width, height) * 0.72,
                fontWeight: FontWeight.bold,
                color: sign.broken ? NeonTheme.magenta : NeonTheme.ink,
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
        : report.conflicts.length +
              report.brokenConstraints.length +
              report.givenMismatches.length;
    final conflicts = {
      for (final p in report?.conflicts ?? const <GridPoint>[])
        p.y * _size + p.x,
    };
    final broken = {...?report?.brokenConstraints};
    return Scaffold(
      body: NeonBg(
        child: SafeArea(
          child: Column(
            children: [
              NeonAppBar(title: 'futo_title'.tr, onBack: Get.back),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    const pad = 16.0;
                    final unit = ((box.maxWidth - 2 * pad) / (_size + 1.2))
                        .clamp(36.0, 68.0)
                        .floorToDouble();
                    final gap = (unit * 0.36).clamp(14.0, 26.0).floorToDouble();
                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(pad),
                      child: Column(
                        children: [
                          Text(
                            'futo_help'.tr,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: NeonTheme.ink),
                          ),
                          const SizedBox(height: 12),
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              _message(
                                'futo_solved'.tr,
                                report?.isSolved == true,
                                const Key('futoSolved'),
                              ),
                              _message(
                                'futo_issues'.trParams({'n': '$problems'}),
                                report != null && !report.isSolved,
                                const Key('futoIssues'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Center(
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: Column(
                                key: const Key('futoBoard'),
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (var y = 0; y < _size; y++) ...[
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        for (var x = 0; x < _size; x++) ...[
                                          _cell(y * _size + x, unit, conflicts),
                                          if (x + 1 < _size)
                                            _signBox(
                                              _signBetween(
                                                GridPoint(x, y),
                                                GridPoint(x + 1, y),
                                                broken,
                                              ),
                                              gap,
                                              unit,
                                            ),
                                        ],
                                      ],
                                    ),
                                    if (y + 1 < _size)
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          for (var x = 0; x < _size; x++) ...[
                                            _signBox(
                                              _signBetween(
                                                GridPoint(x, y),
                                                GridPoint(x, y + 1),
                                                broken,
                                              ),
                                              unit,
                                              gap,
                                            ),
                                            if (x + 1 < _size)
                                              SizedBox(width: gap, height: gap),
                                          ],
                                        ],
                                      ),
                                  ],
                                ],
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
                                CommonButton(
                                  key: Key('futoKey$d'),
                                  label: '$d',
                                  semanticLabel: '$d',
                                  color: NeonTheme.cyan,
                                  onTap: () => _enter(d),
                                ),
                              CommonButton(
                                key: const Key('futoErase'),
                                label: 'sudoku_erase'.tr,
                                semanticLabel: 'sudoku_erase'.tr,
                                color: NeonTheme.orange,
                                onTap: () => _enter(0),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              CommonButton(
                                key: const Key('futoCheck'),
                                label: 'futo_check'.tr,
                                semanticLabel: 'futo_check'.tr,
                                color: NeonTheme.teal,
                                onTap: () =>
                                    setState(() => _report = _verdict()),
                              ),
                              CommonButton(
                                key: const Key('futoNew'),
                                label: 'futo_new'.tr,
                                semanticLabel: 'futo_new'.tr,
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
