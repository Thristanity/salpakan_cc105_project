/// SERVICE: PushService
/// Single wrapper around Firebase Cloud Messaging for Salpakan!.
/// Used by app.dart (Milestone 6); a clean no-op on Web and in tests.
library;

import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/push_event.dart';

/// Registers the device token and exposes foreground/tap push events.
class PushService {
  PushService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  /// Native channel created in MainActivity.kt; matches DEFAULT_CHANNEL_ID in
  /// `supabase/functions/_shared/fcm.ts`.
  static const String channelId = 'salpakan_matches';

  /// Clearing the stored token must never delay the sign-out flow.
  static const Duration clearTokenTimeout = Duration(seconds: 2);

  final SupabaseClient _client;
  final StreamController<PushEvent> _foreground =
      StreamController<PushEvent>.broadcast();
  final StreamController<PushEvent> _taps =
      StreamController<PushEvent>.broadcast();

  StreamSubscription<RemoteMessage>? _foregroundSub;
  StreamSubscription<RemoteMessage>? _tapSub;
  StreamSubscription<String>? _refreshSub;
  String? _userId;
  String? _token;
  bool _initialized = false;

  /// True once a real Firebase app is available on this platform.
  bool get isSupported {
    // 1. Web and unit tests never have a Firebase app.
    if (kIsWeb) {
      return false;
    }

    // 2. A missing google-services.json leaves the app list empty.
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// True after a successful initialisation on this device.
  bool get isReady => _initialized;

  /// Last token registered for the signed-in player.
  String? get token => _token;

  /// Foreground pushes for the in-app floating SnackBar.
  Stream<PushEvent> get foregroundEvents => _foreground.stream;

  /// Pushes the player tapped (background or terminated state).
  Stream<PushEvent> get tapEvents => _taps.stream;

  /// Requests permission, registers the token and starts both streams.
  Future<void> initialize({required String userId}) async {
    // 1. Web and tests simply have no FCM, so stay silent.
    if (!isSupported) {
      return;
    }

    // 2. Re-initialising for the same user is a no-op.
    if (_initialized && _userId == userId) {
      return;
    }

    try {
      // 3. Ask for notification permission (Android 13+ and iOS).
      final NotificationSettings settings =
          await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        return;
      }

      // 4. Android shows notified messages through the native channel.
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      // 5. Listen for the token before registering, otherwise the very first
      //    registration can emit before this listener exists and be lost.
      _userId = userId;
      await _refreshSub?.cancel();
      _refreshSub = FirebaseMessaging.instance.onRegistered
          .listen(_handleTokenRefresh);

      // 5b. register() makes FCM issue the token for this device.
      await FirebaseMessaging.instance.register();

      // 6. Foreground messages become SnackBars; taps open the match.
      await _foregroundSub?.cancel();
      _foregroundSub = FirebaseMessaging.onMessage.listen(_handleForeground);
      await _tapSub?.cancel();
      _tapSub = FirebaseMessaging.onMessageOpenedApp.listen(_handleTap);

      // 7. A cold start from a push arrives through getInitialMessage.
      final RemoteMessage? initial =
          await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) {
        _handleTap(initial);
      }

      _initialized = true;
    } catch (error) {
      // 8. A missing google-services.json must never crash the app.
      debugPrint('[push] initialization skipped: $error');
    }
  }

  /// Stores a fresh token on the profile without calling select.
  Future<void> _saveToken(String? token) async {
    // 1. Without a user id there is nowhere to save the token.
    final String? userId = _userId;
    if (userId == null) {
      return;
    }

    // 2. fcm_token is writable but not readable, so no select call here.
    try {
      await _client
          .from('profiles')
          .update(<String, dynamic>{'fcm_token': token})
          .eq('id', userId);
    } catch (error) {
      debugPrint('[push] could not store the token: $error');
    }
  }

  /// Keeps the stored token in sync when FCM rotates it.
  Future<void> _handleTokenRefresh(String token) async {
    _token = token;
    await _saveToken(token);
  }

  /// Converts a foreground message into a UI event.
  void _handleForeground(RemoteMessage message) {
    final PushEvent? event = PushEvent.tryParse(
      data: message.data,
      title: message.notification?.title,
      body: message.notification?.body,
    );
    if (event != null) {
      _foreground.add(event);
    }
  }

  /// Converts a tapped message into a routing event.
  void _handleTap(RemoteMessage message) {
    final PushEvent? event = PushEvent.tryParse(
      data: message.data,
      title: message.notification?.title,
      body: message.notification?.body,
    );
    if (event != null) {
      _taps.add(event);
    }
  }

  /// Clears the stored token before sign-out, waiting at most two seconds.
  Future<void> clearToken() async {
    // 1. Nothing to clear when push never initialised on this device.
    final String? userId = _userId;
    if (userId == null) {
      return;
    }

    // 2. Delete the device token so no push lands on a signed-out device.
    try {
      await FirebaseMessaging.instance.unregister();
    } catch (error) {
      debugPrint('[push] could not delete the device token: $error');
    }

    // 3. Race the profile update against the hard two second budget.
    try {
      await Future.any<void>(<Future<void>>[
        _clearRemoteToken(userId),
        Future<void>.delayed(clearTokenTimeout),
      ]);
    } finally {
      _token = null;
      _initialized = false;
      _userId = null;
    }
  }

  /// Writes a null token to the profile without calling select.
  Future<void> _clearRemoteToken(String userId) async {
    // 1. fcm_token is writable but not selectable, so no select call.
    try {
      await _client
          .from('profiles')
          .update(<String, dynamic>{'fcm_token': null})
          .eq('id', userId);
    } catch (error) {
      debugPrint('[push] could not clear the token: $error');
    }
  }

  /// Releases every subscription and stream when the app is torn down.
  Future<void> dispose() async {
    await _foregroundSub?.cancel();
    await _tapSub?.cancel();
    await _refreshSub?.cancel();
    await _foreground.close();
    await _taps.close();
  }
}
