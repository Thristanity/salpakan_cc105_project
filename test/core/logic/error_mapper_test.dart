/// TEST: ErrorMapper
/// Verifies that every failure kind becomes a user-friendly sentence that never
/// leaks a host name, a URL, a socket error or a raw SQL message.
/// Runs as part of flutter test.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:salpakan_cc105_project/core/logic/error_mapper.dart';
import 'package:salpakan_cc105_project/core/models/app_exception.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Stands in for the package:http client failure, which is not a direct
/// dependency of this project. The mapper classifies it by its class name.
class ClientException implements Exception {
  /// Creates the stand-in failure around one raw message.
  ClientException(this.message);

  /// The raw text a real client failure would carry.
  final String message;

  @override
  String toString() => 'ClientException: $message';
}

/// Asserts the sentence is friendly and free of every internal detail.
void expectSafe(String message) {
  // 1. The sentence must actually say something to the player.
  expect(message, isNotEmpty);

  // 2. None of these fragments may ever appear in a displayed sentence.
  final String lower = message.toLowerCase();
  expect(lower, isNot(contains('supabase.co')));
  expect(lower, isNot(contains('http')));
  expect(lower, isNot(contains('socketexception')));
  expect(lower, isNot(contains('clientexception')));
  expect(lower, isNot(contains('exception')));
  expect(lower, isNot(contains('failed host lookup')));
  expect(lower, isNot(contains('postgres')));
  expect(lower, isNot(contains('relation')));
}

void main() {
  // 1. A raw socket failure pointing at the real backend host.
  group('network failures', () {
    test('a SocketException becomes the offline sentence', () {
      final SocketException error = SocketException(
        "Failed host lookup: 'abcdefghijklm.supabase.co'",
      );

      final AppException mapped = ErrorMapper.toAppException(error);

      expect(mapped.code, 'OFFLINE');
      expect(mapped.message, ErrorMapper.offlineMessage);
      expectSafe(mapped.message);
    });

    test('a ClientException becomes the offline sentence', () {
      final ClientException error = ClientException(
        "with SocketException: Failed host lookup: 'project.supabase.co'",
      );

      final String message = ErrorMapper.message(error);

      expect(message, ErrorMapper.offlineMessage);
      expectSafe(message);
    });

    test('a wrapped host failure is still read as offline', () {
      final _WrappedFailure error = _WrappedFailure(
        'ClientException with Failed host lookup: api.supabase.co',
      );

      final AppException mapped = ErrorMapper.toAppException(error);

      expect(mapped.code, 'OFFLINE');
      expectSafe(mapped.message);
    });

    test('a retryable auth fetch failure is offline, not a login error', () {
      final AuthRetryableFetchException error = AuthRetryableFetchException(
        message: "ClientException with SocketException: Failed host lookup: "
            "'xyz.supabase.co'",
      );

      final String message = ErrorMapper.message(error);

      expect(message, ErrorMapper.offlineMessage);
      expectSafe(message);
    });
  });

  // 2. A request that never answered.
  group('timeouts', () {
    test('a TimeoutException becomes the timeout sentence', () {
      final TimeoutException error = TimeoutException('sign in', const Duration(seconds: 5));

      final AppException mapped = ErrorMapper.toAppException(error);

      expect(mapped.code, 'TIMEOUT');
      expect(mapped.message, ErrorMapper.timeoutMessage);
      expectSafe(mapped.message);
    });
  });

  // 3. Supabase auth failures are translated from their machine code only.
  group('auth failures', () {
    test('wrong credentials never echo the server text', () {
      const AuthException error = AuthException(
        'Invalid login credentials',
        statusCode: '400',
        code: 'invalid_credentials',
      );

      final AppException mapped = ErrorMapper.toAppException(error);

      expect(mapped.code, 'invalid_credentials');
      expect(mapped.message, contains('email or password'));
      expect(mapped.message, isNot(contains('Invalid login credentials')));
      expectSafe(mapped.message);
    });

    test('an unconfirmed email gets its own sentence', () {
      const AuthException error = AuthException(
        'Email not confirmed',
        statusCode: '400',
        code: 'email_not_confirmed',
      );

      final String message = ErrorMapper.message(error);

      expect(message, contains('Confirm your email'));
      expectSafe(message);
    });

    test('a registered email gets its own sentence', () {
      const AuthException error = AuthException(
        'User already registered',
        statusCode: '422',
        code: 'user_already_exists',
      );

      final String message = ErrorMapper.message(error);

      expect(message, contains('already uses that email'));
      expectSafe(message);
    });

    test('a rate limit gets its own sentence', () {
      const AuthException error = AuthException(
        'Request rate limit reached',
        statusCode: '429',
        code: 'over_request_rate_limit',
      );

      final String message = ErrorMapper.message(error);

      expect(message, ErrorMapper.tooManyAttemptsMessage);
      expectSafe(message);
    });

    test('an unknown auth code stays generic', () {
      const AuthException error = AuthException(
        'GoTrue returned something odd for project abc.supabase.co',
        statusCode: '500',
        code: 'unexpected_failure',
      );

      final AppException mapped = ErrorMapper.toAppException(error);

      expect(mapped.message, ErrorMapper.genericMessage);
      expectSafe(mapped.message);
    });
  });

  // 4. Postgres details are never shown to the player.
  group('postgrest failures', () {
    test('a missing relation stays generic', () {
      const PostgrestException error = PostgrestException(
        message: 'relation "public.matches_private" does not exist',
        code: '42P01',
      );

      final AppException mapped = ErrorMapper.toAppException(
        error,
        fallbackCode: 'MATCHES_FAILED',
      );

      expect(mapped.code, 'MATCHES_FAILED');
      expect(mapped.message, ErrorMapper.genericMessage);
      expectSafe(mapped.message);
    });

    test('a permission failure stays generic', () {
      const PostgrestException error = PostgrestException(
        message: 'permission denied for table matches',
        code: '42501',
      );

      final String message = ErrorMapper.message(error);

      expect(message, ErrorMapper.genericMessage);
      expectSafe(message);
    });
  });

  // 5. Only whitelisted Edge Function codes reach the player.
  group('edge function failures', () {
    test('a whitelisted code keeps the function sentence', () {
      final AppException mapped = ErrorMapper.fromFunctionPayload(
        <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'MATCH_LIMIT_REACHED',
            'message': 'You already have 5 open matches. Cancel one first.',
          },
        },
        statusCode: 409,
      );

      expect(mapped.code, 'MATCH_LIMIT_REACHED');
      expect(mapped.message, contains('5 open matches'));
      expect(mapped.statusCode, 409);
      expectSafe(mapped.message);
    });

    test('a whitelisted code with an unsafe body uses our own sentence', () {
      final AppException mapped = ErrorMapper.fromFunctionPayload(
        <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'MATCH_UNAVAILABLE',
            'message': 'POST https://abc.supabase.co/functions/v1/join-match '
                'failed with 500',
          },
        },
        statusCode: 500,
      );

      expect(mapped.code, 'MATCH_UNAVAILABLE');
      expect(mapped.message, contains('already taken or closed'));
      expectSafe(mapped.message);
    });

    test('a non-whitelisted code is generic', () {
      final AppException mapped = ErrorMapper.fromFunctionPayload(
        <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'FORBIDDEN',
            'message': 'Not your match.',
          },
        },
        statusCode: 403,
      );

      expect(mapped.code, 'FORBIDDEN');
      expect(mapped.message, ErrorMapper.genericMessage);
      expectSafe(mapped.message);
    });

    test('an unreadable body is generic', () {
      final AppException mapped = ErrorMapper.fromFunctionPayload('<html>');

      expect(mapped.code, 'UNKNOWN_ERROR');
      expect(mapped.message, ErrorMapper.genericMessage);
      expectSafe(mapped.message);
    });

    test('a FunctionException is mapped through the same whitelist', () {
      final FunctionException error = FunctionException(
        status: 409,
        details: <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'NOT_YOUR_TURN',
            'message': 'It is not your turn yet.',
          },
        },
      );

      final String message = ErrorMapper.message(error);

      expect(message, 'It is not your turn yet.');
      expectSafe(message);
    });
  });

  // 6. Anything unknown becomes the one safe fallback sentence.
  group('unknown failures', () {
    test('a random exception is generic', () {
      final AppException mapped = ErrorMapper.toAppException(
        const FormatException('Unexpected character at offset 42'),
      );

      expect(mapped.code, 'UNEXPECTED_ERROR');
      expect(mapped.message, ErrorMapper.genericMessage);
      expectSafe(mapped.message);
    });

    test('an AppException with a raw sentence is replaced', () {
      const AppException raw = AppException(
        code: 'AUTH_ERROR',
        message: "ClientException with SocketException: Failed host lookup: "
            "'demo.supabase.co'",
      );

      final AppException mapped = ErrorMapper.toAppException(raw);

      expect(mapped.message, ErrorMapper.genericMessage);
      expectSafe(mapped.message);
    });

    test('a known AppException keeps its own sentence', () {
      const AppException raw = AppException(
        code: 'INVALID_PRESET_NAME',
        message: 'Give the preset a name first.',
      );

      expect(
        ErrorMapper.toAppException(raw).message,
        'Give the preset a name first.',
      );
    });
  });

  // 7. The safety check itself, which every branch above relies on.
  group('isUserSafeText', () {
    test('accepts a plain sentence', () {
      expect(ErrorMapper.isUserSafeText('Your formation was rejected.'), isTrue);
    });

    test('rejects a sentence with a host name', () {
      expect(
        ErrorMapper.isUserSafeText("Failed host lookup: 'abc.supabase.co'"),
        isFalse,
      );
    });

    test('rejects a sentence with SQL words', () {
      expect(
        ErrorMapper.isUserSafeText('relation "matches" does not exist'),
        isFalse,
      );
    });

    test('rejects an empty sentence', () {
      expect(ErrorMapper.isUserSafeText('   '), isFalse);
    });
  });
}

/// A failure the mapper does not know, used to prove the text fallback works.
class _WrappedFailure implements Exception {
  /// Wraps one raw message.
  _WrappedFailure(this.message);

  /// The raw text the wrapper would hide behind toString.
  final String message;

  @override
  String toString() => message;
}
