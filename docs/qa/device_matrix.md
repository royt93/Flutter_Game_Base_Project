# Device QA Matrix

Records describe one build and one exercised flow. Install/launch smoke,
interactive integration, and performance measurements are separate evidence.
They do not certify every feature or the current release.

## Recorded evidence

| Date | Device / OS | Source and build | Type | Result / evidence |
| --- | --- | --- | --- | --- |
| 2026-12-24 | OPPO CPH1989, Android 11 (API 30), physical, 1080x2340 | Commit `ac6a9bea` plus the new `puzzle_demos_device_test.dart`; example debug, `E2E_TEST=true` | Interactive integration | `puzzle_demos_device_test.dart` passed 7/7 on two upright runs (about 80 s each). Minesweeper: open a cell, leave and return (restored), chord on a number with four wrong flags loses (`Mine hit!`), last safe cell wins and the win restores. Block puzzle: pick a piece, place it, return (same save), restart changes the save. Sudoku: digit saved and restored, last cell shows solved. Nonogram: the heart solves, random puzzle saves its seed and comes back. KenKen: digit saved and restored, Check reports problems. Word chain: TEA is accepted and restored. Daily puzzles: same day gives the same fingerprint, next day differs, three `Checked` lines. **Does not prove:** real rotation to landscape and 2x system text (adb shell is denied `WRITE_SETTINGS` on this phone, so both runs were upright; widget tests only), TalkBack, performance. The phone showed its launcher before and after; the debug app was left installed. [log](../../doc/task/evidence/MEDIUM-04-oppo-puzzle-demos.log) |
| 2026-12-24 | Pixel 7 Pro, Android 17, physical, 1440x3120, `font_scale` 2.0 | Commit `079c9c7c`; example debug, `E2E_TEST=true` | Interactive integration | `puzzle_demos_device_test.dart` passed 7/7 on five of six runs at 2x text. Run 1 had 3 failures on text lookups (cause not found, not reproduced). Landscape not exercised: the example app locks `portraitUp` (`example/lib/main.dart:56`), the device stayed in rotation 0 even with a rotation lock. Evidence `doc/task/evidence/MEDIUM-04-pixel7pro-puzzle-demos-2x.log`. |
| 2026-12-24 | Pixel 7 Pro, Android 17, physical, landscape 3120x1440, `font_scale` 2.0 | Example debug, `E2E_TEST=true`, `LANDSCAPE=true` (test sets landscape orientation itself) | Interactive integration | `puzzle_demos_device_test.dart` passed 7/7 in landscape at 2x text; the test prints the real view size and text scale. The earlier run-1 failure was not reproduced in 9 more full runs on fresh installs. Evidence `doc/task/evidence/MEDIUM-04-pixel7pro-puzzle-demos-landscape-2x.log`. |
| 2026-12-26 | Pixel 7 Pro, Android 17, physical, portrait 1440x3120 | Uncommitted tree on `35f0176e`+; example debug, `E2E_TEST=true` | Interactive integration | `puzzle_demos_device_test.dart` passed 9/9 including new Futoshiki and Kakuro Lite flows (enter, restore, solve, reset) and Daily with five games. First run failed only on a stale Daily count (3 vs 5) in the test; fixed. Evidence `doc/task/evidence/FEAT-futoshiki-kakuro-pixel7pro-puzzle-demos.log`. |
| 2026-12-26 | Pixel 7 Pro, Android 17, physical, landscape 3120x1440 and portrait with system font scale 2.0 | `ab0897ae`; example debug, `E2E_TEST=true` (`LANDSCAPE=true` for landscape) | Interactive integration | `puzzle_demos_device_test.dart` passed 9/9 in landscape at 1x text and 9/9 in portrait at 2x text (font scale restored to 1.0 afterwards), covering the new Futoshiki and Kakuro Lite flows and Daily with five games. Evidence `doc/task/evidence/FEAT-futoshiki-kakuro-pixel7pro-landscape.log`, `doc/task/evidence/FEAT-futoshiki-kakuro-pixel7pro-2x.log`. |
| 2026-12-26 | Samsung Galaxy A50s (SM-A507FN), Android 11, physical, portrait 1080x2340, landscape 2340x1080, portrait at font scale 2.0 | `e308dc2a`; example debug, `E2E_TEST=true` (`LANDSCAPE=true` for landscape) | Interactive integration | `puzzle_demos_device_test.dart` passed 10/10 in all three setups, adding the new Hitori flow (shade, restore, solve, reset) to the nine earlier demos and Daily with six games. Used because the Pixel 7 Pro was not connected; the owner approved this device for this run. System font scale restored to its original 1.3. Evidence `doc/task/evidence/FEAT-hitori-a50s-portrait.log`, `doc/task/evidence/FEAT-hitori-a50s-landscape.log`, `doc/task/evidence/FEAT-hitori-a50s-2x.log`. |
| 2026-12-26 | Samsung Galaxy A50s (SM-A507FN), Android 11, physical, portrait 1080x2340, landscape 2340x1080, portrait at font scale 2.0 | `700ef08e`; example debug, `E2E_TEST=true` (`LANDSCAPE=true` for landscape) | Interactive integration | `puzzle_demos_device_test.dart` passed 12/12 in all three setups, adding the new Akari (place bulbs, restore, solve, reset) and Slitherlink (draw edges, restore, solve, reset) flows to the ten earlier demos and Daily with eight games. Used because the Pixel 7 Pro was not connected; the owner approved this device for this run. System font scale restored to its original 1.3. Evidence `doc/task/evidence/FEAT-akari-slitherlink-a50s-portrait.log`, `doc/task/evidence/FEAT-akari-slitherlink-a50s-landscape.log`, `doc/task/evidence/FEAT-akari-slitherlink-a50s-2x.log`. |
| 2026-12-26 | TECNO KJ7, Android 14, physical, portrait 1080x2436, landscape 2436x1080, portrait at font scale 2.0 | `318706eb`; example debug, `E2E_TEST=true` (`LANDSCAPE=true` for landscape) | Interactive integration | `puzzle_demos_device_test.dart` passed 13/13 in all three setups, adding the new Masyu flow (draw edges, restore, solve, reset) to the twelve earlier demos and Daily with nine games. Used because the Pixel 7 Pro and the A50s were not connected; the owner approved this device for this run. System font scale restored to its original 1.15. The device was shared: after the run its foreground app was an unrelated Unity game that this session did not start. Evidence `doc/task/evidence/FEAT-masyu-tecno-portrait.log`, `doc/task/evidence/FEAT-masyu-tecno-landscape.log`, `doc/task/evidence/FEAT-masyu-tecno-2x.log`. |
| 2026-12-26 | TECNO KJ7, Android 14, physical, portrait 1080x2436, landscape 2436x1080, portrait at font scale 2.0 | `9a2a12d1`; example debug, `E2E_TEST=true` (`LANDSCAPE=true` for landscape) | Interactive integration | `puzzle_demos_device_test.dart` passed 14/14 in all three setups, adding the new Nurikabe flow (shade, restore, solve, reset) to the thirteen earlier demos and Daily with ten games. Used because the Pixel 7 Pro and the A50s were not connected; the owner approved this device and, when its foreground was an unrelated Unity game, chose to run over it. System font scale restored to its original 1.15. Evidence `doc/task/evidence/FEAT-nurikabe-tecno-portrait.log`, `doc/task/evidence/FEAT-nurikabe-tecno-landscape.log`, `doc/task/evidence/FEAT-nurikabe-tecno-2x.log`. |
| 2026-12-27 | TECNO KJ7, Android 14, physical, portrait 1080x2436, landscape 2436x1080, portrait at font scale 2.0 | `878da01c`; example debug, `E2E_TEST=true` (`LANDSCAPE=true` for landscape) | Interactive integration | `puzzle_demos_device_test.dart` passed 15/15 in all three setups, adding the new Tents and Trees flow (place tents, restore, solve, reset) to the fourteen earlier demos and Daily with eleven games. Used because the Pixel 7 Pro and the A50s were not connected; the owner approved this device and chose to run over an unrelated Unity game that was in the foreground (second run in a row). System font scale restored to its original 1.15. Evidence `doc/task/evidence/FEAT-tents-tecno-portrait.log`, `doc/task/evidence/FEAT-tents-tecno-landscape.log`, `doc/task/evidence/FEAT-tents-tecno-2x.log`. |
| 2026-12-23 | TECNO KJ7, Android 14 (API 34), physical | Commit `a967b019` (main), `tool/performance_budget_check.dart snapshot --device=...` running `example/integration_test/app_boot_test.dart` once; example debug, `E2E_TEST=true` | Performance baseline refresh | `example_app_boot_wall_ms` = 50073 ms, replacing the 2026-11-21 S24U value of 32952 ms that had passed the 30-day `maxAgeMs`. A debug build on a slower device, so it is NOT comparable with the S24U number; the next refresh on the same TECNO is the one to compare against. The check passes (limit 60000 ms). A single run, no repeat. |
| 2026-12-06 | TECNO KJ7, Android 14 (API 34), physical | Commit `a655bc93` plus the new widgets and `swipe_whats_new_device_test.dart`; example debug, `E2E_TEST=true` | Interactive integration | `swipe_whats_new_device_test.dart` passed on the first run. Settings "What's new" row opens and closes the sheet; the showcase swipe box reports left, right, up, down, a diagonal (longer axis) and a swipe starting 4px inside the box's left edge; a tap is not a swipe. **Does not prove:** a swipe starting at the physical screen edge where the OS back gesture lives (the test starts inside the app's box), RTL on a device, `Grid`/pathfinding (pure Dart, host tests only), performance numbers. The phone was showing another project's app, which was pushed to the background and not uninstalled. [log](../../doc/task/evidence/FEAT-230-234-tecno-swipe-whats-new.log) |
| 2026-12-05 | Samsung Galaxy S24 Ultra `SM-S928B`, Android 17 (API 37), physical | Commit `8a949263` plus the new widgets and `new_widgets_device_test.dart`; example debug, `E2E_TEST=true` | Interactive integration | `new_widgets_device_test.dart` passed on the first run. Showcase: `StatBar` hurt, lag strip catches up, heal; `CandyDropdown` search narrows and a pick shows; `CandyBottomNavBar` tap selects and the badge reads 99+; `OnboardingCarousel` a real swipe and Forward change pages; `QuantityStepper` tap, hold repeats, release stops, hold on minus stops at 1. **Does not prove:** `ReplayPlayer` (pure Dart, host tests only), screen-reader gestures, RTL on a device, performance numbers. [log](../../doc/task/evidence/FEAT-220-228-s24u-new-widgets.log) |
| 2026-11-29 | TECNO KJ7, Android 14 (API 34), physical | Commit `a520bbbb` plus the new `settings_stepper_device_test.dart`; example debug, `E2E_TEST=true` | Interactive integration | `settings_stepper_device_test.dart` passed (attempt 3; attempts 1-2 failed on test code that did not scroll the lazy showcase list). Settings language row opens the sheet, changes the locale and restores it; `QuantityStepper` one tap = +1, hold repeats (more than +3 in 2s), stops on release, hold on minus stops at min 1. **Does not prove:** screen-reader gestures, RTL on a device, performance numbers. [log](../../doc/task/evidence/FEAT-224-225-tecno-settings-stepper.log) |
| 2026-11-28 14:45 +07 | Samsung Galaxy S24 Ultra `SM-S928B`, Android 17/API 37, physical, 1080x2340 | Source `b8e36080` plus uncommitted ENH-127 test; example debug, `E2E_TEST=true` | Manual frame + memory profile (3 runs) | `device_jank_memory_test.dart`; medians across runs: **Match-3** 591 frames, build p50/p90/p99 1.871/2.528/3.912ms, raster 4.825/6.588/10.011ms, total 7.333/9.871/13.551ms, >16.667ms 1 frame (0.17%). **Widget Showcase** 148 frames, build 20.577/52.703/363.625ms, raster 8.193/25.869/31.377ms, total 31.231/68.401/383.285ms, >16.667ms 128 frames (75.71%). High Showcase total reflects the `runAsync` 3× scroll up/down workload and must not be read as a general idle-frame rate. Memory: 3s `dumpsys meminfo` sampling of `com.galaxyjoy.roycasualkit` while the integration test process was alive; per-run PSS sample medians 584,173 / 538,032.5 / 542,936 KB; median-of-run-medians 542,936 KB; samples range 404,094–764,972 KB across transitions/scenes. App returned to launcher; device settings unchanged (font scale 1.08, auto-rotate on, rotation 0). Raw evidence: `doc/task/evidence/ENH-127-s24u-run-log.txt`. **No pass/fail budget set** (first measurement only); no CI gate or `performance_budget_policy.json` change. First invalid attempt (route Future waited forever; before/after package dump found no process) excluded. |
| 2026-11-24 19:40 +07 | TECNO KJ7, Android 14 (physical, NOT the S24U standard device) | Source `5e2b0805` plus the new uncommitted `interruption_test.dart`; example debug, `E2E_TEST=true` | Interactive integration | `interruption_test.dart`: Match-3 session driven through the real binding. 5 background/foreground cycles, `inactive>hidden>paused`, and a player pause across a round trip all ended in the expected phase; pause took ~52ms, resume 0-1ms, zero hook failures. Log: `doc/task/evidence/ENH-124-interruption-device.log`. **Does not prove:** process kill, a real phone call, or real device rotation (the test's rotation step only asserts no exception; no orientation check on screen). Not run on S24U. |
| 2026-12-08 | TECNO KJ7, Android 14 (physical, NOT the S24U standard device) | Example debug APK from `afbc39b4` (tag `v0.12.0`), app data cleared | Manual visual check | FEAT-222 locales: fresh launch opens in English; Settings > Language lists 7 locales; Thai and Japanese render with the system fallback font (Baloo2 has none of those glyphs), also at system font scale 2.0, with no overflow, clipped tone marks or missing-glyph boxes; long Thai labels end with an ellipsis. Screens: `doc/task/evidence/FEAT-222-tecno-2026-12-08/`. **Does not prove:** any screen other than Settings, Thai/Japanese inside Flame games, or translation quality (machine-written, unreviewed). Not run on S24U. |
| 2026-12-08 | TECNO KJ7, Android 14 (physical, NOT the S24U standard device) | Example debug APK from `afbc39b4` (tag `v0.12.0`), app language Thai | Manual visual check | New 0.12.0 widgets and Thai in games: Home, Mini-games hub and Match-3 Lite render Thai without missing glyphs or overflow; FeedbackSheet (attach switch off by default, form and Send stay visible with the soft keyboard, failed send keeps the text and allows retry, second send succeeds and closes), DialogueBox (typing, tap to advance, choice recorded), StepProgressIndicator and PodiumWidget look right. Found one demo-only flaw (podium avatar letters not centred), fixed in the example. Screens: `doc/task/evidence/NEW-WIDGETS-tecno-2026-12-08/`. **Does not prove:** TalkBack (owner deferred), Thai/Japanese inside Classic Flame demo and Sprite Arena, or the S24U. |
| 2026-12-13 | Pixel 7 Pro (physical, NOT the S24U standard device), 1440x3120, font scale 1.0 | Example debug APK from `1fd70818` + uncommitted work, app data cleared | Manual visual check | Thai and Japanese inside the Flame games: Classic Flame demo and Sprite Arena render title, score, wave, buttons and the Flame-drawn circle label with no missing glyphs, clipped tone marks or overflow; Home in Japanese too. Found a pre-existing bug: the demo's score line showed `XP: 0/0ToNext` (GetX replaced `@xp` inside `@xpToNext`); fixed in the example with a regression test. Evidence: `doc/task/evidence/FLAME-THJA-pixel7pro-2026-12-13/`. **Does not prove:** 2x text on this device, TalkBack (owner deferred), S24U/TECNO, translation quality. |
| 2026-12-13 | Pixel 7 Pro (physical, NOT the S24U standard device) | Example debug APK from `053472d6` | Manual visual check | `CoachMark` in the Widget Kit: bubble sits above its target with the arrow pointing down and no text underline; tapping the target counts the tap and closes the hint in one touch; a touch elsewhere reaches the app underneath (a dialogue box advanced); a drag closes it (by design). Evidence: `doc/task/evidence/COACHMARK-pixel7pro-2026-12-13/`. **Does not prove:** 2x text, RTL, rotation, TalkBack (owner deferred), S24U/TECNO. |
| 2026-11-23 | Google Pixel 7 Pro, Android 17 (physical, not S24U) | Source `d33bef36`; example debug, `E2E_TEST=true` | Interactive integration | `app_boot_test.dart` test `Match-3 Lite opens and runs one valid swap on device` passed (1/1). Exercises `Match3Lite` screen with the package `Match3Engine` (default `Match3Config.classic`): open, one valid swap. Does not cover boosters, 5-level progression, save/restore, performance or other devices. [log](../../doc/task/evidence/FEAT-212-pixel7pro-match3-lite-smoke.log) |
| 2026-11-21 | Samsung Galaxy S24 Ultra `SM-S928B`, Android 16 | Source later committed as `d6ae94f2`; example debug, `E2E_TEST=true` | Interactive integration | `analytics_ack_recovery_test.dart` passed: simulated ACK-save failure retains Pending=1 / Uploaded=0; retry produces Pending=0 / Uploaded=1. [Saved run log](../../doc/task/evidence/BUG-139-s24u-analytics-ack-recovery.log). |
| 2026-11-21 16:12:30.507 UTC | Samsung Galaxy S24 Ultra `SM-S928B`, Android 16 | Source `d6ae94f2`; baseline commit `d3a9326c`; debug integration | Boot-test command wall time | `example_app_boot_wall_ms=32952 ms`, source `realDevice`, `recordedAtMs=1795277550507`. [Committed baseline](../../tool/performance_budget_baseline.json). No separate raw benchmark run log was retained. |
| 2026-09-26 | TECNO KJ7, Android 14, arm64-v8a, 1080×2436, ~7.5GB RAM | Historical example release APK, `61.6MB`; source commit not recorded | Install / launch smoke | Historical PASS: install succeeded, process pid confirmed, no `FATAL EXCEPTION` / `AndroidRuntime` found in scanned logcat. Raw log and APK hash were not retained here; not current-release proof. |

### Scope and limitations

- The ACK integration uses synthetic events, a local fake uploader, and isolated
  `StorageService(null)` RAM storage. It does not prove real backend delivery,
  real disk-failure handling, fsync durability, or exactly-once effects. The
  screenshot previously named `ack-retry` still shows the failure state, so it
  is not used as successful-retry proof; the saved integration log is the
  passing flow evidence.
- The boot metric times the full `flutter test` subprocess around
  `app boots to HomeScreen` in `app_boot_test.dart`, including build/install/test
  overhead. It is not isolated app startup latency, frame time, memory, or FPS.
  The tool does not establish a controlled cold-start environment.
- Performance freshness is evaluated by
  `tool/performance_budget_policy.json` against each metric's `recordedAtMs`.
  A previously passing result can expire; use the current check instead of
  treating this table as an indefinitely passing gate.
  `check` prints a `warning:` when a measurement expires within 7 days, and
  when a re-measurement came from a different device model than the baseline
  (`deviceLabel`, recorded by `snapshot --device`). Tests pass `--nowMs` so the
  real policy is checked against a fixed clock, not today's date.
- Old records remain historical. Missing metadata is marked unknown, not
  reconstructed from an unrelated build or newer device run.

## Reproduce on a physical device

From the repository root, discover the current serial; stored serials below
identify past runs only. Check the foreground app and obtain permission before
interrupting unrelated device work.

```bash
adb devices -l
adb -s <device-id> shell getprop ro.product.model
adb -s <device-id> shell getprop ro.build.version.release
```

ACK failure/retry integration:

```bash
cd example
flutter test integration_test/analytics_ack_recovery_test.dart -d <device-id> --dart-define=E2E_TEST=true
```

The recorded S24U run used `R5CX613VZBR`. The test opens Home → **Analytics ACK
smoke** and exercises the demo controls. No external analytics or ad request is
part of this flow.

Performance freshness/budget check (read-only; from repository root):

```bash
dart run tool/performance_budget_check.dart check
```

Collect a new measurement only when authorized; `snapshot` writes the baseline
and refreshes host measurements too:

```bash
dart run tool/performance_budget_check.dart snapshot --device=<device-id> --deviceSource=realDevice
```

Do not refresh only the timestamp, relax the policy, or label an emulator run
`realDevice` to make a gate pass.

## Historical TECNO install / launch procedure

These commands describe the 2026-09-26 procedure, not a new execution. The old
serial was `115333744A005844`; discover the current serial before reuse. Release
signing requires private configuration. Inspect only log output relevant to
the run; no unrelated device data belongs in shared proof.

```bash
cd example
flutter build apk --release
adb -s <device-id> install -r build/app/outputs/flutter-apk/app-release.apk
adb -s <device-id> shell monkey -p com.galaxyjoy.roycasualkit 1
adb -s <device-id> shell pidof com.galaxyjoy.roycasualkit
adb -s <device-id> logcat -d -t 200 | grep -Ei "FATAL EXCEPTION|AndroidRuntime"
```

A pid plus no matching fatal error only establishes launch smoke for that
scanned window; it does not establish gameplay, pause/resume, or performance.

## Manual Classic Flame scenario (not a new recorded result)

1. Open Home → **Flame Demo** → **Classic Flame Demo** (English labels).
2. Tap the circle 10 times.
3. Verify `tap: 10/10`, `gems: 20`, star icon, and confetti.
4. Background and resume the app; verify lifecycle behavior using visible
   state and logs. Do not infer background-state visibility from a foreground
   screenshot.

```bash
cd example
flutter test integration_test/d4_perf_memory_test.dart -d <device-id> --dart-define=E2E_TEST=true
```

## Record format

Use this same metadata for a README summary and its detailed matrix entry:

- Date/time and timezone; device model, OS, physical/emulator classification.
- Source commit (or clearly described working-tree state); build mode, defines,
  package, and artifact hash when captured.
- Evidence type: install/launch, interactive integration, or named measurement.
- Exact command/selector and exercised route/actions.
- Observed result, log/screenshot path, and what the evidence does **not** prove.
- Missing metadata, historical/freshness status, and any failed attempts.

Retain logs under `doc/task/evidence/` rather than linking only to temporary
files. A new run adds a record; it does not silently rewrite old proof.
