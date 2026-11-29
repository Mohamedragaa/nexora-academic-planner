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
    this.currentJoinCode = '',
    this.lastActivityAt,
    this.lastSeenAt,
  });

  final String id;
  final String name;
  final String subject;
  final String description;
  final String ownerId;
  final String status;
  final DateTime? createdAt;
  final String currentJoinCode;
  final DateTime? lastActivityAt;
  final DateTime? lastSeenAt;

  bool get isActive => status == 'active';
  bool get hasUnreadUpdate => lastActivityAt != null &&
      (lastSeenAt == null || lastActivityAt!.isAfter(lastSeenAt!));

  factory AcademicClassroom.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
    {Map<String, dynamic> membershipData = const <String, dynamic>{},}) {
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
      currentJoinCode: _string(membershipData['currentJoinCode']),
      lastActivityAt: data['lastActivityAt'] is Timestamp
          ? (data['lastActivityAt'] as Timestamp).toDate()
          : null,
      lastSeenAt: membershipData['lastSeenAt'] is Timestamp
          ? (membershipData['lastSeenAt'] as Timestamp).toDate()
          : null,
    );
  }

  static String _string(Object? value, {String fallback = ''}) =>
      value is String ? value : fallback;
}
