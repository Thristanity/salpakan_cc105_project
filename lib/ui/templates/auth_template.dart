/// TEMPLATE: AuthTemplate
/// Centred single-column shell shared by the sign-in and create-account forms.
/// Used by AuthPage (Milestone 5) to frame the auth form card.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/config/app_identity.dart';
import '../../core/theme/app_theme.dart';

/// Layout skeleton with an app mark, a form card slot and a footer slot.
class AuthTemplate extends StatelessWidget {
  /// Creates the auth shell from three named slots.
  const AuthTemplate({
    super.key,
    required this.form,
    required this.footer,
    this.appMark,
  });

  /// Optional override for the branded mark above the form card.
  final Widget? appMark;

  /// Form card slot, normally the email and password fields.
  final Widget form;

  /// Footer slot, normally the switch between sign-in and sign-up.
  final Widget footer;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. A centred column capped at 440px keeps the form readable on tablets.
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          // 2. Scrolling the whole column keeps the form above the keyboard.
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // 3. App mark, then the form card, then the footer slot.
                  appMark ?? _buildAppMark(scheme),
                  const SizedBox(height: 24),
                  Card(
                    elevation: 0,
                    color: scheme.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(color: scheme.outlineVariant),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: form,
                    ),
                  ),
                  const SizedBox(height: 16),
                  footer,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Branded mark: brass badge, the official app name and the tagline.
  Widget _buildAppMark(ColorScheme scheme) {
    // 1. The badge reuses the brass accent so both themes look branded.
    return Column(
      children: <Widget>[
        Container(
          width: 76,
          height: 76,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppTheme.brass.withValues(alpha: 0.16),
            shape: BoxShape.circle,
            border: Border.all(color: AppTheme.brass.withValues(alpha: 0.5)),
          ),
          child: const Icon(
            Icons.military_tech,
            size: 40,
            color: AppTheme.brass,
          ),
        ),
        const SizedBox(height: 12),

        // 2. The name and tagline come from the single AppIdentity source.
        Text(
          AppIdentity.appName,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 28,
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
      ],
    );
  }
}
