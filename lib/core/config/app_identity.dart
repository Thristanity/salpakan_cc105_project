/// CONFIG: App identity
/// Single source of truth for the Salpakan! name and store identifiers.
/// Used by main.dart, the tests and the Android/Web launch settings.
library;

/// Names that must stay identical across Dart, Android and the Web shell.
class AppIdentity {
  const AppIdentity._();

  /// Display name of the app: `Salpakan!`.
  static const String appName = 'Salpakan!';

  /// Dart package name declared in pubspec.yaml.
  static const String dartPackageName = 'salpakan_cc105_project';

  /// Android applicationId / namespace used by Gradle and the manifest.
  static const String androidApplicationId = 'com.thristanity.Salpakan';

  /// Tagline shown under the logo on the splash and auth screens.
  static const String tagline = 'Async Game of the Generals';
}
