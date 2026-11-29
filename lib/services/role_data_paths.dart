import 'package:cloud_firestore/cloud_firestore.dart';

/// Centralizes Firestore paths for each StudyFlow role.
///
/// Existing shared collections are intentionally preserved:
/// users/{uid}/tasks
/// users/{uid}/courses
///
/// Role-specific data is stored under:
/// users/{uid}/roles/{role}/tasks
/// users/{uid}/roles/{role}/courses
/// users/{uid}/roles/{role}/courses/{courseId}/materials
/// Student weekly sessions are stored in the course document's timetableEntries field.
///
/// Teacher lesson schedules are stored separately:
/// users/{uid}/roles/teacher/lessons
class RoleDataPaths {
  RoleDataPaths._();

  static const Set<String> supportedRoles = {
    'student',
    'teacher',
    'personal',
  };

  /// Normalizes and validates the selected role.
  ///
  /// Throws [ArgumentError] for an unsupported role.
  static String normalizeRole(String role) {
    final normalized = role.trim().toLowerCase();

    if (!supportedRoles.contains(normalized)) {
      throw ArgumentError.value(
        role,
        'role',
        'Expected student, teacher, or personal.',
      );
    }

    return normalized;
  }

  /// Returns the signed-in user's document reference.
  ///
  /// Path: users/{uid}
  static DocumentReference<Map<String, dynamic>> userDocument({
    required String userId,
  }) {
    if (userId.trim().isEmpty) {
      throw ArgumentError.value(
        userId,
        'userId',
        'User ID cannot be empty.',
      );
    }

    return FirebaseFirestore.instance.collection('users').doc(userId);
  }

  /// Returns the document for a specific role.
  ///
  /// Path: users/{uid}/roles/{role}
  static DocumentReference<Map<String, dynamic>> roleDocument({
    required String userId,
    required String role,
  }) {
    return userDocument(userId: userId)
        .collection('roles')
        .doc(normalizeRole(role));
  }

  /// Returns the role-specific tasks collection.
  ///
  /// Path: users/{uid}/roles/{role}/tasks
  static CollectionReference<Map<String, dynamic>> tasksCollection({
    required String userId,
    required String role,
  }) {
    return roleDocument(
      userId: userId,
      role: role,
    ).collection('tasks');
  }

  /// Returns the role-specific courses collection.
  ///
  /// Path: users/{uid}/roles/{role}/courses
  static CollectionReference<Map<String, dynamic>> coursesCollection({
    required String userId,
    required String role,
  }) {
    return roleDocument(
      userId: userId,
      role: role,
    ).collection('courses');
  }

  /// Returns course PDF metadata.
  ///
  /// Path:
  /// users/{uid}/roles/{role}/courses/{courseId}/materials
  static CollectionReference<Map<String, dynamic>> courseMaterialsCollection({
    required String userId,
    required String role,
    required String courseId,
  }) {
    if (courseId.trim().isEmpty) {
      throw ArgumentError.value(
        courseId,
        'courseId',
        'Course ID cannot be empty.',
      );
    }

    return coursesCollection(
      userId: userId,
      role: role,
    ).doc(courseId).collection('materials');
  }

  /// Returns the teacher's lesson schedules collection.
  ///
  /// Path:
  /// users/{uid}/roles/teacher/lessons
  ///
  /// Lesson schedules are available only in the teacher experience.
  static CollectionReference<Map<String, dynamic>> lessonsCollection({
    required String userId,
    required String role,
  }) {
    final normalizedRole = normalizeRole(role);

    if (normalizedRole != 'teacher') {
      throw ArgumentError.value(
        role,
        'role',
        'Lesson schedules are available to the teacher experience only.',
      );
    }

    return roleDocument(
      userId: userId,
      role: normalizedRole,
    ).collection('lessons');
  }
}
