import 'dart:async';

import 'package:erasmus_hub/models/exchange_experience.dart';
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
  Future<UserProfile?> getProfile(String uid) async => null;

  @override
  Future<void> saveProfile(UserProfile profile) async => saved = profile;

  @override
  Future<void> deleteProfile(String uid) async {}

  final List<String> experienceCalls = [];

  @override
  Future<void> saveExperience(
    String uid,
    ExchangeExperience experience,
  ) async => experienceCalls.add('save:$uid:${experience.id}');

  @override
  Future<void> deleteExperience(String uid, String experienceId) async =>
      experienceCalls.add('delete:$uid:$experienceId');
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

  test('experiences are saved and deleted for the bound user', () async {
    final repo = _FakeProfileRepository();
    final provider = ProfileProvider(repo)..bind('u1');
    const experience = ExchangeExperience(
      id: 'e1',
      hostUniversity: 'TU Delft',
      city: 'Delft',
      country: 'Netherlands',
      program: ExchangeProgram.erasmus,
      term: 'Fall 2026',
      department: 'CS',
    );
    await provider.saveExperience(experience);
    await provider.deleteExperience('e1');
    expect(repo.experienceCalls, ['save:u1:e1', 'delete:u1:e1']);
  });

  test('experience changes need a signed-in user', () {
    final provider = ProfileProvider(_FakeProfileRepository());
    expect(() => provider.deleteExperience('e1'), throwsStateError);
  });
}
