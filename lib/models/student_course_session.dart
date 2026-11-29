import 'dart:convert';

class StudentCourseSession {
  const StudentCourseSession({
    required this.courseId,
    required this.courseName,
    required this.weekday,
    required this.startMinutes,
    this.endMinutes,
    this.location = '',
    this.reminderMinutesBefore,
  });

  final String courseId;
  final String courseName;

  /// ISO weekday: Monday = 1 through Sunday = 7.
  final int weekday;
  final int startMinutes;
  final int? endMinutes;
  final String location;
  final int? reminderMinutesBefore;

  String get reminderId =>
      jsonEncode([courseId, weekday, startMinutes, endMinutes, location]);

  static int? parseWeekday(String raw) {
    final day = raw.trim().toLowerCase().replaceAll('.', '');
    const weekdays = <String, int>{
      'mon': 1,
      'monday': 1,
      'tue': 2,
      'tues': 2,
      'tuesday': 2,
      'wed': 3,
      'wednesday': 3,
      'thu': 4,
      'thur': 4,
      'thurs': 4,
      'thursday': 4,
      'fri': 5,
      'friday': 5,
      'sat': 6,
      'saturday': 6,
      'sun': 7,
      'sunday': 7,
      'الاثنين': 1,
      'الإثنين': 1,
      'الثلاثاء': 2,
      'الأربعاء': 3,
      'الاربعاء': 3,
      'الخميس': 4,
      'الجمعة': 5,
      'السبت': 6,
      'الأحد': 7,
      'الاحد': 7,
    };
    return weekdays[day];
  }

  static int? parseTime(String raw) {
    final normalizedDigits = raw.replaceAllMapped(
      RegExp(r'[٠-٩۰-۹]'),
      (match) {
        final code = match.group(0)!.codeUnitAt(0);
        final zero = code >= 0x06F0 ? 0x06F0 : 0x0660;
        return String.fromCharCode(0x30 + code - zero);
      },
    );
    final value = normalizedDigits.trim().toLowerCase().replaceAll('.', '');
    final match =
        RegExp(r'^(\d{1,2})(?::(\d{2}))?\s*(am|pm|ص|م)?$').firstMatch(value);
    if (match == null) return null;

    var hour = int.tryParse(match.group(1)!);
    final minute = int.tryParse(match.group(2) ?? '0');
    final meridiem = match.group(3);
    if (hour == null || minute == null || minute > 59) return null;

    if (meridiem == 'am' ||
        meridiem == 'pm' ||
        meridiem == 'ص' ||
        meridiem == 'م') {
      if (hour < 1 || hour > 12) return null;
      if (hour == 12) hour = 0;
      if (meridiem == 'pm' || meridiem == 'م') hour += 12;
    } else if (hour > 23) {
      return null;
    }

    return hour * 60 + minute;
  }

  Map<String, Object?> toMap() => {
        'weekday': weekday,
        'startMinutes': startMinutes,
        if (endMinutes != null) 'endMinutes': endMinutes,
        'location': location,
        if (reminderMinutesBefore != null)
          'reminderMinutesBefore': reminderMinutesBefore,
      };

  factory StudentCourseSession.fromMap({
    required String courseId,
    required String courseName,
    required Map<Object?, Object?> data,
  }) {
    return StudentCourseSession(
      courseId: courseId,
      courseName: courseName,
      weekday: data['weekday'] as int,
      startMinutes: data['startMinutes'] as int,
      endMinutes: data['endMinutes'] is int ? data['endMinutes'] as int : null,
      location: data['location'] is String ? data['location'] as String : '',
      reminderMinutesBefore: data['reminderMinutesBefore'] is int
          ? data['reminderMinutesBefore'] as int
          : null,
    );
  }
}
