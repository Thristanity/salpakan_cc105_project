/// MODEL: FormationValidationResult
/// The outcome of checking a 21-piece formation before it is submitted.
/// Used by FormationValidator and the formation editor error banner.
library;

/// Immutable result: a boolean plus the human readable problems found.
class FormationValidationResult {
  FormationValidationResult({required List<String> issues})
      : issues = List<String>.unmodifiable(issues);

  /// Problems found, in the order the validator discovered them.
  final List<String> issues;

  /// True when no rule was broken.
  bool get isValid => issues.isEmpty;

  /// The first problem, or null when the formation is legal.
  String? get firstIssue => issues.isEmpty ? null : issues.first;

  /// One line summary for the editor inline hint.
  String get summary => isValid ? 'Formation ready.' : issues.first;
}
