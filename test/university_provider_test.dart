import 'package:erasmus_hub/models/university.dart';
import 'package:erasmus_hub/providers/university_provider.dart';
import 'package:erasmus_hub/services/firestore_university_repository.dart';
import 'package:erasmus_hub/services/repositories/university_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_university_repository.dart';

const _seed = [
  University(
    id: 'tu-delft',
    name: 'TU Delft',
    city: 'Delft',
    country: 'Netherlands',
  ),
  University(
    id: 'lund',
    name: 'Lund University',
    city: 'Lund',
    country: 'Sweden',
  ),
  University(
    id: 'uppsala',
    name: 'Uppsala University',
    city: 'Uppsala',
    country: 'Sweden',
  ),
];

void main() {
  test('starts loading, then lists universities by name', () async {
    final provider = UniversityProvider(FakeUniversityRepository(_seed));
    expect(provider.isLoading, isTrue);
    await pumpEventQueue();
    expect(provider.isLoading, isFalse);
    expect(provider.universities.map((u) => u.id), [
      'lund',
      'tu-delft',
      'uppsala',
    ]);
    provider.dispose();
  });

  test('stays loading while the repository has not answered', () async {
    final provider = UniversityProvider(
      FakeUniversityRepository(_seed)..hold = true,
    );
    await pumpEventQueue();
    expect(provider.isLoading, isTrue);
    expect(provider.isEmpty, isFalse);
    provider.dispose();
  });

  test('search and country filter are sent to the repository', () async {
    final repo = FakeUniversityRepository(_seed);
    final provider = UniversityProvider(repo);
    provider.setCountry('Sweden');
    provider.setQuery('  upp ');
    await pumpEventQueue();
    expect(repo.watchCalls.last, (prefix: 'upp', country: 'Sweden'));
    expect(provider.universities.map((u) => u.id), ['uppsala']);
    provider.dispose();
  });

  test('reports empty when nothing matches', () async {
    final provider = UniversityProvider(FakeUniversityRepository(_seed))
      ..setQuery('zzz');
    await pumpEventQueue();
    expect(provider.isEmpty, isTrue);
    provider.dispose();
  });

  test('shows an error and recovers on retry', () async {
    final repo = FakeUniversityRepository(_seed)
      ..watchError = Exception('offline');
    final provider = UniversityProvider(repo);
    await pumpEventQueue();
    expect(provider.error, isNotNull);
    expect(provider.isEmpty, isFalse);

    repo.watchError = null;
    provider.retry();
    expect(provider.isLoading, isTrue);
    await pumpEventQueue();
    expect(provider.error, isNull);
    expect(provider.universities, hasLength(3));
    provider.dispose();
  });

  test('a failed search uses the last complete list', () async {
    final repo = FakeUniversityRepository(_seed);
    final provider = UniversityProvider(repo)..bindUser('a');
    await pumpEventQueue();
    repo.watchError = Exception('offline');

    provider.setCountry('Sweden');
    await pumpEventQueue();
    expect(provider.error, isNotNull);
    expect(provider.universities.map((u) => u.id), ['lund', 'uppsala']);
    provider.setQuery('UPP');
    await pumpEventQueue();
    expect(provider.universities.map((u) => u.id), ['uppsala']);
    provider
      ..setQuery('')
      ..setCountry(null);
    await pumpEventQueue();
    expect(provider.universities, hasLength(3));

    // The next user never sees the list of the previous one.
    provider.bindUser('b');
    await pumpEventQueue();
    expect(provider.universities, isEmpty);
    expect(provider.error, isNotNull);
    provider.dispose();
  });

  test('addUniversity updates the list and rejects duplicate names', () async {
    final repo = FakeUniversityRepository(_seed);
    final provider = UniversityProvider(repo)..bindUser('a');
    final id = await provider.addUniversity(
      name: ' KU Leuven ',
      city: 'Leuven',
      country: 'Belgium',
    );
    await pumpEventQueue();
    expect(id, 'ku-leuven');
    expect(provider.universities.map((u) => u.name), contains('KU Leuven'));
    expect(repo.universities.last.approved, isFalse);
    expect(repo.universities.last.createdBy, 'a');

    expect(
      provider.addUniversity(
        name: 'ku   LEUVEN',
        city: 'Leuven',
        country: 'Belgium',
      ),
      throwsA(isA<DuplicateUniversityException>()),
    );
    // Seeded IDs are short ("lund"), so the name must be checked, not the ID.
    expect(
      provider.addUniversity(
        name: 'LUND university',
        city: 'Lund',
        country: 'Sweden',
      ),
      throwsA(isA<DuplicateUniversityException>()),
    );
    provider.dispose();
  });

  test(
    'a pending university is hidden from everyone but its creator',
    () async {
      final repo = FakeUniversityRepository(_seed);
      final creator = UniversityProvider(repo)..bindUser('a');
      final other = UniversityProvider(repo)..bindUser('b');
      await creator.addUniversity(
        name: 'KU Leuven',
        city: 'Leuven',
        country: 'Belgium',
      );
      await pumpEventQueue();

      Iterable<String> ids(List<University> list) => list.map((u) => u.id);
      expect(ids(creator.universities), contains('ku-leuven'));
      expect(ids(await creator.loadAll()), contains('ku-leuven'));
      // The approved universities stay visible to both.
      expect(ids(other.universities), ['lund', 'tu-delft', 'uppsala']);
      expect(ids(await other.loadAll()), ['lund', 'tu-delft', 'uppsala']);

      // Someone else adding the same name learns why it is not in their list.
      await expectLater(
        other.addUniversity(name: 'KU Leuven', city: 'x', country: 'Belgium'),
        throwsA(
          isA<DuplicateUniversityException>().having(
            (e) => e.pending,
            'pending',
            isTrue,
          ),
        ),
      );
      creator.dispose();
      other.dispose();
    },
  );

  test(
    'switching accounts drops the old pending universities at once',
    () async {
      final repo = FakeUniversityRepository(const [
        University(
          id: 'graz',
          name: 'University of Graz',
          city: 'Graz',
          country: 'Austria',
          approved: false,
          createdBy: 'a',
        ),
      ]);
      final provider = UniversityProvider(repo)..bindUser('a');
      await pumpEventQueue();
      expect(provider.universities, hasLength(1));

      provider.bindUser('b');
      expect(provider.universities, isEmpty);
      await pumpEventQueue();
      expect(provider.universities, isEmpty);
      provider.dispose();
    },
  );

  test('addUniversity needs a signed-in user', () async {
    final repo = FakeUniversityRepository(_seed);
    final provider = UniversityProvider(repo)..bindUser(null);
    await expectLater(
      provider.addUniversity(name: 'KU Leuven', city: 'x', country: 'Belgium'),
      throwsStateError,
    );
    expect(repo.universities, hasLength(_seed.length));
    provider.dispose();
  });

  test('restarts only when the signed-in account changes', () async {
    final repo = FakeUniversityRepository(_seed);
    final provider = UniversityProvider(repo)..bindUser('a');
    await pumpEventQueue();
    expect(repo.watchCalls, hasLength(1));

    provider.bindUser('a');
    expect(repo.watchCalls, hasLength(1));

    provider.bindUser(null);
    await pumpEventQueue();
    expect(provider.universities, isEmpty);
    provider.setCountry('Sweden'); // stored, not loaded while signed out
    expect(repo.watchCalls, hasLength(1));

    provider.bindUser('b');
    await pumpEventQueue();
    expect(repo.watchCalls.last, (prefix: '', country: 'Sweden'));
    expect(provider.universities, hasLength(2));
    provider.dispose();
  });

  test(
    'slugFor gives the same ID for names that differ only in case/spaces',
    () {
      expect(
        FirestoreUniversityRepository.slugFor('  TU   Delft '),
        'tu-delft',
      );
      expect(FirestoreUniversityRepository.slugFor('TU Delft'), 'tu-delft');
    },
  );
}
