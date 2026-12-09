import '../../models/post.dart';
import '../../models/university.dart';
import '../../features/home/university_ratings.dart';
import 'posts_data.dart';

/// Placeholder data owned by Mehmet (Home, University detail, Add university).
/// Own file on purpose, so it never conflicts with placeholder_data.dart.
/// IDs match the host university IDs used by the post screens.
final List<University> placeholderUniversities = [
  const University(
    id: 'vienna',
    name: 'University of Vienna',
    city: 'Vienna',
    country: 'Austria',
    imageUrl: 'https://picsum.photos/seed/erasmushub-vienna/800/400',
  ),
  const University(
    id: 'polimi',
    name: 'Politecnico di Milano',
    city: 'Milan',
    country: 'Italy',
    imageUrl: 'https://picsum.photos/seed/erasmushub-milan/800/400',
  ),
  const University(
    id: 'tu-delft',
    name: 'TU Delft',
    city: 'Delft',
    country: 'Netherlands',
    imageUrl: 'https://picsum.photos/seed/erasmushub-delft/800/400',
  ),
  const University(
    id: 'uppsala',
    name: 'Uppsala University',
    city: 'Uppsala',
    country: 'Sweden',
    imageUrl: 'https://picsum.photos/seed/erasmushub-uppsala/800/400',
  ),
  const University(
    id: 'lund',
    name: 'Lund University',
    city: 'Lund',
    country: 'Sweden',
    imageUrl: 'https://picsum.photos/seed/erasmushub-lund/800/400',
  ),
  const University(
    id: 'ku-leuven',
    name: 'KU Leuven',
    city: 'Leuven',
    country: 'Belgium',
    imageUrl: 'https://picsum.photos/seed/erasmushub-leuven/800/400',
  ),
  const University(
    id: 'tum',
    name: 'Technical University of Munich',
    city: 'Munich',
    country: 'Germany',
    imageUrl: 'https://picsum.photos/seed/erasmushub-munich/800/400',
  ),
  const University(
    id: 'barcelona',
    name: 'University of Barcelona',
    city: 'Barcelona',
    country: 'Spain',
    imageUrl: 'https://picsum.photos/seed/erasmushub-barcelona/800/400',
  ),
];

/// Countries offered in the Add university form.
const List<String> kUniversityCountries = [
  'Australia',
  'Austria',
  'Belgium',
  'Canada',
  'China',
  'Czechia',
  'Denmark',
  'Finland',
  'France',
  'Germany',
  'Hong Kong',
  'Hungary',
  'Ireland',
  'Italy',
  'Japan',
  'Netherlands',
  'Norway',
  'Poland',
  'Portugal',
  'Singapore',
  'South Korea',
  'Spain',
  'Sweden',
  'Switzerland',
  'Turkey',
  'United Kingdom',
  'United States',
];

/// Posts about one university, newest first (same order as placeholderPosts).
/// Still used by the Home card and "Top rated" sort until post counts and
/// averages are stored with each university.
List<Post> postsForUniversity(String universityId) =>
    placeholderPosts.where((p) => p.universityId == universityId).toList();

/// Overall average rating of one university's placeholder posts.
double? overallAverage(String universityId) =>
    overallAverageOf(postsForUniversity(universityId));
