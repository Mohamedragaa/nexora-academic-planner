import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/lesson_schedule.dart';
import 'role_data_paths.dart';

/// Handles Firestore operations for the teacher's lesson schedules.
///
/// Responsibilities:
/// - Stream lessons belonging to the signed-in teacher.
/// - Read the teacher's available subjects.
/// - Create, update, and delete lessons.
/// - Validate lesson data before writing to Firestore.
///
/// Lesson records are stored independently from ordinary study tasks.
class LessonScheduleService {
  LessonScheduleService._();

  static final LessonScheduleService instance = LessonScheduleService._();

  static const Set<int> supportedReminderIntervals = {
    0,
    5,
    10,
    15,
    30,
    60,
  };

  /// Returns the currently authenticated user's ID.
  ///
  /// Throws [StateError] when nobody is signed in.
  String get _currentUserId {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw StateError(
        'You must be signed in to manage lesson schedules.',
      );
    }

    return user.uid;
  }

  /// Returns the teacher's lesson collection.
  ///
  /// Path:
  /// users/{uid}/roles/teacher/lessons
  CollectionReference<Map<String, dynamic>> _lessonsCollection({
    String role = 'teacher',
  }) {
    return RoleDataPaths.lessonsCollection(
      userId: _currentUserId,
      role: role,
    );
  }

  /// Returns the current teacher's subjects.
  ///
  /// Path:
  /// users/{uid}/roles/teacher/courses
  CollectionReference<Map<String, dynamic>> _coursesCollection({
    String role = 'teacher',
  }) {
    return RoleDataPaths.coursesCollection(
      userId: _currentUserId,
      role: role,
    );
  }

  /// Continuously observes the teacher's saved lessons.
  ///
  /// Lessons are sorted by their starting date and time.
  Stream<List<LessonSchedule>> watchLessons({
    String role = 'teacher',
  }) {
    return _lessonsCollection(role: role).snapshots().map((snapshot) {
      final lessons = snapshot.docs.map(LessonSchedule.fromDocument).toList();

      lessons.sort((first, second) {
        final dateComparison = first.startsAt.compareTo(second.startsAt);

        if (dateComparison != 0) {
          return dateComparison;
        }

        return first.title.toLowerCase().compareTo(second.title.toLowerCase());
      });

      return lessons;
    });
  }

  /// Loads the subjects that can be selected for a lesson.
  ///
  /// Returns an empty list when the teacher has no subjects.
  Future<List<LessonCourseOption>> getCourseOptions({
    String role = 'teacher',
  }) async {
    final snapshot = await _coursesCollection(
      role: role,
    ).get();

    final courses = <LessonCourseOption>[];

    for (final document in snapshot.docs) {
      final data = document.data();
      final name = (data['name'] ?? '').toString().trim();

      if (name.isEmpty) {
        continue;
      }

      courses.add(
        LessonCourseOption(
          id: document.id,
          name: name,
        ),
      );
    }

    courses.sort(
      (first, second) =>
          first.name.toLowerCase().compareTo(second.name.toLowerCase()),
    );

    return courses;
  }

  /// Creates a new lesson.
  ///
  /// Returns the newly created Firestore document ID.
  Future<String> addLesson({
    required LessonSchedule lesson,
    String role = 'teacher',
  }) async {
    _validateLesson(lesson);

    if (lesson.id.trim().isNotEmpty) {
      throw ArgumentError(
        'A new lesson must not already have a document ID.',
      );
    }

    final document = _lessonsCollection(
      role: role,
    ).doc();

    await document.set(
      lesson.toFirestore(isNew: true),
    );

    return document.id;
  }

  /// Updates an existing lesson.
  ///
  /// The original createdAt field is preserved.
  Future<void> updateLesson({
    required LessonSchedule lesson,
    String role = 'teacher',
  }) async {
    _validateLesson(lesson);

    final lessonId = lesson.id.trim();

    if (lessonId.isEmpty) {
      throw ArgumentError(
        'A lesson ID is required when updating a lesson.',
      );
    }

    final document = _lessonsCollection(
      role: role,
    ).doc(lessonId);

    // Use update instead of set so a missing lesson is not
    // accidentally recreated when editing an old record.
    await document.update(
      lesson.toFirestore(isNew: false),
    );
  }

  /// Deletes one lesson.
  ///
  /// The lesson ID must belong to the signed-in teacher's
  /// lesson collection.
  Future<void> deleteLesson({
    required String lessonId,
    String role = 'teacher',
  }) async {
    final normalizedId = lessonId.trim();

    if (normalizedId.isEmpty) {
      throw ArgumentError(
        'Lesson ID cannot be empty.',
      );
    }

    await _lessonsCollection(
      role: role,
    ).doc(normalizedId).delete();
  }

  /// Reads one lesson by its document ID.
  ///
  /// Returns null if the lesson no longer exists.
  Future<LessonSchedule?> getLesson({
    required String lessonId,
    String role = 'teacher',
  }) async {
    final normalizedId = lessonId.trim();

    if (normalizedId.isEmpty) {
      throw ArgumentError(
        'Lesson ID cannot be empty.',
      );
    }

    final document = await _lessonsCollection(
      role: role,
    ).doc(normalizedId).get();

    if (!document.exists) {
      return null;
    }

    final data = document.data();

    if (data == null) {
      return null;
    }

    final startsAt = _readDateTime(data['startsAt']);

    final endsAt = _readDateTime(data['endsAt']);

    if (startsAt == null || endsAt == null) {
      throw const FormatException(
        'The saved lesson contains invalid date information.',
      );
    }

    return LessonSchedule(
      id: document.id,
      title: _readString(
        data['title'],
        fallback: 'Untitled lesson',
      ),
      courseId: _readString(data['courseId']),
      courseName: _readString(data['courseName']),
      startsAt: startsAt,
      endsAt: endsAt,
      location: _readString(data['location']),
      onlineLink: _readString(data['onlineLink']),
      notes: _readString(data['notes']),
      reminderMinutesBefore: _readReminderMinutes(
        data['reminderMinutesBefore'],
      ),
    );
  }

  /// Validates the fields that are essential for a lesson.
  ///
  /// Validation happens before any Firestore write.
  void _validateLesson(LessonSchedule lesson) {
    if (lesson.title.trim().isEmpty) {
      throw ArgumentError(
        'The lesson title cannot be empty.',
      );
    }

    if (!lesson.endsAt.isAfter(lesson.startsAt)) {
      throw ArgumentError(
        'The lesson end time must be after its start time.',
      );
    }

    // A course ID and course name must either both be present
    // or both be empty.
    final hasCourseId = lesson.courseId.trim().isNotEmpty;
    final hasCourseName = lesson.courseName.trim().isNotEmpty;

    if (hasCourseId != hasCourseName) {
      throw ArgumentError(
        'The course ID and course name must be provided together.',
      );
    }

    final reminderMinutes = lesson.reminderMinutesBefore;

    if (reminderMinutes != null &&
        !supportedReminderIntervals.contains(reminderMinutes)) {
      throw ArgumentError(
        'Unsupported lesson reminder interval.',
      );
    }

    _validateOnlineLink(lesson.onlineLink);
  }

  /// Validates an optional online meeting URL.
  ///
  /// Empty links are allowed because lessons can take place
  /// in a physical classroom.
  void _validateOnlineLink(String value) {
    final link = value.trim();

    if (link.isEmpty) {
      return;
    }

    final uri = Uri.tryParse(link);

    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw ArgumentError(
        'Enter a valid online meeting link starting with http:// or https://.',
      );
    }
  }

  /// Safely reads Firestore date values.
  DateTime? _readDateTime(Object? value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    if (value is String) {
      return DateTime.tryParse(value);
    }

    return null;
  }

  /// Safely reads string fields.
  String _readString(
    Object? value, {
    String fallback = '',
  }) {
    return value is String ? value : fallback;
  }

  /// Rejects unsupported reminder values in saved data.
  int? _readReminderMinutes(Object? value) {
    if (value is! int) {
      return null;
    }

    if (!supportedReminderIntervals.contains(value)) {
      return null;
    }

    return value;
  }
}
