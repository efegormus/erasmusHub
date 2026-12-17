import '../../models/university.dart';
import '../../models/user_profile.dart';
import 'text_utils.dart';

/// Shown when the user may not write a post about a university.
const String kPostNotAllowedMessage =
    'You can only write posts about your home university or a university '
    'you are going to or came back from.';

/// Exchange statuses that let a student write about the host university:
/// going (ExchangeStatus.planning, shown as "Going") and returned.
const Set<ExchangeStatus> kPostableStatuses = {
  ExchangeStatus.planning,
  ExchangeStatus.returned,
};

/// Profiles and experiences store the university name, so names are
/// compared after trimming, lower casing and replacing Turkish letters, so
/// "Sabancı University" and "Sabanci University" are the same university.
String normalizeUniversityName(String name) =>
    asciiOnly(name).trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// True when [profile] may write a post about [universityName]: it is the
/// user's home university or the host university of one of their exchange
/// experiences with a going or returned status. No profile means no posts.
bool canPostAbout(UserProfile? profile, String universityName) {
  if (profile == null) return false;
  final target = normalizeUniversityName(universityName);
  if (target.isEmpty) return false;
  if (normalizeUniversityName(profile.homeUniversity) == target) return true;
  return profile.experiences.any(
    (experience) =>
        kPostableStatuses.contains(experience.status) &&
        normalizeUniversityName(experience.hostUniversity) == target,
  );
}

/// The universities from [universities] that [profile] may write posts
/// about, in their original order.
List<University> postableUniversities(
  UserProfile? profile,
  List<University> universities,
) => [
  for (final university in universities)
    if (canPostAbout(profile, university.name)) university,
];
