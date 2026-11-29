import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents an official teacher-led Nexora classroom.
class AcademicClassroom {
  const AcademicClassroom({
    required this.id,
    required this.name,
    required this.subject,
    required this.description,
    required this.ownerId,
    required this.status,
    this.createdAt,
  });

  final String id;
  final String name;
  final String subject;
  final String description;
  final String ownerId;
  final String status;
  final DateTime? createdAt;

  bool get isActive => status == 'active';

  factory AcademicClassroom.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data() ?? const <String, dynamic>{};
    final rawCreatedAt = data['createdAt'];

    return AcademicClassroom(
      id: document.id,
      name: _string(data['name'], fallback: 'Untitled classroom'),
      subject: _string(data['subject']),
      description: _string(data['description']),
      ownerId: _string(data['ownerId']),
      status: _string(data['status'], fallback: 'active'),
      createdAt: rawCreatedAt is Timestamp ? rawCreatedAt.toDate() : null,
    );
  }

  static String _string(Object? value, {String fallback = ''}) =>
      value is String ? value : fallback;
}
