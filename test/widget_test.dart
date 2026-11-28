/// TEST: App shell
/// Verifies the official title and the clean configuration error screen.
/// Runs as part of flutter test for every milestone.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:salpakan_cc105_project/app.dart';
import 'package:salpakan_cc105_project/core/config/app_identity.dart';

void main() {
  testWidgets('an unconfigured build shows the config error screen', (
    WidgetTester tester,
  ) async {
    // 1. Without dart-defines there is no Supabase project to talk to.
    await tester.pumpWidget(const SalpakanApp());

    // 2. The app keeps its official title in the task switcher.
    final MaterialApp app = tester.widget<MaterialApp>(
      find.byType(MaterialApp),
    );
    expect(app.title, AppIdentity.appName);
    expect(AppIdentity.appName, 'Salpakan!');

    // 3. The player sees what to fix, not a red screen.
    expect(find.byKey(SalpakanApp.configErrorKey), findsOneWidget);
    expect(find.textContaining('not connected to Supabase'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
