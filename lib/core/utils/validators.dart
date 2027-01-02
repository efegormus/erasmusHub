abstract final class Validators {
  static String? required(String? value) {
    return value == null || value.trim().isEmpty
        ? 'This field is required.'
        : null;
  }

  /// The longest name the security rules accept as the author of a review.
  static const fullNameMaxLength = 100;

  /// Required full name, counted like the saved name: trimmed.
  static String? fullName(String? value) {
    final requiredError = required(value);
    if (requiredError != null) return requiredError;
    return value!.trim().length > fullNameMaxLength
        ? 'Use at most $fullNameMaxLength characters.'
        : null;
  }

  /// Department names (major, minor) are written with English letters only, so
  /// the same department is always spelled the same way in Matches.
  static final _englishText = RegExp(r"^[A-Za-z0-9 .,&'()/+-]+$");

  static const _englishOnly =
      'Use English letters only (no ç, ğ, ı, ö, ş, ü).';

  /// Required department name in English letters.
  static String? department(String? value) {
    final requiredError = required(value);
    if (requiredError != null) return requiredError;
    return _englishText.hasMatch(value!.trim()) ? null : _englishOnly;
  }

  /// Optional department name (minor): empty is fine, otherwise English only.
  static String? optionalDepartment(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return _englishText.hasMatch(value.trim()) ? null : _englishOnly;
  }

  /// Suitable for TextFormField.validator; spaces count toward password length.
  static String? Function(String?) minLength(int minimum) {
    if (minimum < 0) {
      throw ArgumentError.value(minimum, 'minimum', 'Must not be negative.');
    }
    return (value) => (value?.runes.length ?? 0) < minimum
        ? 'Enter at least $minimum characters.'
        : null;
  }

  /// Academic suffix heuristic, not proof of enrollment or email ownership.
  static String? universityEmail(String? value) {
    final requiredError = required(value);
    if (requiredError != null) return requiredError;
    final parts = value!.trim().toLowerCase().split('@');
    if (parts.length != 2 ||
        !RegExp(r"^[a-z0-9!#$%&'*+/=?^_`{|}~.-]+$").hasMatch(parts.first) ||
        parts.first.startsWith('.') ||
        parts.first.endsWith('.') ||
        parts.first.contains('..')) {
      return 'Enter a valid university email address.';
    }
    final labels = parts.last.split('.');
    final validLabel = RegExp(r'^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$');
    if (labels.length < 2 || !labels.every(validLabel.hasMatch)) {
      return 'Enter a valid university email address.';
    }
    final isAcademic =
        labels.last == 'edu' ||
        (labels.length >= 3 &&
            labels[labels.length - 2] == 'edu' &&
            labels.last == 'tr');
    return isAcademic
        ? null
        : 'Please use your university email (.edu or .edu.tr).';
  }
}
