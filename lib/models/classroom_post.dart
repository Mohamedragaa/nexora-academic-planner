import 'package:cloud_firestore/cloud_firestore.dart';

enum ClassroomPostKind { announcement, material }

class ClassroomPost {
  const ClassroomPost({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.authorId,
    required this.createdAt,
    this.linkUrl,
    this.category = 'General',
  });

  final String id;
  final ClassroomPostKind kind;
  final String title;
  final String body;
  final String authorId;
  final DateTime? createdAt;
  final String? linkUrl;
  final String category;

  factory ClassroomPost.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data() ?? const <String, dynamic>{};
    final timestamp = data['createdAt'];
    return ClassroomPost(
      id: document.id,
      kind: data['kind'] == 'material'
          ? ClassroomPostKind.material
          : ClassroomPostKind.announcement,
      title: data['title'] is String ? data['title'] as String : 'Untitled',
      body: data['body'] is String ? data['body'] as String : '',
      authorId: data['authorId'] is String ? data['authorId'] as String : '',
      createdAt: timestamp is Timestamp ? timestamp.toDate() : null,
      linkUrl: data['linkUrl'] is String ? data['linkUrl'] as String : null,
      category:
          data['category'] is String ? data['category'] as String : 'General',
    );
  }
}
