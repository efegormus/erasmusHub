import '../../models/university.dart';

abstract interface class UniversityRepository {
  Stream<List<University>> watchUniversities();
  Future<University?> getUniversity(String id);
  Future<String> createUniversity(University university);
}
