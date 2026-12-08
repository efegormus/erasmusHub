import 'package:erasmus_hub/core/data/profile_data.dart';
import 'package:erasmus_hub/core/router/app_routes.dart';
import 'package:erasmus_hub/features/profile/profile_store.dart';
import 'package:erasmus_hub/services/repositories/auth_repository.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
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
  );
}

Future<void> openEdit(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Edit profile'));
  await tester.tap(find.text('Edit profile'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => profileStore.update(kCurrentUser));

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
}
