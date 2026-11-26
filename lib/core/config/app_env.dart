/// CONFIG: App environment
/// Compile-time Supabase credentials supplied through --dart-define.
/// Read by main.dart when Supabase is initialised (Milestone 5).
library;

/// Holds the values injected with `--dart-define-from-file=dart_defines.json`.
class AppEnv {
  const AppEnv._();

  /// Supabase project URL (never hardcoded in source control).
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  /// Supabase anonymous key used by the Flutter client.
  static const String supabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');

  /// True when both credentials were supplied at build time.
  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// Names of the defines that are still missing, used by the startup guard.
  static List<String> get missingKeys {
    // 1. Collect every absent define so the error message can list them all.
    final List<String> missing = <String>[];
    if (supabaseUrl.isEmpty) {
      missing.add('SUPABASE_URL');
    }
    if (supabaseAnonKey.isEmpty) {
      missing.add('SUPABASE_ANON_KEY');
    }

    // 2. An empty list means the build is ready to talk to Supabase.
    return missing;
  }
}
