import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/exchange_experience.dart';
import '../models/user_profile.dart';
import 'repositories/profile_repository.dart';

/// Profile lives in users/{uid}; experiences in users/{uid}/experiences.
///
/// Without a connection Firestore keeps these writes on the device and sends
/// them later, but their futures only complete when the server answers. So
/// saving stops waiting after [_writeWait] instead of loading forever.
class FirestoreProfileRepository implements ProfileRepository {
  const FirestoreProfileRepository(this._db);
  final FirebaseFirestore _db;

  static const _writeWait = Duration(seconds: 4);

  static Future<void> _saved(Future<void> write) =>
      write.timeout(_writeWait, onTimeout: () {});

  DocumentReference<Map<String, dynamic>> _user(String uid) =>
      _db.collection('users').doc(uid);

  @override
  Stream<UserProfile?> watchProfile(String uid) {
    late final StreamController<UserProfile?> controller;
    StreamSubscription<dynamic>? profileSub;
    StreamSubscription<dynamic>? experiencesSub;
    Map<String, dynamic>? data;
    var hasProfileEvent = false;
    var experiences = <ExchangeExperience>[];

    void emit() {
      if (!hasProfileEvent) return;
      controller.add(
        data == null
            ? null
            : UserProfile.fromMap(data!, uid, experiences: experiences),
      );
    }

    controller = StreamController<UserProfile?>(
      onListen: () {
        profileSub = _user(uid).snapshots().listen((snap) {
          data = snap.data();
          hasProfileEvent = true;
          emit();
        }, onError: controller.addError);
        experiencesSub = _user(uid)
            .collection('experiences')
            .snapshots()
            .listen((snap) {
          experiences = snap.docs
              .map((d) => ExchangeExperience.fromMap(d.data(), d.id))
              .toList();
          emit();
        }, onError: controller.addError);
      },
      onCancel: () async {
        await profileSub?.cancel();
        await experiencesSub?.cancel();
      },
    );
    return controller.stream;
  }

  @override
  Future<UserProfile?> getProfile(String uid) async {
    final snap = await _user(uid).get();
    final data = snap.data();
    return data == null ? null : UserProfile.fromMap(data, uid);
  }

  @override
  Future<void> saveProfile(UserProfile profile) =>
      _saved(_user(profile.id).set(profile.toMap(), SetOptions(merge: true)));

  @override
  Future<void> saveExperience(String uid, ExchangeExperience experience) =>
      _saved(
        _user(uid)
            .collection('experiences')
            .doc(experience.id)
            .set(experience.toMap()),
      );

  @override
  Future<void> deleteExperience(String uid, String experienceId) =>
      _saved(_user(uid).collection('experiences').doc(experienceId).delete());

  @override
  Future<void> deleteProfile(String uid) async {
    final experiences = await _user(uid).collection('experiences').get();
    final batch = _db.batch();
    for (final doc in experiences.docs) {
      batch.delete(doc.reference);
    }
    batch.delete(_user(uid));
    await batch.commit();
  }
}
