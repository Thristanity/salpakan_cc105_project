/// TEST: AuthPage
/// Verifies the Sign In / Create Account toggle, the inline validation and the
/// server error line.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:salpakan_cc105_project/controllers/auth_controller.dart';
import 'package:salpakan_cc105_project/core/models/app_exception.dart';
import 'package:salpakan_cc105_project/core/theme/app_theme.dart';
import 'package:salpakan_cc105_project/ui/pages/auth_page.dart';

/// Hosts the page inside a MaterialApp with the real theme.
Widget _host(AuthController controller) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: AuthPage(controller: controller),
  );
}

void main() {
  group('AuthPage', () {
    testWidgets('sign in validates the fields before any request', (
      WidgetTester tester,
    ) async {
      bool requested = false;
      final AuthController controller = AuthController(
        signInHandler: (String email, String password) async {
          requested = true;
          return 'user-a';
        },
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_host(controller));

      // 1. The default mode is Sign In, so the username field stays hidden.
      expect(find.byKey(AuthPage.usernameKey), findsNothing);
      expect(find.text('Sign in'), findsOneWidget);

      // 2. An empty form reports both problems inline and sends nothing.
      await tester.tap(find.byKey(AuthPage.submitKey));
      await tester.pump();
      expect(find.text('Enter your email address.'), findsOneWidget);
      expect(
        find.text('Passwords need at least 6 characters.'),
        findsOneWidget,
      );
      expect(requested, isFalse);

      // 3. A malformed email is refused too.
      await tester.enterText(find.byKey(AuthPage.emailKey), 'soldier.example');
      await tester.enterText(find.byKey(AuthPage.passwordKey), 'secret123');
      await tester.tap(find.byKey(AuthPage.submitKey));
      await tester.pump();
      expect(
        find.text('Enter a valid email such as soldier@example.com.'),
        findsOneWidget,
      );
      expect(requested, isFalse);
    });

    testWidgets('create account reveals the username rule', (
      WidgetTester tester,
    ) async {
      bool requested = false;
      final AuthController controller = AuthController(
        signUpHandler: (String email, String password, String username) async {
          requested = true;
          return 'user-a';
        },
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_host(controller));

      // 1. The toggle swaps the button and shows the username field.
      await tester.tap(find.byKey(AuthPage.switchModeKey));
      await tester.pump();
      expect(find.byKey(AuthPage.usernameKey), findsOneWidget);
      expect(find.text('Create account'), findsOneWidget);

      // 2. A username with a space breaks the 3-20 character rule.
      await tester.enterText(
        find.byKey(AuthPage.emailKey),
        'soldier@example.com',
      );
      await tester.enterText(find.byKey(AuthPage.passwordKey), 'secret123');
      await tester.enterText(find.byKey(AuthPage.usernameKey), 'bad name');
      await tester.tap(find.byKey(AuthPage.submitKey));
      await tester.pump();
      expect(
        find.text('Use 3-20 letters, numbers or underscores.'),
        findsOneWidget,
      );
      expect(requested, isFalse);
    });

    testWidgets('a controller failure is shown inline', (
      WidgetTester tester,
    ) async {
      final AuthController controller = AuthController(
        signInHandler: (String email, String password) async {
          throw const AppException(
            code: 'INVALID_CREDENTIALS',
            message: 'Invalid login credentials.',
          );
        },
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_host(controller));
      await tester.enterText(
        find.byKey(AuthPage.emailKey),
        'soldier@example.com',
      );
      await tester.enterText(find.byKey(AuthPage.passwordKey), 'secret123');

      // 1. A valid form reaches the controller, which reports the failure.
      await tester.tap(find.byKey(AuthPage.submitKey));
      await tester.pumpAndSettle();

      expect(find.byKey(AuthPage.errorKey), findsOneWidget);
      expect(find.text('Invalid login credentials.'), findsOneWidget);
    });
  });
}
