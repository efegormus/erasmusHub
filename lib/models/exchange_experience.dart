/// Exchange program type shown in forms and cards.
enum ExchangeProgram {
  erasmus('Erasmus+'),
  exchange('Exchange');

  const ExchangeProgram(this.label);
  final String label;
}

/// Whether the student is going on, or has returned from, an exchange.
enum ExchangeStatus {
  planning('Going'),
  returned('Returned');

  const ExchangeStatus(this.label);
  final String label;
}

/// One exchange experience of a student. A user can have several.
class ExchangeExperience {
  const ExchangeExperience({
    required this.id,
    required this.hostUniversity,
    required this.city,
    required this.country,
    required this.program,
    required this.term,
    required this.department,
    this.status = ExchangeStatus.returned,
  });

  final String id;
  final String hostUniversity;
  final String city;
  final String country;
  final ExchangeProgram program;

  /// e.g. "Spring 2026"
  final String term;
  final String department;
  final ExchangeStatus status;

  ExchangeExperience copyWith({
    String? id,
    String? hostUniversity,
    String? city,
    String? country,
    ExchangeProgram? program,
    String? term,
    String? department,
    ExchangeStatus? status,
  }) {
    return ExchangeExperience(
      id: id ?? this.id,
      hostUniversity: hostUniversity ?? this.hostUniversity,
      city: city ?? this.city,
      country: country ?? this.country,
      program: program ?? this.program,
      term: term ?? this.term,
      department: department ?? this.department,
      status: status ?? this.status,
    );
  }

  factory ExchangeExperience.fromMap(Map<String, dynamic> map, String id) {
    return ExchangeExperience(
      id: id,
      hostUniversity: map['hostUniversity'] as String? ?? '',
      city: map['city'] as String? ?? '',
      country: map['country'] as String? ?? '',
      program:
          ExchangeProgram.values.asNameMap()[map['program']] ??
          ExchangeProgram.exchange,
      term: map['term'] as String? ?? '',
      department: map['department'] as String? ?? '',
      status:
          ExchangeStatus.values.asNameMap()[map['status']] ??
          ExchangeStatus.returned,
    );
  }

  Map<String, dynamic> toMap() => {
    'hostUniversity': hostUniversity,
    'city': city,
    'country': country,
    'program': program.name,
    'term': term,
    'department': department,
    'status': status.name,
  };
}
