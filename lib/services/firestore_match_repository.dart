import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/utils/text_utils.dart';
import '../models/student.dart';
import '../models/user_profile.dart';
import 'repositories/match_repository.dart';

/// Joins users/{uid} with every users/{uid}/experiences document.
class FirestoreMatchRepository implements MatchRepository {
  const FirestoreMatchRepository(this._db);
  final FirebaseFirestore _db;

  @override
  Stream<List<Student>> watchStudents() {
    late final StreamController<List<Student>> controller;
    StreamSubscription<dynamic>? usersSub;
    StreamSubscription<dynamic>? experiencesSub;
    Map<String, Map<String, dynamic>>? users;
    Map<String, List<Map<String, dynamic>>>? experiences;

    void emit() {
      // Wait for both, so nobody is briefly listed without their exchanges.
      if (users == null || experiences == null) return;
      controller.add(buildStudents(users!, experiences!));
    }

    controller = StreamController<List<Student>>(
      onListen: () {
        usersSub = _db.collection('users').snapshots().listen((snap) {
          users = {for (final doc in snap.docs) doc.id: doc.data()};
          emit();
        }, onError: controller.addError);
        experiencesSub = _db.collectionGroup('experiences').snapshots().listen((
          snap,
        ) {
          final byUser = <String, List<Map<String, dynamic>>>{};
          for (final doc in snap.docs) {
            final uid = doc.reference.parent.parent?.id;
            if (uid != null) (byUser[uid] ??= []).add(doc.data());
          }
          experiences = byUser;
          emit();
        }, onError: controller.addError);
      },
      onCancel: () async {
        await usersSub?.cancel();
        await experiencesSub?.cancel();
      },
    );
    return controller.stream;
  }
}

/// Turns the documents of [users] and their [experiences], both by uid, into
/// Matches entries sorted by name. The e-mail address and the contact links
/// are left out on purpose: only the student profile screen reads those links.
List<Student> buildStudents(
  Map<String, Map<String, dynamic>> users,
  Map<String, List<Map<String, dynamic>>> experiences,
) {
  final students = <Student>[];
  for (final MapEntry(key: uid, value: user) in users.entries) {
    final name = user['name'];
    if (name is! String || name.trim().isEmpty) continue;

    final major = _department(user['major']);
    Student entry(Map<String, dynamic> exchange) => Student.fromMap({
      'name': capitalizeWords(name),
      'homeUniversity': user['homeUniversity'],
      ...exchange,
    }, uid);

    final own = experiences[uid] ?? const [];
    for (final exchange in own) {
      final department = _department(exchange['department']);
      students.add(
        entry({
          'hostUniversity': exchange['hostUniversity'],
          'term': exchange['term'],
          // Exchanges saved before the status existed count as returned.
          'status': exchange['status'] ?? ExchangeStatus.returned.name,
          'department': department.isEmpty ? major : department,
        }),
      );
    }
    if (own.isEmpty) {
      students.add(entry({'department': major, 'status': user['status']}));
    }
  }
  return students..sort((a, b) => a.name.compareTo(b.name));
}

String _department(Object? value) =>
    value is String ? normalizeDepartment(value) : '';
