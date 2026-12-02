/// ENTRY: Salpakan!
/// Locks portrait mode, boots Supabase, SharedPreferences and FCM, then hands
/// over to SalpakanApp. A missing configuration shows the clean error screen.
library;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show DeviceOrientation, SystemChrome;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config/app_env.dart';
import 'core/logic/error_mapper.dart';
import 'core/services/push_service.dart';

/// HANDLER: background push
/// Runs in its own isolate when a push arrives while the app is not visible.
/// Registered by main() through `FirebaseMessaging.onBackgroundMessage`.
///
/// Android paints the system notification itself (every payload carries a
/// `notification` block), so this handler only records the message id.
@pragma('vm:entry-point')
Future<void> salpakanBackgroundHandler(RemoteMessage message) async {
  ErrorMapper.log('[push] background message ${message.messageId}', scope: 'push');
}

/// Starts the Salpakan! app.
Future<void> main() async {
  // 1. Flutter needs its bindings before any plugin is touched.
  WidgetsFlutterBinding.ensureInitialized();

  // 2. The whole game is portrait only, on Android and on the Web shell.
  await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.portraitUp,
  ]);

  // 3. Without the dart-defines the shell shows what is missing instead.
  if (!AppEnv.isConfigured) {
    runApp(const SalpakanApp());
    return;
  }

  try {
    // 4. Supabase restores the stored session before the first frame.
    //    `publishableKey` is the current name for the anon (client) key.
    await Supabase.initialize(
      url: AppEnv.supabaseUrl,
      publishableKey: AppEnv.supabaseAnonKey,
    );

    // 5. The theme choice lives in shared_preferences.
    final SharedPreferences preferences = await SharedPreferences.getInstance();

    // 6. Firebase powers Android push only; Web keeps the in-app SnackBars.
    if (!kIsWeb) {
      try {
        // 6a. The handler must exist before the first background push arrives.
        FirebaseMessaging.onBackgroundMessage(salpakanBackgroundHandler);
      } catch (error) {
        ErrorMapper.log(error, scope: 'push');
      }

      try {
        // 6b. google-services.json supplies the Android Firebase options.
        await Firebase.initializeApp();
      } catch (error) {
        // 6c. A clone without google-services.json still boots normally.
        ErrorMapper.log(error, scope: 'boot');
      }
    }

    // 7. PushService stays silent whenever there is no Firebase app.
    final PushService pushService = PushService();

    runApp(
      SalpakanApp(themePreferences: preferences, pushService: pushService),
    );
  } catch (error) {
    // 8. A failed boot still shows a readable screen instead of a crash.
    runApp(SalpakanApp(bootError: 'Startup failed: $error'));
  }
}
