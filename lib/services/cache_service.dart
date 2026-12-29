import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'preferences_service.dart';

/// Keep the device theme, but never reuse one student's data for another.
class CacheService {
  CacheService(this._db, this._storage);

  final FirebaseFirestore _db;
  final SharedPreferencesAsync _storage;
  static const ownerKey = 'firestore_cache_owner';

  /// The marker survives a process exit between sign-out and cleanup.
  Future<void> prepare(String? uid, {required bool startup}) async {
    final owner = await _storage.getString(ownerKey);
    final next = uid ?? '';
    if (owner == next) return;
    if (owner != '') {
      if (!startup) await _db.terminate();
      await _db.clearPersistence();
      await _storage.clear(
        allowList: {
          PreferencesService.homeCountryKey,
          PreferencesService.placesCityKey,
          PreferencesService.placesCategoryKey,
          PreferencesService.lastTabKey,
        },
      );
    }
    await _storage.setString(ownerKey, next);
  }
}
