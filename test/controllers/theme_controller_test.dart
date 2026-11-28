/// TEST: ThemeController
/// Verifies the default mode, the persisted restore and the race safety.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salpakan_cc105_project/controllers/theme_controller.dart';

/// Returns the mock storage after seeding it with the given mode name.
Future<SharedPreferences> _prefsWith(String? modeName) async {
  SharedPreferences.setMockInitialValues(
    modeName == null
        ? <String, Object>{}
        : <String, Object>{ThemeController.storageKey: modeName},
  );
  return SharedPreferences.getInstance();
}

void main() {
  // 1. shared_preferences needs the test binding before it can be mocked.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ThemeController', () {
    test('defaults to the system theme before anything is restored', () {
      final ThemeController controller = ThemeController();

      expect(controller.mode, ThemeMode.system);
      expect(controller.isDark, isFalse);
      expect(controller.isReady, isFalse);
      controller.dispose();
    });

    test('restore applies the persisted dark mode', () async {
      final SharedPreferences preferences = await _prefsWith('dark');
      final ThemeController controller = ThemeController(
        preferences: preferences,
      );

      await controller.restore();

      expect(controller.mode, ThemeMode.dark);
      expect(controller.isDark, isTrue);
      expect(controller.isReady, isTrue);
      controller.dispose();
    });

    test('restore falls back to system for an unknown value', () async {
      final SharedPreferences preferences = await _prefsWith('sepia');
      final ThemeController controller = ThemeController(
        preferences: preferences,
      );

      await controller.restore();

      expect(controller.mode, ThemeMode.system);
      expect(controller.isReady, isTrue);
      controller.dispose();
    });

    test('setThemeMode persists the choice', () async {
      final SharedPreferences preferences = await _prefsWith(null);
      final ThemeController controller = ThemeController(
        preferences: preferences,
      );

      await controller.setThemeMode(ThemeMode.light);

      expect(controller.mode, ThemeMode.light);
      expect(preferences.getString(ThemeController.storageKey), 'light');
      controller.dispose();
    });

    test('a tap made during the restore always wins', () async {
      final SharedPreferences preferences = await _prefsWith('dark');
      final ThemeController controller = ThemeController(
        preferences: preferences,
      );

      // 1. Start the restore, then tap before it can answer.
      final Future<void> restoring = controller.restore();
      await controller.setThemeMode(ThemeMode.light);

      // 2. The stored dark value must not overwrite the player choice.
      await restoring;
      expect(controller.mode, ThemeMode.light);
      expect(controller.isReady, isTrue);
      controller.dispose();
    });

    test('modeFromName parses only the three legal names', () {
      expect(ThemeController.modeFromName('system'), ThemeMode.system);
      expect(ThemeController.modeFromName('light'), ThemeMode.light);
      expect(ThemeController.modeFromName('dark'), ThemeMode.dark);
      expect(ThemeController.modeFromName('darkest'), isNull);
      expect(ThemeController.modeFromName(null), isNull);
    });
  });
}
