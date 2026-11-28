/// CONTROLLER: AuthController
/// Plain ChangeNotifier around AuthService plus the sign-out token clear.
/// Used by app.dart (session gate), AuthPage and HomePage (Milestone 5).
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show ChangeNotifier, debugPrint;
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthResponse, AuthState, User;

import '../core/models/app_exception.dart';
import '../core/services/auth_service.dart';
import '../core/services/push_service.dart';

/// Owns the signed-in session, the busy flag and the last friendly error.
class AuthController extends ChangeNotifier {
  /// Creates the controller; the real services are built on first use only.
  AuthController({
    AuthService? authService,
    PushService? pushService,
    this.signInHandler,
    this.signUpHandler,
    this.signOutHandler,
  }) : _injectedAuth = authService,
       _injectedPush = pushService;

  /// Test seam: signs in and returns the user id, or null when it failed.
  final Future<String?> Function(String email, String password)? signInHandler;

  /// Test seam: creates the account and returns the user id.
  final Future<String?> Function(
    String email,
    String password,
    String username,
  )?
  signUpHandler;

  /// Test seam: performs the sign-out without touching Supabase.
  final Future<void> Function()? signOutHandler;

  /// Message shown when an unexpected failure reaches the UI.
  static const String fallbackMessage =
      'Something went wrong. Please try again.';

  final AuthService? _injectedAuth;
  final PushService? _injectedPush;
  AuthService? _authService;
  PushService? _pushService;
  StreamSubscription<AuthState>? _authSub;

  User? _user;
  String? _userId;
  String? _email;
  String? _username;
  bool _isBusy = false;
  bool _isRestoring = true;
  bool _isDisposed = false;
  String? _errorMessage;

  /// Supabase auth handle, created the first time a session call is needed.
  AuthService get _auth => _authService ??= _injectedAuth ?? AuthService();

  /// Push handle, created only when the sign-out token clear is needed.
  PushService get _push => _pushService ??= _injectedPush ?? PushService();

  /// Signed-in Supabase user, or null when signed out.
  User? get currentUser => _user;

  /// Profile UUID of the signed-in player, or null.
  String? get userId => _userId;

  /// Email of the signed-in player, or null.
  String? get email => _email;

  /// Username stored in the auth metadata, or null when it is not there.
  String? get username => _username;

  /// True while a sign-in, sign-up or sign-out request is in flight.
  bool get isBusy => _isBusy;

  /// True until [restoreSession] has answered once.
  bool get isRestoring => _isRestoring;

  /// True when a session exists, which is what the shell gates on.
  bool get isSignedIn => _userId != null;

  /// Last friendly failure, or null when the last request worked.
  String? get errorMessage => _errorMessage;

  /// Applies the session Supabase restored and follows every later change.
  Future<void> restoreSession() async {
    try {
      // 1. Supabase restored the stored session during initialize().
      final AuthService service = _auth;
      _applyUser(service.currentUser);

      // 2. Refreshes and remote sign-outs keep the gate correct.
      await _authSub?.cancel();
      _authSub = service.authStateChanges.listen((AuthState state) {
        _applyUser(state.session?.user);
        _notify();
      });
    } catch (error) {
      // 3. A broken session must not trap the player on the splash screen.
      debugPrint('[auth] session restore skipped: $error');
      _applyUser(null);
    } finally {
      _isRestoring = false;
      _notify();
    }
  }

  /// Signs in with an email and password; true when a session was created.
  Future<bool> signIn({required String email, required String password}) async {
    // 1. A double tap must not fire two requests.
    if (_isBusy) {
      return false;
    }
    _isBusy = true;
    _errorMessage = null;
    _notify();

    try {
      // 2. Tests and previews answer through the injected handler.
      final Future<String?> Function(String, String)? handler = signInHandler;
      if (handler != null) {
        return _applyHandlerResult(
          await handler(email.trim(), password),
          email: email.trim(),
        );
      }

      // 3. The real call goes through AuthService.
      final AuthResponse response = await _auth.signIn(
        email: email,
        password: password,
      );
      _applyUser(response.user);
      return response.user != null;
    } on AppException catch (error) {
      _errorMessage = error.message;
      return false;
    } catch (error) {
      debugPrint('[auth] sign in failed: $error');
      _errorMessage = fallbackMessage;
      return false;
    } finally {
      _isBusy = false;
      _notify();
    }
  }

  /// Creates an account; true when Supabase accepted the sign-up.
  Future<bool> signUp({
    required String email,
    required String password,
    required String username,
  }) async {
    // 1. Ignore a second tap while the first request runs.
    if (_isBusy) {
      return false;
    }
    _isBusy = true;
    _errorMessage = null;
    _notify();

    try {
      // 2. Tests answer through the injected handler.
      final Future<String?> Function(String, String, String)? handler =
          signUpHandler;
      if (handler != null) {
        return _applyHandlerResult(
          await handler(email.trim(), password, username.trim()),
          email: email.trim(),
          username: username.trim(),
        );
      }

      // 3. The username travels as metadata for the database trigger.
      final AuthResponse response = await _auth.signUp(
        email: email,
        password: password,
        username: username,
      );
      _applyUser(response.user);
      return response.user != null;
    } on AppException catch (error) {
      _errorMessage = error.message;
      return false;
    } catch (error) {
      debugPrint('[auth] sign up failed: $error');
      _errorMessage = fallbackMessage;
      return false;
    } finally {
      _isBusy = false;
      _notify();
    }
  }

  /// Clears the device token, signs out and forgets the session.
  Future<void> signOut() async {
    // 1. Ignore a second tap while the first sign-out is running.
    if (_isBusy) {
      return;
    }
    _isBusy = true;
    _errorMessage = null;
    _notify();

    try {
      final Future<void> Function()? handler = signOutHandler;
      if (handler != null) {
        // 2. Tests replace the whole sign-out with a handler.
        await handler();
      } else {
        // 3. Clear the token first so no push lands on a signed-out phone.
        try {
          await _push.clearToken();
        } catch (error) {
          debugPrint('[auth] could not clear the push token: $error');
        }
        await _auth.signOut();
      }
    } on AppException catch (error) {
      _errorMessage = error.message;
    } catch (error) {
      debugPrint('[auth] sign out failed: $error');
      _errorMessage = 'We could not sign you out. Please try again.';
    } finally {
      // 4. The local session is gone either way, so the shell shows the form.
      _applyUser(null);
      _isBusy = false;
      _notify();
    }
  }

  /// Clears the last error so the form stops showing a stale message.
  void clearError() {
    if (_errorMessage == null) {
      return;
    }
    _errorMessage = null;
    _notify();
  }

  /// Stores the plain identity fields of a session user.
  void _applyUser(User? user) {
    _user = user;
    _userId = user?.id;
    _email = user?.email;

    // 1. The username lives in the auth metadata written at sign-up.
    final Object? metadata = user?.userMetadata?['username'];
    _username = metadata is String && metadata.isNotEmpty ? metadata : null;
  }

  /// Applies the result of an injected handler and reports success.
  bool _applyHandlerResult(String? userId, {String? email, String? username}) {
    // 1. A null id means the handler wants the error message to stay.
    if (userId == null || userId.isEmpty) {
      _errorMessage = _errorMessage ?? fallbackMessage;
      return false;
    }

    // 2. Otherwise the session fields are filled from the handler values.
    _userId = userId;
    _email = email;
    _username = username;
    return true;
  }

  /// Notifies listeners unless the controller is already gone.
  void _notify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _authSub?.cancel();
    super.dispose();
  }
}
