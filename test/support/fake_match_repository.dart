import 'dart:async';

import 'package:erasmus_hub/models/student.dart';
import 'package:erasmus_hub/services/repositories/match_repository.dart';

/// In-memory students for Matches tests. [emit] replaces the list and
/// [emitError] fails the stream, like a Firestore listener.
class FakeMatchRepository implements MatchRepository {
  FakeMatchRepository([this.students = const [], this.watchError]);

  List<Student> students;
  Object? watchError;
  final _updates = StreamController<List<Student>>.broadcast();

  @override
  Stream<List<Student>> watchStudents() => Stream.multi((listener) {
    final error = watchError;
    if (error != null) {
      listener.addError(error);
      return;
    }
    final subscription = _updates.stream.listen(
      listener.add,
      onError: listener.addError,
    );
    listener.onCancel = subscription.cancel;
    listener.add(students);
  });

  void emit(List<Student> next) {
    students = next;
    _updates.add(next);
  }

  void emitError(Object error) => _updates.addError(error);
}
