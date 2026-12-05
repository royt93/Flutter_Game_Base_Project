import 'package:flutter/material.dart';

import '../../../core/neon_theme.dart';
import '../pressable_scale.dart';
import 'bottom_sheet_panel.dart';
import 'candy_search_bar.dart';
import 'list_tile_row.dart';

/// One choice in a [CandyDropdown]: the [value] the app tracks and the [label]
/// shown to the player, with an optional [subtitle].
class CandyDropdownItem<T> {
  CandyDropdownItem({required this.value, required this.label, this.subtitle}) {
    if (label.trim().isEmpty) {
      throw ArgumentError.value(label, 'label', 'must not be blank');
    }
  }

  final T value;
  final String label;
  final String? subtitle;
}

/// A compact picker: a field showing the current choice that opens a bottom
/// sheet listing every item, with a check mark on the current one. Use it where
/// a group of radio buttons would take too much room (language, sort order,
/// country).
///
/// When there are at least [searchThreshold] items, the sheet starts with a
/// search box that filters by label (case-insensitive); with fewer it shows the
/// plain list. Set [searchThreshold] to 0 to always search or to a large number
/// to never search.
///
/// A [value] that matches no item (or null) shows [placeholder] instead of
/// throwing. With no [items], or a null [onChanged], or [enabled] false, the
/// field is dimmed and does nothing. The constructor throws [ArgumentError] for
/// duplicate item values or a negative [searchThreshold].
class CandyDropdown<T> extends StatelessWidget {
  CandyDropdown({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
    this.placeholder = 'Select',
    this.label,
    this.sheetTitle,
    this.searchHint = 'Search',
    this.noResultsLabel = 'No results',
    this.searchThreshold = 8,
    this.enabled = true,
  }) {
    final seen = <T>{};
    for (final item in items) {
      if (!seen.add(item.value)) {
        throw ArgumentError.value(item.value, 'items', 'values must be unique');
      }
    }
    if (searchThreshold < 0) {
      throw ArgumentError.value(
        searchThreshold,
        'searchThreshold',
        'must be >= 0',
      );
    }
  }

  final List<CandyDropdownItem<T>> items;
  final T? value;
  final ValueChanged<T>? onChanged;
  final String placeholder;

  /// Small caption above the field; also read by a screen reader.
  final String? label;

  /// Heading inside the sheet; defaults to [label], then [placeholder].
  final String? sheetTitle;
  final String searchHint;
  final String noResultsLabel;
  final int searchThreshold;
  final bool enabled;

  bool get _active => enabled && onChanged != null && items.isNotEmpty;

  CandyDropdownItem<T>? get _selected {
    for (final item in items) {
      if (item.value == value) return item;
    }
    return null;
  }

  void _open(BuildContext context) {
    showCommonBottomSheet<void>(
      context,
      child: _DropdownSheet<T>(
        title: sheetTitle ?? label ?? placeholder,
        items: items,
        selected: value,
        searchable: items.length >= searchThreshold,
        searchHint: searchHint,
        noResultsLabel: noResultsLabel,
        onPick: (v) {
          Navigator.of(context).pop();
          onChanged?.call(v);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    final text = selected?.label ?? placeholder;
    final color = _active ? NeonTheme.ink : NeonTheme.muted;
    return Semantics(
      container: true,
      button: true,
      enabled: _active,
      label: label,
      value: text,
      onTap: _active ? () => _open(context) : null,
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (label != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  label!,
                  style: TextStyle(
                    color: NeonTheme.inkSoft,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            // PressableScale gives the field the kit's press feedback; the
            // button semantics are the Semantics node wrapping this whole field.
            PressableScale(
              onTap: _active ? () => _open(context) : null,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: NeonTheme.s16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: NeonTheme.card,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: _active ? NeonTheme.purple : NeonTheme.muted,
                      width: 2,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: selected == null ? NeonTheme.inkSoft : color,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Icon(Icons.expand_more_rounded, color: color),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DropdownSheet<T> extends StatefulWidget {
  const _DropdownSheet({
    required this.title,
    required this.items,
    required this.selected,
    required this.searchable,
    required this.searchHint,
    required this.noResultsLabel,
    required this.onPick,
  });

  final String title;
  final List<CandyDropdownItem<T>> items;
  final T? selected;
  final bool searchable;
  final String searchHint;
  final String noResultsLabel;
  final ValueChanged<T> onPick;

  @override
  State<_DropdownSheet<T>> createState() => _DropdownSheetState<T>();
}

class _DropdownSheetState<T> extends State<_DropdownSheet<T>> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final shown = q.isEmpty
        ? widget.items
        : [
            for (final item in widget.items)
              if (item.label.toLowerCase().contains(q)) item,
          ];
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.7,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: NeonTheme.s16),
            child: Text(
              widget.title,
              style: TextStyle(
                color: NeonTheme.ink,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (widget.searchable)
            Padding(
              padding: const EdgeInsets.only(bottom: NeonTheme.s8),
              child: CandySearchBar(
                controller: _controller,
                hintText: widget.searchHint,
                semanticLabel: widget.searchHint,
                debounce: Duration.zero,
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
          Flexible(
            child: shown.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(NeonTheme.s16),
                    child: Center(
                      child: Text(
                        widget.noResultsLabel,
                        style: TextStyle(color: NeonTheme.inkSoft),
                      ),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: shown.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: NeonTheme.s8),
                    itemBuilder: (_, i) {
                      final item = shown[i];
                      return CommonListTile(
                        title: item.label,
                        subtitle: item.subtitle,
                        trailing: item.value == widget.selected
                            ? Icon(Icons.check_circle, color: NeonTheme.purple)
                            : null,
                        onTap: () => widget.onPick(item.value),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
