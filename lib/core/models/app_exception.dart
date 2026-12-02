/// MODEL: AppException
/// The single error type the UI understands: a stable code plus a sentence that
/// is already safe to display. Built by core/logic/error_mapper.dart only.
library;

/// A failure with a stable machine code and a message safe to display.
class AppException implements Exception {
  const AppException({
    required this.code,
    required this.message,
    this.details,
    this.statusCode,
  });

  /// Machine readable code such as MATCH_LIMIT_REACHED.
  final String code;

  /// Sentence that can be shown directly to the player.
  final String message;

  /// Optional structured details, for example the validation issue list.
  final Object? details;

  /// HTTP status when the failure came from an Edge Function.
  final int? statusCode;

  /// True when the failure is a validation problem worth listing.
  bool get isValidationError =>
      statusCode == 422 || code == 'INVALID_SETUP';

  @override
  String toString() => 'AppException($code): $message';
}
