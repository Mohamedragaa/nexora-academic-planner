import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/classroom_post.dart';

/// Classroom announcements and shared secure links.
/// Membership and teacher permissions are enforced by Firestore Rules.
class AcademicClassroomContentService {
  AcademicClassroomContentService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> _posts(String classroomId) {
    final id = classroomId.trim();
    if (id.isEmpty) throw ArgumentError('Classroom ID cannot be empty.');
    return _firestore
        .collection('academicClassrooms')
        .doc(id)
        .collection('posts');
  }

  Stream<List<ClassroomPost>> watchPosts(String classroomId) {
    return _posts(classroomId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map(ClassroomPost.fromDocument)
            .toList(growable: false));
  }

  Future<void> addAnnouncement({
    required String classroomId,
    required String title,
    required String body,
  }) =>
      _createPost(
        classroomId: classroomId,
        kind: ClassroomPostKind.announcement,
        title: title,
        body: body,
      );

  Future<void> addMaterialLink({
    required String classroomId,
    required String title,
    required String description,
    required String linkUrl,
    required String category,
  }) async {
    final uri = Uri.tryParse(linkUrl.trim());
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw ArgumentError('Use a valid secure link starting with https://.');
    }
    await _createPost(
      classroomId: classroomId,
      kind: ClassroomPostKind.material,
      title: title,
      body: description,
      linkUrl: uri.toString(),
      category: category,
    );
  }

  Future<void> _createPost({
    required String classroomId,
    required ClassroomPostKind kind,
    required String title,
    required String body,
    String? linkUrl,
    String category = 'General',
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Please sign in before posting.');

    final cleanTitle = title.trim();
    final cleanBody = body.trim();
    if (cleanTitle.isEmpty || cleanTitle.length > 120) {
      throw ArgumentError('Title must contain 1 to 120 characters.');
    }
    if (cleanBody.length > 5000) {
      throw ArgumentError('Description cannot exceed 5000 characters.');
    }
    if (kind == ClassroomPostKind.announcement && cleanBody.isEmpty) {
      throw ArgumentError('Write a message for the announcement.');
    }

    final data = <String, dynamic>{
      'kind': kind.name,
      'title': cleanTitle,
      'body': cleanBody,
      'authorId': user.uid,
      'createdAt': FieldValue.serverTimestamp(),
    };
    if (linkUrl != null) data['linkUrl'] = linkUrl;
    if (linkUrl != null) data['category'] = category;
    final batch = _firestore.batch();
    batch.set(_posts(classroomId).doc(), data);
    batch.update(_firestore.collection('academicClassrooms').doc(classroomId), {
      'lastActivityAt': FieldValue.serverTimestamp(),
      'lastActivityTitle': cleanTitle,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }
}
