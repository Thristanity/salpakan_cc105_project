/// TEST: AccountSheet organism
/// Verifies identity, theme selection, push status and the sign-out trigger.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salpakan_cc105_project/core/theme/app_theme.dart';
import 'package:salpakan_cc105_project/ui/organisms/account_sheet.dart';

/// Hosts one account sheet at a phone width.
Widget _host({
  String username = 'Bantay',
  String email = 'bantay@salpakan.ph',
  ThemeMode themeMode = ThemeMode.system,
  ValueChanged<ThemeMode>? onThemeModeChanged,
  VoidCallback? onSignOut,
  bool isSigningOut = false,
}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: 360,
          child: AccountSheet(
            username: username,
            email: email,
            themeMode: themeMode,
            onThemeModeChanged: onThemeModeChanged ?? (ThemeMode mode) {},
            pushStatusLabel: 'Push notifications are on.',
            isPushEnabled: true,
            onSignOut: onSignOut ?? () {},
            isSigningOut: isSigningOut,
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('AccountSheet', () {
    testWidgets('shows the username, email and push status', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host());

      // 1. Identity and the push sentence are both visible.
      expect(find.text('Bantay'), findsWidgets);
      expect(find.text('bantay@salpakan.ph'), findsOneWidget);
      expect(find.text('Push notifications are on.'), findsOneWidget);
      expect(find.byIcon(Icons.notifications_active_outlined), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('reports every theme choice', (WidgetTester tester) async {
      final List<ThemeMode> choices = <ThemeMode>[];
      await tester.pumpWidget(
        _host(onThemeModeChanged: (ThemeMode mode) => choices.add(mode)),
      );

      // 1. Each option reports its own mode.
      await tester.tap(find.byKey(AccountSheet.lightThemeKey));
      await tester.pump();
      await tester.tap(find.byKey(AccountSheet.darkThemeKey));
      await tester.pump();
      await tester.tap(find.byKey(AccountSheet.systemThemeKey));
      await tester.pump();

      expect(choices, <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
        ThemeMode.system,
      ]);
    });

    testWidgets('sign out fires and shows a spinner while busy', (
      WidgetTester tester,
    ) async {
      int signOuts = 0;
      await tester.pumpWidget(_host(onSignOut: () => signOuts += 1));

      // 1. Tapping Sign Out reports to the page.
      await tester.tap(find.byKey(AccountSheet.signOutKey));
      expect(signOuts, 1);

      // 2. A busy sheet swaps the label for a spinner and blocks taps.
      await tester.pumpWidget(_host(isSigningOut: true));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      final FilledButton button = tester.widget<FilledButton>(
        find.byKey(AccountSheet.signOutKey),
      );
      expect(button.onPressed, isNull);
    });
  });
}
