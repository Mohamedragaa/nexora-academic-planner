import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/student_course_session.dart';
import 'notification_service.dart';
import 'role_data_paths.dart';

class StudentCourseScheduleService {
  StudentCourseScheduleService({
    FirebaseAuth? auth,
  }) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  Stream<List<StudentCourseSession>> watchSessions() {
    final user = _auth.currentUser;
    if (user == null) {
      return Stream<List<StudentCourseSession>>.error(
        StateError('Please sign in to view your course schedule.'),
      );
    }

    return RoleDataPaths.coursesCollection(
      userId: user.uid,
      role: 'student',
    ).snapshots().map((snapshot) {
      final sessions = <StudentCourseSession>[];
      for (final document in snapshot.docs) {
        final data = document.data();
        final courseName = data['name'];
        final rawEntries = data['timetableEntries'];
        if (courseName is! String || rawEntries is! List) continue;

        for (final rawEntry in rawEntries) {
          if (rawEntry is! Map ||
              rawEntry['weekday'] is! int ||
              rawEntry['startMinutes'] is! int) {
            continue;
          }
          final weekday = rawEntry['weekday'] as int;
          final startMinutes = rawEntry['startMinutes'] as int;
          final endMinutes = rawEntry['endMinutes'] is int
              ? rawEntry['endMinutes'] as int
              : null;
          if (weekday < DateTime.monday ||
              weekday > DateTime.sunday ||
              startMinutes < 0 ||
              startMinutes >= 24 * 60 ||
              (endMinutes != null &&
                  (endMinutes <= startMinutes || endMinutes >= 24 * 60))) {
            continue;
          }
          sessions.add(
            StudentCourseSession.fromMap(
              courseId: document.id,
              courseName: courseName,
              data: Map<Object?, Object?>.from(rawEntry),
            ),
          );
        }
      }
      sessions.sort((a, b) {
        final dayOrder = a.weekday.compareTo(b.weekday);
        return dayOrder == 0
            ? a.startMinutes.compareTo(b.startMinutes)
            : dayOrder;
      });
      return sessions;
    });
  }

  Future<void> clearCourseSchedule(String courseId) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Please sign in again.');
    final course = RoleDataPaths.coursesCollection(
      userId: user.uid,
      role: 'student',
    ).doc(courseId);
    final snapshot = await course.get();
    final rawEntries = snapshot.data()?['timetableEntries'];
    final reminders = rawEntries is List
        ? rawEntries.whereType<Map>().where((entry) {
            final value = entry['reminderMinutesBefore'];
            return value is int &&
                value >= 0 &&
                entry['weekday'] is int &&
                entry['startMinutes'] is int;
          }).map((entry) {
            final session = StudentCourseSession.fromMap(
              courseId: courseId,
              courseName: snapshot.data()?['name'] is String
                  ? snapshot.data()!['name'] as String
                  : 'Course',
              data: Map<Object?, Object?>.from(entry),
            );
            return session.reminderId;
          }).toList(growable: false)
        : const <String>[];
    await course.update({
      'timetableEntries': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    for (final reminderId in reminders) {
      await NotificationService.instance
          .cancelStudentCourseSessionReminder(reminderId);
    }
  }

  Future<void> updateSession({
    required StudentCourseSession previous,
    required StudentCourseSession updated,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Please sign in again.');
    int? savedReminder;
    final course = _courseDocument(user.uid, previous.courseId);
    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final snapshot = await transaction.get(course);
      final rawEntries = snapshot.data()?['timetableEntries'];
      if (rawEntries is! List) throw StateError('The timetable has changed.');
      final entries = rawEntries
          .whereType<Map>()
          .map((entry) => Map<String, dynamic>.from(entry))
          .toList();
      final index =
          entries.indexWhere((entry) => _matchesSession(entry, previous));
      if (index < 0) throw StateError('This class session no longer exists.');
      final oldEntry = entries[index];
      savedReminder = oldEntry['reminderMinutesBefore'] is int
          ? oldEntry['reminderMinutesBefore'] as int
          : null;
      final updatedEntry = Map<String, dynamic>.from(updated.toMap());
      final reminder = updated.reminderMinutesBefore ?? savedReminder;
      if (reminder != null) updatedEntry['reminderMinutesBefore'] = reminder;
      entries[index] = updatedEntry;
      transaction.update(course, {
        'timetableEntries': entries,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });

    if (savedReminder != null && previous.reminderId != updated.reminderId) {
      await NotificationService.instance
          .cancelStudentCourseSessionReminder(previous.reminderId);
    }
    if (savedReminder != null) {
      await NotificationService.instance.scheduleWeeklyStudentCourseReminder(
        sessionId: updated.reminderId,
        courseName: updated.courseName,
        weekday: updated.weekday,
        startMinutes: updated.startMinutes,
        minutesBefore: savedReminder!,
      );
    }
  }

  Future<void> deleteSession(StudentCourseSession session) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Please sign in again.');
    int? savedReminder;
    final course = _courseDocument(user.uid, session.courseId);
    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final snapshot = await transaction.get(course);
      final rawEntries = snapshot.data()?['timetableEntries'];
      if (rawEntries is! List) throw StateError('The timetable has changed.');
      final entries = rawEntries
          .whereType<Map>()
          .map((entry) => Map<String, dynamic>.from(entry))
          .toList();
      final index =
          entries.indexWhere((entry) => _matchesSession(entry, session));
      if (index < 0) throw StateError('This class session no longer exists.');
      final removed = entries.removeAt(index);
      savedReminder = removed['reminderMinutesBefore'] is int
          ? removed['reminderMinutesBefore'] as int
          : null;
      transaction.update(course, {
        'timetableEntries': entries,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
    if (savedReminder != null) {
      await NotificationService.instance
          .cancelStudentCourseSessionReminder(session.reminderId);
    }
  }

  Future<void> setSessionReminder({
    required StudentCourseSession session,
    required int? minutesBefore,
  }) async {
    if (minutesBefore != null &&
        !const {0, 5, 10, 15, 30, 60}.contains(minutesBefore)) {
      throw ArgumentError.value(minutesBefore, 'minutesBefore');
    }
    final user = _auth.currentUser;
    if (user == null) throw StateError('Please sign in again.');
    final course = _courseDocument(user.uid, session.courseId);
    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final snapshot = await transaction.get(course);
      final rawEntries = snapshot.data()?['timetableEntries'];
      if (rawEntries is! List) throw StateError('The timetable has changed.');
      final entries = rawEntries
          .whereType<Map>()
          .map((entry) => Map<String, dynamic>.from(entry))
          .toList();
      final index =
          entries.indexWhere((entry) => _matchesSession(entry, session));
      if (index < 0) throw StateError('This class session no longer exists.');
      entries[index].remove('reminderMinutesBefore');
      if (minutesBefore != null) {
        entries[index]['reminderMinutesBefore'] = minutesBefore;
      }
      transaction.update(course, {
        'timetableEntries': entries,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
    if (minutesBefore == null) {
      await NotificationService.instance
          .cancelStudentCourseSessionReminder(session.reminderId);
      return;
    }
    await NotificationService.instance.scheduleWeeklyStudentCourseReminder(
      sessionId: session.reminderId,
      courseName: session.courseName,
      weekday: session.weekday,
      startMinutes: session.startMinutes,
      minutesBefore: minutesBefore,
    );
  }

  DocumentReference<Map<String, dynamic>> _courseDocument(
    String userId,
    String courseId,
  ) =>
      RoleDataPaths.coursesCollection(userId: userId, role: 'student')
          .doc(courseId);

  bool _matchesSession(
    Map<String, dynamic> entry,
    StudentCourseSession session,
  ) =>
      entry['weekday'] == session.weekday &&
      entry['startMinutes'] == session.startMinutes &&
      entry['endMinutes'] == session.endMinutes &&
      (entry['location'] ?? '').toString() == session.location;
}
