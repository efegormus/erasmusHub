import 'package:cloud_firestore/cloud_firestore.dart';

/// One comment under a post, stored in posts/{postId}/comments/{id}.
class Comment {
  const Comment({
    required this.id,
    required this.author,
    required this.text,
    this.authorId,
    this.createdAt,
  });

  final String id;
  final String author;
  final String text;

  /// Account id of the writer. Null for old placeholder comments.
  final String? authorId;

  /// Set by the server when the comment is added. Null until then.
  final DateTime? createdAt;

  /// Reads a comment document. Missing or wrongly typed fields fall back to
  /// empty values instead of throwing.
  factory Comment.fromMap(Map<String, dynamic> map, String id) {
    final author = map['author'];
    final text = map['text'];
    final authorId = map['authorId'];
    final createdAt = map['createdAt'];
    return Comment(
      id: id,
      author: author is String ? author : '',
      text: text is String ? text : '',
      authorId: authorId is String ? authorId : null,
      createdAt: createdAt is Timestamp ? createdAt.toDate() : null,
    );
  }

  /// Fields stored in the comment document. id is the document id.
  Map<String, dynamic> toMap() => {
    'author': author,
    'text': text,
    'authorId': authorId,
    if (createdAt != null) 'createdAt': Timestamp.fromDate(createdAt!),
  };
}
