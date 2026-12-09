import 'package:erasmus_hub/models/exchange_experience.dart';
import 'package:erasmus_hub/models/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('UserProfile round trips through toMap and fromMap', () {
    const p = UserProfile(
      id: 'u1',
      name: 'Onur',
      email: 'onur@sabanciuniv.edu',
      homeUniversity: 'Sabanci University',
      major: 'CS',
      status: ExchangeStatus.returned,
      minor: 'Math',
    );
    final back = UserProfile.fromMap(p.toMap(), 'u1');
    expect(back.name, 'Onur');
    expect(back.minor, 'Math');
    expect(back.status, ExchangeStatus.returned);
  });

  test('UserProfile.fromMap tolerates missing fields', () {
    final p = UserProfile.fromMap({}, 'u2');
    expect(p.name, '');
    expect(p.status, ExchangeStatus.planning);
  });

  test('ExchangeExperience round trips and survives bad enum values', () {
    const e = ExchangeExperience(
      id: 'e1',
      hostUniversity: 'UPC',
      city: 'Barcelona',
      country: 'Spain',
      program: ExchangeProgram.erasmus,
      term: 'Spring 2026',
      department: 'CS',
    );
    final back = ExchangeExperience.fromMap(e.toMap(), 'e1');
    expect(back.program, ExchangeProgram.erasmus);
    final bad = ExchangeExperience.fromMap({'program': 'zzz'}, 'e2');
    expect(bad.program, ExchangeProgram.exchange);
  });
}
