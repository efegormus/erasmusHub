import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/comment.dart';
import '../models/post.dart';
import 'repositories/post_repository.dart';

/// Posts live in posts/{id}; comments in posts/{id}/comments/{commentId};
/// reports in reports/{reportId}.
class FirestorePostRepository implements PostRepository {
  const FirestorePostRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _posts =>
      _db.collection('posts');

  CollectionReference<Map<String, dynamic>> _comments(String postId) =>
      _posts.doc(postId).collection('comments');

  @override
  Stream<List<Post>> watchPosts({String? universityId, String? authorId}) {
    Query<Map<String, dynamic>> query = _posts;
    // Filtering on one field and ordering by createdAt needs the composite
    // indexes (universityId, createdAt) and (authorId, createdAt) in
    // firestore.indexes.json.
    if (universityId != null) {
      query = query.where('universityId', isEqualTo: universityId);
    }
    if (authorId != null) {
      query = query.where('authorId', isEqualTo: authorId);
    }
    return query
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map(
                (doc) => Post.fromMap(
                  doc.data(),
                  doc.id,
                ),
              )
              .toList(),
        );
  }

  @override
  Stream<Post?> watchPost(String id) {
    late final StreamController<Post?> controller;
    StreamSubscription<dynamic>? postSub;
    StreamSubscription<dynamic>? commentsSub;
    Map<String, dynamic>? data;
    var hasPostEvent = false;
    var comments = <Comment>[];

    void emit() {
      if (!hasPostEvent) return;
      controller.add(
        data == null ? null : Post.fromMap(data!, id, comments: comments),
      );
    }

    controller = StreamController<Post?>(
      onListen: () {
        postSub = _posts.doc(id).snapshots().listen((snap) {
          data = snap.data();
          hasPostEvent = true;
          emit();
        }, onError: controller.addError);
        commentsSub = _comments(id).orderBy('createdAt').snapshots().listen((
          snap,
        ) {
          comments = snap.docs
              .map(
                (d) => Comment.fromMap(
                  d.data(),
                  d.id,
                ),
              )
              .toList();
          emit();
        }, onError: controller.addError);
      },
      onCancel: () async {
        await postSub?.cancel();
        await commentsSub?.cancel();
      },
    );
    return controller.stream;
  }

  /// Firestore picks the document id; post.id is ignored.
  @override
  Future<String> createPost(Post post) async {
    final doc = _posts.doc();
    await doc.set({
      ...post.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  /// Updates only the fields the author may edit. authorId, universityId and
  /// createdAt are left out, so the rules can check they did not change.
  @override
  Future<void> updatePost(Post post) => _posts.doc(post.id).update({
    'title': post.title,
    'term': post.term,
    'program': post.program.name,
    'major': post.major,
    'courses': post.courses,
    'ratings': <String, num>{
      for (final entry in post.ratings.entries) entry.key.name: entry.value,
    },
    'tip': post.tip,
    'showInMatches': post.showInMatches,
  });

  /// Deletes the post together with its comments in one batch.
  @override
  Future<void> deletePost(String id) async {
    final comments = await _comments(id).get();
    final batch = _db.batch();
    for (final doc in comments.docs) {
      batch.delete(doc.reference);
    }
    batch.delete(_posts.doc(id));
    await batch.commit();
  }

  /// Firestore picks the comment id; comment.id is ignored.
  @override
  Future<void> addComment(String postId, Comment comment) =>
      _comments(postId).add({
        ...comment.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      });

  /// Counts posts/{postId}/comments on the server without downloading the
  /// comments themselves.
  @override
  Future<int> countComments(String postId) async {
    final snapshot = await _comments(postId).count().get();
    return snapshot.count ?? 0;
  }

  /// The rules only let a signed-in user create a report as themselves;
  /// nobody can read reports from the app. The comment field is only
  /// written when the user typed one.
  @override
  Future<void> reportPost({
    required String postId,
    required String reporterId,
    required String reason,
    String? comment,
  }) {
    final text = comment?.trim() ?? '';
    return _db.collection('reports').add({
      'postId': postId,
      'reporterId': reporterId,
      'reason': reason,
      if (text.isNotEmpty) 'comment': text,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
