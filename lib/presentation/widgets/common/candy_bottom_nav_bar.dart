import 'package:flutter/material.dart';

import '../../../core/neon_theme.dart';
import '../pressable_scale.dart';

/// One destination in a [CandyBottomNavBar]: an [icon], a short [label] and an
/// optional unread [badgeCount].
///
/// [badgeCount] null or 0 shows no badge; a positive number shows it (capped at
/// "99+"). A negative count throws [ArgumentError].
class CandyBottomNavItem {
  CandyBottomNavItem({
    required this.icon,
    required this.label,
    this.badgeCount,
    this.selectedIcon,
    this.semanticLabel,
  }) {
    if (label.trim().isEmpty) {
      throw ArgumentError.value(label, 'label', 'must not be blank');
    }
    final count = badgeCount;
    if (count != null && count < 0) {
      throw ArgumentError.value(count, 'badgeCount', 'must be >= 0');
    }
  }

  final IconData icon;

  /// Icon shown while this item is selected; defaults to [icon].
  final IconData? selectedIcon;
  final String label;
  final int? badgeCount;

  /// What a screen reader says instead of [label].
  final String? semanticLabel;

  bool get _hasBadge => (badgeCount ?? 0) > 0;
}

/// A flat bottom navigation bar with 3 to 5 destinations, each an icon with a
/// label and an optional count badge. The selected item gets a highlighted pill
/// that slides between items (it jumps when reduced motion is on).
///
/// It is a controlled widget: [currentIndex] is the selected item and
/// [onChanged] reports a tap on a different item. It does not manage routes or
/// pages; the app switches content itself. Tapping the already selected item
/// does nothing, and a null [onChanged] disables the whole bar.
///
/// Each item is announced as a selected-or-not button with its label and, when
/// it has one, "N unread". Items follow the reading direction, so the first
/// item is on the right in a right-to-left layout. The constructor throws
/// [ArgumentError] for fewer than 3 or more than 5 items, or a [currentIndex]
/// outside the list.
class CandyBottomNavBar extends StatelessWidget {
  CandyBottomNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onChanged,
    this.activeColor,
    this.height = 64,
  }) {
    if (items.length < 3 || items.length > 5) {
      throw ArgumentError.value(
        items.length,
        'items.length',
        'CandyBottomNavBar supports 3-5 items',
      );
    }
    if (currentIndex < 0 || currentIndex >= items.length) {
      throw ArgumentError.value(
        currentIndex,
        'currentIndex',
        'must be within 0..${items.length - 1}',
      );
    }
    if (!height.isFinite || height < 48) {
      throw ArgumentError.value(height, 'height', 'must be >= 48');
    }
  }

  final List<CandyBottomNavItem> items;
  final int currentIndex;
  final ValueChanged<int>? onChanged;
  final Color? activeColor;
  final double height;

  @override
  Widget build(BuildContext context) {
    final active = activeColor ?? NeonTheme.purple;
    final enabled = onChanged != null;
    final n = items.length;
    final reduced = NeonTheme.reducedMotion(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: NeonTheme.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: NeonTheme.drop(y: -2, blur: 10),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: height,
          child: LayoutBuilder(
            builder: (context, box) {
              final slot = box.maxWidth / n;
              return Stack(
                children: [
                  AnimatedAlign(
                    duration: reduced
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    curve: Curves.easeOutBack,
                    alignment: AlignmentDirectional(
                      -1 + 2 * currentIndex / (n - 1),
                      0,
                    ),
                    // The 6dp gap is inside the slot-wide box, so the pill stays
                    // centred under its item at both ends of the bar.
                    child: SizedBox(
                      width: slot,
                      height: height - 12,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: DecoratedBox(
                          key: const ValueKey('nav_pill'),
                          decoration: BoxDecoration(
                            color: active.withValues(
                              alpha: enabled ? 0.18 : 0.08,
                            ),
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < n; i++)
                        Expanded(
                          child: _NavTile(
                            item: items[i],
                            selected: i == currentIndex,
                            enabled: enabled,
                            color: active,
                            onTap: !enabled || i == currentIndex
                                ? null
                                : () => onChanged!(i),
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.item,
    required this.selected,
    required this.enabled,
    required this.color,
    required this.onTap,
  });

  final CandyBottomNavItem item;
  final bool selected;
  final bool enabled;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tint = !enabled
        ? NeonTheme.muted
        : selected
        ? color
        : NeonTheme.inkSoft;
    final spoken = item.semanticLabel ?? item.label;
    final label = item._hasBadge
        ? '$spoken, ${item.badgeCount} unread'
        : spoken;
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        enabled: enabled,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: PressableScale(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(
                        selected ? (item.selectedIcon ?? item.icon) : item.icon,
                        color: tint,
                        size: 26,
                      ),
                      if (item._hasBadge)
                        PositionedDirectional(
                          end: -10,
                          top: -6,
                          child: _Badge(count: item.badgeCount!),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tint,
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final fill = NeonTheme.red;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white, width: 1.5),
      ),
      alignment: Alignment.center,
      child: Text(
        count > 99 ? '99+' : '$count',
        style: TextStyle(
          color: NeonTheme.textOnFill(fill),
          fontSize: 9,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
