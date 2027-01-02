import 'fixtures/profile_data.dart';

import 'package:erasmus_hub/core/router/app_routes.dart';
import 'package:erasmus_hub/services/repositories/auth_repository.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_backend.dart';
import 'support/pump_app.dart';

import 'package:go_router/go_router.dart';

const _session = AuthSession(
  uid: 'u1',
  email: 'utku.batmaz@sabanciuniv.edu',
  emailVerified: true,
);

Future<GoRouter> openProfile(
  WidgetTester tester, {
  Size size = const Size(360, 640),
  double textScale = 1,
  FakeProfileRepository? repository,
  FakeAuthRepository? auth,
  FakeLinkLauncher? launcher,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final authRepository = auth ?? FakeAuthRepository(initialSession: _session);
  addTearDown(authRepository.dispose);
  final profiles = repository ?? FakeProfileRepository();
  addTearDown(profiles.dispose);
  return pumpApp(
    tester,
    path: AppRoutes.profile,
    authRepository: authRepository,
    profileRepository: profiles,
    linkLauncher: launcher,
  );
}

Future<void> openEdit(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Edit profile'));
  await tester.tap(find.text('Edit profile'));
  await tester.pumpAndSettle();
}

void main() {
  for (final size in const [Size(320, 568), Size(360, 640), Size(430, 932)]) {
    testWidgets('Profile and Edit profile do not overflow at $size', (
      tester,
    ) async {
      await openProfile(tester, size: size, textScale: 1.3);
      expect(tester.takeException(), isNull);
      await openEdit(tester);
      expect(find.text('Save changes'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Removing an experience card works and can be undone', (
    tester,
  ) async {
    final repository = FakeProfileRepository();
    await openProfile(tester, repository: repository);
    await openEdit(tester);
    expect(find.text('TU Delft · Fall 2026'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove experience').first);
    await tester.pumpAndSettle();
    expect(find.text('TU Delft · Fall 2026'), findsNothing);
    expect(repository.current!.experiences, hasLength(1));
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('TU Delft · Fall 2026'), findsOneWidget);
    expect(repository.current!.experiences, hasLength(2));
  });

  testWidgets('Profile lists the experiences loaded from the provider', (
    tester,
  ) async {
    await openProfile(tester);
    expect(find.text('Uppsala University · Spring 2025'), findsOneWidget);
  });

  testWidgets('A failed experience removal keeps it and shows a message', (
    tester,
  ) async {
    final repository = FakeProfileRepository(
      saveError: FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
      ),
    );
    await openProfile(tester, repository: repository);
    await openEdit(tester);
    await tester.tap(find.byTooltip('Remove experience').first);
    await tester.pumpAndSettle();
    expect(find.text('TU Delft · Fall 2026'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('Edit form validates inline and confirms before returning', (
    tester,
  ) async {
    final router = await openProfile(tester);
    await openEdit(tester);
    await tester.enterText(find.byType(TextFormField).first, '');
    await tester.pump();
    expect(find.text('This field is required.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Ada Lovelace');
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.text('Profile updated'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.profile);
    expect(find.text('Ada Lovelace'), findsOneWidget);
  });

  testWidgets('Delete account asks for the password before deleting', (
    tester,
  ) async {
    final auth = FakeAuthRepository(initialSession: _session);
    final repository = FakeProfileRepository();
    final router = await openProfile(
      tester,
      repository: repository,
      auth: auth,
    );
    await openEdit(tester);
    await tester.ensureVisible(find.text('Delete account'));
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    expect(find.text('Delete your account?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.editProfile);
    expect(auth.calls, isEmpty);
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    final field = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(field, 'secret-123');
    await tester.pump();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(auth.calls, ['reauthenticate', 'deleteAccount']);
    expect(auth.lastPassword, 'secret-123');
    expect(repository.current, isNull);
    expect(router.state.uri.path, AppRoutes.login);
  });

  testWidgets('A wrong password keeps the account and shows a message', (
    tester,
  ) async {
    final auth = FakeAuthRepository(
      initialSession: _session,
      actionError: FirebaseException(
        plugin: 'firebase_auth',
        code: 'invalid-credential',
      ),
    );
    final repository = FakeProfileRepository();
    final router = await openProfile(
      tester,
      repository: repository,
      auth: auth,
    );
    await openEdit(tester);
    await tester.ensureVisible(find.text('Delete account'));
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'wrong-password',
    );
    await tester.pump();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Email or password is incorrect.'), findsOneWidget);
    expect(auth.calls, ['reauthenticate']);
    expect(repository.current, isNotNull);
    expect(router.state.uri.path, AppRoutes.editProfile);
  });

  testWidgets('Profile shows the details loaded from the provider', (
    tester,
  ) async {
    await openProfile(tester);
    expect(find.text('Onur Utku Batmaz'), findsOneWidget);
    expect(find.text('Sabancı University'), findsOneWidget);
    expect(find.text('Computer Science · Economics'), findsOneWidget);
  });

  testWidgets('Saving writes the edited profile through the repository', (
    tester,
  ) async {
    final repository = FakeProfileRepository();
    await openProfile(tester, repository: repository);
    await openEdit(tester);
    await tester.enterText(find.byType(TextFormField).first, 'Ada Lovelace');
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(repository.saved, hasLength(1));
    expect(repository.saved.single.name, 'Ada Lovelace');
    expect(repository.saved.single.homeUniversity, 'Sabancı University');
  });

  testWidgets('A failed save shows a message and stays on Edit profile', (
    tester,
  ) async {
    final repository = FakeProfileRepository(
      saveError: FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
      ),
    );
    final router = await openProfile(tester, repository: repository);
    await openEdit(tester);
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.text('Profile updated'), findsNothing);
    expect(router.state.uri.path, AppRoutes.editProfile);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('Edit profile limits the full name to 100 characters', (
    tester,
  ) async {
    final repository = FakeProfileRepository();
    await openProfile(tester, repository: repository);
    await openEdit(tester);
    final name = find.byType(TextFormField).first;
    await tester.enterText(name, 'A' * 101);
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.text('Use at most 100 characters.'), findsOneWidget);
    expect(repository.saved, isEmpty);

    await tester.enterText(name, 'A' * 100);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(repository.saved.single.name, 'A' * 100);
  });

  testWidgets('A missing profile shows the empty state and keeps Log out', (
    tester,
  ) async {
    await openProfile(
      tester,
      repository: FakeProfileRepository(hasProfile: false),
    );
    expect(find.text('Profile not found'), findsOneWidget);
    expect(find.text('Log out'), findsOneWidget);
    expect(find.text('Edit profile'), findsNothing);
  });

  testWidgets('A profile load error shows a retry and keeps Log out', (
    tester,
  ) async {
    await openProfile(
      tester,
      repository: FakeProfileRepository(watchError: StateError('boom')),
    );
    expect(find.text('Could not load your profile'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Log out'), findsOneWidget);
  });

  testWidgets('A valid LinkedIn address is a link that opens in the browser', (
    tester,
  ) async {
    final launcher = FakeLinkLauncher();
    await openProfile(
      tester,
      launcher: launcher,
      repository: FakeProfileRepository(
        profile: kCurrentUser.copyWith(linkedin: 'linkedin.com/in/onur'),
      ),
    );
    await tester.ensureVisible(find.text('linkedin.com/in/onur'));
    await tester.tap(find.text('linkedin.com/in/onur'));
    await tester.pumpAndSettle();
    expect(launcher.opened, [Uri.parse('https://www.linkedin.com/in/onur')]);
  });

  testWidgets('A LinkedIn text that is not a web address stays plain text', (
    tester,
  ) async {
    final launcher = FakeLinkLauncher();
    await openProfile(
      tester,
      launcher: launcher,
      repository: FakeProfileRepository(
        profile: kCurrentUser.copyWith(linkedin: 'my linkedin'),
      ),
    );
    expect(find.text('LinkedIn: my linkedin'), findsOneWidget);
    await tester.ensureVisible(find.text('LinkedIn: my linkedin'));
    await tester.tap(find.text('LinkedIn: my linkedin'));
    await tester.pumpAndSettle();
    expect(launcher.opened, isEmpty);
  });

  testWidgets('An empty LinkedIn field says Not added', (tester) async {
    await openProfile(
      tester,
      repository: FakeProfileRepository(
        profile: kCurrentUser.copyWith(linkedin: ''),
      ),
    );
    expect(find.text('LinkedIn: Not added'), findsOneWidget);
  });

  testWidgets('A link that cannot be opened shows a message', (tester) async {
    await openProfile(
      tester,
      launcher: FakeLinkLauncher(result: false),
      repository: FakeProfileRepository(
        profile: kCurrentUser.copyWith(linkedin: 'linkedin.com/in/onur'),
      ),
    );
    await tester.ensureVisible(find.text('linkedin.com/in/onur'));
    await tester.tap(find.text('linkedin.com/in/onur'));
    await tester.pumpAndSettle();
    expect(find.text('Could not open this link.'), findsOneWidget);
  });

  testWidgets('An Instagram handle opens that Instagram profile', (
    tester,
  ) async {
    final launcher = FakeLinkLauncher();
    await openProfile(
      tester,
      launcher: launcher,
      repository: FakeProfileRepository(
        profile: kCurrentUser.copyWith(instagram: 'onurutku_batmaz'),
      ),
    );
    await tester.ensureVisible(find.text('@onurutku_batmaz'));
    await tester.tap(find.text('@onurutku_batmaz'));
    await tester.pumpAndSettle();
    expect(launcher.opened, [
      Uri.parse('https://www.instagram.com/onurutku_batmaz'),
    ]);
  });

  testWidgets('An empty Instagram field says Not added', (tester) async {
    await openProfile(
      tester,
      repository: FakeProfileRepository(
        profile: kCurrentUser.copyWith(instagram: ''),
      ),
    );
    expect(find.text('Instagram: Not added'), findsOneWidget);
  });

  testWidgets('Profile shows an Instagram username with the @ in front', (
    tester,
  ) async {
    await openProfile(
      tester,
      repository: FakeProfileRepository(
        profile: kCurrentUser.copyWith(instagram: 'onurutku_batmaz'),
      ),
    );
    expect(find.text('@onurutku_batmaz'), findsOneWidget);
  });

  testWidgets('Edit profile keeps only the username, the @ is automatic', (
    tester,
  ) async {
    final repository = FakeProfileRepository();
    await openProfile(tester, repository: repository);
    await openEdit(tester);
    await tester.enterText(
      find.byType(TextFormField).at(3),
      '@onurutku_batmaz',
    );
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(repository.saved.single.instagram, 'onurutku_batmaz');
  });

  testWidgets('Edit profile rejects an Instagram username with spaces', (
    tester,
  ) async {
    final repository = FakeProfileRepository();
    await openProfile(tester, repository: repository);
    await openEdit(tester);
    await tester.enterText(find.byType(TextFormField).at(3), 'two words');
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(
      find.text('Use only letters, numbers, dots and underscores.'),
      findsOneWidget,
    );
    expect(repository.saved, isEmpty);
  });

  testWidgets('Edit profile keeps only the LinkedIn username', (tester) async {
    final repository = FakeProfileRepository();
    await openProfile(tester, repository: repository);
    await openEdit(tester);
    await tester.enterText(
      find.byType(TextFormField).at(4),
      'https://www.linkedin.com/in/onur-utku-batmaz/',
    );
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(repository.saved.single.linkedin, 'onur-utku-batmaz');
  });

  testWidgets('Edit profile rejects a LinkedIn username with spaces', (
    tester,
  ) async {
    final repository = FakeProfileRepository();
    await openProfile(tester, repository: repository);
    await openEdit(tester);
    await tester.enterText(find.byType(TextFormField).at(4), 'two words');
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(
      find.text('Use 3 or more letters, numbers or hyphens.'),
      findsOneWidget,
    );
    expect(repository.saved, isEmpty);
  });

  testWidgets('Tapping the phone number copies it', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await openProfile(
      tester,
      repository: FakeProfileRepository(
        profile: kCurrentUser.copyWith(phone: '+90 555 111 22 33'),
      ),
    );
    await tester.ensureVisible(find.text('+90 555 111 22 33'));
    await tester.tap(find.text('+90 555 111 22 33'));
    await tester.pumpAndSettle();
    expect(copied, '+90 555 111 22 33');
    expect(find.text('Phone number copied'), findsOneWidget);
  });

  testWidgets('An empty phone number says Not added', (tester) async {
    await openProfile(
      tester,
      repository: FakeProfileRepository(
        profile: kCurrentUser.copyWith(phone: ''),
      ),
    );
    expect(find.text('Phone: Not added'), findsOneWidget);
  });

  testWidgets('Edit profile asks for the phone number with a country code', (
    tester,
  ) async {
    final repository = FakeProfileRepository();
    await openProfile(tester, repository: repository);
    await openEdit(tester);
    await tester.enterText(find.byType(TextFormField).at(5), '0555 111 22 33');
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(
      find.text('Include the country code, e.g. +90 555 111 22 33.'),
      findsOneWidget,
    );
    expect(repository.saved, isEmpty);

    await tester.enterText(
      find.byType(TextFormField).at(5),
      '+90 555 111 22 33',
    );
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(repository.saved.single.phone, '+90 555 111 22 33');
  });
}
