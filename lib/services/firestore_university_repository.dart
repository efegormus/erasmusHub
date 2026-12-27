import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/university.dart';
import 'repositories/university_repository.dart';

/// Universities live in universities/{id}. Each document stores name_lower
/// (see University.toMap) so that search can run as a prefix range query.
class FirestoreUniversityRepository implements UniversityRepository {
  const FirestoreUniversityRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _universities =>
      _db.collection('universities');

  @override
  Stream<List<University>> watchUniversities({
    String prefix = '',
    String? country,
  }) {
    Query<Map<String, dynamic>> query = _universities;
    if (country != null) {
      // country == X together with orderBy(name_lower) needs the composite
      // index (country ASC, name_lower ASC) in firestore.indexes.json.
      query = query.where('country', isEqualTo: country);
    }
    final p = University.normalizeName(prefix);
    if (p.isNotEmpty) {
      // '' sorts after every normal character, so this range holds
      // exactly the names that start with p.
      query = query
          .where('name_lower', isGreaterThanOrEqualTo: p)
          .where('name_lower', isLessThan: '$p');
    }
    return query
        .orderBy('name_lower')
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => University.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  @override
  Future<University?> getUniversity(String id) async {
    final snap = await _universities.doc(id).get();
    final data = snap.data();
    return data == null ? null : University.fromMap(data, snap.id);
  }

  /// The transaction needs the server, so without a connection this ends with
  /// an `unavailable` error or a [TimeoutException] instead of waiting forever.
  @override
  Future<String> createUniversity(
    University university, {
    required String createdBy,
  }) => _create(university, createdBy).timeout(const Duration(seconds: 10));

  Future<String> _create(University university, String createdBy) async {
    // Seeded documents keep short IDs (e.g. "vienna"), so first look the name
    // up by name_lower. New documents get an ID derived from the name, so two
    // users adding the same name at the same moment hit the same document: the
    // transaction refuses to overwrite it, and the security rules allow create
    // but not update.
    final existingName = await _universities
        .where(
          'name_lower',
          isEqualTo: University.normalizeName(university.name),
        )
        .limit(1)
        .get();
    if (existingName.docs.isNotEmpty) {
      throw _duplicate(existingName.docs.first);
    }
    final id = slugFor(university.name);
    final ref = _universities.doc(id);
    await _db.runTransaction((tx) async {
      final existing = await tx.get(ref);
      if (existing.exists) throw _duplicate(existing);
      tx.set(ref, {
        ...university.toMap(),
        'approved': false,
        'createdBy': createdBy,
      });
    });
    return id;
  }

  static DuplicateUniversityException _duplicate(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final existing = University.fromMap(doc.data()!, doc.id);
    return DuplicateUniversityException(
      existing.name,
      pending: !existing.approved,
    );
  }

  /// "TU Delft" -> "tu-delft". Same normalization as name_lower.
  static String slugFor(String name) {
    final slug = University.normalizeName(name)
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return slug.isEmpty ? 'university' : slug;
  }
}
