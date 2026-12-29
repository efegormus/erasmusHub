import 'dart:async';

import 'package:erasmus_hub/services/cache_service.dart';
import 'package:erasmus_hub/services/firebase_auth_repository.dart';
import 'package:erasmus_hub/services/preferences_service.dart';
import 'package:erasmus_hub/session_cache_gate.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_backend.dart';

class _Storage extends Fake implements SharedPreferencesAsync {
  final values = <String, String>{};

  @override
  Future<String?> getString(String key) async => values[key];

  @override
  Future<void> setString(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> clear({Set<String>? allowList}) async {
    values.removeWhere((k, _) => allowList!.contains(k));
  }
}

class _Database extends FakeFirestore {
  final calls = <String>[];
  String? cached;
  bool fail = false;

  @override
  Future<void> terminate() async {
    calls.add('terminate');
  }

  @override
  Future<void> clearPersistence() async {
    calls.add('clear');
    if (fail) throw StateError('busy');
    cached = null;
  }
}

class _Auth extends FakeFirebaseAuth {
  bool signedOut = false;
  @override
  Future<void> signOut() async {
    signedOut = true;
  }
}

void main() {
  test('Logout clears account data before a second user can read it', () async {
    final db = _Database();
    final store = _Storage();
    final cache = CacheService(db, store);
    store.values.addAll({
      CacheService.ownerKey: 'a',
      PreferencesService.homeCountryKey: 'Germany',
      PreferencesService.placesCategoryKey: 'cafe',
      PreferencesService.placesCityKey: 'Berlin',
      PreferencesService.lastTabKey: '2',
      PreferencesService.themeModeKey: 'dark',
    });
    db.cached = 'private A';
    await cache.prepare('a', startup: true);
    expect(db.cached, 'private A');
    await cache.prepare(null, startup: false);
    await cache.prepare('b', startup: false);
    expect(db.calls, ['terminate', 'clear']);
    expect(db.cached, isNull);
    expect(store.values, {
      CacheService.ownerKey: 'b',
      PreferencesService.themeModeKey: 'dark',
    });
  });

  test(
    'A different account at startup clears a previous interrupted session',
    () async {
      final store = _Storage()..values[CacheService.ownerKey] = 'a';
      final db = _Database()..cached = 'private A';
      await CacheService(db, store).prepare('b', startup: true);
      expect(db.calls, ['clear']);
      expect(db.cached, isNull);
    },
  );

  testWidgets('Keep listeners unmounted until a failed cleanup is retried', (
    tester,
  ) async {
    final store = _Storage()..values[CacheService.ownerKey] = 'a';
    final db = _Database()..cached = 'private A';
    final accounts = StreamController<String?>();
    addTearDown(accounts.close);
    await tester.pumpWidget(
      SessionCacheGate(
        accounts: accounts.stream,
        cache: CacheService(db, store),
        child: Builder(
          builder: (_) =>
              Text(db.cached ?? 'clean', textDirection: TextDirection.ltr),
        ),
      ),
    );
    accounts.add('a');
    await tester.pumpAndSettle();
    expect(find.text('private A'), findsOneWidget);
    db.fail = true;
    accounts.add('b');
    await tester.pumpAndSettle();
    expect(find.text('private A'), findsNothing);
    expect(store.values[CacheService.ownerKey], 'a');
    db.fail = false;
    await tester.tap(find.text('Retry clearing local data'));
    await tester.pumpAndSettle();
    expect(find.text('clean'), findsOneWidget);
    expect(store.values[CacheService.ownerKey], 'b');
  });

  testWidgets(
    'Pending writes prevent destructive logout until sync completes',
    (tester) async {
      final auth = _Auth();
      final pending = Completer<void>();
      final repo = FirebaseAuthRepository(
        auth,
        waitForPendingWrites: () => pending.future,
      );
      final result = expectLater(
        repo.signOut(),
        throwsA(isA<FirebaseAuthException>()),
      );
      await tester.pump(const Duration(seconds: 5));
      await result;
      expect(auth.signedOut, isFalse);
      pending.complete();
      await repo.signOut();
      expect(auth.signedOut, isTrue);
    },
  );
}
