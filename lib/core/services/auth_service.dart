/// SERVICE: AuthService
/// Email/password sign-in, sign-up with a username and timed sign-out.
/// Used by AuthController (Milestone 5); never by widgets directly.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

import '../logic/error_mapper.dart';

/// Thin wrapper around the Supabase auth client.
class AuthService {
  AuthService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  /// Sign-out must never block the account sheet for more than five seconds.
  static const Duration signOutTimeout = Duration(seconds: 5);

  final SupabaseClient _client;

  /// Current session, or null when signed out.
  Session? get currentSession => _client.auth.currentSession;

  /// Signed-in user, or null when signed out.
  User? get currentUser => _client.auth.currentUser;

  /// Profile UUID of the signed-in user, or null.
  String? get currentUserId => _client.auth.currentUser?.id;

  /// Emits whenever the session is created, refreshed or destroyed.
  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  /// Signs in with an email and password.
  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    // 1. Trim the email so keyboards that add spaces still work.
    final String cleanEmail = email.trim();

    // 2. Delegate to Supabase Auth; every failure leaves through the mapper, so
    //    a raw socket error or host name can never reach the player.
    try {
      return await _client.auth.signInWithPassword(
        email: cleanEmail,
        password: password,
      );
    } catch (error) {
      throw ErrorMapper.toAppException(error, scope: 'auth-service');
    }
  }

  /// Creates an account; handle_new_user reads the username from metadata.
  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String username,
  }) async {
    // 1. Normalise the typed values before they reach the database trigger.
    final String cleanEmail = email.trim();
    final String cleanUsername = username.trim();

    // 2. The username travels as user metadata so the trigger can copy it.
    try {
      return await _client.auth.signUp(
        email: cleanEmail,
        password: password,
        data: <String, dynamic>{'username': cleanUsername},
      );
    } catch (error) {
      throw ErrorMapper.toAppException(error, scope: 'auth-service');
    }
  }

  /// Signs out, giving up after five seconds so the UI never hangs.
  Future<void> signOut() async {
    // 1. Try the normal sign-out inside the five second budget.
    try {
      await _client.auth.signOut().timeout(signOutTimeout);
    } catch (error) {
      // 2. A slow or offline network must not trap the player and must never
      //    raise an error on the sign-in screen: the stored session is dropped
      //    locally anyway, so the failure only reaches the debug console.
      ErrorMapper.log(error, scope: 'auth-service');
    }
  }
}
