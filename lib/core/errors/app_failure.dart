/// Base type for expected, recoverable errors crossing layer boundaries.
///
/// Data sources and repositories translate infrastructure exceptions into
/// these failures so domain and presentation code never depend on Dio, Drift
/// or platform exception types. Unexpected errors are not failures and should
/// be reported to the error boundary instead.
sealed class AppFailure implements Exception {
  const AppFailure(this.message, {this.code, this.stackTrace});

  /// Human-readable, non-localised description for logs and diagnostics.
  final String message;

  /// Stable machine-readable code, typically mirrored from a backend error.
  final String? code;

  final StackTrace? stackTrace;

  @override
  String toString() => '$runtimeType(code: $code, message: $message)';
}

/// Connectivity or transport failure.
final class NetworkFailure extends AppFailure {
  const NetworkFailure(super.message, {super.code, super.stackTrace});
}

/// Local storage, database or file-system failure.
final class StorageFailure extends AppFailure {
  const StorageFailure(super.message, {super.code, super.stackTrace});
}

/// Content or user input failed validation.
final class ValidationFailure extends AppFailure {
  const ValidationFailure(
    super.message, {
    this.fieldErrors = const <String, String>{},
    super.code,
    super.stackTrace,
  });

  final Map<String, String> fieldErrors;
}

/// A required asset or data file is missing or malformed.
final class ContentFailure extends AppFailure {
  const ContentFailure(super.message, {super.code, super.stackTrace});
}

/// Catch-all for expected failures that do not fit a more specific category.
final class UnexpectedFailure extends AppFailure {
  const UnexpectedFailure(super.message, {super.code, super.stackTrace});
}
