import 'package:cloud_firestore/cloud_firestore.dart';

class PendingTeacherApplication {
  const PendingTeacherApplication({
    required this.uid,
    required this.email,
    required this.displayName,
    this.createdAt,
  });

  final String uid;
  final String email;
  final String displayName;
  final DateTime? createdAt;

  factory PendingTeacherApplication.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data() ?? const <String, dynamic>{};
    final createdAtValue = data['createdAt'];
    return PendingTeacherApplication(
      uid: document.id,
      email: data['email'] is String ? data['email'] as String : '',
      displayName:
          data['displayName'] is String ? data['displayName'] as String : '',
      createdAt: createdAtValue is Timestamp ? createdAtValue.toDate() : null,
    );
  }
}

/// Admin approval uses Firestore Rules and the trusted `admin` custom claim.
/// No callable Cloud Functions deployment is needed on the Spark plan.
class TeacherApprovalAdminService {
  TeacherApprovalAdminService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Future<List<PendingTeacherApplication>> listPendingTeachers() async {
    final snapshot = await _firestore
        .collection('users')
        .where('userType', isEqualTo: 'teacher')
        .where('teacherStatus', isEqualTo: 'pending')
        .get();

    return snapshot.docs
        .map(PendingTeacherApplication.fromDocument)
        .toList(growable: false);
  }

  Future<void> setTeacherStatus({
    required String uid,
    required String status,
    String note = '',
  }) async {
    if (!const {'approved', 'rejected'}.contains(status)) {
      throw ArgumentError.value(
          status, 'status', 'Unsupported teacher status.');
    }
    if (uid.trim().isEmpty) {
      throw ArgumentError.value(uid, 'uid', 'Teacher UID cannot be empty.');
    }

    await _firestore.collection('users').doc(uid).update({
      'teacherStatus': status,
    });
  }
}
