/// LOGIC: ErrorMapper
/// Turns any thrown Object into the one AppException the UI understands, so no
/// raw URL, hostname, status code or stack text can ever reach a player.
/// Used by every service, controller and page before an error is displayed.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/app_exception.dart';

/// The single translation table between raw failures and player-facing text.
class ErrorMapper {
  /// The mapper is a stateless toolbox, so it is never instantiated.
  const ErrorMapper._();

  /// Shown whenever the device cannot reach the network at all.
  static const String offlineMessage =
      'No internet connection. Please check your network and try again.';

  /// Shown when a request never answered inside its time budget.
  static const String timeoutMessage =
      'The request timed out. Please try again.';

  /// Shown for anything we cannot explain without leaking internals.
  static const String genericMessage =
      'Something went wrong. Please try again.';

  /// Shown when Supabase throttles the sign-in or sign-up attempts.
  static const String tooManyAttemptsMessage =
      'Too many attempts. Please wait a moment and try again.';

  /// Shown when the stored session is no longer accepted by the server.
  static const String sessionExpiredMessage =
      'Your session expired. Please sign in again.';

  /// The longest sentence we display; longer text is server noise.
  static const int maxMessageLength = 160;

  /// Converts any failure into the single error type the UI knows how to show.
  static AppException toAppException(
    Object error, {
    String scope = 'app',
    String fallbackCode = 'UNEXPECTED_ERROR',
  }) {
    // 1. The untouched failure is only ever written to the debug console.
    log(error, scope: scope);

    // 2. Our own exception already holds a sentence; keep it when it is safe.
    if (error is AppException) {
      return AppException(
        code: error.code,
        message: safeMessageOr(error.message, genericMessage),
        details: error.details,
        statusCode: error.statusCode,
      );
    }

    // 3. A dead network is the most common failure and always reads the same.
    if (_isNetworkFailure(error)) {
      return const AppException(code: 'OFFLINE', message: offlineMessage);
    }

    // 4. A request that never answered inside its budget.
    if (error is TimeoutException) {
      return const AppException(code: 'TIMEOUT', message: timeoutMessage);
    }

    // 5. Supabase auth failures are translated from their machine code only.
    if (error is AuthException) {
      return _fromAuth(error);
    }

    // 6. An Edge Function failure only surfaces a whitelisted domain sentence.
    if (error is FunctionException) {
      return fromFunctionPayload(error.details, statusCode: error.status);
    }

    // 7. A Postgrest failure is a SQL detail the player must never see.
    if (error is PostgrestException) {
      return AppException(code: fallbackCode, message: genericMessage);
    }

    // 8. Everything else is unknown to the mapper.
    return AppException(code: fallbackCode, message: genericMessage);
  }

  /// Shortcut for a catch block that only needs the sentence to display.
  static String message(Object error, {String scope = 'app'}) =>
      toAppException(error, scope: scope).message;

  /// Reads the `{ error: { code, message, details } }` envelope of a function.
  static AppException fromFunctionPayload(Object? payload, {int? statusCode}) {
    // 1. A JSON string body is decoded before the envelope is read.
    Object? decoded = payload;
    if (decoded is String) {
      decoded = _tryDecode(decoded);
    }

    // 2. Only the documented envelope carries a code and a sentence.
    if (decoded is Map<String, dynamic>) {
      final Object? rawError = decoded['error'];
      if (rawError is Map<String, dynamic>) {
        final String code = rawError['code']?.toString() ?? 'UNKNOWN_ERROR';
        final String serverMessage = rawError['message']?.toString() ?? '';
        return AppException(
          code: code,
          message: _domainMessage(code, serverMessage),
          details: rawError['details'],
          statusCode: statusCode,
        );
      }
    }

    // 3. An unreadable body is logged for developers and shown as generic.
    log('unreadable function payload', scope: 'function');
    return AppException(
      code: 'UNKNOWN_ERROR',
      message: genericMessage,
      statusCode: statusCode,
    );
  }

  /// Writes the untouched failure to the debug console only, never to the UI.
  static void log(Object error, {String scope = 'app'}) {
    if (kDebugMode) {
      debugPrint('[$scope] $error');
    }
  }

  /// True when the text is a plain sentence we are happy to display.
  static bool isUserSafeText(String text) {
    // 1. Empty or very long text is never a sentence we wrote ourselves.
    final String trimmed = text.trim();
    if (trimmed.isEmpty || trimmed.length > maxMessageLength) {
      return false;
    }

    // 2. Any of these fragments means internals leaked into the string.
    final String lower = trimmed.toLowerCase();
    for (final String fragment in _bannedFragments) {
      if (lower.contains(fragment)) {
        return false;
      }
    }

    // 3. A status code such as 401 or 500 is an internal detail as well.
    return !_statusCodePattern.hasMatch(trimmed);
  }

  /// Returns [fallback] whenever [text] is not safe to show.
  static String safeMessageOr(String text, String fallback) =>
      isUserSafeText(text) ? text.trim() : fallback;

  /// Maps one Supabase auth failure using its machine code only.
  static AppException _fromAuth(AuthException error) {
    // 1. A known code always maps to a sentence we wrote ourselves.
    final String? code = error.code;
    final String? known = _authMessages[code];
    if (known != null) {
      return AppException(code: code!, message: known);
    }

    // 2. Supabase answers 429 when it throttles a burst of attempts.
    if (error.statusCode == '429') {
      return const AppException(
        code: 'RATE_LIMITED',
        message: tooManyAttemptsMessage,
      );
    }

    // 3. A retryable fetch is a network problem even without a code.
    if (error is AuthRetryableFetchException) {
      return const AppException(code: 'OFFLINE', message: offlineMessage);
    }

    // 4. Anything else is internal to Supabase, so it stays generic.
    return AppException(code: code ?? 'AUTH_ERROR', message: genericMessage);
  }

  /// True when the failure means the device could not reach the network.
  static bool _isNetworkFailure(Object error) {
    // 1. The class name alone already tells us the host was unreachable.
    if (_networkTypeNames.contains(error.runtimeType.toString())) {
      return true;
    }

    // 2. Wrapped failures keep the original words inside their message.
    final String text = _rawText(error).toLowerCase();
    for (final String hint in _networkHints) {
      if (text.contains(hint)) {
        return true;
      }
    }
    return false;
  }

  /// Picks the sentence for one whitelisted Edge Function code.
  static String _domainMessage(String code, String serverMessage) {
    // 1. A code we do not recognise is never trusted to be user-safe.
    final String? fixed = _domainMessages[code];
    if (fixed == null) {
      return genericMessage;
    }

    // 2. Our own function sentence is used when it is a plain sentence.
    if (isUserSafeText(serverMessage)) {
      return serverMessage.trim();
    }

    // 3. Otherwise the fixed sentence keeps the meaning without the raw text.
    return fixed;
  }

  /// Collects the text a failure object can offer, for classification only.
  static String _rawText(Object error) {
    if (error is AuthException) {
      return '${error.code} ${error.message}';
    }
    if (error is PostgrestException) {
      return '${error.code} ${error.message} ${error.details}';
    }
    if (error is FunctionException) {
      return '${error.reasonPhrase} ${error.details}';
    }
    return error.toString();
  }

  /// Decodes a JSON string, returning null when it is not valid JSON.
  static Object? _tryDecode(String text) {
    try {
      return jsonDecode(text);
    } catch (_) {
      return null;
    }
  }

  /// Matches a three digit HTTP status hidden inside a message.
  static final RegExp _statusCodePattern = RegExp(r'\b[1-5]\d{2}\b');

  /// Class names that always mean the device could not reach the network.
  /// Matching names, instead of importing dart:io and package:http, keeps this
  /// file compiling for the Web build where dart:io does not exist.
  static const Set<String> _networkTypeNames = <String>{
    'SocketException',
    'ClientException',
    'HttpException',
    'HandshakeException',
    'TlsException',
    'AuthRetryableFetchException',
  };

  /// Message fragments that only appear in a real connectivity failure.
  static const List<String> _networkHints = <String>[
    'socketexception',
    'clientexception',
    'failed host lookup',
    'failed to fetch',
    'xmlhttprequest error',
    'connection refused',
    'connection closed',
    'connection reset',
    'network is unreachable',
    'networkerror',
    'nodename nor servname',
    'temporary failure in name resolution',
    'no address associated with hostname',
  ];

  /// Fragments that prove a string belongs to the internals, not the player.
  static const List<String> _bannedFragments = <String>[
    'http',
    'www.',
    '://',
    '.co',
    '.io',
    'supabase',
    'localhost',
    '127.0.0.1',
    'exception',
    'socket',
    'stack',
    'trace',
    'sql',
    'postgres',
    'pgrst',
    'relation "',
    'duplicate key',
    'permission denied',
    'violates',
    'null value',
    'row-level',
    'rls',
    'jwt',
    'apikey',
    'api key',
    'status code',
    'errno',
    'deno',
    '<html',
  ];

  /// Whitelisted Supabase auth codes and the sentence shown for each one.
  static const Map<String, String> _authMessages = <String, String>{
    'invalid_credentials':
        'That email or password is not correct. Check them and try again.',
    'invalid_grant':
        'That email or password is not correct. Check them and try again.',
    'user_not_found':
        'That email or password is not correct. Check them and try again.',
    'email_not_confirmed': 'Confirm your email address first, then sign in.',
    'email_exists': 'An account already uses that email. Try signing in.',
    'user_already_exists':
        'An account already uses that email. Try signing in.',
    'email_address_invalid': 'Enter a valid email address.',
    'weak_password': 'Choose a stronger password with at least 6 characters.',
    'same_password': 'Choose a password you have not used before.',
    'signup_disabled': 'New accounts are disabled right now. Try again later.',
    'over_request_rate_limit': tooManyAttemptsMessage,
    'over_email_send_rate_limit':
        'Too many emails were sent. Wait a few minutes and try again.',
    'session_expired': sessionExpiredMessage,
    'refresh_token_not_found': sessionExpiredMessage,
    'invalid_jwt': sessionExpiredMessage,
  };

  /// Whitelisted Edge Function codes: game and domain facts worth telling.
  /// Every other code (permissions, SQL, 5xx, internal failures) stays generic.
  static const Map<String, String> _domainMessages = <String, String>{
    'MATCH_LIMIT_REACHED':
        'You already have 5 open matches. Finish or cancel one first.',
    'MATCH_NOT_FOUND':
        'That match no longer exists. Refresh Home and try again.',
    'MATCH_UNAVAILABLE':
        'That room is already taken or closed. Refresh and pick another.',
    'NOT_YOUR_TURN': 'It is not your turn yet.',
    'NOT_YOUR_PIECE': 'That piece belongs to your opponent.',
    'INVALID_MOVE': 'That move is not allowed.',
    'NOT_ORTHOGONAL': 'Pieces only move one square up, down, left or right.',
    'OUT_OF_BOUNDS': 'That square is off the board.',
    'SAME_SQUARE': 'Pick a different square to move to.',
    'INVALID_COORDINATE': 'That square is not on the board.',
    'NO_PIECE': 'There is no piece on that square.',
    'FRIENDLY_OCCUPIED': 'One of your own pieces is already on that square.',
    'GAME_OVER': 'This match is already finished.',
    'FLAG_CAPTURED': 'The flag is already captured, so the match is over.',
    'INVALID_SETUP':
        'Your formation was rejected. Check the 21 pieces and retry.',
    'ROSTER_COUNT_MISMATCH': 'A formation needs exactly 21 pieces.',
    'OUT_OF_HOME_ROWS': 'Keep your pieces inside your own three home rows.',
    'DUPLICATE_COORDINATE': 'Two pieces cannot stand on the same square.',
    'INVALID_RANK': 'That piece rank is not allowed in a formation.',
    'INVALID_RPS_PICK': 'Pick rock, paper or scissors.',
    'MISSING_RPS_PICK': 'Pick rock, paper or scissors first.',
    'RPS_ALREADY_PICKED': 'You already locked a pick for this round.',
    'ALREADY_SUBMITTED': 'You already sent your answer for this round.',
    'NOT_RPS_WINNER': 'Only the toss winner picks who moves first.',
    'INVALID_FIRST_PLAYER': 'Choose one of the two players.',
    'DRAW_ALREADY_OFFERED': 'A draw is already on the table.',
    'DRAW_NOT_OFFERED': 'Nobody has offered a draw right now.',
    'CLOCK_NOT_EXPIRED': 'The 72-hour clock has not expired yet.',
    'INVALID_ACTION': 'That action is not available right now.',
    'INVALID_MATCH_TYPE': 'Choose a private room or a public challenge.',
    'UNAUTHORIZED': sessionExpiredMessage,
  };
}
