import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:erasmus_hub/models/exchange_experience.dart';
import 'package:erasmus_hub/services/firestore_profile_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/profile_data.dart';
import 'support/fake_backend.dart';
import 'support/pump_app.dart';

const noConnection = 'No connection. Try again when you are online.';

/// Firestore without a network: every write stays pending.
class _OfflineFirestore extends FakeFirestore {
  final written = <String>[];

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _Collection(this, path);
}

// ignore: subtype_of_sealed_class
class _Collection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  _Collection(this.db, this.path);
  final _OfflineFirestore db;
  @override
  final String path;

  @override
  DocumentReference<Map<String, dynamic>> doc([String? id]) =>
      _Document(db, '$path/$id');
}

// ignore: subtype_of_sealed_class
class _Document extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  _Document(this.db, this.path);
  final _OfflineFirestore db;
  @override
  final String path;

  @override
  CollectionReference<Map<String, dynamic>> collection(String name) =>
      _Collection(db, '$path/$name');

  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) =>
      _pending();

  @override
  Future<void> delete() => _pending();

  Future<void> _pending() {
    db.written.add(path);
    return Completer<void>().future;
  }
}

void main() {
  final networkError = FirebaseAuthException(code: 'network-request-failed');

  testWidgets('Saving a profile or exchange offline finishes on the device', (
    tester,
  ) async {
    final db = _OfflineFirestore();
    final repository = FirestoreProfileRepository(db);
    const experience = ExchangeExperience(
      id: 'e1',
      hostUniversity: 'TU Delft',
      city: 'Delft',
      country: 'Netherlands',
      program: ExchangeProgram.erasmus,
      term: 'Fall 2026',
      department: 'Computer Science',
    );
    var finished = 0;
    for (final write in [
      repository.saveProfile(kCurrentUser),
      repository.saveExperience('u1', experience),
      repository.deleteExperience('u1', 'e1'),
    ]) {
      unawaited(write.then((_) => finished++));
    }
    await tester.pump(const Duration(seconds: 3));
    expect(finished, 0);
    await tester.pump(const Duration(seconds: 2));
    expect(finished, 3);
    expect(db.written, [
      'users/${kCurrentUser.id}',
      'users/u1/experiences/e1',
      'users/u1/experiences/e1',
    ]);
  });

  testWidgets('Login without a connection explains it and can be repeated', (
    tester,
  ) async {
    final auth = FakeAuthRepository(actionError: networkError);
    addTearDown(auth.dispose);
    await pumpApp(tester, authRepository: auth);
    await tester.enterText(find.byType(TextFormField).at(0), 'student@mit.edu');
    await tester.enterText(find.byType(TextFormField).at(1), 'password1');
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(find.text(noConnection), findsOneWidget);
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(auth.calls.where((call) => call == 'signIn'), hasLength(2));
  });

  testWidgets('Edit profile keeps the form open without a connection', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(
      tester,
      path: '/profile/edit',
      profileRepository: FakeProfileRepository(saveError: networkError),
    );
    final name = find.byType(TextFormField).first;
    await tester.enterText(name, 'New Name');
    final save = find.widgetWithText(FilledButton, 'Save changes');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text(noConnection), findsOneWidget);
    expect(find.text('New Name'), findsOneWidget);
    expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
  });
}
