import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';

const _saveKey = 'kakuro_save_v1';
const _size = 4;

/// A small Kakuro-lite on [KakuroGenerator] and [Kakuro.check]: fill 1..9 with
/// no repeats in a row or column so every line matches its target sum.
class KakuroScreen extends StatefulWidget {
  const KakuroScreen({super.key, this.seed});

  final int? seed;

  @override
  State<KakuroScreen> createState() => _KakuroScreenState();
}

class _KakuroScreenState extends State<KakuroScreen> {
  late int _seed;
  late KakuroPuzzle _puzzle;
  late List<int> _cells;
  late final VersionedJsonStore<Map<String, Object?>> _save;
  int? _selected;
  KakuroCheck? _report;

  (int, KakuroPuzzle) _generate(int seed) {
    for (var s = seed; ; s++) {
      final r = KakuroGenerator.generate(size: _size, seed: s);
      if (r is SdkSuccess<KakuroPuzzle>) return (s, r.value);
    }
  }

  int _newSeed() => widget.seed ?? Random().nextInt(0x7fffffff);

  List<int> _flatGivens(KakuroPuzzle puzzle) => [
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
        board.every((v) => v is int && v >= 0 && v <= 9)) {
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

  KakuroCheck _verdict() =>
      (Kakuro.check(
                size: _size,
                rowSums: _puzzle.rowSums,
                colSums: _puzzle.colSums,
                givens: _puzzle.givens,
                board: _grid,
              )
              as SdkSuccess<KakuroCheck>)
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

  Widget _sumHeader(int sum, double size, bool wrong) => SizedBox.square(
    dimension: size,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: NeonTheme.ink.withAlpha(18),
        border: Border.all(color: NeonTheme.inkSoft),
      ),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '$sum',
            style: TextStyle(
              fontSize: size * 0.4,
              fontWeight: FontWeight.bold,
              decoration: wrong ? TextDecoration.underline : null,
              color: wrong ? NeonTheme.magenta : NeonTheme.ink,
            ),
          ),
        ),
      ),
    ),
  );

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
          child: InkWell(
            key: Key('kakuroCell$i'),
            onTap: given ? null : () => setState(() => _selected = i),
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(
                  color: selected ? NeonTheme.ink : NeonTheme.inkSoft,
                  width: selected ? 2.5 : 1,
                ),
              ),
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
    final problems = report == null
        ? 0
        : report.conflicts.length +
              report.wrongRows.length +
              report.wrongCols.length +
              report.givenMismatches.length;
    final conflicts = {
      for (final p in report?.conflicts ?? const <GridPoint>[])
        p.y * _size + p.x,
    };
    final wrongRows = {...?report?.wrongRows};
    final wrongCols = {...?report?.wrongCols};
    return Scaffold(
      body: NeonBg(
        child: SafeArea(
          child: Column(
            children: [
              NeonAppBar(title: 'kakuro_title'.tr, onBack: Get.back),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    const pad = 16.0;
                    final size = ((box.maxWidth - 2 * pad) / (_size + 1))
                        .clamp(38.0, 68.0)
                        .floorToDouble();
                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(pad),
                      child: Column(
                        children: [
                          Text(
                            'kakuro_help'.tr,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: NeonTheme.ink),
                          ),
                          const SizedBox(height: 12),
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              _message(
                                'kakuro_solved'.tr,
                                report?.isSolved == true,
                                const Key('kakuroSolved'),
                              ),
                              _message(
                                'kakuro_issues'.trParams({'n': '$problems'}),
                                report != null && !report.isSolved,
                                const Key('kakuroIssues'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Center(
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: Column(
                                key: const Key('kakuroBoard'),
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox.square(
                                        dimension: size,
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            color: NeonTheme.ink.withAlpha(32),
                                            border: Border.all(
                                              color: NeonTheme.inkSoft,
                                            ),
                                          ),
                                        ),
                                      ),
                                      for (var x = 0; x < _size; x++)
                                        _sumHeader(
                                          _puzzle.colSums[x],
                                          size,
                                          wrongCols.contains(x),
                                        ),
                                    ],
                                  ),
                                  for (var y = 0; y < _size; y++)
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        _sumHeader(
                                          _puzzle.rowSums[y],
                                          size,
                                          wrongRows.contains(y),
                                        ),
                                        for (var x = 0; x < _size; x++)
                                          _cell(y * _size + x, size, conflicts),
                                      ],
                                    ),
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
                              for (var d = 1; d <= 9; d++)
                                CommonButton(
                                  key: Key('kakuroKey$d'),
                                  label: '$d',
                                  semanticLabel: '$d',
                                  color: NeonTheme.cyan,
                                  onTap: () => _enter(d),
                                ),
                              CommonButton(
                                key: const Key('kakuroErase'),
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
                                key: const Key('kakuroCheck'),
                                label: 'kakuro_check'.tr,
                                semanticLabel: 'kakuro_check'.tr,
                                color: NeonTheme.teal,
                                onTap: () =>
                                    setState(() => _report = _verdict()),
                              ),
                              CommonButton(
                                key: const Key('kakuroNew'),
                                label: 'kakuro_new'.tr,
                                semanticLabel: 'kakuro_new'.tr,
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
