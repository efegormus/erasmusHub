import 'package:erasmus_hub/models/university.dart';
import 'package:erasmus_hub/services/repositories/auth_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/fake_backend.dart';
import 'support/fake_university_repository.dart';
import 'support/pump_app.dart';

const _universities = [
  University(
    id: 'graz',
    name: 'University of Graz',
    city: 'Graz',
    country: 'Austria',
  ),
  University(
    id: 'ghent',
    name: 'Ghent University',
    city: 'Ghent',
    country: 'Belgium',
  ),
];

Future<GoRouter> openAddExchange(
  WidgetTester tester, {
  required FakeUniversityRepository universities,
  required FakeProfileRepository profiles,
}) {
  final auth = FakeAuthRepository(
    initialSession: const AuthSession(
      uid: 'u1',
      email: 'utku.batmaz@sabanciuniv.edu',
      emailVerified: true,
    ),
  );
  addTearDown(auth.dispose);
  addTearDown(profiles.dispose);
  return pumpApp(
    tester,
    path: '/profile/exchanges/new',
    authRepository: auth,
    profileRepository: profiles,
    universityRepository: universities,
  );
}

Future<void> tapText(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label).last);
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

Future<void> choose(WidgetTester tester, int index, String value) async {
  final field = find.byType(DropdownButtonFormField<String>).at(index);
  await tester.ensureVisible(field);
  await tester.tap(field);
  await tester.pumpAndSettle();
  await tester.tap(find.text(value).last);
  await tester.pumpAndSettle();
}

Future<void> chooseUniversity(WidgetTester tester, String name) async {
  await tester.tap(find.text('Select university'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Add exchange offers the universities stored in Firestore', (
    tester,
  ) async {
    final profiles = FakeProfileRepository();
    final repository = FakeUniversityRepository(_universities);
    final router = await openAddExchange(
      tester,
      universities: repository,
      profiles: profiles,
    );
    final count = profiles.current!.experiences.length;
    await chooseUniversity(tester, 'University of Graz');
    await choose(tester, 0, 'Fall 2026');
    await tapText(tester, 'Going');
    await tapText(tester, 'Save exchange');
    await tapText(tester, 'OK');
    expect(router.state.uri.path, '/profile/edit');
    final added = profiles.current!.experiences.last;
    expect(profiles.current!.experiences.length, count + 1);
    expect(added.hostUniversity, 'University of Graz');
    expect(added.city, 'Graz');
    expect(added.country, 'Austria');
  });

  testWidgets('Add exchange shows a loading state while the list loads', (
    tester,
  ) async {
    final repository = FakeUniversityRepository(_universities)..hold = true;
    await pumpApp(
      tester,
      path: '/profile/exchanges/new',
      universityRepository: repository,
      settle: false,
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Loading universities…'), findsOneWidget);
    expect(find.text('Save exchange'), findsNothing);
  });

  testWidgets('Add exchange shows an error and loads again on retry', (
    tester,
  ) async {
    final repository = FakeUniversityRepository(_universities)
      ..watchError = Exception('offline');
    await pumpApp(
      tester,
      path: '/profile/exchanges/new',
      universityRepository: repository,
    );
    expect(find.text('Could not load universities'), findsOneWidget);
    repository.watchError = null;
    await tapText(tester, 'Try again');
    expect(find.text('Could not load universities'), findsNothing);
    expect(find.text('Save exchange'), findsOneWidget);
  });

  testWidgets('A university added from the form is selected afterwards', (
    tester,
  ) async {
    final repository = FakeUniversityRepository(_universities);
    await pumpApp(
      tester,
      path: '/profile/exchanges/new',
      universityRepository: repository,
    );
    await tapText(tester, 'Not in the list? Add a university');
    expect(find.text('Add university'), findsWidgets);

    await tester.enterText(
      find.byType(TextFormField).first,
      'Charles University',
    );
    await tester.tap(find.text('Select country'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'czech');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Czechia').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).last, 'Prague');
    await tester.tap(find.widgetWithText(FilledButton, 'Add university'));
    await tester.pumpAndSettle();

    expect(repository.universities.last.name, 'Charles University');
    expect(find.text('Save exchange'), findsOneWidget);
    expect(find.text('Charles University'), findsOneWidget);
  });

  testWidgets('The university list can be searched by name or city', (
    tester,
  ) async {
    final repository = FakeUniversityRepository(_universities);
    await pumpApp(
      tester,
      path: '/profile/exchanges/new',
      universityRepository: repository,
    );
    await tester.tap(find.text('Select university'));
    await tester.pumpAndSettle();
    expect(find.text('University of Graz'), findsOneWidget);
    expect(find.text('Ghent University'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'ghent');
    await tester.pumpAndSettle();
    expect(find.text('Ghent University'), findsOneWidget);
    expect(find.text('University of Graz'), findsNothing);

    // The city and the country are searched too.
    await tester.enterText(find.byType(TextField).last, 'austria');
    await tester.pumpAndSettle();
    expect(find.text('University of Graz'), findsOneWidget);
    expect(find.text('Ghent University'), findsNothing);

    await tester.enterText(find.byType(TextField).last, 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No university found.'), findsOneWidget);
  });
}
