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

  /// Without a connection Firestore saves a write on the device at once and
  /// sends it later, but its future only ends when the server answers. After
  /// four seconds the write counts as saved, so no screen waits forever.
  static Future<void> _saved(Future<void> write) =>
      write.timeout(const Duration(seconds: 4), onTimeout: () {});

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
    await _saved(
      doc.set({...post.toMap(), 'createdAt': FieldValue.serverTimestamp()}),
    );
    return doc.id;
  }

  /// Updates only the fields the author may edit. authorId, universityId and
  /// createdAt are left out, so the rules can check they did not change.
  @override
  Future<void> updatePost(Post post) => _saved(
    _posts.doc(post.id).update({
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
    }),
  );

  /// Deletes the post together with its comments. The comments are read first,
  /// which needs a connection; without one this fails and nothing is deleted.
  @override
  Future<void> deletePost(String id) async =>
      _saved((await _deleteBatch(id)).commit());

  /// One batch with the post and all of its comments. They are read from the
  /// server, because the device may not have every comment.
  Future<WriteBatch> _deleteBatch(String id) async {
    final comments = await _comments(id)
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 10));
    final batch = _db.batch();
    for (final doc in comments.docs) {
      batch.delete(doc.reference);
    }
    batch.delete(_posts.doc(id));
    return batch;
  }

  /// Deletes the user's posts and then the user's comments under every other
  /// post. A comment can only be found through its post, so the second part
  /// asks each remaining post for the comments written by [uid].
  @override
  Future<void> deleteUserContent(String uid) async {
    const server = GetOptions(source: Source.server);
    final own = await _posts.where('authorId', isEqualTo: uid).get(server);
    for (final doc in own.docs) {
      // Waits for the server: the account is deleted right after this.
      await (await _deleteBatch(doc.id)).commit();
    }
    final others = await _posts.get(server);
    for (final post in others.docs) {
      final mine = await _comments(
        post.id,
      ).where('authorId', isEqualTo: uid).get(server);
      await _deleteAll(mine.docs.map((doc) => doc.reference).toList());
    }
  }

  /// A batch holds at most 500 writes, so long lists go in parts.
  Future<void> _deleteAll(List<DocumentReference<Map<String, dynamic>>> refs) async {
    for (var start = 0; start < refs.length; start += 400) {
      final batch = _db.batch();
      for (final ref in refs.skip(start).take(400)) {
        batch.delete(ref);
      }
      await batch.commit();
    }
  }

  /// Firestore picks the comment id; comment.id is ignored.
  @override
  Future<void> addComment(String postId, Comment comment) => _saved(
    _comments(postId)
        .doc()
        .set({...comment.toMap(), 'createdAt': FieldValue.serverTimestamp()}),
  );

  /// Counts posts/{postId}/comments on the server without downloading the
  /// comments themselves. It needs a connection and fails without one.
  @override
  Future<int> countComments(String postId) async {
    final snapshot = await _comments(postId)
        .count()
        .get()
        .timeout(const Duration(seconds: 10));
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
    return _saved(
      _db.collection('reports').doc().set({
        'postId': postId,
        'reporterId': reporterId,
        'reason': reason,
        if (text.isNotEmpty) 'comment': text,
        'createdAt': FieldValue.serverTimestamp(),
      }),
    );
  }
}
