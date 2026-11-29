/// Broad category of an [SdkFailure], so a caller can branch (retry, show a
/// message, report) without parsing the message text.
///
/// `validation`: bad input or a rule the request breaks (e.g. an empty id, an
/// amount <= 0, not enough balance). `storage`: reading/writing local data
/// failed. `platform`: a platform channel or OS API failed. `network`: a
/// remote call failed. `conflict`: local and remote state disagree.
/// `unknown`: anything that fits none of the above.
enum SdkErrorKind { validation, storage, platform, network, conflict, unknown }

/// Result of a kit API that can fail in more than one way: either an
/// [SdkSuccess] carrying a value or an [SdkFailure] carrying a typed error,
/// instead of throwing or returning null.
///
/// Sealed, so a `switch` over it must handle both cases. [isSuccess] and
/// [value] are shortcuts; [value] is null on failure.
sealed class SdkResult<T> {
  const SdkResult();
  bool get isSuccess => this is SdkSuccess<T>;
  T? get value => switch (this) {
    SdkSuccess<T> success => success.value,
    SdkFailure<T> _ => null,
  };
}

/// A successful [SdkResult] holding [value]. Two successes are equal when
/// their values are equal.
final class SdkSuccess<T> extends SdkResult<T> {
  const SdkSuccess(this.value);
  @override
  final T value;
  @override
  String toString() => 'SdkSuccess<$T>($value)';
  @override
  bool operator ==(Object other) =>
      other is SdkSuccess<T> && other.value == value;
  @override
  int get hashCode => Object.hash(T, value);
}

/// A failed [SdkResult]: what kind of failure ([kind]), a consumer-safe
/// [message], whether trying again could help ([retryable], default false),
/// and optionally the underlying [cause] and [stackTrace] for logging.
///
/// Equality compares [kind], [message] and [retryable] only; [cause] and
/// [stackTrace] are ignored.
final class SdkFailure<T> extends SdkResult<T> {
  const SdkFailure({
    required this.kind,
    required this.message,
    this.retryable = false,
    this.cause,
    this.stackTrace,
  });
  final SdkErrorKind kind;

  /// Safe message for consumers; never include raw secrets or payloads here.
  final String message;
  final bool retryable;
  final Object? cause;
  final StackTrace? stackTrace;
  @override
  String toString() =>
      'SdkFailure<$T>($kind, retryable: $retryable, message: $message)';
  @override
  bool operator ==(Object other) =>
      other is SdkFailure<T> &&
      other.kind == kind &&
      other.message == message &&
      other.retryable == retryable;
  @override
  int get hashCode => Object.hash(T, kind, message, retryable);
}
