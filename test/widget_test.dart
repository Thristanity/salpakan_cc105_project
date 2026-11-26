/// TEST: App identity
/// Verifies the MaterialApp title and the branded placeholder screen.
/// Runs as part of `flutter test` for every milestone.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:salpakan_cc105_project/core/config/app_identity.dart';
import 'package:salpakan_cc105_project/main.dart';

void main() {
  testWidgets('app uses the Salpakan! name and title', (
    WidgetTester tester,
  ) async {
    // 1. Pump the placeholder shell.
    await tester.pumpWidget(const SalpakanApp());

    // 2. MaterialApp.title drives the OS task switcher label.
    final MaterialApp app = tester.widget<MaterialApp>(
      find.byType(MaterialApp),
    );
    expect(app.title, AppIdentity.appName);
    expect(AppIdentity.appName, 'Salpakan!');

    // 3. The placeholder screen shows the brand twice (app bar and body).
    expect(find.text('Salpakan!'), findsWidgets);
    expect(find.text(AppIdentity.tagline), findsOneWidget);
  });
}
