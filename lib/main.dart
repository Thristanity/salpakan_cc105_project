/// ENTRY: Salpakan!
/// Locks portrait mode, boots Supabase, SharedPreferences and FCM, then hands
/// over to SalpakanApp. A missing configuration shows the clean error screen.
library;

import 'package:flutter/services.dart' show DeviceOrientation, SystemChrome;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config/app_env.dart';
import 'core/services/push_service.dart';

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

    // 6. FCM is Android only; PushService stays silent on Web and in tests.
    final PushService pushService = PushService();

    runApp(
      SalpakanApp(themePreferences: preferences, pushService: pushService),
    );
  } catch (error) {
    // 7. A failed boot still shows a readable screen instead of a crash.
    runApp(SalpakanApp(bootError: 'Startup failed: $error'));
  }
}
