import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/core/app_translations.dart';
import 'package:roy_casual_kit/core/audio_manager.dart';
import 'package:roy_casual_kit/core/locale_service.dart';
import 'package:roy_casual_kit/core/neon_theme.dart';
import 'package:roy_casual_kit/core/storage_service.dart';
import 'package:roy_casual_kit/core/utils/pseudo_locale.dart';
import 'package:roy_casual_kit/core/wake_lock_service.dart';
import 'package:roy_casual_kit/presentation/widgets/common/candy_slider.dart';
import 'package:roy_casual_kit/presentation/widgets/common/common_button.dart';
import 'package:roy_casual_kit/presentation/widgets/common/list_tile_row.dart';
import 'package:roy_casual_kit/presentation/widgets/common/toggle_switch.dart';
import 'package:roy_casual_kit/presentation/widgets/neon_dialog.dart';
import 'package:roy_casual_kit/presentation/widgets/neon_button.dart';
import 'package:roy_casual_kit_example/screens/game_demo_screen.dart';
import 'package:roy_casual_kit_example/screens/mini_game_hub_screen.dart';
import 'package:roy_casual_kit_example/screens/sprite_arena_demo_screen.dart';
import 'package:roy_casual_kit_example/screens/match3_lite_screen.dart';
import 'package:roy_casual_kit_example/screens/daily_reward_screen.dart';
import 'package:roy_casual_kit_example/screens/home_screen.dart';
import 'package:roy_casual_kit_example/screens/save_cloud_screen.dart';
import 'package:roy_casual_kit_example/screens/settings_screen.dart';
import 'package:roy_casual_kit_example/screens/shop_screen.dart';
import 'package:roy_casual_kit_example/screens/widget_showcase_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Regression net for the base project's two screens. `NeonBg` (used by both)
/// runs a permanent `Ticker`, so `pumpAndSettle()` never returns here — use a
/// bounded `pump(duration)` instead (see CLAUDE.md's testing note).
Future<StorageService> _boot() async {
  SharedPreferences.setMockInitialValues({});
  final store = StorageService(await SharedPreferences.getInstance());
  Get.put(store, permanent: true);
  Get.put(LocaleService(store), permanent: true);
  return store;
}

Widget _wrap(Widget child) => GetMaterialApp(
  translations: AppTranslations(),
  locale: AppTranslations.fallback,
  fallbackLocale: AppTranslations.fallback,
  home: child,
);

void main() {
  tearDown(() async {
    await Get.delete<StorageService>(force: true);
    Get.reset();
    NeonTheme.dark = false;
    NeonTheme.colorBlindSafe = false;
  });

  group('HomeScreen', () {
    testWidgets('renders title and a Settings entry point', (tester) async {
      await _boot();

      await tester.pumpWidget(_wrap(const HomeScreen()));
      await tester.pump(const Duration(milliseconds: 100));

      // StrokeText renders a stroke Text + a fill Text stacked, so both
      // titles match twice.
      expect(find.text('Roy Casual Kit Example'), findsWidgets);
      expect(find.text('Settings'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    group('ENH-54: navigation', () {
      testWidgets('tap "Settings" → điều hướng thật sang SettingsScreen', (
        tester,
      ) async {
        await _boot();

        await tester.pumpWidget(_wrap(const HomeScreen()));
        await tester.pump(const Duration(milliseconds: 100));

        await tester.tap(find.widgetWithText(NeonButton, 'Settings').first);
        for (var i = 0; i < 3; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }

        // Get.to() pushes SettingsScreen on top — HomeScreen stays mounted
        // underneath (standard Navigator back-stack behavior, not a bug),
        // so this only asserts the NEW screen actually arrived.
        expect(find.byType(SettingsScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets(
        'tap "Widget Kit" → điều hướng thật sang WidgetShowcaseScreen',
        (tester) async {
          await _boot();

          await tester.pumpWidget(_wrap(const HomeScreen()));
          await tester.pump(const Duration(milliseconds: 100));

          await tester.tap(find.widgetWithText(NeonButton, 'Widget Kit').first);
          for (var i = 0; i < 3; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }

          expect(find.byType(WidgetShowcaseScreen), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'tap Flame Demo → hub opens Classic, Sprite Arena, and Match-3',
        (tester) async {
          await _boot();

          await tester.pumpWidget(_wrap(const HomeScreen()));
          await tester.pump(const Duration(milliseconds: 100));

          await tester.tap(find.widgetWithText(NeonButton, 'Flame Demo').first);
          for (var i = 0; i < 3; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }

          expect(find.byType(MiniGameHubScreen), findsOneWidget);

          // Can navigate to Sprite Arena
          await tester.tap(
            find.byWidgetPredicate(
              (widget) =>
                  widget is CommonButton && widget.label == '2D Sprite Arena',
            ),
          );
          for (var i = 0; i < 3; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(find.byType(SpriteArenaDemoScreen), findsOneWidget);

          Get.back();
          for (var i = 0; i < 8; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(find.byType(SpriteArenaDemoScreen), findsNothing);
          expect(find.byType(MiniGameHubScreen), findsOneWidget);

          await tester.tap(
            find.byWidgetPredicate(
              (widget) =>
                  widget is CommonButton && widget.label == 'Match-3 Lite',
            ),
          );
          for (var i = 0; i < 3; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(find.byType(Match3LiteScreen), findsOneWidget);
          expect(tester.takeException(), isNull);

          Get.back();
          for (var i = 0; i < 8; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(find.byType(MiniGameHubScreen), findsOneWidget);

          // Can navigate to Classic Flame demo
          await tester.tap(
            find.byWidgetPredicate(
              (widget) =>
                  widget is CommonButton &&
                  widget.label == 'Classic Flame Demo',
            ),
          );
          for (var i = 0; i < 3; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(find.byType(GameDemoScreen), findsOneWidget);

          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'tap "Daily Rewards" → điều hướng thật sang DailyRewardScreen',
        (tester) async {
          await _boot();

          await tester.pumpWidget(_wrap(const HomeScreen()));
          await tester.pump(const Duration(milliseconds: 100));

          await tester.tap(
            find.widgetWithText(NeonButton, 'Daily Rewards').first,
          );
          for (var i = 0; i < 3; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }

          expect(find.byType(DailyRewardScreen), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets('tap "Shop" → điều hướng thật sang ShopScreen', (
        tester,
      ) async {
        await _boot();

        await tester.pumpWidget(_wrap(const HomeScreen()));
        await tester.pump(const Duration(milliseconds: 100));

        await tester.tap(find.widgetWithText(NeonButton, 'Shop').first);
        for (var i = 0; i < 3; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }

        expect(find.byType(ShopScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('tap "Save & Cloud" → điều hướng thật sang SaveCloudScreen', (
        tester,
      ) async {
        await _boot();

        await tester.pumpWidget(_wrap(const HomeScreen()));
        await tester.pump(const Duration(milliseconds: 100));

        await tester.tap(find.widgetWithText(NeonButton, 'Save & Cloud').first);
        for (var i = 0; i < 3; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }

        expect(find.byType(SaveCloudScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });
  });

  group('SettingsScreen without AudioManager registered', () {
    testWidgets('does not crash (regression: bare Obx on a null-guarded '
        'AudioManager throws "improper use of a GetX")', (tester) async {
      await _boot();
      expect(Get.isRegistered<AudioManager>(), isFalse);

      await tester.pumpWidget(_wrap(const SettingsScreen()));
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      // Dark-mode, accessibility, and pseudo-locale (FEAT-79, always
      // visible under kDebugMode which flutter test always runs as)
      // switches remain available without audio.
      expect(find.byType(CandyToggleSwitch), findsNWidgets(3));
      expect(find.widgetWithText(CommonListTile, 'Dark Mode'), findsOneWidget);
      // Language picker still renders fine on its own.
      expect(find.text('Language'), findsOneWidget);
    });
  });

  group('SettingsScreen with AudioManager registered', () {
    testWidgets('renders the sound switch and toggles mute', (tester) async {
      await _boot();
      final audio = Get.put(AudioManager(), permanent: true);
      expect(audio.muted.value, isFalse);

      await tester.pumpWidget(_wrap(const SettingsScreen()));
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      final soundRow = find.widgetWithText(CommonListTile, 'Sound');
      expect(soundRow, findsOneWidget);
      final soundSwitch = find.descendant(
        of: soundRow,
        matching: find.byType(CandyToggleSwitch),
      );
      expect(tester.widget<CandyToggleSwitch>(soundSwitch).value, isTrue);

      await tester.tap(soundSwitch);
      await tester.pump(const Duration(milliseconds: 100));

      expect(audio.muted.value, isTrue);
      expect(tester.widget<CandyToggleSwitch>(soundSwitch).value, isFalse);
    });

    testWidgets(
      'ENH-95: hiện 2 slider BGM/SFX có semantics, kéo cập nhật volume và vẫn '
      'hiện dù đang mute',
      (tester) async {
        await _boot();
        final audio = Get.put(AudioManager(), permanent: true);
        audio.toggleMute();

        await tester.pumpWidget(_wrap(const SettingsScreen()));
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.byType(CandySlider), findsNWidgets(2));
        final bgmSemantics = tester.getSemantics(
          find
              .ancestor(
                of: find.byType(CandySlider).first,
                matching: find.byType(Semantics),
              )
              .first,
        );
        expect(bgmSemantics.label, 'Background music volume');

        await tester.drag(
          find.descendant(
            of: find.byType(CandySlider).first,
            matching: find.byType(Slider),
          ),
          const Offset(-200, 0),
        );
        await tester.pump(const Duration(milliseconds: 100));

        expect(audio.bgmVolume.value, lessThan(1.0));
        expect(tester.takeException(), isNull);
      },
      semanticsEnabled: true,
    );
  });

  group('SettingsScreen with WakeLockService registered', () {
    testWidgets('renders the keep-screen-on switch and toggles it', (
      tester,
    ) async {
      await _boot();
      final wakeLock = Get.put(WakeLockService(), permanent: true);
      expect(wakeLock.enabled.value, isTrue);

      await tester.pumpWidget(_wrap(const SettingsScreen()));
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      final row = find.widgetWithText(CommonListTile, 'Keep Screen On');
      expect(row, findsOneWidget);
      final wakeLockSwitch = find.descendant(
        of: row,
        matching: find.byType(CandyToggleSwitch),
      );
      expect(tester.widget<CandyToggleSwitch>(wakeLockSwitch).value, isTrue);

      await tester.tap(wakeLockSwitch);
      await tester.pump(const Duration(milliseconds: 100));

      expect(wakeLock.enabled.value, isFalse);
      expect(tester.widget<CandyToggleSwitch>(wakeLockSwitch).value, isFalse);
    });
  });

  group('SettingsScreen without WakeLockService registered', () {
    testWidgets('does not crash and does not render the keep-screen-on row', (
      tester,
    ) async {
      await _boot();
      expect(Get.isRegistered<WakeLockService>(), isFalse);

      await tester.pumpWidget(_wrap(const SettingsScreen()));
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      expect(find.text('Keep Screen On'), findsNothing);
    });
  });

  group('SettingsScreen dark mode toggle', () {
    testWidgets(
      'toggling persists StorageKeys.themeDark and flips NeonTheme.dark',
      (tester) async {
        final store = await _boot();
        expect(NeonTheme.dark, isFalse);

        await tester.pumpWidget(_wrap(const SettingsScreen()));
        await tester.pump(const Duration(milliseconds: 100));

        final darkRow = find.widgetWithText(CommonListTile, 'Dark Mode');
        final darkSwitch = find.descendant(
          of: darkRow,
          matching: find.byType(CandyToggleSwitch),
        );
        expect(tester.widget<CandyToggleSwitch>(darkSwitch).value, isFalse);

        await tester.tap(darkSwitch);
        await tester.pump(const Duration(milliseconds: 100));

        expect(NeonTheme.dark, isTrue);
        expect(store.getBool(StorageKeys.themeDark, def: false), isTrue);
        expect(tester.widget<CandyToggleSwitch>(darkSwitch).value, isTrue);
      },
    );
  });

  group('ENH-54: _pickLanguage', () {
    // The sheet's slide-up entrance animation lands its rows far enough
    // down that a real screen tap can't reliably land on them within a
    // bounded pump (verified empirically — its AnimationController only
    // starts ticking on its own first frame, so timing it exactly via
    // pump(duration) races with NeonBg's already-running permanent Ticker
    // on the screen underneath). Invoking the row's own `onTap` directly
    // exercises the exact same production callback `_pickLanguage` wires
    // up, without depending on the sheet's transition having visually
    // settled at a precise pixel position.
    Future<void> tapLocaleRow(WidgetTester tester, String languageCode) async {
      final tile = tester.widget<CommonListTile>(
        find.widgetWithText(CommonListTile, languageCode).last,
      );
      tile.onTap!();
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets(
      'tap Language row mở bottom sheet, chọn locale khác → LocaleService.current đổi đúng và subtitle cập nhật',
      (tester) async {
        final store = await _boot();
        final localeService = Get.find<LocaleService>();
        expect(localeService.current.value.languageCode, 'en');

        await tester.pumpWidget(_wrap(const SettingsScreen()));
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('EN'), findsOneWidget);

        await tester.tap(find.widgetWithText(CommonListTile, 'Language'));
        await tester.pump(const Duration(milliseconds: 100));

        // Bottom sheet lists 1 CommonListTile per supported locale (EN, VI)
        // — the current one (EN) is checked, VI isn't yet.
        expect(find.widgetWithText(CommonListTile, 'VI'), findsOneWidget);

        await tapLocaleRow(tester, 'VI');

        expect(localeService.current.value.languageCode, 'vi');
        expect(
          store.getString(StorageKeys.localeCode),
          AppTranslations.codeOf(const Locale('vi')),
        );
        // Sheet closed, subtitle back on SettingsScreen now reads VI.
        expect(find.byType(SettingsScreen), findsOneWidget);
        expect(find.text('VI'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'chọn lại đúng locale hiện tại (EN) → không đổi gì, sheet vẫn đóng bình thường',
      (tester) async {
        final store = await _boot();
        final localeService = Get.find<LocaleService>();

        await tester.pumpWidget(_wrap(const SettingsScreen()));
        await tester.pump(const Duration(milliseconds: 100));

        await tester.tap(find.widgetWithText(CommonListTile, 'Language'));
        await tester.pump(const Duration(milliseconds: 100));

        await tapLocaleRow(tester, 'EN');

        expect(localeService.current.value.languageCode, 'en');
        expect(
          store.getString(StorageKeys.localeCode),
          AppTranslations.codeOf(const Locale('en')),
        );
        expect(find.byType(SettingsScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group("SettingsScreen What's new row", () {
    testWidgets('opens the sheet in English and Vietnamese, records nothing', (
      tester,
    ) async {
      final store = await _boot();
      await tester.pumpWidget(_wrap(const SettingsScreen()));
      await tester.pump(const Duration(milliseconds: 100));

      final row = find.byKey(const Key('settingsWhatsNew'));
      expect(row, findsOneWidget);
      await tester.ensureVisible(row);
      await tester.pump();
      await tester.tap(row);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Quantity picker'), findsOneWidget);
      expect(find.byType(BottomSheet), findsOneWidget);
      // Opening it by hand must not mark any release as seen.
      expect(store.getString(StorageKeys.onboardingSeenV1), isNull);

      await tester.tap(find.byKey(const ValueKey('whatsNewClose')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(BottomSheet), findsNothing);
    });
  });

  group('SettingsScreen color blind safe toggle', () {
    testWidgets('toggling persists and updates the gem palette', (
      tester,
    ) async {
      final store = await _boot();
      expect(NeonTheme.colorBlindSafe, isFalse);

      await tester.pumpWidget(_wrap(const SettingsScreen()));
      await tester.pump(const Duration(milliseconds: 100));

      final row = find.widgetWithText(CommonListTile, 'Color-blind Safe');
      final toggle = find.descendant(
        of: row,
        matching: find.byType(CandyToggleSwitch),
      );
      await tester.tap(toggle);
      await tester.pump(const Duration(milliseconds: 100));

      expect(NeonTheme.colorBlindSafe, isTrue);
      expect(store.getBool(StorageKeys.colorBlindSafe), isTrue);
      expect(NeonTheme.gemColors, NeonTheme.colorBlindSafeGemColors);
    });
  });

  group('FEAT-79: Pseudo-locale (QA) toggle', () {
    testWidgets(
      'bật toggle -> title đổi sang bản pseudo-localize; tắt lại -> về tiếng Anh gốc',
      (tester) async {
        await _boot();
        await tester.pumpWidget(_wrap(const SettingsScreen()));
        await tester.pump(const Duration(milliseconds: 100));

        // NeonAppBar's title renders via StrokeText — a stroke layer +
        // fill layer, each its own Text widget with identical text, so
        // any assertion here uses findsWidgets (>=1) not findsOneWidget.
        expect(find.text('Settings'), findsWidgets);

        final row = find.widgetWithText(CommonListTile, 'Pseudo-locale (QA)');
        expect(row, findsOneWidget);
        // Invoking onChanged directly (not tester.tap) — same workaround
        // as `tapLocaleRow` above: Get.updateLocale ultimately calls
        // GetX's forceAppUpdate/performReassemble, which conflicts with
        // Flutter test's scheduler-phase assertion when triggered from
        // inside a real simulated gesture's frame.
        CandyToggleSwitch toggleWidget() => tester.widget<CandyToggleSwitch>(
          find.descendant(of: row, matching: find.byType(CandyToggleSwitch)),
        );

        toggleWidget().onChanged!(true);
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text(pseudoLocalize('Settings')), findsWidgets);
        expect(find.text('Settings'), findsNothing);
        expect(tester.takeException(), isNull);

        toggleWidget().onChanged!(false);
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('Settings'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('FEAT-94: PlayerDataRightsService tiles', () {
    testWidgets('tap "Request Data Export" -> shows toast with key count', (
      tester,
    ) async {
      final store = await _boot();
      await store.setString('demo_key', 'demo_value');

      await tester.pumpWidget(_wrap(const SettingsScreen()));
      await tester.pump(const Duration(milliseconds: 100));

      final exportFinder = find.byKey(const Key('settingsRequestExport'));

      // IDEA-59: SaveHealthCard (debug-only) now renders above this tile,
      // pushing it far enough down that this ListView (a Sliver list,
      // lazy even with a plain `children:` list) never builds it into
      // the element tree until scrolled into range — `ensureVisible`
      // can't help (needs the element to already exist); scroll
      // incrementally like `cookbook_screen_test.dart`'s own
      // `_scrollUntilVisible` does for the same reason.
      await tester.scrollUntilVisible(
        exportFinder,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      // scrollUntilVisible stops the moment the target FIRST overlaps
      // the viewport at all (even by 1px) — nudge a bit further so its
      // center is actually hit-testable, not just technically visible.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -150));
      await tester.pump(const Duration(milliseconds: 100));
      expect(exportFinder, findsOneWidget);
      await tester.tap(exportFinder);
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.textContaining('Exported'), findsOneWidget);
      expect(tester.takeException(), isNull);
      // Drain the toast's auto-dismiss timer before the test ends.
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets(
      'tap "Request Data Erasure" then Cancel -> does NOT delete anything, storage intact',
      (tester) async {
        final store = await _boot();
        await store.setString('demo_key', 'demo_value');

        await tester.pumpWidget(_wrap(const SettingsScreen()));
        await tester.pump(const Duration(milliseconds: 100));

        final erasureFinder = find.byKey(const Key('settingsRequestErasure'));
        await tester.scrollUntilVisible(
          erasureFinder,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        // Same nudge as the export tile's own test above.
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -150));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(erasureFinder);
        // NeonDialog wraps its content in an IgnorePointer during its
        // 220ms entrance transition (neon_dialog.dart) — a shorter pump
        // taps while it's still absorbing pointer events, missing the
        // button entirely.
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Delete all data?'), findsOneWidget);

        // Same robust direct-invoke as the confirm case below — a
        // coordinate-based tap() here intermittently misses too.
        final cancelButton = tester.widget<NeonDialogButton>(
          find.byWidgetPredicate(
            (w) => w is NeonDialogButton && w.action.label == 'Cancel',
          ),
        );
        cancelButton.action.onTap();
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          find.text('Delete all data?'),
          findsNothing,
          reason: 'dialog must close after Cancel',
        );
        expect(store.exportAll(), isNotEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'tap "Request Data Erasure" then confirm -> deletes storage, shows toast receipt',
      (tester) async {
        final store = await _boot();
        await store.setString('demo_key', 'demo_value');

        await tester.pumpWidget(_wrap(const SettingsScreen()));
        await tester.pump(const Duration(milliseconds: 100));

        final erasureFinder = find.byKey(const Key('settingsRequestErasure'));
        await tester.scrollUntilVisible(
          erasureFinder,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        // Same nudge as the export tile's own test above.
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -150));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(erasureFinder);
        await tester.pump(const Duration(milliseconds: 300));

        // The confirm button's tap coordinate sometimes lands on an
        // IgnorePointer left over from the route transition, even after
        // pumping well past its 220ms duration (a coordinate-hit-test
        // flakiness the "Cancel" case above doesn't hit, likely position-
        // dependent) — invoke its own onTap directly instead, same
        // workaround `tapLocaleRow` above already uses for a similar
        // route-transition-timing issue.
        final confirmButton = tester.widget<NeonDialogButton>(
          find.byWidgetPredicate(
            (w) => w is NeonDialogButton && w.action.label == 'Delete',
          ),
        );
        confirmButton.action.onTap();
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          find.text('Delete all data?'),
          findsNothing,
          reason: 'dialog must close after Delete',
        );
        expect(store.exportAll(), isEmpty);
        // The toast itself has its own ~220ms entrance animation, on top
        // of the dialog-close pump above — give it 1 more settle window.
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.textContaining('Erased'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(seconds: 3));
      },
    );
  });
}
