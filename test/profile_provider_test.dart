import 'dart:async';

import 'package:erasmus_hub/models/user_profile.dart';
import 'package:erasmus_hub/providers/profile_provider.dart';
import 'package:erasmus_hub/services/repositories/profile_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeProfileRepository implements ProfileRepository {
  final controller = StreamController<UserProfile?>.broadcast();
  UserProfile? saved;

  @override
  Stream<UserProfile?> watchProfile(String uid) => controller.stream;

  @override
  Future<void> saveProfile(UserProfile profile) async => saved = profile;

  @override
  Future<void> deleteProfile(String uid) async {}
}

const _profile = UserProfile(
  id: 'u1',
  name: 'Onur',
  email: 'onur@sabanciuniv.edu',
  homeUniversity: 'Sabanci University',
  major: 'CS',
  status: ExchangeStatus.planning,
);

Future<void> _tick() => Future<void>.delayed(Duration.zero);

void main() {
  test('loading, then data', () async {
    final repo = _FakeProfileRepository();
    final provider = ProfileProvider(repo)..bind('u1');
    expect(provider.isLoading, isTrue);
    repo.controller.add(_profile);
    await _tick();
    expect(provider.isLoading, isFalse);
    expect(provider.profile?.name, 'Onur');
    provider.dispose();
  });

  test('empty when no profile document exists', () async {
    final repo = _FakeProfileRepository();
    final provider = ProfileProvider(repo)..bind('u1');
    repo.controller.add(null);
    await _tick();
    expect(provider.isEmpty, isTrue);
    provider.dispose();
  });

  test('error is kept and cleared when signed out', () async {
    final repo = _FakeProfileRepository();
    final provider = ProfileProvider(repo)..bind('u1');
    repo.controller.addError(Exception('denied'));
    await _tick();
    expect(provider.error, isNotNull);
    expect(provider.isLoading, isFalse);
    provider.bind(null);
    expect(provider.error, isNull);
    expect(provider.profile, isNull);
    provider.dispose();
  });

  test('save passes the profile to the repository', () async {
    final repo = _FakeProfileRepository();
    final provider = ProfileProvider(repo);
    await provider.save(_profile);
    expect(repo.saved?.id, 'u1');
    provider.dispose();
  });
}
