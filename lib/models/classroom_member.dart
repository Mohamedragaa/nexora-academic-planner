import 'package:cloud_firestore/cloud_firestore.dart';

class ClassroomMember {
  const ClassroomMember({
    required this.userId,
    required this.role,
    required this.status,
    required this.displayName,
    required this.joinedAt,
  });

  final String userId;
  final String role;
  final String status;
  final String displayName;
  final DateTime? joinedAt;

  bool get isOwner => role == 'owner';

  factory ClassroomMember.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data() ?? const <String, dynamic>{};
    final timestamp = data['joinedAt'];
    return ClassroomMember(
      userId: data['userId'] is String ? data['userId'] as String : document.id,
      role: data['role'] is String ? data['role'] as String : 'student',
      status: data['status'] is String ? data['status'] as String : 'active',
      displayName:
          data['displayName'] is String ? data['displayName'] as String : '',
      joinedAt: timestamp is Timestamp ? timestamp.toDate() : null,
    );
  }
}
