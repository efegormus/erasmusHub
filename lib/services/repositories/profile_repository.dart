import '../../models/exchange_experience.dart';
import '../../models/user_profile.dart';

abstract interface class ProfileRepository {
  /// Emits null when no profile exists. SDK errors must remain stream errors.
  Stream<UserProfile?> watchProfile(String uid);
  Future<void> saveProfile(UserProfile profile);
  Future<void> deleteProfile(String uid);
  Future<void> saveExperience(String uid, ExchangeExperience experience);
  Future<void> deleteExperience(String uid, String experienceId);
}
