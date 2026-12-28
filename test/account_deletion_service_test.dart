import 'package:erasmus_hub/services/account_deletion_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_backend.dart';
import 'support/fake_place_repository.dart';
import 'support/fake_post_repository.dart';

/// Writes its name to a shared log, so tests can check the order of steps.
class _LoggingPosts extends FakePostRepository {
  _LoggingPosts(this.log);
  final List<String> log;

  @override
  Future<void> deleteUserContent(String uid) async {
    log.add('posts');
    await super.deleteUserContent(uid);
  }
}

class _LoggingPlaces extends FakePlaceRepository {
  _LoggingPlaces(this.log);
  final List<String> log;

  @override
  Future<void> deleteUserContent(String uid) async {
    log.add('places');
    await super.deleteUserContent(uid);
  }
}

class _LoggingAuth extends FakeAuthRepository {
  _LoggingAuth(this.log);
  final List<String> log;

  @override
  Future<void> reauthenticate(String password) async {
    log.add('password');
    await super.reauthenticate(password);
  }

  @override
  Future<void> deleteAccount() async {
    log.add('auth');
    await super.deleteAccount();
  }
}

void main() {
  test('Checks the password first, deletes the data, and the account last', () async {
    final log = <String>[];
    final auth = _LoggingAuth(log);
    final profiles = FakeProfileRepository();
    final service = AccountDeletionService(
      auth: auth,
      profiles: profiles,
      posts: _LoggingPosts(log),
      places: _LoggingPlaces(log),
    );
    await service.deleteAccount(uid: 'u1', password: 'secret-123');
    expect(log, ['password', 'posts', 'places', 'auth']);
    expect(auth.lastPassword, 'secret-123');
    expect(profiles.current, isNull);
    await auth.dispose();
    await profiles.dispose();
  });

  test('A wrong password deletes nothing', () async {
    final log = <String>[];
    final auth = _LoggingAuth(log)..actionError = StateError('wrong password');
    final profiles = FakeProfileRepository();
    final service = AccountDeletionService(
      auth: auth,
      profiles: profiles,
      posts: _LoggingPosts(log),
      places: _LoggingPlaces(log),
    );
    await expectLater(
      service.deleteAccount(uid: 'u1', password: 'bad'),
      throwsStateError,
    );
    expect(log, ['password']);
    expect(profiles.current, isNotNull);
    await auth.dispose();
    await profiles.dispose();
  });

  test('If the posts cannot be deleted, the account and profile stay', () async {
    final log = <String>[];
    final auth = _LoggingAuth(log);
    final profiles = FakeProfileRepository();
    final posts = _LoggingPosts(log)..actionError = StateError('offline');
    final service = AccountDeletionService(
      auth: auth,
      profiles: profiles,
      posts: posts,
      places: _LoggingPlaces(log),
    );
    await expectLater(
      service.deleteAccount(uid: 'u1', password: 'secret-123'),
      throwsA(isA<AccountDataException>()),
    );
    expect(log, ['password', 'posts']);
    expect(profiles.current, isNotNull);
    await auth.dispose();
    await profiles.dispose();
  });

  test('If the places cannot be deleted, the account and profile stay', () async {
    final log = <String>[];
    final auth = _LoggingAuth(log);
    final profiles = FakeProfileRepository();
    final places = _LoggingPlaces(log)..actionError = StateError('offline');
    final service = AccountDeletionService(
      auth: auth,
      profiles: profiles,
      posts: _LoggingPosts(log),
      places: places,
    );
    await expectLater(
      service.deleteAccount(uid: 'u1', password: 'secret-123'),
      throwsA(isA<AccountDataException>()),
    );
    expect(log, ['password', 'posts', 'places']);
    expect(profiles.current, isNotNull);
    await auth.dispose();
    await profiles.dispose();
  });

  test('A cleanup that never finishes counts as a failure', () async {
    final log = <String>[];
    final auth = _LoggingAuth(log);
    final profiles = FakeProfileRepository();
    final service = AccountDeletionService(
      auth: auth,
      profiles: profiles,
      posts: _HangingPosts(),
      places: _LoggingPlaces(log),
      timeout: const Duration(milliseconds: 50),
    );
    await expectLater(
      service.deleteAccount(uid: 'u1', password: 'secret-123'),
      throwsA(isA<AccountDataException>()),
    );
    expect(log, ['password']);
    await auth.dispose();
    await profiles.dispose();
  });
}

class _HangingPosts extends FakePostRepository {
  @override
  Future<void> deleteUserContent(String uid) => Future<void>.delayed(
    const Duration(seconds: 5),
  );
}
