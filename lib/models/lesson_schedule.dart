import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents a scheduled lesson in the teacher workspace.
///
/// Lessons are stored separately from ordinary StudyFlow tasks.
/// Each lesson can be connected to a subject and can have its own reminder.
class LessonSchedule {
  const LessonSchedule({
    this.id = '',
    required this.title,
    this.courseId = '',
    this.courseName = '',
    required this.startsAt,
    required this.endsAt,
    this.location = '',
    this.onlineLink = '',
    this.notes = '',
    this.reminderMinutesBefore,
  });

  /// Firestore document ID.
  ///
  /// An empty ID means the lesson has not been saved yet.
  final String id;

  /// Lesson title.
  final String title;

  /// ID of the associated teacher subject.
  final String courseId;

  /// Subject name displayed in the interface.
  final String courseName;

  /// Lesson start date and time.
  final DateTime startsAt;

  /// Lesson end date and time.
  final DateTime endsAt;

  /// Physical classroom or location.
  final String location;

  /// Online meeting URL.
  final String onlineLink;

  /// Preparation notes for the teacher.
  final String notes;

  /// Number of minutes before the lesson to send a reminder.
  ///
  /// Null means that reminders are disabled.
  /// Zero means that the reminder is scheduled at the lesson start time.
  final int? reminderMinutesBefore;

  /// Calculates the actual reminder date and time.
  DateTime? get reminderAt {
    final minutes = reminderMinutesBefore;

    if (minutes == null) {
      return null;
    }

    return startsAt.subtract(Duration(minutes: minutes));
  }

  /// Returns the lesson duration.
  Duration get duration => endsAt.difference(startsAt);

  /// Returns whether the lesson has started.
  bool get hasStarted => !startsAt.isAfter(DateTime.now());

  /// Returns whether the lesson has ended.
  bool get hasEnded => !endsAt.isAfter(DateTime.now());

  /// Returns whether the lesson is happening now.
  bool get isInProgress {
    final now = DateTime.now();

    return !startsAt.isAfter(now) && endsAt.isAfter(now);
  }

  /// Creates a copy while preserving unchanged values.
  ///
  /// Use [clearReminder] to explicitly remove a configured reminder.
  LessonSchedule copyWith({
    String? id,
    String? title,
    String? courseId,
    String? courseName,
    DateTime? startsAt,
    DateTime? endsAt,
    String? location,
    String? onlineLink,
    String? notes,
    int? reminderMinutesBefore,
    bool clearReminder = false,
  }) {
    return LessonSchedule(
      id: id ?? this.id,
      title: title ?? this.title,
      courseId: courseId ?? this.courseId,
      courseName: courseName ?? this.courseName,
      startsAt: startsAt ?? this.startsAt,
      endsAt: endsAt ?? this.endsAt,
      location: location ?? this.location,
      onlineLink: onlineLink ?? this.onlineLink,
      notes: notes ?? this.notes,
      reminderMinutesBefore: clearReminder
          ? null
          : reminderMinutesBefore ?? this.reminderMinutesBefore,
    );
  }

  /// Creates a lesson from its Firestore document.
  factory LessonSchedule.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();

    final startsAt = _readDateTime(data['startsAt']) ?? DateTime.now();

    final endsAt =
        _readDateTime(data['endsAt']) ?? startsAt.add(const Duration(hours: 1));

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

  /// Converts the lesson to a Firestore-compatible map.
  ///
  /// The service decides whether this is a new lesson or an update.
  /// Existing createdAt values are preserved when editing a lesson.
  Map<String, dynamic> toFirestore({
    required bool isNew,
  }) {
    return {
      'title': title.trim(),
      'courseId': courseId.trim(),
      'courseName': courseName.trim(),
      'startsAt': Timestamp.fromDate(startsAt),
      'endsAt': Timestamp.fromDate(endsAt),
      'location': location.trim(),
      'onlineLink': onlineLink.trim(),
      'notes': notes.trim(),
      'reminderMinutesBefore': reminderMinutesBefore,
      if (isNew) 'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  /// Reads text safely from Firestore.
  static String _readString(
    Object? value, {
    String fallback = '',
  }) {
    return value is String ? value : fallback;
  }

  /// Supports Firestore timestamps and compatible legacy date formats.
  static DateTime? _readDateTime(Object? value) {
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

  /// Accepts only the reminder intervals supported by StudyFlow.
  static int? _readReminderMinutes(Object? value) {
    if (value is! int) {
      return null;
    }

    const validValues = {0, 5, 10, 15, 30, 60};

    return validValues.contains(value) ? value : null;
  }
}

/// Represents a subject option in the lesson form.
class LessonCourseOption {
  const LessonCourseOption({
    required this.id,
    required this.name,
  });

  /// Stable Firestore subject ID.
  final String id;

  /// Subject name displayed to the teacher.
  final String name;
}
