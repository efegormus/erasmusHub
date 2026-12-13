import 'package:erasmus_hub/models/exchange_experience.dart';
import 'package:erasmus_hub/models/user_profile.dart';

const List<ExchangeExperience> kPlaceholderExperiences = [
  ExchangeExperience(
    id: 'exp1',
    hostUniversity: 'TU Delft',
    city: 'Delft',
    country: 'Netherlands',
    program: ExchangeProgram.erasmus,
    term: 'Fall 2026',
    department: 'Computer Science',
    status: ExchangeStatus.planning,
  ),
  ExchangeExperience(
    id: 'exp2',
    hostUniversity: 'Uppsala University',
    city: 'Uppsala',
    country: 'Sweden',
    program: ExchangeProgram.erasmus,
    term: 'Spring 2025',
    department: 'Computer Science',
    status: ExchangeStatus.returned,
  ),
];

const UserProfile kCurrentUser = UserProfile(
  id: 'u1',
  name: 'Onur Utku Batmaz',
  email: 'utku.batmaz@sabanciuniv.edu',
  homeUniversity: 'Sabancı University',
  major: 'Computer Science',
  minor: 'Economics',
  status: ExchangeStatus.planning,
  experiences: kPlaceholderExperiences,
);
