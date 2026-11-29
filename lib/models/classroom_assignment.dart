import 'package:cloud_firestore/cloud_firestore.dart';

class ClassroomAssignment {
  const ClassroomAssignment({
    required this.id,
    required this.title,
    required this.description,
    required this.ownerId,
    required this.dueAt,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String description;
  final String ownerId;
  final DateTime dueAt;
  final DateTime? createdAt;

  factory ClassroomAssignment.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data() ?? const <String, dynamic>{};
    final dueAt = data['dueAt'];
    final createdAt = data['createdAt'];
    return ClassroomAssignment(
      id: document.id,
      title: data['title'] is String ? data['title'] as String : 'Assignment',
      description: data['description'] is String
          ? data['description'] as String
          : '',
      ownerId: data['ownerId'] is String ? data['ownerId'] as String : '',
      dueAt: dueAt is Timestamp ? dueAt.toDate() : DateTime.now(),
      createdAt: createdAt is Timestamp ? createdAt.toDate() : null,
    );
  }
}

class ClassroomSubmission {
  const ClassroomSubmission({
    required this.userId,
    required this.responseText,
    required this.linkUrl,
    required this.fileId,
    required this.fileName,
    required this.submittedAt,
    required this.grade,
    required this.feedback,
    required this.graded,
  });

  final String userId;
  final String responseText;
  final String linkUrl;
  final String fileId;
  final String fileName;
  final DateTime? submittedAt;
  final double? grade;
  final String feedback;
  final bool graded;

  factory ClassroomSubmission.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data() ?? const <String, dynamic>{};
    final timestamp = data['submittedAt'];
    final rawGrade = data['grade'];
    return ClassroomSubmission(
      userId: data['userId'] is String ? data['userId'] as String : document.id,
      responseText:
          data['responseText'] is String ? data['responseText'] as String : '',
      linkUrl: data['linkUrl'] is String ? data['linkUrl'] as String : '',
      fileId: data['fileId'] is String ? data['fileId'] as String : '',
      fileName: data['fileName'] is String ? data['fileName'] as String : '',
      submittedAt: timestamp is Timestamp ? timestamp.toDate() : null,
      grade: rawGrade is num ? rawGrade.toDouble() : null,
      feedback: data['feedback'] is String ? data['feedback'] as String : '',
      graded: data['status'] == 'graded',
    );
  }
}
