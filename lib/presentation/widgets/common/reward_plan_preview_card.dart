import 'package:flutter/material.dart';

import '../../../core/neon_theme.dart';
import 'common_button.dart';
import 'panel_card.dart';

/// Caller-owned state of the preview and its apply operation.
enum RewardPlanPreviewStatus { ready, stale, executing, applied, failed }

/// One caller-formatted reward entry; [amountText] is displayed verbatim.
@immutable
class RewardPlanPreviewLine {
  /// Creates a line with non-blank [label] and [amountText].
  RewardPlanPreviewLine({required this.label, required this.amountText}) {
    if (label.trim().isEmpty) {
      throw ArgumentError.value(label, 'label', 'must not be blank');
    }
    if (amountText.trim().isEmpty) {
      throw ArgumentError.value(amountText, 'amountText', 'must not be blank');
    }
  }

  final String label;
  final String amountText;
}

/// Card previewing a caller-computed reward plan, with confirm, refresh and
/// cancel actions driven by [RewardPlanPreviewStatus]. It only displays the
/// plan; applying it is up to the [onConfirm] callback. The constructor throws
/// [ArgumentError] for a blank label.
class RewardPlanPreviewCard extends StatefulWidget {
  /// Shows a caller-computed preview; displaying it does not grant rewards or
  /// guarantee they remain available. Confirm is enabled only when [status]
  /// is [RewardPlanPreviewStatus.ready], [lines] is non-empty, and no action
  /// is busy. Refresh is offered for stale/failed previews; async action errors
  /// are shown using [actionErrorLabel].
  RewardPlanPreviewCard({
    super.key,
    required List<RewardPlanPreviewLine> lines,
    required this.status,
    this.onConfirm,
    this.onRefresh,
    this.onCancel,
    this.busy = false,
    this.title = 'Reward preview',
    this.readyLabel = 'Ready to apply',
    this.staleLabel = 'Preview is out of date. Refresh before applying.',
    this.executingLabel = 'Applying rewards',
    this.appliedLabel = 'Rewards applied',
    this.failedLabel = 'Rewards were not fully applied.',
    this.emptyLabel = 'No rewards in this preview.',
    this.previewNote = 'A preview is not a grant. Availability may change.',
    this.confirmLabel = 'Apply these rewards',
    this.refreshLabel = 'Refresh preview',
    this.cancelLabel = 'Cancel',
    this.actionErrorLabel = 'Action failed. Try again.',
  }) : lines = List.unmodifiable(lines) {
    for (final (name, value) in [
      ('title', title),
      ('readyLabel', readyLabel),
      ('staleLabel', staleLabel),
      ('executingLabel', executingLabel),
      ('appliedLabel', appliedLabel),
      ('failedLabel', failedLabel),
      ('emptyLabel', emptyLabel),
      ('previewNote', previewNote),
      ('confirmLabel', confirmLabel),
      ('refreshLabel', refreshLabel),
      ('cancelLabel', cancelLabel),
      ('actionErrorLabel', actionErrorLabel),
    ]) {
      if (value.trim().isEmpty) {
        throw ArgumentError.value(value, name, 'must not be blank');
      }
    }
  }

  /// Immutable copy of the caller-computed entries shown in the preview.
  final List<RewardPlanPreviewLine> lines;

  /// Caller-provided preview/apply state; the card does not validate freshness.
  final RewardPlanPreviewStatus status;

  /// Applies the preview. Enabled only for a non-empty [lines] list in [ready]
  /// state while not [busy]. A thrown error is shown inline.
  final Future<void> Function()? onConfirm;

  /// Refreshes a stale or failed preview. A thrown error is shown inline.
  final Future<void> Function()? onRefresh;

  /// Optional cancel action, disabled while any action is running.
  final VoidCallback? onCancel;
  final bool busy;
  final String title;
  final String readyLabel;
  final String staleLabel;
  final String executingLabel;
  final String appliedLabel;
  final String failedLabel;
  final String emptyLabel;
  final String previewNote;
  final String confirmLabel;
  final String refreshLabel;
  final String cancelLabel;
  final String actionErrorLabel;

  @override
  State<RewardPlanPreviewCard> createState() => _RewardPlanPreviewCardState();
}

class _RewardPlanPreviewCardState extends State<RewardPlanPreviewCard> {
  bool _running = false;
  bool _failed = false;
  int _generation = 0;

  bool get _isBusy =>
      _running ||
      widget.busy ||
      widget.status == RewardPlanPreviewStatus.executing;

  @override
  void didUpdateWidget(covariant RewardPlanPreviewCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.status != widget.status ||
        oldWidget.busy != widget.busy ||
        !_sameLines(oldWidget.lines, widget.lines)) {
      _generation++;
      _failed = false;
    }
  }

  bool _sameLines(
    List<RewardPlanPreviewLine> a,
    List<RewardPlanPreviewLine> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].label != b[i].label || a[i].amountText != b[i].amountText) {
        return false;
      }
    }
    return true;
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_isBusy) return;
    final generation = _generation;
    setState(() {
      _running = true;
      _failed = false;
    });
    var failed = false;
    try {
      await action();
    } catch (_) {
      failed = true;
    }
    if (!mounted) return;
    setState(() {
      _running = false;
      if (generation == _generation) _failed = failed;
    });
  }

  String get _statusLabel => switch (widget.status) {
    RewardPlanPreviewStatus.ready => widget.readyLabel,
    RewardPlanPreviewStatus.stale => widget.staleLabel,
    RewardPlanPreviewStatus.executing => widget.executingLabel,
    RewardPlanPreviewStatus.applied => widget.appliedLabel,
    RewardPlanPreviewStatus.failed => widget.failedLabel,
  };

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    child: PanelCard(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.title,
              style: TextStyle(color: NeonTheme.ink, fontSize: 18),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  widget.status == RewardPlanPreviewStatus.applied
                      ? Icons.check_circle_outline
                      : Icons.card_giftcard,
                  color: NeonTheme.ink,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Semantics(liveRegion: true, child: Text(_statusLabel)),
                ),
              ],
            ),
            if (widget.lines.isEmpty) Text(widget.emptyLabel),
            for (final line in widget.lines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text('${line.label}: ${line.amountText}'),
              ),
            Text(widget.previewNote),
            if (_failed) Text(widget.actionErrorLabel),
            if (widget.onConfirm != null) ...[
              const SizedBox(height: 8),
              CommonButton(
                key: const ValueKey('rewardPlanConfirm'),
                label: widget.confirmLabel,
                width: double.infinity,
                loading: _running,
                onTap:
                    _isBusy ||
                        widget.status != RewardPlanPreviewStatus.ready ||
                        widget.lines.isEmpty
                    ? null
                    : () => _run(widget.onConfirm!),
              ),
            ],
            if (widget.onRefresh != null &&
                (widget.status == RewardPlanPreviewStatus.stale ||
                    widget.status == RewardPlanPreviewStatus.failed)) ...[
              const SizedBox(height: 8),
              CommonButton(
                key: const ValueKey('rewardPlanRefresh'),
                label: widget.refreshLabel,
                width: double.infinity,
                onTap: _isBusy ? null : () => _run(widget.onRefresh!),
              ),
            ],
            if (widget.onCancel != null) ...[
              const SizedBox(height: 8),
              CommonButton(
                key: const ValueKey('rewardPlanCancel'),
                label: widget.cancelLabel,
                variant: CommonButtonVariant.secondary,
                width: double.infinity,
                onTap: _isBusy ? null : widget.onCancel,
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
