import 'package:erasmus_hub/models/comment.dart';
import 'package:erasmus_hub/models/exchange_experience.dart';
import 'package:erasmus_hub/models/place.dart';
import 'package:erasmus_hub/models/post.dart';
import 'package:erasmus_hub/models/student.dart';
import 'package:erasmus_hub/models/university.dart';
import 'package:erasmus_hub/models/user_profile.dart';

/// Real names can be long, and one long word cannot wrap at a space.
const longWord = 'Rheinisch-Westfaelischetechnischehochschuleaachenuniversity';
const longText =
    'The International Faculty of Architecture, Civil Engineering and '
    'Environmental Sciences of the Northern Provinces $longWord';

/// The signed-in user in pumpApp, who owns all of this.
const longTextUid = 'test-user';

final longExperience = ExchangeExperience(
  id: 'e1',
  hostUniversity: longText,
  city: longWord,
  country: longWord,
  program: ExchangeProgram.erasmus,
  term: 'Spring 2026',
  department: longText,
  status: ExchangeStatus.returned,
);

final longProfile = UserProfile(
  id: longTextUid,
  name: longText,
  email: '$longWord@$longWord.edu',
  homeUniversity: longText,
  major: longText,
  minor: longText,
  status: ExchangeStatus.planning,
  instagram: longWord,
  linkedin: longWord,
  phone: '+90 555 111 22 33 44 55',
  experiences: [longExperience],
);

const longUniversity = University(
  id: 'long',
  name: longText,
  city: longWord,
  country: longWord,
);

final longPost = Post(
  id: 'long-post',
  universityId: 'long',
  universityName: longText,
  title: longText,
  author: longText,
  authorId: longTextUid,
  term: 'Spring 2026',
  major: longText,
  program: ExchangeProgram.erasmus,
  courses: const [longText, longWord],
  ratings: {for (final c in RatingCategory.values) c: 4},
  tip: '$longText $longText $longText',
  comments: const [
    Comment(id: 'c1', author: longText, text: longText, authorId: longTextUid),
    Comment(id: 'c2', author: longWord, text: longWord),
  ],
);

const longPlace = Place(
  id: 'long-place',
  name: longText,
  city: longWord,
  category: PlaceCategory.nightlife,
  addedBy: longText,
  ownerId: longTextUid,
  comment: '$longText $longText',
  mapsUrl: 'https://maps.app.goo.gl/x',
  ratingCount: 1,
  ratingTotal: 4,
);

const longStudent = Student(
  id: 'long-student',
  name: longText,
  homeUniversity: longText,
  department: longText,
  hostUniversity: longText,
  term: 'Spring 2026',
  status: ExchangeStatus.returned,
  instagram: longWord,
  linkedin: longWord,
  phone: '+90 555 111 22 33 44 55',
);
