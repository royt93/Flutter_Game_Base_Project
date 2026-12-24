import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';

const _saveKey = 'sudoku_save_v1';
const _givens = 40;

/// A small Sudoku on [SudokuGenerator], [Sudoku.conflicts] and
/// [Sudoku.nextHint]: pick a cell, press a digit. The screen only draws and
/// routes taps; the puzzle, its answer and the checks come from the kit.
class SudokuScreen extends StatefulWidget {
  const SudokuScreen({super.key, this.seed});

  final int? seed;

  @override
  State<SudokuScreen> createState() => _SudokuScreenState();
}

class _SudokuScreenState extends State<SudokuScreen> {
  late int _seed;
  late SudokuPuzzle _puzzle;
  late List<int> _cells;
  late List<int> _given;
  late final VersionedJsonStore<Map<String, Object?>> _save;
  int? _selected;
  bool _noHint = false;

  SudokuPuzzle _generate(int seed) =>
      (SudokuGenerator.generate(seed: seed, givens: _givens)
              as SdkSuccess<SudokuPuzzle>)
          .value;

  List<int> _flat(Grid<int> g) => [
    for (var y = 0; y < 9; y++)
      for (var x = 0; x < 9; x++) g[GridPoint(x, y)],
  ];

  Grid<int> get _grid => Grid<int>.generate(9, 9, (p) => _cells[p.y * 9 + p.x]);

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
    _seed = _newSeed();
    _puzzle = _generate(_seed);
    _given = _flat(_puzzle.puzzle);
    _cells = List.of(_given);
    final saved = _save.load();
    final seed = saved?['seed'];
    final board = saved?['board'];
    if (seed is int && board is List && board.length == 81) {
      final candidate = _generate(seed);
      final givens = _flat(candidate.puzzle);
      var ok = true;
      for (var i = 0; i < 81; i++) {
        final v = board[i];
        if (v is! int || v < 0 || v > 9 || (givens[i] != 0 && v != givens[i])) {
          ok = false;
          break;
        }
      }
      if (ok) {
        _seed = seed;
        _puzzle = candidate;
        _given = givens;
        _cells = board.cast<int>().toList();
      }
    }
  }

  // A failed write only loses the resume point, so it is not worth crashing for.
  void _persist() => unawaited(
    _save.save({'seed': _seed, 'board': _cells}).catchError((Object _) {}),
  );

  bool _isGiven(int i) => _given[i] != 0;

  Set<int> get _conflicting => {
    for (final p
        in (Sudoku.conflicts(_grid) as SdkSuccess<List<GridPoint>>).value)
      p.y * 9 + p.x,
  };

  bool get _solved {
    final answer = _flat(_puzzle.solution);
    for (var i = 0; i < 81; i++) {
      if (_cells[i] != answer[i]) return false;
    }
    return true;
  }

  void _enter(int value) {
    final i = _selected;
    if (i == null || _isGiven(i) || _solved || _cells[i] == value) return;
    setState(() {
      _cells[i] = value;
      _noHint = false;
    });
    _persist();
  }

  void _hint() {
    if (_solved) return;
    final r = Sudoku.nextHint(_grid);
    final hint = r.value;
    setState(() {
      if (hint == null) {
        _noHint = true;
        return;
      }
      final i = hint.cell.y * 9 + hint.cell.x;
      _cells[i] = hint.value;
      _selected = i;
    });
    if (!_noHint) _persist();
  }

  void _restart() {
    setState(() {
      _seed = _newSeed();
      _puzzle = _generate(_seed);
      _given = _flat(_puzzle.puzzle);
      _cells = List.of(_given);
      _selected = null;
      _noHint = false;
    });
    _persist();
  }

  Widget _cell(int i, double size, Set<int> conflicts) {
    final value = _cells[i];
    final given = _isGiven(i);
    final conflict = conflicts.contains(i);
    final selected = _selected == i;
    final state = value == 0
        ? 'sudoku_empty'.tr
        : (given
                  ? 'sudoku_given'
                  : (conflict ? 'sudoku_conflict' : 'sudoku_value'))
              .trParams({'n': '$value'});
    // Thicker gaps between the 3 x 3 boxes.
    final x = i % 9, y = i ~/ 9;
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
      child: Padding(
        padding: EdgeInsets.only(
          left: x % 3 == 0 && x != 0 ? 3 : 0,
          top: y % 3 == 0 && y != 0 ? 3 : 0,
        ),
        child: SizedBox.square(
          dimension: size,
          child: Padding(
            padding: const EdgeInsets.all(1),
            child: Material(
              color: selected
                  ? NeonTheme.cyan
                  : (conflict
                        ? NeonTheme.orange
                        : (given ? NeonTheme.card : NeonTheme.cardAlt)),
              borderRadius: BorderRadius.circular(4),
              child: InkWell(
                key: Key('sudokuCell$i'),
                borderRadius: BorderRadius.circular(4),
                onTap: () => setState(() => _selected = i),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      value == 0 ? '' : '$value',
                      style: TextStyle(
                        fontSize: size * 0.55,
                        fontWeight: given ? FontWeight.w900 : FontWeight.w500,
                        decoration: conflict ? TextDecoration.underline : null,
                        color: NeonTheme.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _key(
    String key,
    String label,
    VoidCallback onTap, {
    String? semantic,
  }) {
    return Semantics(
      label: semantic ?? label,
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
  }

  @override
  Widget build(BuildContext context) {
    final conflicts = _conflicting;
    final solved = _solved;
    return Scaffold(
      body: NeonBg(
        child: SafeArea(
          child: Column(
            children: [
              NeonAppBar(title: 'sudoku_title'.tr, onBack: Get.back),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    const pad = 16.0;
                    final size = ((box.maxWidth - 2 * pad - 6) / 9)
                        .clamp(24.0, 48.0)
                        .floorToDouble();
                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(pad),
                      child: Column(
                        children: [
                          Text(
                            'sudoku_help'.tr,
                            style: TextStyle(color: NeonTheme.ink),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'sudoku_conflicts'.trParams({
                              'n': '${conflicts.length}',
                            }),
                            key: const Key('sudokuConflicts'),
                            style: TextStyle(color: NeonTheme.ink),
                          ),
                          // Both messages are laid out, one hidden, so the board
                          // does not move when either shows up.
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              Visibility(
                                visible: solved,
                                maintainSize: true,
                                maintainAnimation: true,
                                maintainState: true,
                                child: Text(
                                  'sudoku_solved'.tr,
                                  key: solved
                                      ? const Key('sudokuSolved')
                                      : null,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: NeonTheme.ink,
                                    fontSize: 24,
                                  ),
                                ),
                              ),
                              Visibility(
                                visible: _noHint,
                                maintainSize: true,
                                maintainAnimation: true,
                                maintainState: true,
                                child: Text(
                                  'sudoku_no_hint'.tr,
                                  key: _noHint
                                      ? const Key('sudokuNoHint')
                                      : null,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: NeonTheme.ink),
                                ),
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
                                  key: const Key('sudokuBoard'),
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    for (var y = 0; y < 9; y++)
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          for (var x = 0; x < 9; x++)
                                            _cell(y * 9 + x, size, conflicts),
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
                              for (var d = 1; d <= 9; d++)
                                _key('sudokuKey$d', '$d', () => _enter(d)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            alignment: WrapAlignment.center,
                            children: [
                              CommonButton(
                                key: const Key('sudokuErase'),
                                label: 'sudoku_erase'.tr,
                                color: NeonTheme.cyan,
                                onTap: () => _enter(0),
                              ),
                              CommonButton(
                                key: const Key('sudokuHint'),
                                label: 'sudoku_hint'.tr,
                                color: NeonTheme.orange,
                                onTap: _hint,
                              ),
                              CommonButton(
                                key: const Key('sudokuNew'),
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
