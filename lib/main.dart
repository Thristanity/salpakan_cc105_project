/// ENTRY: Salpakan!
/// Boots the branded placeholder shell that Milestone 5 replaces with the
/// real controllers and pages. Keeps the app name, theme and portrait layout.
library;

import 'package:material_ui/material_ui.dart';

import 'core/config/app_identity.dart';
import 'core/theme/app_theme.dart';

/// Starts the Salpakan! app.
void main() {
  runApp(const SalpakanApp());
}

/// Root widget: branded placeholder until the controllers arrive.
class SalpakanApp extends StatelessWidget {
  /// Creates the root app widget.
  const SalpakanApp({super.key});

  @override
  Widget build(BuildContext context) {
    // 1. MaterialApp owns the official app title used by the task switcher.
    return MaterialApp(
      title: AppIdentity.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,

      // 2. The temporary home screen proves theme and identity are wired up.
      home: Scaffold(
        appBar: AppBar(title: const Text(AppIdentity.appName)),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const Icon(Icons.military_tech, size: 72),
              const SizedBox(height: 16),
              Text(
                AppIdentity.appName,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              const Text(AppIdentity.tagline),
            ],
          ),
        ),
      ),
    );
  }
}
