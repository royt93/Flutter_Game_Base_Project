import 'package:flutter/material.dart';

import '../../../core/debug_log.dart';
import '../../../core/neon_theme.dart';
import '../../../core/onboarding_coordinator_service.dart';
import 'bottom_sheet_panel.dart';
import 'common_button.dart';

/// One line of a "what's new" sheet: an [icon], a short [title] and a longer
/// [description]. The app supplies the text; the kit keeps none.
class WhatsNewItem {
  WhatsNewItem({
    required this.icon,
    required this.title,
    required this.description,
  }) {
    if (title.trim().isEmpty) {
      throw ArgumentError.value(title, 'title', 'must not be blank');
    }
  }

  final IconData icon;
  final String title;
  final String description;
}

/// A bottom sheet that lists what changed in a release, shown once per release.
///
/// [showIfUnseen] opens the sheet only when the player has not yet seen
/// [releaseNumber] for [flowId], then records it as seen when the sheet closes
/// (by the button, a swipe down or a tap outside), so it does not come back. A
/// player who skipped several releases sees only the newest one: seen state is
/// one number per flow and `isFlowSeen` treats any stored number at or above
/// [releaseNumber] as seen. [show] always opens the sheet and records nothing,
/// for a "What's new" row in settings.
///
/// The app gives a [releaseNumber] that rises with every release that has new
/// content (it is a plain integer, not the app version string, so the kit never
/// has to compare versions). Seen state lives in [OnboardingCoordinatorService]:
/// pass [coordinator], or register that service and it is found for you. If no
/// service is available [showIfUnseen] shows nothing and returns false, since
/// showing the sheet on every launch would be worse than not showing it.
///
/// An empty [items] list shows nothing (and is not recorded as seen). A blank
/// [flowId] or a [releaseNumber] below 1 throws [ArgumentError]. A second call
/// for the same flow while its sheet is open is ignored.
class WhatsNewSheet {
  const WhatsNewSheet._();

  // Open sheets by flow id. Each holds a token and the opener's mounted check;
  // an entry whose screen was torn down without the sheet completing counts as
  // closed, so it cannot block that flow for the rest of the app's life.
  static final Map<String, _OpenSheet> _open = {};

  /// Shows the sheet if [releaseNumber] is unseen. Returns whether it was
  /// shown, completing when the sheet is closed.
  static Future<bool> showIfUnseen(
    BuildContext context, {
    required String flowId,
    required int releaseNumber,
    required List<WhatsNewItem> items,
    String title = "What's new",
    String closeLabel = 'Got it',
    OnboardingCoordinatorService? coordinator,
  }) async {
    if (flowId.trim().isEmpty) {
      throw ArgumentError.value(flowId, 'flowId', 'must not be blank');
    }
    if (releaseNumber < 1) {
      throw ArgumentError.value(releaseNumber, 'releaseNumber', 'must be >= 1');
    }
    if (items.isEmpty) return false;
    final existing = _open[flowId];
    if (existing != null && existing.isMounted()) return false;
    final service = coordinator ?? OnboardingCoordinatorService.maybe;
    if (service == null) {
      dlog('WhatsNewSheet: no OnboardingCoordinatorService, not shown');
      return false;
    }
    if (service.isFlowSeen(flowId, version: releaseNumber)) return false;
    final entry = _OpenSheet(() => context.mounted);
    _open[flowId] = entry;
    try {
      await _present(context, title, closeLabel, items);
      service.markFlowSeen(flowId, version: releaseNumber);
    } finally {
      if (identical(_open[flowId], entry)) _open.remove(flowId);
    }
    return true;
  }

  /// Opens the sheet without checking or recording anything. Returns when it
  /// is closed. An empty [items] list opens nothing.
  static Future<void> show(
    BuildContext context, {
    required List<WhatsNewItem> items,
    String title = "What's new",
    String closeLabel = 'Got it',
  }) async {
    if (items.isEmpty) return;
    await _present(context, title, closeLabel, items);
  }

  static Future<void> _present(
    BuildContext context,
    String title,
    String closeLabel,
    List<WhatsNewItem> items,
  ) {
    return showCommonBottomSheet<void>(
      context,
      child: WhatsNewSheetBody(
        title: title,
        closeLabel: closeLabel,
        items: items,
      ),
    );
  }
}

class _OpenSheet {
  _OpenSheet(this.isMounted);

  final bool Function() isMounted;
}

/// The content of the What's new sheet (title, the items and the close
/// button), without the bottom-sheet route around it. [WhatsNewSheet] shows it
/// for you; use this directly only to place the same content in your own layout
/// or dialog. Closing pops the nearest route, like the built-in sheet does.
class WhatsNewSheetBody extends StatelessWidget {
  const WhatsNewSheetBody({
    super.key,
    required this.title,
    required this.closeLabel,
    required this.items,
  });

  final String title;
  final String closeLabel;
  final List<WhatsNewItem> items;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.7,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Padding(
              padding: const EdgeInsets.only(bottom: NeonTheme.s16),
              child: Text(
                title,
                style: TextStyle(
                  color: NeonTheme.ink,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: NeonTheme.s16),
              itemBuilder: (_, i) {
                final item = items[i];
                return MergeSemantics(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(item.icon, color: NeonTheme.purple, size: 28),
                      const SizedBox(width: NeonTheme.s16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: TextStyle(
                                color: NeonTheme.ink,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (item.description.trim().isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  item.description,
                                  style: TextStyle(
                                    color: NeonTheme.inkSoft,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: NeonTheme.s16),
          CommonButton(
            key: const ValueKey('whatsNewClose'),
            label: closeLabel,
            onTap: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}
