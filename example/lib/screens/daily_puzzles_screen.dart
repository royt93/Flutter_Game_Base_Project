import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';

/// One generated puzzle of the day. [fingerprint] is a short hash of the whole
/// puzzle, so two devices can compare it instead of the puzzle itself.
class DailyPuzzle {
  const DailyPuzzle({
    required this.game,
    required this.seed,
    required this.fingerprint,
    required this.verified,
    required this.detailKey,
    required this.detailCount,
  });

  /// A day with no puzzle (the generator ran out of attempts).
  const DailyPuzzle.unavailable(this.game)
    : seed = 0,
      fingerprint = '',
      verified = false,
      detailKey = '',
      detailCount = 0;

  final String game; // 'sudoku' | 'kenken' | 'nonogram'
  final int seed;
  final String fingerprint;

  /// Whether the kit's solver, run just now, found exactly one answer.
  final bool verified;
  final String detailKey; // translation key with an `@n`
  final int detailCount;

  bool get available => fingerprint.isNotEmpty;
}

String _hex(String s) => fnv1aHash(s).toRadixString(16).padLeft(8, '0');

// Tries seeds from [from] up, a bounded number of times, like the demo screens.
T? _firstGood<T>(
  int from,
  SdkResult<T> Function(int seed) make,
  void Function(int seed) used,
) {
  for (var s = from; s < from + 50; s++) {
    final r = make(s);
    if (r is SdkSuccess<T>) {
      used(s);
      return r.value;
    }
  }
  return null;
}

/// Today's puzzles for [epochDay], the same on every device: each game's seed
/// comes from [dailySeed] and the generators are deterministic. Nothing is read
/// from a clock or a server here.
List<DailyPuzzle> dailyPuzzles(int epochDay) {
  int seedOf(String game) =>
      dailySeed(gameKey: 'daily_$game', epochDay: epochDay);

  DailyPuzzle sudoku() {
    final seed = seedOf('sudoku');
    final r = SudokuGenerator.generate(seed: seed, givens: 36);
    if (r is! SdkSuccess<SudokuPuzzle>) {
      return const DailyPuzzle.unavailable('sudoku');
    }
    final p = r.value;
    final solved = Sudoku.solve(p.puzzle, maxSolutions: 2);
    final unique =
        solved is SdkSuccess<SudokuSolveResult> &&
        solved.value.complete &&
        solved.value.solutions.length == 1;
    final text = [
      for (var y = 0; y < 9; y++)
        for (var x = 0; x < 9; x++) p.puzzle[GridPoint(x, y)],
    ].join();
    return DailyPuzzle(
      game: 'sudoku',
      seed: seed,
      fingerprint: _hex(text),
      verified: unique,
      detailKey: 'daily_clues',
      detailCount: p.givens,
    );
  }

  DailyPuzzle kenken() {
    var used = seedOf('kenken');
    final p = _firstGood(
      used,
      (s) => KenKenGenerator.generate(size: 4, seed: s),
      (s) => used = s,
    );
    if (p == null) return const DailyPuzzle.unavailable('kenken');
    final solved = KenKen.solve(size: 4, cages: p.cages, maxSolutions: 2);
    final unique =
        solved is SdkSuccess<KenKenSolveResult> &&
        solved.value.complete &&
        solved.value.solutions.length == 1;
    final text = [
      for (final c in p.cages)
        '${c.operation.name}${c.target}:${[for (final q in c.cells) '${q.x},${q.y}'].join(';')}',
    ].join('|');
    return DailyPuzzle(
      game: 'kenken',
      seed: used,
      fingerprint: _hex(text),
      verified: unique,
      detailKey: 'daily_cages',
      detailCount: p.cages.length,
    );
  }

  DailyPuzzle nonogram() {
    var used = seedOf('nonogram');
    final p = _firstGood(
      used,
      (s) => NonogramGenerator.generate(width: 5, height: 5, seed: s),
      (s) => used = s,
    );
    if (p == null) return const DailyPuzzle.unavailable('nonogram');
    final solved = NonogramSolver.solve(p.clues);
    var filled = 0;
    for (var y = 0; y < 5; y++) {
      for (var x = 0; x < 5; x++) {
        if (p.picture[GridPoint(x, y)]) filled++;
      }
    }
    final text =
        '${p.clues.rows.map((r) => r.join(',')).join('/')}'
        '#${p.clues.columns.map((r) => r.join(',')).join('/')}';
    return DailyPuzzle(
      game: 'nonogram',
      seed: used,
      fingerprint: _hex(text),
      // Line reasoning alone finished it, so only one picture fits.
      verified: solved.status == NonogramStatus.solved,
      detailKey: 'daily_filled',
      detailCount: filled,
    );
  }

  DailyPuzzle futoshiki() {
    final seed = seedOf('futoshiki');
    final p = FutoshikiGenerator.generate(size: 4, seed: seed).value;
    if (p == null) return const DailyPuzzle.unavailable('futoshiki');
    final solved = Futoshiki.solve(
      size: 4,
      givens: p.givens,
      constraints: p.constraints,
    ).value!;
    final text =
        '${[for (var y = 0; y < 4; y++)
          for (var x = 0; x < 4; x++) p.givens[GridPoint(x, y)]].join()}|${p.constraints.map((c) => '${c.greater.x},${c.greater.y}>${c.lesser.x},${c.lesser.y}').join(';')}';
    return DailyPuzzle(
      game: 'futoshiki',
      seed: seed,
      fingerprint: _hex(text),
      verified: solved.complete && solved.solutions.length == 1,
      detailKey: 'daily_inequalities',
      detailCount: p.constraints.length,
    );
  }

  DailyPuzzle kakuro() {
    final seed = seedOf('kakuro');
    final p = KakuroGenerator.generate(size: 4, seed: seed).value;
    if (p == null) return const DailyPuzzle.unavailable('kakuro');
    final solved = Kakuro.solve(
      size: 4,
      rowSums: p.rowSums,
      colSums: p.colSums,
      givens: p.givens,
    ).value!;
    final clues = [
      for (var y = 0; y < 4; y++)
        for (var x = 0; x < 4; x++) p.givens[GridPoint(x, y)],
    ];
    return DailyPuzzle(
      game: 'kakuro',
      seed: seed,
      fingerprint: _hex(
        '${p.rowSums.join(',')}|${p.colSums.join(',')}|${clues.join()}',
      ),
      verified: solved.complete && solved.solutions.length == 1,
      detailKey: 'daily_clues',
      detailCount: clues.where((v) => v != 0).length,
    );
  }

  DailyPuzzle hitori() {
    final seed = seedOf('hitori');
    final p = HitoriGenerator.generate(size: 5, seed: seed).value;
    if (p == null) return const DailyPuzzle.unavailable('hitori');
    final solved = Hitori.solve(size: 5, numbers: p.numbers).value!;
    final numbers = [
      for (var y = 0; y < 5; y++)
        for (var x = 0; x < 5; x++) p.numbers[GridPoint(x, y)],
    ];
    return DailyPuzzle(
      game: 'hitori',
      seed: seed,
      fingerprint: _hex(numbers.join()),
      verified: solved.complete && solved.solutions.length == 1,
      detailKey: 'daily_shaded',
      detailCount: [
        for (var y = 0; y < 5; y++)
          for (var x = 0; x < 5; x++) p.solution[GridPoint(x, y)],
      ].where((v) => v).length,
    );
  }

  DailyPuzzle akari() {
    final seed = seedOf('akari');
    final p = AkariGenerator.generate(size: 5, seed: seed).value;
    if (p == null) return const DailyPuzzle.unavailable('akari');
    final solved = Akari.solve(size: 5, black: p.black, clues: p.clues).value!;
    final cells = [
      for (var y = 0; y < 5; y++)
        for (var x = 0; x < 5; x++)
          '${p.black[GridPoint(x, y)] ? 1 : 0}${p.clues[GridPoint(x, y)]}',
    ];
    return DailyPuzzle(
      game: 'akari',
      seed: seed,
      fingerprint: _hex(cells.join(',')),
      verified: solved.complete && solved.solutions.length == 1,
      detailKey: 'daily_bulbs',
      detailCount: [
        for (var y = 0; y < 5; y++)
          for (var x = 0; x < 5; x++) p.solution[GridPoint(x, y)],
      ].where((v) => v).length,
    );
  }

  DailyPuzzle slitherlink() {
    final seed = seedOf('slitherlink');
    final p = SlitherlinkGenerator.generate(size: 4, seed: seed).value;
    if (p == null) return const DailyPuzzle.unavailable('slitherlink');
    final solved = Slitherlink.solve(size: 4, clues: p.clues).value!;
    final clues = [
      for (var y = 0; y < 4; y++)
        for (var x = 0; x < 4; x++) p.clues[GridPoint(x, y)],
    ];
    final loop = Slitherlink.check(
      size: 4,
      clues: p.clues,
      edges: p.solution,
    ).value!;
    return DailyPuzzle(
      game: 'slitherlink',
      seed: seed,
      fingerprint: _hex(clues.join(',')),
      verified: solved.complete && solved.solutions.length == 1,
      detailKey: 'daily_loop',
      detailCount: loop.edgeCount,
    );
  }

  DailyPuzzle masyu() {
    final seed = seedOf('masyu');
    final p = MasyuGenerator.generate(size: 5, seed: seed).value;
    if (p == null) return const DailyPuzzle.unavailable('masyu');
    final solved = Masyu.solve(size: 5, circles: p.circles).value!;
    final cells = [
      for (var y = 0; y < 5; y++)
        for (var x = 0; x < 5; x++) p.circles[GridPoint(x, y)],
    ];
    return DailyPuzzle(
      game: 'masyu',
      seed: seed,
      fingerprint: _hex(cells.join(',')),
      verified: solved.complete && solved.solutions.length == 1,
      detailKey: 'daily_masyu',
      detailCount: cells.where((c) => c != 0).length,
    );
  }

  DailyPuzzle nurikabe() {
    final seed = seedOf('nurikabe');
    final p = NurikabeGenerator.generate(size: 5, seed: seed).value;
    if (p == null) return const DailyPuzzle.unavailable('nurikabe');
    final solved = Nurikabe.solve(size: 5, clues: p.clues).value!;
    final cells = [
      for (var y = 0; y < 5; y++)
        for (var x = 0; x < 5; x++) p.clues[GridPoint(x, y)],
    ];
    return DailyPuzzle(
      game: 'nurikabe',
      seed: seed,
      fingerprint: _hex(cells.join(',')),
      verified: solved.complete && solved.solutions.length == 1,
      detailKey: 'daily_islands',
      detailCount: cells.where((c) => c != 0).length,
    );
  }

  DailyPuzzle tents() {
    final seed = seedOf('tents');
    final p = TentsAndTreesGenerator.generate(size: 5, seed: seed).value;
    if (p == null) return const DailyPuzzle.unavailable('tents');
    final solved = TentsAndTrees.solve(
      size: 5,
      trees: p.trees,
      rowCounts: p.rowCounts,
      columnCounts: p.columnCounts,
    ).value!;
    final cells = [
      for (var y = 0; y < 5; y++)
        for (var x = 0; x < 5; x++) p.trees[GridPoint(x, y)] ? 1 : 0,
    ];
    return DailyPuzzle(
      game: 'tents',
      seed: seed,
      fingerprint: _hex(
        '${cells.join()}|${p.rowCounts.join()}|${p.columnCounts.join()}',
      ),
      verified: solved.complete && solved.solutions.length == 1,
      detailKey: 'daily_trees',
      detailCount: cells.fold<int>(0, (a, b) => a + b),
    );
  }

  return [
    sudoku(),
    kenken(),
    nonogram(),
    futoshiki(),
    kakuro(),
    hitori(),
    akari(),
    slitherlink(),
    masyu(),
    nurikabe(),
    tents(),
  ];
}

String _dateOf(int epochDay) {
  final d = DateTime.utc(1970).add(Duration(days: epochDay));
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)}';
}

/// A page of the day's puzzles, one per game, with a way to step through days.
/// It shows that the same UTC day always gives the same puzzles (compare the
/// fingerprint across devices) and that each has exactly one answer.
class DailyPuzzlesScreen extends StatefulWidget {
  const DailyPuzzlesScreen({super.key, this.epochDay});

  /// The day to open on; null means today (UTC).
  final int? epochDay;

  @override
  State<DailyPuzzlesScreen> createState() => _DailyPuzzlesScreenState();
}

class _DailyPuzzlesScreenState extends State<DailyPuzzlesScreen> {
  late int _day;
  late List<DailyPuzzle> _puzzles;

  @override
  void initState() {
    super.initState();
    _day = widget.epochDay ?? epochDayUtc(DateTime.now().toUtc());
    _puzzles = dailyPuzzles(_day);
  }

  void _go(int delta) {
    final day = _day + delta;
    setState(() {
      _day = day;
      _puzzles = dailyPuzzles(day);
    });
  }

  Widget _card(DailyPuzzle p) {
    final title = switch (p.game) {
      'sudoku' => 'sudoku_title',
      'kenken' => 'kenken_title',
      'futoshiki' => 'futo_title',
      'kakuro' => 'kakuro_title',
      'hitori' => 'hitori_title',
      'akari' => 'akari_title',
      'slitherlink' => 'slither_title',
      'masyu' => 'masyu_title',
      'nurikabe' => 'nuri_title',
      'tents' => 'tents_title',
      _ => 'nono_title',
    }.tr;
    final style = TextStyle(color: NeonTheme.ink, fontSize: 16);
    return Container(
      key: Key('daily_${p.game}'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: NeonTheme.card,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: p.available
            ? [
                Text(
                  title,
                  style: style.copyWith(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text('daily_seed'.trParams({'n': '${p.seed}'}), style: style),
                Text(
                  p.detailKey.trParams({'n': '${p.detailCount}'}),
                  style: style,
                ),
                Text(
                  'daily_print'.trParams({'n': p.fingerprint}),
                  style: style,
                ),
                if (p.verified)
                  Text(
                    'daily_checked'.tr,
                    style: style.copyWith(fontWeight: FontWeight.bold),
                  ),
              ]
            : [
                Text(
                  title,
                  style: style.copyWith(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text('daily_failed'.tr, style: style),
              ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: NeonBg(
        child: SafeArea(
          child: Column(
            children: [
              NeonAppBar(title: 'daily_title'.tr, onBack: Get.back),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text(
                        'daily_help'.tr,
                        style: TextStyle(color: NeonTheme.ink),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'daily_day'.trParams({'n': _dateOf(_day)}),
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: NeonTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        alignment: WrapAlignment.center,
                        children: [
                          CommonButton(
                            key: const Key('dailyPrev'),
                            label: 'daily_prev'.tr,
                            color: NeonTheme.cyan,
                            onTap: () => _go(-1),
                          ),
                          CommonButton(
                            key: const Key('dailyNext'),
                            label: 'daily_next'.tr,
                            color: NeonTheme.teal,
                            onTap: () => _go(1),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      for (final p in _puzzles) ...[
                        _card(p),
                        const SizedBox(height: 12),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
