import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:roy_casual_kit/roy_casual_kit.dart';

/// Minimal settings screen: locale picker + audio mute toggle. Exercises the
/// 3 kept StorageKeys end to end; extend per-project.
///
/// NeonAppBar is a plain widget (not a PreferredSizeWidget), so it's placed
/// inside the body's Column rather than passed to Scaffold's `appBar:`.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // FEAT-79: debug-only QA toggle — never shown outside kDebugMode, so it
  // can never leak into a release build's UI (see
  // PseudoLocaleTranslations's own doc comment for the same discipline at
  // the translations-data level).
  bool _pseudoLocaleEnabled = false;
  Locale? _localeBeforePseudo;

  // FEAT-94: reuses the app's real StorageService singleton — an export/
  // erasure request operates on the SAME storage every other screen reads/
  // writes, not a throwaway instance. Null only if StorageService was
  // never registered (e.g. a test that boots without it), matching this
  // screen's existing `AudioManager.maybe`/`WakeLockService.maybe` posture.
  late final PlayerDataRightsService? _dataRights = StorageService.maybe != null
      ? PlayerDataRightsService(storage: StorageService.to)
      : null;

  Future<void> _requestExport() async {
    final rights = _dataRights;
    if (rights == null) return;
    final receipt = rights.requestExport();
    if (!mounted) return;
    ToastBanner.show(
      context,
      message: 'settings_export_success'.trParams({
        'count': '${receipt.data.length}',
        'version': '${receipt.schemaVersion}',
        'time': '${DateTime.fromMillisecondsSinceEpoch(receipt.exportedAtMs)}',
      }),
    );
  }

  Future<void> _requestErasure() async {
    final rights = _dataRights;
    if (rights == null) return;
    final receipt = await rights.requestErasure();
    if (!mounted) return;
    ToastBanner.show(
      context,
      message: 'settings_erasure_success'.trParams({
        'count': '${receipt.erasedKeyCount}',
        'time': '${DateTime.fromMillisecondsSinceEpoch(receipt.completedAtMs)}',
      }),
    );
  }

  void _togglePseudoLocale(bool enabled, LocaleService locale) {
    if (enabled) {
      _localeBeforePseudo = locale.current.value;
      Get.addTranslations(
        PseudoLocaleTranslations(baseKeys: AppTranslations().keys['en']!).keys,
      );
      Get.updateLocale(PseudoLocaleTranslations.defaultLocale);
    } else {
      Get.updateLocale(_localeBeforePseudo ?? AppTranslations.fallback);
    }
    setState(() => _pseudoLocaleEnabled = enabled);
  }

  @override
  Widget build(BuildContext context) {
    final locale = Get.find<LocaleService>();
    final audio = AudioManager.maybe;
    final wakeLock = WakeLockService.maybe;
    return Scaffold(
      body: NeonBg(
        child: SafeArea(
          child: Column(
            children: [
              NeonAppBar(title: 'settings'.tr, onBack: Get.back),
              Expanded(
                child: ListView(
                  children: [
                    Obx(
                      () => SettingsChoiceTile<Locale>(
                        title: 'language'.tr,
                        subtitle: locale.current.value.languageCode
                            .toUpperCase(),
                        options: [
                          for (final language in AppTranslations.supported)
                            SettingsChoiceOption(
                              value: language,
                              label: language.languageCode.toUpperCase(),
                            ),
                        ],
                        selected: locale.current.value,
                        onSelected: locale.change,
                      ),
                    ),
                    // AudioManager may not be registered (e.g.
                    // `app(withAudio: false)`, used by tests) — the
                    // null-check must sit outside Obx, or `?.` short-circuits
                    // and Obx registers no observable, which GetX treats as
                    // "improper use of a GetX".
                    if (audio != null) ...[
                      Obx(
                        () => SettingsSwitchTile(
                          title: 'sound'.tr,
                          value: !audio.muted.value,
                          onChanged: (_) => audio.toggleMute(),
                        ),
                      ),
                      // ENH-95: mute is a separate orthogonal gate — these
                      // sliders stay enabled and keep their saved value even
                      // while muted, exactly like the volume knobs on a real
                      // mixer stay where you left them while the channel is
                      // muted.
                      Obx(
                        () => SettingsSliderTile(
                          title: 'bgm_volume'.tr,
                          valueLabel:
                              '${(audio.bgmVolume.value * 100).round()}%',
                          value: audio.bgmVolume.value,
                          activeColor: NeonTheme.purple,
                          onChanged: audio.setBgmVolume,
                        ),
                      ),
                      Obx(
                        () => SettingsSliderTile(
                          title: 'sfx_volume'.tr,
                          valueLabel:
                              '${(audio.sfxVolume.value * 100).round()}%',
                          value: audio.sfxVolume.value,
                          activeColor: NeonTheme.cyan,
                          onChanged: audio.setSfxVolume,
                        ),
                      ),
                    ],
                    // Same null-outside-Obx reasoning as AudioManager above —
                    // WakeLockService may not be registered (e.g. a test that
                    // boots without the wakeLock module).
                    if (wakeLock != null)
                      Obx(
                        () => SettingsSwitchTile(
                          title: 'keep_screen_on'.tr,
                          value: wakeLock.enabled.value,
                          onChanged: wakeLock.setEnabled,
                        ),
                      ),
                    CommonListTile(
                      key: const Key('settingsWhatsNew'),
                      title: 'whats_new_title'.tr,
                      subtitle: 'whats_new_row_subtitle'.tr,
                      leading: Icon(
                        Icons.new_releases_outlined,
                        color: NeonTheme.purple,
                      ),
                      trailing: Icon(
                        Icons.chevron_right,
                        color: NeonTheme.inkSoft,
                      ),
                      onTap: () => WhatsNewSheet.show(
                        context,
                        title: 'whats_new_title'.tr,
                        closeLabel: 'whats_new_close'.tr,
                        items: [
                          WhatsNewItem(
                            icon: Icons.tune,
                            title: 'settings'.tr,
                            description:
                                'Switches, sliders, pickers and a confirmed reset in one tidy section.',
                          ),
                          WhatsNewItem(
                            icon: Icons.add_circle_outline,
                            title: 'Quantity picker',
                            description:
                                'Tap or hold + and - to pick an amount within a range.',
                          ),
                        ],
                      ),
                    ),
                    SettingsSwitchTile(
                      title: 'dark_mode'.tr,
                      value: NeonTheme.dark,
                      onChanged: (v) {
                        StorageService.maybe?.setBool(StorageKeys.themeDark, v);
                        setState(() => NeonTheme.dark = v);
                      },
                    ),
                    SettingsSwitchTile(
                      title: 'color_blind_safe'.tr,
                      value: NeonTheme.colorBlindSafe,
                      onChanged: (v) {
                        StorageService.maybe?.setBool(
                          StorageKeys.colorBlindSafe,
                          v,
                        );
                        setState(() => NeonTheme.colorBlindSafe = v);
                      },
                    ),
                    // FEAT-79: QA-only, never shown in a release build —
                    // catches hardcoded strings (stay plain ASCII while
                    // everything real turns accented) and overflow
                    // (pseudo-localized text runs ~40% longer) before a
                    // real translator ever touches a key.
                    if (kDebugMode)
                      SettingsSwitchTile(
                        title: 'Pseudo-locale (QA)',
                        subtitle: 'settings_pseudo_locale_subtitle'.tr,
                        value: _pseudoLocaleEnabled,
                        onChanged: (v) => _togglePseudoLocale(v, locale),
                      ),
                    // IDEA-59: QA/support self-check — "is the save
                    // currently healthy" without pulling device logs.
                    // Debug-only, same reasoning as the pseudo-locale tile
                    // above (a normal player never needs this).
                    if (kDebugMode && StorageService.maybe != null)
                      const Padding(
                        padding: EdgeInsets.all(NeonTheme.s16),
                        child: SaveHealthCard(),
                      ),
                    // FEAT-94: GDPR/CCPA-style "player requested their
                    // data" workflow — both tiles are no-ops (never call
                    // PlayerDataRightsService) if StorageService was never
                    // registered.
                    if (_dataRights != null) ...[
                      CommonListTile(
                        key: const Key('settingsRequestExport'),
                        title: 'settings_request_export_title'.tr,
                        subtitle: 'settings_request_export_subtitle'.tr,
                        trailing: Icon(
                          Icons.download_outlined,
                          color: NeonTheme.inkSoft,
                        ),
                        onTap: _requestExport,
                      ),
                      SettingsDangerTile(
                        key: const Key('settingsRequestErasure'),
                        title: 'settings_request_erasure_title'.tr,
                        subtitle: 'settings_request_erasure_subtitle'.tr,
                        leading: Icon(
                          Icons.delete_outline,
                          color: NeonTheme.red,
                        ),
                        confirmTitle: 'settings_erasure_dialog_title'.tr,
                        confirmMessage: 'settings_erasure_dialog_message'.tr,
                        confirmLabel: 'settings_erasure_dialog_confirm'.tr,
                        onConfirmed: _requestErasure,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
