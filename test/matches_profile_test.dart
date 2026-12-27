import 'package:erasmus_hub/models/user_profile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_backend.dart';
import 'support/pump_app.dart';

const _rumeysa = UserProfile(
  id: 's1',
  name: 'Rümeysa Şahin',
  email: 'rumeysa.sahin@sabanciuniv.edu',
  homeUniversity: 'Sabancı University',
  major: 'Computer Science',
  minor: 'Economics',
  status: ExchangeStatus.returned,
  instagram: 'rumeysa.exchange',
  linkedin: 'rumeysa',
  phone: '+90 555 000 00 01',
);

void main() {
  Future<void> pick(WidgetTester tester, int dropdown, String option) async {
    await tester.tap(find.byType(DropdownButtonFormField<String>).at(dropdown));
    await tester.pumpAndSettle();
    await tester.tap(find.text(option).last);
    await tester.pumpAndSettle();
  }

  void phoneSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  group('All Departments', () {
    testWidgets('shows every student of the university', (tester) async {
      phoneSize(tester);
      await pumpApp(tester, path: '/matches');

      // Default: the user's own department only.
      expect(find.text('Rümeysa Ş.'), findsOneWidget);
      expect(find.text('Elif K.'), findsNothing);

      await pick(tester, 1, 'All Departments');

      expect(find.text('All Departments'), findsOneWidget);
      expect(find.text('TU Delft'), findsOneWidget);
      expect(find.text('Rümeysa Ş.'), findsOneWidget);
      expect(find.text('İbrahim Halil A.'), findsOneWidget);
      // Same university, other department: now listed.
      expect(find.text('Elif K.'), findsOneWidget);
    });

    testWidgets('shows going students as well as returned ones', (
      tester,
    ) async {
      phoneSize(tester);
      await pumpApp(tester, path: '/matches');

      await pick(tester, 0, 'Uppsala University');
      await pick(tester, 1, 'All Departments');

      expect(find.text('Mert Y.'), findsOneWidget);
      expect(find.text('Can D.'), findsOneWidget);
      expect(find.text('Going'), findsOneWidget);
    });

    testWidgets('shows the empty state without a department', (tester) async {
      phoneSize(tester);
      await pumpApp(tester, path: '/matches');

      await pick(tester, 0, 'Lund University');
      await pick(tester, 1, 'All Departments');

      expect(
        find.text('No students from this university yet.'),
        findsOneWidget,
      );
    });
  });

  group('Student profile', () {
    testWidgets('opens from a Matches card and shows contact links', (
      tester,
    ) async {
      phoneSize(tester);
      final repository = FakeProfileRepository()..others['s1'] = _rumeysa;
      final launcher = FakeLinkLauncher();
      await pumpApp(
        tester,
        path: '/matches',
        profileRepository: repository,
        linkLauncher: launcher,
      );

      await tester.tap(find.text('Rümeysa Ş.'));
      await tester.pumpAndSettle();

      expect(repository.getProfileCalls, ['s1']);
      expect(find.text('Rümeysa Şahin'), findsOneWidget);
      expect(find.text('Sabancı University'), findsOneWidget);
      expect(find.text('Computer Science · Economics'), findsOneWidget);
      expect(find.text('TU Delft · Fall 2024'), findsOneWidget);
      expect(find.text('@rumeysa.exchange'), findsOneWidget);
      expect(find.text('+90 555 000 00 01'), findsOneWidget);
      // The e-mail address is never shown on another student's profile.
      expect(find.text('rumeysa.sahin@sabanciuniv.edu'), findsNothing);

      await tester.tap(find.text('@rumeysa.exchange'));
      await tester.pumpAndSettle();
      expect(launcher.opened, [
        Uri.parse('https://www.instagram.com/rumeysa.exchange'),
      ]);
    });

    testWidgets('shows "Not added" for missing contact links', (tester) async {
      phoneSize(tester);
      final repository = FakeProfileRepository()
        ..others['s1'] = const UserProfile(
          id: 's1',
          name: 'Rümeysa Şahin',
          email: 'rumeysa.sahin@sabanciuniv.edu',
          homeUniversity: 'Sabancı University',
          major: 'Computer Science',
          status: ExchangeStatus.returned,
        );
      await pumpApp(tester, path: '/matches', profileRepository: repository);

      await tester.tap(find.text('Rümeysa Ş.'));
      await tester.pumpAndSettle();

      expect(find.text('Instagram: Not added'), findsOneWidget);
      expect(find.text('LinkedIn: Not added'), findsOneWidget);
      expect(find.text('Phone: Not added'), findsOneWidget);
    });

    testWidgets('shows a name typed in lower case with capital letters', (
      tester,
    ) async {
      phoneSize(tester);
      final repository = FakeProfileRepository()
        ..others['s1'] = const UserProfile(
          id: 's1',
          name: 'rümeysa şahin',
          email: 'rumeysa.sahin@sabanciuniv.edu',
          homeUniversity: 'Sabancı University',
          major: 'Computer Science',
          status: ExchangeStatus.returned,
        );
      await pumpApp(tester, path: '/matches', profileRepository: repository);

      await tester.tap(find.text('Rümeysa Ş.'));
      await tester.pumpAndSettle();

      expect(find.text('Rümeysa Şahin'), findsOneWidget);
    });

    testWidgets('shows a message when the student has no profile', (
      tester,
    ) async {
      phoneSize(tester);
      await pumpApp(tester, path: '/matches');

      await tester.tap(find.text('Rümeysa Ş.'));
      await tester.pumpAndSettle();

      expect(find.text('Profile not found'), findsOneWidget);
      expect(find.text('This student has no profile yet.'), findsOneWidget);
    });

    testWidgets('shows an error and loads again after Try again', (
      tester,
    ) async {
      phoneSize(tester);
      final repository = FakeProfileRepository()
        ..getProfileErrors['s1'] = StateError('offline');
      await pumpApp(tester, path: '/matches', profileRepository: repository);

      await tester.tap(find.text('Rümeysa Ş.'));
      await tester.pumpAndSettle();
      expect(find.text('Could not load this profile'), findsOneWidget);

      repository.getProfileErrors.remove('s1');
      repository.others['s1'] = _rumeysa;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      expect(find.text('Rümeysa Şahin'), findsOneWidget);
    });

    testWidgets('opens by link without the Matches entry', (tester) async {
      phoneSize(tester);
      final repository = FakeProfileRepository()..others['s1'] = _rumeysa;
      await pumpApp(
        tester,
        path: '/students/s1',
        profileRepository: repository,
      );

      expect(find.text('Rümeysa Şahin'), findsOneWidget);
      // No Matches entry, so no exchange row.
      expect(find.text('TU Delft · Fall 2024'), findsNothing);
    });
  });
}
