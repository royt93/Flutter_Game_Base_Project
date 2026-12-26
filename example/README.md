# roy_casual_kit example

This is a full, production-style Flutter app — not a trimmed-down "hello
world" demo. `lib/main.dart` wires up real usage of most modules the root
package README documents: bootstrap (`RoyCasualKit.initialize`), lifecycle
coordination, deep links, audio, local reminders, theming, and the
debug/QA overlay. Read it directly for the actual integration pattern
instead of a single isolated snippet — that's the fastest way to see how
the pieces fit together in a real app.


## Non-technical demo script

Use this 2-minute script when showing the app to someone who does not read code:

1. Run the example app.
2. From Home, tap **Game Demo** to open the mini-game hub.
3. In the hub, open **Classic Flame**.
4. Tap the circle 10 times.
5. Check these visible results:
   - `tap: 10/10`
   - `gems: 20`
   - star achievement icon
   - confetti burst
6. Press the phone Home button or background the app, then return.
7. Check that the pause panel appears while backgrounded and disappears after resume.

This single flow demonstrates gameplay events, reward economy, achievement unlock, confetti, haptics, repaint isolation, and memory trim lifecycle behavior.

## Proof tests

Three stable golden-path integration tests are run manually on a physical device (not in CI, see ENH-110); use `E2E_TEST=true` (skips audio init, otherwise `audioplayers` leaves a frame callback after teardown and `analytics_ack_recovery` fails):

```bash
for t in analytics_ack_recovery offline_outbox_recovery experiment_build_mode; do
  flutter test integration_test/${t}_test.dart --dart-define=E2E_TEST=true -d <device-id>
done
```

`match3_game_flow_test.dart` is the Match-3 end-to-end flow (first-run tutorial, a bomb booster, pause and resume, restart from the pause menu); run it the same way on a physical device:

```bash
flutter test integration_test/match3_game_flow_test.dart -d <device-id> --dart-define=E2E_TEST=true
```

`*_perf_test.dart`, `d4_perf_memory_test.dart` and `app_boot_test.dart` (~6k lines) stay manual: they measure frame/memory on real hardware or are too long for a per-PR emulator job.

Focused D4 proof:

```bash
flutter test integration_test/d4_perf_memory_test.dart
```

Game demo widget proof:

```bash
flutter test test/game_demo_screen_test.dart
```

Release build proof:

```bash
flutter build apk --release
```

## Run it

```bash
cd example
flutter run
```

## Where to look

All paths below are relative to `example/`:

- `lib/main.dart` — app bootstrap: `RoyCasualKit.initialize(...)` module
  wiring, error handlers, deep-link routing, theme setup.
- `lib/screens/home_screen.dart` — navigation entrypoint for settings, the
  widget showcase, mini-game hub, rewards, shop, save/cloud, progression,
  season leaderboard, monetization, cookbook, and analytics ACK smoke demos.
- `lib/screens/mini_game_hub_screen.dart` — **Game Demo** destination from Home;
  choose **Classic Flame**, **Sprite Arena**, **Match-3 Lite**, **Merge
  Slide**, any of the puzzle demos, or **Daily puzzles** here.
- `lib/screens/widget_showcase_screen.dart` — grouped widget and service-state
  demos; use it as the living reference for package widgets.
- `lib/screens/cookbook_screen.dart` — core service cookbook and integration
  examples.
- `lib/screens/game_demo_screen.dart`, `sprite_arena_demo_screen.dart`,
  `match3_lite_screen.dart`, `merge_slide_screen.dart` — individual game demos.
- `lib/game/merge_slide_engine.dart` — the pure-Dart rules of **Merge Slide**
  (slide and merge tiles on a `Grid`, undo with `UndoStack`, save and resume).
  The screen only draws it and wires the kit: session, pause overlay, wallet,
  scoreboard and a versioned save. It adds no API to the package.
- Puzzle demos (one per generator in the package, each with save/restore and a
  Check button): `minesweeper_screen.dart`, `block_puzzle_screen.dart`,
  `sudoku_screen.dart`, `nonogram_screen.dart`, `kenken_screen.dart`,
  `word_chain_screen.dart`, `futoshiki_screen.dart`, `kakuro_screen.dart`,
  `hitori_screen.dart`, `akari_screen.dart`, `slitherlink_screen.dart`,
  `masyu_screen.dart`, `nurikabe_screen.dart`, `tents_screen.dart`.
  `daily_puzzles_screen.dart` shows today's seeded puzzle of each generator with
  a fingerprint and a "checked: exactly one answer" line. Widget tests sit in
  `example/test/`; the on-device flow is
  `example/integration_test/puzzle_demos_device_test.dart`.
- Other focused demo screens include `settings_screen.dart`,
  `daily_reward_screen.dart`, `shop_screen.dart`, `save_cloud_screen.dart`,
  `level_progression_screen.dart`, `season_leaderboard_screen.dart`,
  `monetization_screen.dart`, and `analytics_ack_demo_screen.dart`.

For what each core service (storage, economy, live-ops, analytics, …)
actually does, see the root package README.
