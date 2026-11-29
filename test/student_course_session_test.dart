import 'package:flutter_test/flutter_test.dart';
import 'package:student_academic_planner/models/student_course_session.dart';

void main() {
  group('StudentCourseSession.parseWeekday', () {
    test('accepts English abbreviations and full names', () {
      expect(StudentCourseSession.parseWeekday(' Mon. '), 1);
      expect(StudentCourseSession.parseWeekday('Thursday'), 4);
      expect(StudentCourseSession.parseWeekday('SUN'), 7);
    });

    test('accepts Arabic weekday names and rejects unknown values', () {
      expect(StudentCourseSession.parseWeekday('الأربعاء'), 3);
      expect(StudentCourseSession.parseWeekday('الاحد'), 7);
      expect(StudentCourseSession.parseWeekday('Funday'), isNull);
    });
  });

  group('StudentCourseSession.parseTime', () {
    test('parses 24-hour and 12-hour values', () {
      expect(StudentCourseSession.parseTime('09:30'), 570);
      expect(StudentCourseSession.parseTime('12:00 am'), 0);
      expect(StudentCourseSession.parseTime('12:30 PM'), 750);
      expect(StudentCourseSession.parseTime('7:05 pm'), 1145);
    });

    test('normalizes Arabic digits and meridiem markers', () {
      expect(StudentCourseSession.parseTime('١٢:٣٠ م'), 750);
      expect(StudentCourseSession.parseTime('۹:۰۵ ص'), 545);
    });

    test('rejects invalid hours, minutes, and formats', () {
      expect(StudentCourseSession.parseTime('24:00'), isNull);
      expect(StudentCourseSession.parseTime('9:60'), isNull);
      expect(StudentCourseSession.parseTime('0 pm'), isNull);
      expect(StudentCourseSession.parseTime('not a time'), isNull);
    });
  });

  test('session data round-trips without dropping reminder metadata', () {
    const session = StudentCourseSession(
      courseId: 'course-123',
      courseName: 'Physics',
      weekday: 2,
      startMinutes: 570,
      endMinutes: 620,
      location: 'Room 4',
      reminderMinutesBefore: 15,
    );

    final restored = StudentCourseSession.fromMap(
      courseId: session.courseId,
      courseName: session.courseName,
      data: session.toMap(),
    );

    expect(restored.weekday, session.weekday);
    expect(restored.startMinutes, session.startMinutes);
    expect(restored.endMinutes, session.endMinutes);
    expect(restored.location, session.location);
    expect(restored.reminderMinutesBefore, session.reminderMinutesBefore);
    expect(restored.reminderId, session.reminderId);
  });
}
