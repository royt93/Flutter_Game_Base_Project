import 'package:flutter/material.dart';

import '../../../core/neon_theme.dart';
import 'bottom_sheet_panel.dart';
import 'candy_slider.dart';
import 'confirm_dialog.dart';
import 'list_tile_row.dart';
import 'section_header.dart';
import 'toggle_switch.dart';

/// A labeled grouping container for settings rows ([SettingsSwitchTile],
/// [SettingsSliderTile], etc.).
///
/// Composes a [SectionHeader] above [children] with consistent spacing,
/// matching the candy design system.
class SettingsSection extends StatelessWidget {
  SettingsSection({
    super.key,
    required this.title,
    required this.children,
    this.trailing,
    this.spacing = NeonTheme.s8,
  }) {
    if (title.trim().isEmpty) {
      throw ArgumentError.value(title, 'title', 'must not be empty');
    }
    if (!spacing.isFinite || spacing < 0) {
      throw ArgumentError.value(
        spacing,
        'spacing',
        'must be finite and non-negative',
      );
    }
  }

  final String title;
  final List<Widget> children;
  final Widget? trailing;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: title, trailing: trailing),
        SizedBox(height: spacing),
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) SizedBox(height: spacing),
          children[i],
        ],
      ],
    );
  }
}

/// A settings row with an integrated [CandyToggleSwitch].
///
/// Tapping anywhere on the tile toggles [value] when [enabled] is true and
/// [onChanged] is non-null.
class SettingsSwitchTile extends StatelessWidget {
  SettingsSwitchTile({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    required this.value,
    required this.onChanged,
    this.activeColor,
    this.enabled = true,
  }) {
    if (title.trim().isEmpty) {
      throw ArgumentError.value(title, 'title', 'must not be empty');
    }
  }

  final String title;
  final String? subtitle;
  final Widget? leading;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color? activeColor;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final canToggle = enabled && onChanged != null;
    return CommonListTile(
      title: title,
      subtitle: subtitle,
      leading: leading,
      trailing: CandyToggleSwitch(
        value: value,
        onChanged: canToggle ? onChanged : null,
        activeColor: activeColor,
      ),
      onTap: canToggle ? () => onChanged!(!value) : null,
    );
  }
}

/// A settings row containing a title, optional value label, and a full-width
/// [CandySlider].
class SettingsSliderTile extends StatelessWidget {
  SettingsSliderTile({
    super.key,
    required this.title,
    this.subtitle,
    this.valueLabel,
    this.leading,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.activeColor,
    this.enabled = true,
  }) {
    if (title.trim().isEmpty) {
      throw ArgumentError.value(title, 'title', 'must not be empty');
    }
    if (!min.isFinite || !max.isFinite || min >= max || !(max - min).isFinite) {
      throw ArgumentError.value(
        min,
        'min',
        'requires finite range with min < max',
      );
    }
    if (!value.isFinite || value < min || value > max) {
      throw ArgumentError.value(value, 'value', 'must be within [$min, $max]');
    }
    if (divisions != null && divisions! <= 0) {
      throw ArgumentError.value(divisions, 'divisions', 'must be positive');
    }
  }

  final String title;
  final String? subtitle;
  final String? valueLabel;
  final Widget? leading;
  final double value;
  final ValueChanged<double>? onChanged;
  final double min;
  final double max;
  final int? divisions;
  final Color? activeColor;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final semanticValue =
        valueLabel ?? '${((value - min) / (max - min) * 100).round()}%';
    return Container(
      padding: const EdgeInsets.all(NeonTheme.s16),
      decoration: BoxDecoration(
        color: NeonTheme.card,
        borderRadius: BorderRadius.circular(18),
        boxShadow: NeonTheme.drop(y: 2, blur: 6),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: NeonTheme.s16),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: enabled ? NeonTheme.ink : NeonTheme.muted,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: enabled ? NeonTheme.inkSoft : NeonTheme.muted,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (valueLabel != null) ...[
                const SizedBox(width: NeonTheme.s8),
                Text(
                  valueLabel!,
                  style: TextStyle(
                    color: enabled ? NeonTheme.inkSoft : NeonTheme.muted,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: NeonTheme.s8),
          Semantics(
            container: true,
            label: title,
            value: semanticValue,
            slider: true,
            enabled: enabled && onChanged != null,
            child: CandySlider(
              value: value,
              min: min,
              max: max,
              divisions: divisions,
              activeColor: activeColor,
              onChanged: enabled ? onChanged : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// An option in a [SettingsChoiceTile] picker sheet.
class SettingsChoiceOption<T> {
  SettingsChoiceOption({
    required this.value,
    required this.label,
    this.subtitle,
    this.icon,
  }) {
    if (label.trim().isEmpty) {
      throw ArgumentError.value(label, 'label', 'must not be empty');
    }
  }

  final T value;
  final String label;
  final String? subtitle;
  final Widget? icon;
}

/// A settings row that opens a candy-styled [showCommonBottomSheet] choice
/// picker.
class SettingsChoiceTile<T> extends StatelessWidget {
  SettingsChoiceTile({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.sheetTitle,
    this.enabled = true,
  }) {
    if (title.trim().isEmpty) {
      throw ArgumentError.value(title, 'title', 'must not be empty');
    }
    if (options.isEmpty) {
      throw ArgumentError.value(options, 'options', 'must not be empty');
    }
  }

  final String title;
  final String? subtitle;
  final Widget? leading;
  final List<SettingsChoiceOption<T>> options;
  final T selected;
  final ValueChanged<T>? onSelected;
  final String? sheetTitle;
  final bool enabled;

  void _openSheet(BuildContext context) {
    showCommonBottomSheet<void>(
      context,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: NeonTheme.s16),
                child: Text(
                  sheetTitle ?? title,
                  style: TextStyle(
                    color: NeonTheme.ink,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              for (final option in options) ...[
                CommonListTile(
                  title: option.label,
                  subtitle: option.subtitle,
                  leading: option.icon,
                  trailing: option.value == selected
                      ? Icon(Icons.check_circle, color: NeonTheme.purple)
                      : null,
                  onTap: () {
                    Navigator.of(context).pop();
                    onSelected?.call(option.value);
                  },
                ),
                const SizedBox(height: NeonTheme.s8),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canOpen = enabled && onSelected != null;
    return CommonListTile(
      title: title,
      subtitle: subtitle,
      leading: leading,
      trailing: Icon(
        Icons.chevron_right,
        color: canOpen ? NeonTheme.inkSoft : NeonTheme.muted,
      ),
      onTap: canOpen ? () => _openSheet(context) : null,
    );
  }
}

/// A settings row for destructive or irreversible actions (e.g. erasing saved
/// data), guarded by [showConfirmDialog].
class SettingsDangerTile extends StatelessWidget {
  SettingsDangerTile({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    required this.confirmTitle,
    this.confirmMessage,
    this.confirmLabel,
    this.cancelLabel,
    required this.onConfirmed,
    this.color,
    this.enabled = true,
  }) {
    if (title.trim().isEmpty) {
      throw ArgumentError.value(title, 'title', 'must not be empty');
    }
    if (confirmTitle.trim().isEmpty) {
      throw ArgumentError.value(
        confirmTitle,
        'confirmTitle',
        'must not be empty',
      );
    }
  }

  final String title;
  final String? subtitle;
  final Widget? leading;
  final String confirmTitle;
  final String? confirmMessage;
  final String? confirmLabel;
  final String? cancelLabel;
  final VoidCallback? onConfirmed;
  final Color? color;
  final bool enabled;

  Future<void> _handleTap(BuildContext context) async {
    final confirmed = await showConfirmDialog(
      context,
      title: confirmTitle,
      message: confirmMessage,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      color: color ?? NeonTheme.red,
    );
    if (confirmed && context.mounted) {
      onConfirmed?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final dangerColor = color ?? NeonTheme.red;
    final canTap = enabled && onConfirmed != null;
    return CommonListTile(
      title: title,
      subtitle: subtitle,
      leading: leading,
      trailing: Icon(
        Icons.arrow_forward_ios_rounded,
        size: 16,
        color: canTap ? dangerColor : NeonTheme.muted,
      ),
      onTap: canTap ? () => _handleTap(context) : null,
    );
  }
}
