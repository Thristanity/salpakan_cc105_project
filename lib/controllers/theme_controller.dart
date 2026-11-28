/// CONTROLLER: ThemeController
/// Plain ChangeNotifier that stores the Light / Dark / System choice.
/// Used by app.dart (MaterialApp.themeMode) and HomePage (1-tap toggle).
library;

import 'package:flutter/foundation.dart' show ChangeNotifier, debugPrint;
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

/// Holds the theme mode and mirrors it into `shared_preferences`.
class ThemeController extends ChangeNotifier {
  /// Creates the controller, optionally around an already loaded storage.
  ThemeController({SharedPreferences? preferences}) {
    _preferences = preferences;
  }

  /// Key the chosen mode is stored under.
  static const String storageKey = 'theme_mode';

  SharedPreferences? _preferences;
  ThemeMode _mode = ThemeMode.system;
  bool _isReady = false;
  bool _hasUserChoice = false;
  bool _isDisposed = false;
  int _restoreToken = 0;

  /// Mode MaterialApp must use right now; `system` until a choice is stored.
  ThemeMode get mode => _mode;

  /// True once [restore] has answered, so the splash gate can move on.
  bool get isReady => _isReady;

  /// True when the player explicitly picked the dark theme.
  bool get isDark => _mode == ThemeMode.dark;

  /// Reads the stored mode and applies it, unless the player already tapped.
  Future<void> restore() async {
    // 1. Number this restore so a slow answer can be recognised as stale.
    final int token = ++_restoreToken;

    // 2. Storage may be slow or missing; that must never block the boot.
    SharedPreferences? preferences;
    try {
      preferences = await _loadPreferences();
    } catch (error) {
      debugPrint('[theme] could not read the stored mode: $error');
    }

    // 3. A newer restore or a tap already decided, so keep the current mode.
    if (token != _restoreToken || _hasUserChoice) {
      _isReady = true;
      _notify();
      return;
    }

    // 4. Apply the stored value, falling back to the system default.
    final String? stored = preferences?.getString(storageKey);
    _mode = modeFromName(stored) ?? ThemeMode.system;
    _isReady = true;
    _notify();
  }

  /// Applies a new mode and persists it, best effort.
  Future<void> setThemeMode(ThemeMode mode) async {
    // 1. A tap is authoritative: the pending restore must not overwrite it.
    _hasUserChoice = true;
    final bool hasChanged = _mode != mode;
    _mode = mode;
    if (hasChanged) {
      _notify();
    }

    // 2. Persisting is best effort, because a storage failure is not fatal.
    try {
      final SharedPreferences preferences = await _loadPreferences();
      await preferences.setString(storageKey, mode.name);
    } catch (error) {
      debugPrint('[theme] could not save the mode: $error');
    }
  }

  /// Parses a stored mode name, returning null for anything unknown.
  static ThemeMode? modeFromName(String? value) {
    // 1. Compare against the three legal names.
    for (final ThemeMode mode in ThemeMode.values) {
      if (mode.name == value) {
        return mode;
      }
    }

    // 2. Anything else means "no usable choice was stored".
    return null;
  }

  /// Loads shared_preferences once and reuses it for every later write.
  Future<SharedPreferences> _loadPreferences() async {
    final SharedPreferences? injected = _preferences;
    if (injected != null) {
      return injected;
    }
    final SharedPreferences loaded = await SharedPreferences.getInstance();
    _preferences = loaded;
    return loaded;
  }

  /// Notifies listeners unless the controller is already gone.
  void _notify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
