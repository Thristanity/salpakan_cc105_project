/// MODEL: AppException
/// The single error type the UI understands, parsed from function JSON.
/// Used by every service and by the pages that show friendly messages.
library;

import 'dart:convert';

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

  /// Parses the { error: { code, message, details } } envelope.
  factory AppException.fromPayload(Object? payload, {int? statusCode}) {
    // 1. A JSON string is decoded first (details may arrive as text).
    Object? decoded = payload;
    if (decoded is String) {
      decoded = _tryDecode(decoded);
    }

    // 2. Read the nested envelope when it is present.
    if (decoded is Map<String, dynamic>) {
      final Object? rawError = decoded['error'];
      if (rawError is Map<String, dynamic>) {
        return AppException(
          code: rawError['code']?.toString() ?? 'UNKNOWN_ERROR',
          message: rawError['message']?.toString() ?? _fallbackMessage,
          details: rawError['details'],
          statusCode: statusCode,
        );
      }
    }

    // 3. Anything else becomes a generic failure with the HTTP status.
    return AppException(
      code: 'UNKNOWN_ERROR',
      message: _fallbackMessage,
      statusCode: statusCode,
    );
  }

  /// A timeout while waiting for the network or Supabase.
  factory AppException.timeout(String action) => AppException(
        code: 'TIMEOUT',
        message: 'The $action took too long. Check your connection.',
      );

  /// A Supabase auth failure such as a wrong password.
  factory AppException.auth({String? code, String? message}) => AppException(
        code: code ?? 'AUTH_ERROR',
        message: message ?? 'We could not sign you in. Please try again.',
      );

  /// The message used whenever the server response is unreadable.
  static const String _fallbackMessage =
      'Something went wrong. Please try again.';

  /// Decodes a JSON string, returning null when it is not valid JSON.
  static Object? _tryDecode(String text) {
    try {
      return jsonDecode(text);
    } catch (_) {
      return null;
    }
  }

  /// True when the failure is a validation problem worth listing.
  bool get isValidationError =>
      statusCode == 422 || code == 'INVALID_SETUP';

  @override
  String toString() => 'AppException($code): $message';
}
