import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:erasmus_hub/models/student.dart';
import 'package:erasmus_hub/models/user_profile.dart';

import 'support/fake_match_repository.dart';
import 'support/pump_app.dart';

void main() {
  Future<void> pick(WidgetTester tester, int dropdown, String option) async {
    await tester.tap(find.byType(DropdownButtonFormField<String>).at(dropdown));
    await tester.pumpAndSettle();
    await tester.tap(find.text(option).last);
    await tester.pumpAndSettle();
  }

  testWidgets('Matches shows students for university and department', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(tester, path: '/matches');

    expect(find.text('TU Delft'), findsOneWidget);
    expect(find.text('Computer Science'), findsOneWidget);
    expect(find.text('Rümeysa Ş.'), findsOneWidget);
    expect(find.text('İbrahim Halil A.'), findsOneWidget);
    // Same university, other department.
    expect(find.text('Elif K.'), findsNothing);
    expect(find.text('Returned'), findsNWidgets(2));
    // Contact links are only on the student profile.
    expect(find.text('Phone'), findsNothing);
    expect(find.text('Instagram'), findsNothing);

    await pick(tester, 0, 'Uppsala University');
    // Mert returned and Can is still going: both are listed.
    expect(find.text('Mert Y.'), findsOneWidget);
    expect(find.text('Returned'), findsOneWidget);
    expect(find.text('Can D.'), findsOneWidget);
    expect(find.text('Going'), findsOneWidget);

    await pick(tester, 0, 'Lund University');
    expect(
      find.text('No students from this university and department yet.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Browse other universities'));
    await tester.pumpAndSettle();
    expect(find.text('Find your destination'), findsOneWidget);
  });

  Student student(
    String id,
    String name, {
    String host = '',
    String home = '',
  }) => Student(
    id: id,
    name: name,
    homeUniversity: home,
    department: 'Computer Science',
    hostUniversity: host,
    term: 'Fall 2026',
    status: ExchangeStatus.planning,
  );

  testWidgets('Matches labels home students and leaves out the user', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakeMatchRepository([
      student('test-user', 'Me Myself', host: 'TU Delft'),
      student('a', 'Going Student', host: 'TU Delft', home: 'Koç University'),
      student('b', 'Local Student', home: 'TU Delft'),
    ]);
    await pumpApp(tester, path: '/matches', matchRepository: repository);

    expect(find.text('Going Student'), findsOneWidget);
    expect(find.text('Going'), findsOneWidget);
    expect(find.text('Local Student'), findsOneWidget);
    expect(find.text('Home university'), findsOneWidget);
    expect(find.text('Me Myself'), findsNothing);
    // The term is shown for the exchange only, not on the home card.
    expect(find.text('Fall 2026'), findsOneWidget);

    // A home university can be chosen too, and changes show up live.
    await pick(tester, 0, 'Koç University');
    expect(find.text('Going Student'), findsOneWidget);
    expect(find.text('Home university'), findsOneWidget);
    repository.emit([student('c', 'New Student', home: 'Koç University')]);
    await tester.pumpAndSettle();
    expect(find.text('New Student'), findsOneWidget);
    expect(find.text('Going Student'), findsNothing);
  });

  testWidgets('Matches shows an error when the students cannot be read', (
    tester,
  ) async {
    await pumpApp(
      tester,
      path: '/matches',
      matchRepository: FakeMatchRepository(const [], Exception('denied')),
    );
    expect(find.text('Could not load matches'), findsOneWidget);
  });
}
