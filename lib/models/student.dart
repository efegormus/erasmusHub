import 'user_profile.dart';

/// Another student shown on the Matches screen (wireframe page 13).
class Student {
  const Student({
    required this.id,
    required this.name,
    required this.homeUniversity,
    required this.department,
    required this.hostUniversity,
    required this.term,
    required this.status,
    this.avatarUrl,
    this.instagram = '',
    this.linkedin = '',
    this.phone = '',
  });

  final String id;

  /// Short display name, e.g. "Rümeysa Ş.".
  final String name;
  final String homeUniversity;
  final String department;

  /// Exchange destination of the student.
  final String hostUniversity;

  /// e.g. "Fall 2024"
  final String term;

  /// Reuses the profile status: going on exchange or returned.
  final ExchangeStatus status;

  /// Network image for the avatar; initials are shown when it fails.
  final String? avatarUrl;

  /// Optional contact links. Empty when not set.
  final String instagram;
  final String linkedin;
  final String phone;

  bool get hasContacts =>
      instagram.isNotEmpty || linkedin.isNotEmpty || phone.isNotEmpty;

  /// Reads a students/{id} document. Missing or wrongly typed fields fall
  /// back to empty values, and an unknown status falls back to planning.
  factory Student.fromMap(Map<String, dynamic> map, String id) {
    String text(String key) {
      final value = map[key];
      return value is String ? value.trim() : '';
    }

    final avatarUrl = text('avatarUrl');
    return Student(
      id: id,
      name: text('name'),
      homeUniversity: text('homeUniversity'),
      department: text('department'),
      hostUniversity: text('hostUniversity'),
      term: text('term'),
      status:
          ExchangeStatus.values.asNameMap()[map['status']] ??
          ExchangeStatus.planning,
      avatarUrl: avatarUrl.isEmpty ? null : avatarUrl,
      instagram: text('instagram'),
      linkedin: text('linkedin'),
      phone: text('phone'),
    );
  }

  Map<String, dynamic> toMap() => {
    'name': name,
    'homeUniversity': homeUniversity,
    'department': department,
    'hostUniversity': hostUniversity,
    'term': term,
    'status': status.name,
    if (avatarUrl != null) 'avatarUrl': avatarUrl,
    'instagram': instagram,
    'linkedin': linkedin,
    'phone': phone,
  };
}
