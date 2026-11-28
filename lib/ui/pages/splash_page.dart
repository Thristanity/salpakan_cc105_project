/// PAGE: SplashPage
/// Branded Salpakan! boot screen shown while the session and theme resolve.
/// Used by app.dart as the very first screen of a configured build.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/config/app_identity.dart';
import '../../core/theme/app_theme.dart';

/// Brass badge, the official app name, the tagline and a small progress ring.
class SplashPage extends StatelessWidget {
  /// Creates the boot screen; it holds no state and reads no service.
  const SplashPage({super.key});

  /// Key for the boot progress ring, used by the widget tests.
  static const Key progressKey = Key('splash-progress');

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. One centred column keeps the brand readable on every phone.
    // 2. The ring tells the player the stored session is still being read.
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 92,
                height: 92,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppTheme.brass.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppTheme.brass.withValues(alpha: 0.55),
                  ),
                ),
                child: const Icon(
                  Icons.military_tech,
                  size: 46,
                  color: AppTheme.brass,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                AppIdentity.appName,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                AppIdentity.tagline,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 26),
              const SizedBox(
                key: SplashPage.progressKey,
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
