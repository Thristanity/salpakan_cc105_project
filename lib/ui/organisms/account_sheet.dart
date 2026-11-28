/// ORGANISM: AccountSheet
/// Bottom-sheet account card: identity, theme selector, push status, sign out.
/// Used by HomePage (Milestone 5) through showModalBottomSheet.
library;

import 'package:material_ui/material_ui.dart';

import '../atoms/user_avatar.dart';

/// Shows the signed-in player and reports the chosen theme mode.
class AccountSheet extends StatelessWidget {
  /// Creates the account card from plain session values.
  const AccountSheet({
    super.key,
    required this.username,
    required this.email,
    required this.themeMode,
    required this.onThemeModeChanged,
    required this.pushStatusLabel,
    required this.onSignOut,
    this.isPushEnabled = false,
    this.isSigningOut = false,
  });

  /// Key for the Light theme option.
  static const Key lightThemeKey = Key('account-theme-light');

  /// Key for the Dark theme option.
  static const Key darkThemeKey = Key('account-theme-dark');

  /// Key for the System theme option.
  static const Key systemThemeKey = Key('account-theme-system');

  /// Key for the Sign Out button.
  static const Key signOutKey = Key('account-sign-out');

  /// Handle shown next to the avatar.
  final String username;

  /// Email address of the signed-in account.
  final String email;

  /// Theme mode currently persisted by ThemeController.
  final ThemeMode themeMode;

  /// Reports a new theme choice to the page.
  final ValueChanged<ThemeMode> onThemeModeChanged;

  /// Plain sentence such as `Push notifications are on.`
  final String pushStatusLabel;

  /// True when this device has a registered FCM token.
  final bool isPushEnabled;

  /// Requests a sign out; the page clears the token first.
  final VoidCallback onSignOut;

  /// True while the sign-out request is in flight.
  final bool isSigningOut;

  @override
  Widget build(BuildContext context) {
    // 1. Identity block: initial avatar, username and email.
    // 2. Theme selector: three equal options, one already selected.
    // 3. Push status line, then the destructive sign-out button.
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _buildIdentity(context),
            const SizedBox(height: 20),
            Text(
              'Theme',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: _buildThemeOption(
                    context,
                    mode: ThemeMode.light,
                    label: 'Light',
                    icon: Icons.light_mode_outlined,
                    optionKey: AccountSheet.lightThemeKey,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildThemeOption(
                    context,
                    mode: ThemeMode.dark,
                    label: 'Dark',
                    icon: Icons.dark_mode_outlined,
                    optionKey: AccountSheet.darkThemeKey,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildThemeOption(
                    context,
                    mode: ThemeMode.system,
                    label: 'System',
                    icon: Icons.settings_suggest_outlined,
                    optionKey: AccountSheet.systemThemeKey,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _buildPushStatus(context),
            const SizedBox(height: 20),
            FilledButton(
              key: AccountSheet.signOutKey,
              onPressed: isSigningOut ? null : onSignOut,
              child: isSigningOut
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Sign Out'),
            ),
          ],
        ),
      ),
    );
  }

  /// Avatar, username and email in one wrapping row.
  Widget _buildIdentity(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. Long usernames and emails wrap instead of being clipped.
    return Row(
      children: <Widget>[
        UserAvatar(initial: username, size: 52, semanticLabel: username),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                username,
                softWrap: true,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                email,
                softWrap: true,
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// One of the three theme choices, tinted when it is the active mode.
  Widget _buildThemeOption(
    BuildContext context, {
    required ThemeMode mode,
    required String label,
    required IconData icon,
    required Key optionKey,
  }) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isSelected = themeMode == mode;

    // 1. The active option gets the primary tint and a thicker border.
    return GestureDetector(
      key: optionKey,
      behavior: HitTestBehavior.opaque,
      onTap: () => onThemeModeChanged(mode),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected
              ? scheme.primary.withValues(alpha: 0.14)
              : scheme.surfaceContainerHighest.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? scheme.primary : scheme.outlineVariant,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              icon,
              size: 22,
              color: isSelected ? scheme.primary : scheme.onSurfaceVariant,
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? scheme.primary : scheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// One line that reports whether pushes reach this device.
  Widget _buildPushStatus(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. The icon mirrors the state, the sentence comes from the page.
    return Row(
      children: <Widget>[
        Icon(
          isPushEnabled
              ? Icons.notifications_active_outlined
              : Icons.notifications_off_outlined,
          size: 18,
          color: isPushEnabled ? scheme.primary : scheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            pushStatusLabel,
            softWrap: true,
            style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}
