import 'package:flutter/material.dart';

import '../../../core/neon_theme.dart';
import '../../../core/utils/sdk_result.dart';
import 'bottom_sheet_panel.dart';
import 'candy_radio_group.dart';
import 'candy_text_field.dart';
import 'common_button.dart';
import 'toggle_switch.dart';

/// What the player chose to send from a [FeedbackSheet].
class FeedbackSubmission {
  const FeedbackSubmission({
    required this.category,
    required this.text,
    this.diagnostics,
  });

  /// The chosen entry of [FeedbackSheet.categories] (its `value`).
  final String category;

  /// The message, trimmed.
  final String text;

  /// Whatever the app's `diagnosticsBuilder` returned, present only when the
  /// player switched the attachment on. `null` otherwise.
  final Map<String, Object?>? diagnostics;
}

/// A bottom-sheet form for player feedback: pick a kind, write a message,
/// optionally attach diagnostics, send.
///
/// **This widget never sends anything.** It only calls [onSubmit] with a
/// [FeedbackSubmission] when the player taps Send; transport, storage and
/// privacy handling belong to the app. It does not log the message either.
///
/// [onSubmit] returns an `SdkResult<void>`. A failure shows its message and
/// keeps the typed text so the player can try again; a success shows
/// [thanksText] and then calls [onSent]. Pressing Send twice quickly calls
/// [onSubmit] once.
///
/// **Diagnostics are opt-in.** The attach switch appears only when the app
/// supplies [diagnosticsBuilder], starts OFF, and (once on) shows a summary
/// of what will be sent, from [diagnosticsSummary] or the keys of the built
/// map. The app may disable the switch with [diagnosticsAllowed] `false` and a
/// reason in [diagnosticsBlockedReason], for example when its own consent
/// state does not allow it. Attach only data you have already redacted: build
/// it with `DiagnosticsExportBundle`, which omits raw storage dumps, and do not
/// add unredacted player data, tokens or file paths to it.
///
/// The constructor throws [ArgumentError] for zero or more than five
/// [categories], blank or duplicate category values, a non-positive
/// [maxLength], or a [diagnosticsAllowed] of `false` without a reason.
class FeedbackSheet extends StatefulWidget {
  FeedbackSheet({
    super.key,
    required this.categories,
    required this.onSubmit,
    this.onSent,
    this.diagnosticsBuilder,
    this.diagnosticsSummary,
    this.diagnosticsAllowed = true,
    this.diagnosticsBlockedReason,
    this.maxLength = 1000,
    this.title = 'Send feedback',
    this.hintText = 'Tell us what happened',
    this.sendLabel = 'Send',
    this.thanksText = 'Thanks for your feedback!',
    this.attachLabel = 'Attach diagnostics',
    this.willSendPrefix = 'Will send: ',
    this.diagnosticsErrorText = 'Could not prepare diagnostics.',
    this.sendErrorText = 'Could not send. Please try again.',
  }) {
    if (categories.isEmpty || categories.length > 5) {
      throw ArgumentError.value(
        categories.length,
        'categories.length',
        'must be between 1 and 5',
      );
    }
    final seen = <String>{};
    for (final c in categories) {
      if (c.value.trim().isEmpty) {
        throw ArgumentError.value(c.value, 'categories', 'value is blank');
      }
      if (!seen.add(c.value)) {
        throw ArgumentError.value(
          c.value,
          'categories',
          'values must be unique',
        );
      }
    }
    if (maxLength <= 0) {
      throw ArgumentError.value(maxLength, 'maxLength', 'must be positive');
    }
    if (!diagnosticsAllowed &&
        (diagnosticsBlockedReason == null ||
            diagnosticsBlockedReason!.trim().isEmpty)) {
      throw ArgumentError.value(
        diagnosticsBlockedReason,
        'diagnosticsBlockedReason',
        'is required when diagnosticsAllowed is false',
      );
    }
  }

  /// 1-5 kinds of feedback; each `value` is passed back in the submission.
  final List<CandyRadioOption<String>> categories;

  /// Sends the feedback. Return `SdkSuccess` or an `SdkFailure`; a thrown
  /// error is treated as a retryable failure.
  final Future<SdkResult<void>> Function(FeedbackSubmission submission)
  onSubmit;

  /// Called after the thanks message has been shown following a success.
  final VoidCallback? onSent;

  /// Builds the diagnostics to attach. Only called when the player has the
  /// switch on and taps Send. `null` hides the switch.
  final Future<Map<String, Object?>> Function()? diagnosticsBuilder;

  /// Plain-language description of what is attached, shown when the switch is
  /// on. Defaults to a list of the attachment's top-level keys when null.
  final String? diagnosticsSummary;

  /// `false` disables the attach switch (shown with
  /// [diagnosticsBlockedReason]).
  final bool diagnosticsAllowed;

  /// Why attaching is unavailable; required when [diagnosticsAllowed] is
  /// `false`.
  final String? diagnosticsBlockedReason;

  /// Maximum message length in characters.
  final int maxLength;

  /// Texts, so the app can localize them.
  final String title;
  final String hintText;
  final String sendLabel;
  final String thanksText;
  final String attachLabel;

  /// Shown before the attachment's key list when no [diagnosticsSummary] is
  /// given.
  final String willSendPrefix;

  /// Shown when [diagnosticsBuilder] throws.
  final String diagnosticsErrorText;

  /// Shown when [onSubmit] throws instead of returning a result.
  final String sendErrorText;

  /// Opens this form in a bottom sheet and resolves when it is dismissed.
  static Future<void> show(BuildContext context, FeedbackSheet sheet) =>
      showCommonBottomSheet<void>(context, child: sheet);

  @override
  State<FeedbackSheet> createState() => _FeedbackSheetState();
}

enum _Phase { editing, sending, sent }

class _FeedbackSheetState extends State<FeedbackSheet> {
  final TextEditingController _text = TextEditingController();
  late String _category = widget.categories.first.value;
  bool _attach = false;
  _Phase _phase = _Phase.editing;
  String? _error;
  Map<String, Object?>? _preview;
  bool _previewing = false;

  bool get _canSend => _phase == _Phase.editing && _text.text.trim().isNotEmpty;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  // Each toggle starts a new generation; a builder that finishes after a later
  // toggle belongs to an old generation and must not touch the state.
  int _generation = 0;

  Future<void> _toggleAttach(bool on) async {
    final generation = ++_generation;
    setState(() {
      _attach = on;
      _preview = null;
      _previewing = on;
    });
    if (!on) return;
    try {
      final built = await widget.diagnosticsBuilder!();
      if (mounted && generation == _generation) {
        setState(() {
          _preview = built;
          _previewing = false;
        });
      }
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() {
          _attach = false;
          _previewing = false;
          _error = widget.diagnosticsErrorText;
        });
      }
    }
  }

  Future<void> _send() async {
    if (!_canSend) return;
    setState(() {
      _phase = _Phase.sending;
      _error = null;
    });
    SdkResult<void> result;
    try {
      result = await widget.onSubmit(
        FeedbackSubmission(
          category: _category,
          text: _text.text.trim(),
          diagnostics: _attach ? _preview : null,
        ),
      );
    } catch (_) {
      result = SdkFailure<void>(
        kind: SdkErrorKind.unknown,
        message: widget.sendErrorText,
        retryable: true,
      );
    }
    if (!mounted) return;
    switch (result) {
      case SdkSuccess<void>():
        setState(() => _phase = _Phase.sent);
        widget.onSent?.call();
      case SdkFailure<void>(:final message):
        setState(() {
          _phase = _Phase.editing;
          _error = message;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_phase == _Phase.sent) {
      return Semantics(
        liveRegion: true,
        container: true,
        child: Padding(
          padding: const EdgeInsets.all(NeonTheme.s16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.check_circle_rounded, color: NeonTheme.lime),
              const SizedBox(width: NeonTheme.s8),
              Flexible(
                child: Text(
                  widget.thanksText,
                  key: const ValueKey('feedbackThanks'),
                  style: TextStyle(
                    color: NeonTheme.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final sending = _phase == _Phase.sending;
    final hasDiagnostics = widget.diagnosticsBuilder != null;
    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                widget.title,
                style: TextStyle(
                  color: NeonTheme.ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(height: NeonTheme.s16),
            if (widget.categories.length > 1)
              CandyRadioGroup<String>(
                options: widget.categories,
                value: _category,
                onChanged: sending
                    ? (_) {}
                    : (v) => setState(() => _category = v),
              ),
            if (widget.categories.length > 1)
              const SizedBox(height: NeonTheme.s16),
            CandyTextField(
              key: const ValueKey('feedbackText'),
              controller: _text,
              hintText: widget.hintText,
              minLines: 3,
              maxLines: 6,
              maxLength: widget.maxLength,
              keyboardType: TextInputType.multiline,
              enabled: !sending,
              onChanged: (_) => setState(() {}),
            ),
            if (hasDiagnostics) ...[
              const SizedBox(height: NeonTheme.s16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.attachLabel,
                      style: TextStyle(
                        color: NeonTheme.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  CandyToggleSwitch(
                    key: const ValueKey('feedbackAttach'),
                    value: _attach,
                    semanticLabel: widget.attachLabel,
                    onChanged: widget.diagnosticsAllowed && !sending
                        ? _toggleAttach
                        : null,
                  ),
                ],
              ),
              if (!widget.diagnosticsAllowed)
                Padding(
                  padding: const EdgeInsets.only(top: NeonTheme.s8),
                  child: Text(
                    widget.diagnosticsBlockedReason!,
                    key: const ValueKey('feedbackBlockedReason'),
                    style: TextStyle(color: NeonTheme.inkSoft, fontSize: 12),
                  ),
                ),
              if (_attach)
                Padding(
                  padding: const EdgeInsets.only(top: NeonTheme.s8),
                  child: Text(
                    _previewing
                        ? '...'
                        : (widget.diagnosticsSummary ??
                              '${widget.willSendPrefix}${(_preview ?? {}).keys.join(', ')}'),
                    key: const ValueKey('feedbackPreview'),
                    style: TextStyle(color: NeonTheme.inkSoft, fontSize: 12),
                  ),
                ),
            ],
            if (_error != null) ...[
              const SizedBox(height: NeonTheme.s8),
              Semantics(
                liveRegion: true,
                child: Text(
                  _error!,
                  key: const ValueKey('feedbackError'),
                  style: TextStyle(
                    color: NeonTheme.red,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
            const SizedBox(height: NeonTheme.s16),
            CommonButton(
              key: const ValueKey('feedbackSend'),
              label: widget.sendLabel,
              loading: sending,
              onTap: _canSend && !(_attach && _previewing) ? _send : null,
            ),
          ],
        ),
      ),
    );
  }
}
