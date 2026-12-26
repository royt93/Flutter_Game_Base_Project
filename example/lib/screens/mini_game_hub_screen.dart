import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';

import 'daily_puzzles_screen.dart';
import 'akari_screen.dart';
import 'futoshiki_screen.dart';
import 'hitori_screen.dart';
import 'masyu_screen.dart';
import 'nurikabe_screen.dart';
import 'tents_screen.dart';
import 'slitherlink_screen.dart';
import 'kakuro_screen.dart';
import 'game_demo_screen.dart';
import 'sprite_arena_demo_screen.dart';
import 'match3_lite_screen.dart';
import 'merge_slide_screen.dart';
import 'block_puzzle_screen.dart';
import 'minesweeper_screen.dart';
import 'nonogram_screen.dart';
import 'kenken_screen.dart';
import 'sudoku_screen.dart';
import 'word_chain_screen.dart';

/// Selects between the classic Flame starter and the full-screen sprite arena.
class MiniGameHubScreen extends StatelessWidget {
  const MiniGameHubScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: NeonBg(
      child: SafeArea(
        child: Column(
          children: [
            NeonAppBar(title: 'mini_games_title'.tr, onBack: Get.back),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(NeonTheme.s24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'mini_games_subtitle'.tr,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: NeonTheme.inkSoft,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: NeonTheme.s24),
                      CommonButton(
                        label: 'mini_game_classic_flame'.tr,
                        semanticLabel: 'mini_game_classic_flame'.tr,
                        color: NeonTheme.orange,
                        onTap: () => Get.to(() => const GameDemoScreen()),
                      ),
                      const SizedBox(height: NeonTheme.s16),
                      CommonButton(
                        label: 'mini_game_sprite_arena'.tr,
                        semanticLabel: 'mini_game_sprite_arena'.tr,
                        color: NeonTheme.cyan,
                        onTap: () =>
                            Get.to(() => const SpriteArenaDemoScreen()),
                      ),
                      const SizedBox(height: NeonTheme.s16),
                      CommonButton(
                        label: 'mini_game_match3'.tr,
                        semanticLabel: 'mini_game_match3'.tr,
                        color: NeonTheme.magenta,
                        onTap: () => Get.to(() => const Match3LiteScreen()),
                      ),
                      const SizedBox(height: NeonTheme.s16),
                      CommonButton(
                        key: const Key('hubMergeSlide'),
                        label: 'mini_game_merge'.tr,
                        semanticLabel: 'mini_game_merge'.tr,
                        color: NeonTheme.teal,
                        onTap: () => Get.to(() => const MergeSlideScreen()),
                      ),
                      const SizedBox(height: NeonTheme.s16),
                      CommonButton(
                        key: const Key('hubMinesweeper'),
                        label: 'mine_title'.tr,
                        semanticLabel: 'mine_title'.tr,
                        color: NeonTheme.orange,
                        onTap: () => Get.to(() => const MinesweeperScreen()),
                      ),
                      const SizedBox(height: NeonTheme.s16),
                      CommonButton(
                        key: const Key('hubBlockPuzzle'),
                        label: 'block_title'.tr,
                        semanticLabel: 'block_title'.tr,
                        color: NeonTheme.cyan,
                        onTap: () => Get.to(() => const BlockPuzzleScreen()),
                      ),
                      const SizedBox(height: NeonTheme.s16),
                      CommonButton(
                        key: const Key('hubSudoku'),
                        label: 'sudoku_title'.tr,
                        semanticLabel: 'sudoku_title'.tr,
                        color: NeonTheme.magenta,
                        onTap: () => Get.to(() => const SudokuScreen()),
                      ),
                      const SizedBox(height: NeonTheme.s16),
                      CommonButton(
                        key: const Key('hubNonogram'),
                        label: 'nono_title'.tr,
                        semanticLabel: 'nono_title'.tr,
                        color: NeonTheme.orange,
                        onTap: () => Get.to(() => const NonogramScreen()),
                      ),
                      const SizedBox(height: NeonTheme.s16),
                      CommonButton(
                        key: const Key('hubKenKen'),
                        label: 'kenken_title'.tr,
                        semanticLabel: 'kenken_title'.tr,
                        color: NeonTheme.teal,
                        onTap: () => Get.to(() => const KenKenScreen()),
                      ),
                      const SizedBox(height: NeonTheme.s16),
                      CommonButton(
                        key: const Key('hubWordChain'),
                        label: 'word_title'.tr,
                        semanticLabel: 'word_title'.tr,
                        color: NeonTheme.cyan,
                        onTap: () => Get.to(() => const WordChainScreen()),
                      ),
                      const SizedBox(height: NeonTheme.s16),
                      CommonButton(
                        key: const Key('hubFutoshiki'),
                        label: 'futo_title'.tr,
                        semanticLabel: 'futo_title'.tr,
                        color: NeonTheme.teal,
                        onTap: () => Get.to(() => const FutoshikiScreen()),
                      ),
                      const SizedBox(height: NeonTheme.s16),
                      CommonButton(
                        key: const Key('hubKakuro'),
                        label: 'kakuro_title'.tr,
                        semanticLabel: 'kakuro_title'.tr,
                        color: NeonTheme.orange,
                        onTap: () => Get.to(() => const KakuroScreen()),
                      ),
                      const SizedBox(height: NeonTheme.s16),
                      CommonButton(
                        key: const Key('hubHitori'),
                        label: 'hitori_title'.tr,
                        semanticLabel: 'hitori_title'.tr,
                        color: NeonTheme.cyan,
                        onTap: () => Get.to(() => const HitoriScreen()),
                      ),
                      const SizedBox(height: NeonTheme.s16),
                      CommonButton(
                        key: const Key('hubAkari'),
                        label: 'akari_title'.tr,
                        semanticLabel: 'akari_title'.tr,
                        color: NeonTheme.orange,
                        onTap: () => Get.to(() => const AkariScreen()),
                      ),
                      const SizedBox(height: NeonTheme.s16),
                      CommonButton(
                        key: const Key('hubSlitherlink'),
                        label: 'slither_title'.tr,
                        semanticLabel: 'slither_title'.tr,
                        color: NeonTheme.teal,
                        onTap: () => Get.to(() => const SlitherlinkScreen()),
                      ),
                      const SizedBox(height: NeonTheme.s16),
                      CommonButton(
                        key: const Key('hubMasyu'),
                        label: 'masyu_title'.tr,
                        semanticLabel: 'masyu_title'.tr,
                        color: NeonTheme.cyan,
                        onTap: () => Get.to(() => const MasyuScreen()),
                      ),
                      const SizedBox(height: NeonTheme.s16),
                      CommonButton(
                        key: const Key('hubNurikabe'),
                        label: 'nuri_title'.tr,
                        semanticLabel: 'nuri_title'.tr,
                        color: NeonTheme.teal,
                        onTap: () => Get.to(() => const NurikabeScreen()),
                      ),
                      const SizedBox(height: NeonTheme.s16),
                      CommonButton(
                        key: const Key('hubTents'),
                        label: 'tents_title'.tr,
                        semanticLabel: 'tents_title'.tr,
                        color: NeonTheme.orange,
                        onTap: () => Get.to(() => const TentsScreen()),
                      ),
                      const SizedBox(height: NeonTheme.s16),
                      CommonButton(
                        key: const Key('hubDaily'),
                        label: 'daily_title'.tr,
                        semanticLabel: 'daily_title'.tr,
                        color: NeonTheme.magenta,
                        onTap: () => Get.to(() => const DailyPuzzlesScreen()),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
