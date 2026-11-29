import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Manages Nexora notifications:
/// - Task reminders.
/// - Teacher lesson reminders.
/// - Daily morning planning reminder.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  static const int _morningSummaryNotificationId = 2147483000;

  static const String _taskRemindersEnabledKey =
      'studyflow.task_reminders_enabled';

  static const String _morningSummaryEnabledKey =
      'studyflow.morning_summary_enabled';

  static const String _morningSummaryHourKey = 'studyflow.morning_summary_hour';

  static const String _morningSummaryMinuteKey =
      'studyflow.morning_summary_minute';

  static const String _lessonNotificationIdsKey =
      'studyflow.lesson_notification_ids';

  static const Set<int> _supportedLessonReminderIntervals = {
    0,
    5,
    10,
    15,
    30,
    60,
  };

  // Task IDs occupy the lower half of the available positive ID range.
  // Lesson IDs occupy a separate range to avoid collisions with task IDs.
  static const int _firstLessonNotificationId = 0x40000000;

  static const int _lastLessonNotificationId =
      _morningSummaryNotificationId - 2;

  static const int _lessonNotificationIdRange =
      _lastLessonNotificationId - _firstLessonNotificationId + 1;

  bool _initialized = false;
  bool _isInitializing = false;

  bool get _isSupportedPlatform {
    return !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
  }

  /// Initialize notifications and the local time zone.
  Future<void> initialize() async {
    if (!_isSupportedPlatform || _initialized || _isInitializing) {
      return;
    }

    _isInitializing = true;

    try {
      tz_data.initializeTimeZones();

      final localTimeZone = await FlutterTimezone.getLocalTimezone();

      tz.setLocalLocation(
        tz.getLocation(localTimeZone.identifier),
      );

      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );

      const iosSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );

      const settings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      );

      await _notifications.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: _onNotificationResponse,
      );

      _initialized = true;

      final preferences = await SharedPreferences.getInstance();

      final morningEnabled =
          preferences.getBool(_morningSummaryEnabledKey) ?? true;

      final hour = preferences.getInt(_morningSummaryHourKey) ?? 8;
      final minute = preferences.getInt(_morningSummaryMinuteKey) ?? 0;

      if (morningEnabled) {
        await _scheduleMorningSummary(
          hour: hour,
          minute: minute,
        );
      }

      debugPrint('[NOTIFICATIONS] Initialised successfully.');
    } catch (error, stackTrace) {
      debugPrint('[NOTIFICATIONS] Initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      _isInitializing = false;
    }
  }

  /// Request notification permission and, when needed,
  /// request access to schedule exact alarms.
  Future<bool> requestPermission() async {
    await initialize();

    if (!_initialized) {
      return false;
    }

    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _notifications.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

        if (android == null) {
          debugPrint(
            '[NOTIFICATIONS] Android notification plugin unavailable.',
          );
          return false;
        }

        final notificationResult =
            await android.requestNotificationsPermission();

        if (notificationResult != true) {
          debugPrint(
            '[NOTIFICATIONS] Notification permission not granted.',
          );
          return false;
        }

        var exactAllowed =
            await android.canScheduleExactNotifications() ?? false;

        debugPrint(
          '[NOTIFICATIONS] Exact alarms allowed: $exactAllowed',
        );

        if (!exactAllowed) {
          debugPrint(
            '[NOTIFICATIONS] Requesting exact alarm permission...',
          );

          final requestResult = await android.requestExactAlarmsPermission();

          exactAllowed = await android.canScheduleExactNotifications() ??
              (requestResult ?? false);

          debugPrint(
            '[NOTIFICATIONS] Exact alarms allowed after request: '
            '$exactAllowed',
          );
        }

        // Notifications remain available using inexact scheduling
        // if Android does not grant exact-alarm access.
        return true;
      }

      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final result = await _notifications
            .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin>()
            ?.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            );

        return result ?? false;
      }

      return false;
    } catch (error, stackTrace) {
      debugPrint('[NOTIFICATIONS] Permission request failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      return false;
    }
  }

  // --------------------------------------------------
  // TASK REMINDERS
  // Existing task reminder behavior is preserved.
  // --------------------------------------------------

  Future<bool> getTaskRemindersEnabled() async {
    final preferences = await SharedPreferences.getInstance();

    return preferences.getBool(_taskRemindersEnabledKey) ?? true;
  }

  Future<void> setTaskRemindersEnabled(bool enabled) async {
    final preferences = await SharedPreferences.getInstance();

    await preferences.setBool(
      _taskRemindersEnabledKey,
      enabled,
    );

    await initialize();

    if (!_initialized || enabled) {
      return;
    }

    try {
      final pending = await _notifications.pendingNotificationRequests();

      for (final notification in pending) {
        // Only cancel task notifications.
        // Lesson and morning reminders are not affected.
        if (notification.payload?.startsWith('task:') == true) {
          await _notifications.cancel(id: notification.id);
        }
      }
    } catch (error, stackTrace) {
      debugPrint('[NOTIFICATIONS] Could not cancel reminders: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  /// Schedule a reminder for an existing Nexora task.
  Future<void> scheduleTaskReminder({
    required String taskId,
    required String taskTitle,
    required DateTime reminderAt,
  }) async {
    await initialize();

    if (!_initialized) {
      throw StateError('Notification service is not initialized.');
    }

    if (taskId.trim().isEmpty) {
      throw ArgumentError('Task ID cannot be empty.');
    }

    final enabled = await getTaskRemindersEnabled();

    if (!enabled) {
      await cancelTaskReminder(taskId);

      debugPrint('[NOTIFICATIONS] Task reminders are disabled.');
      return;
    }

    if (!reminderAt.isAfter(DateTime.now())) {
      await cancelTaskReminder(taskId);

      debugPrint('[NOTIFICATIONS] Reminder time has already passed.');
      return;
    }

    try {
      final notificationId = _taskNotificationId(taskId);

      final scheduledDate = tz.TZDateTime.from(
        reminderAt,
        tz.local,
      );

      var scheduleMode = AndroidScheduleMode.inexactAllowWhileIdle;

      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _notifications.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

        final exactAllowed =
            await android?.canScheduleExactNotifications() ?? false;

        if (exactAllowed) {
          scheduleMode = AndroidScheduleMode.exactAllowWhileIdle;
        } else {
          debugPrint(
            '[NOTIFICATIONS] Exact alarms are unavailable. '
            'Using inexact scheduling; delivery may be delayed.',
          );
        }
      }

      await _notifications.zonedSchedule(
        id: notificationId,
        title: 'Nexora task reminder',
        body: taskTitle.trim().isEmpty
            ? 'You have a task to review.'
            : taskTitle.trim(),
        scheduledDate: scheduledDate,
        notificationDetails: _notificationDetails,
        androidScheduleMode: scheduleMode,
        payload: 'task:$taskId',
      );

      final pending = await _notifications.pendingNotificationRequests();

      final wasQueued = pending.any(
        (request) => request.id == notificationId,
      );

      if (!wasQueued) {
        throw StateError(
          'The notification plugin did not report reminder '
          '$notificationId as pending.',
        );
      }

      debugPrint(
        '[NOTIFICATIONS] Task reminder queued: '
        'id=$notificationId, '
        'at=$scheduledDate, '
        'mode=$scheduleMode, '
        'pending=${pending.length}',
      );
    } catch (error, stackTrace) {
      debugPrint(
        '[NOTIFICATIONS] Scheduling failed for task $taskId: $error',
      );
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  /// Cancel the notification belonging to one task.
  Future<void> cancelTaskReminder(String taskId) async {
    await initialize();

    if (!_initialized || taskId.trim().isEmpty) {
      return;
    }

    try {
      await _notifications.cancel(
        id: _taskNotificationId(taskId),
      );
    } catch (error, stackTrace) {
      debugPrint('[NOTIFICATIONS] Cancellation failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  /// Schedule a local reminder relative to a classroom assignment deadline.
  Future<void> scheduleClassroomAssignmentReminder({
    required String classroomId,
    required String assignmentId,
    required String title,
    required DateTime dueAt,
    required int minutesBefore,
  }) async {
    await initialize();
    if (!_initialized) {
      throw StateError('Notifications are unavailable on this device.');
    }
    if (![30, 60, 1440].contains(minutesBefore)) {
      throw ArgumentError.value(minutesBefore, 'minutesBefore');
    }
    final reminderAt = dueAt.subtract(Duration(minutes: minutesBefore));
    if (!reminderAt.isAfter(DateTime.now())) {
      throw StateError('There is not enough time for that reminder.');
    }
    final userId = FirebaseAuth.instance.currentUser?.uid ?? 'signed-out';
    final key = 'classroom-assignment:$userId:$classroomId:$assignmentId';
    final id = await _lessonNotificationId(key);
    final scheduledDate = tz.TZDateTime.from(reminderAt, tz.local);
    var scheduleMode = AndroidScheduleMode.inexactAllowWhileIdle;
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _notifications.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (await android?.canScheduleExactNotifications() ?? false) {
        scheduleMode = AndroidScheduleMode.exactAllowWhileIdle;
      }
    }
    final offsetLabel = switch (minutesBefore) {
      1440 => 'tomorrow',
      60 => 'in 1 hour',
      _ => 'in 30 minutes',
    };
    await _notifications.zonedSchedule(
      id: id,
      title: 'Nexora assignment reminder',
      body: '${title.trim()} is due $offsetLabel.',
      scheduledDate: scheduledDate,
      notificationDetails: _notificationDetails,
      androidScheduleMode: scheduleMode,
      payload: 'classroom-assignment:$classroomId:$assignmentId',
    );
  }

  Future<void> cancelClassroomAssignmentReminder({
    required String classroomId,
    required String assignmentId,
  }) async {
    await initialize();
    final userId = FirebaseAuth.instance.currentUser?.uid ?? 'signed-out';
    final key = 'classroom-assignment:$userId:$classroomId:$assignmentId';
    final id = await _lessonNotificationId(key);
    if (_initialized) await _notifications.cancel(id: id);
  }

  // --------------------------------------------------
  // TEACHER LESSON REMINDERS
  // --------------------------------------------------

  /// Schedules a repeating student class reminder for the same weekday/time.
  ///
  /// [minutesBefore] supports 0, 5, 10, 15, 30, or 60 minutes.
  Future<void> scheduleWeeklyStudentCourseReminder({
    required String sessionId,
    required String courseName,
    required int weekday,
    required int startMinutes,
    required int minutesBefore,
  }) async {
    await initialize();
    if (!_initialized) {
      throw StateError('Notifications are unavailable on this device.');
    }
    if (sessionId.trim().isEmpty || weekday < 1 || weekday > 7) {
      throw ArgumentError('A valid class session is required.');
    }
    if (startMinutes < 0 || startMinutes >= 24 * 60) {
      throw ArgumentError.value(startMinutes, 'startMinutes');
    }
    if (!_supportedLessonReminderIntervals.contains(minutesBefore)) {
      throw ArgumentError.value(minutesBefore, 'minutesBefore');
    }

    var reminderWeekday = weekday;
    var reminderMinuteOfDay = startMinutes - minutesBefore;
    while (reminderMinuteOfDay < 0) {
      reminderMinuteOfDay += 24 * 60;
      reminderWeekday = reminderWeekday == DateTime.monday
          ? DateTime.sunday
          : reminderWeekday - 1;
    }

    final now = DateTime.now();
    final daysUntilReminder = (reminderWeekday - now.weekday + 7) % 7;
    var nextReminder = DateTime(
      now.year,
      now.month,
      now.day + daysUntilReminder,
      reminderMinuteOfDay ~/ 60,
      reminderMinuteOfDay % 60,
    );
    if (!nextReminder.isAfter(now)) {
      nextReminder = nextReminder.add(const Duration(days: 7));
    }

    final lessonId = 'student-course-session:$sessionId';
    final notificationId = await _lessonNotificationId(lessonId);
    final scheduledDate = tz.TZDateTime.from(nextReminder, tz.local);
    var scheduleMode = AndroidScheduleMode.inexactAllowWhileIdle;
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _notifications.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (await android?.canScheduleExactNotifications() ?? false) {
        scheduleMode = AndroidScheduleMode.exactAllowWhileIdle;
      }
    }
    final title = courseName.trim().isEmpty ? 'your class' : courseName.trim();
    final body = minutesBefore == 0
        ? '$title starts now.'
        : '$title starts in $minutesBefore '
            '${minutesBefore == 1 ? 'minute' : 'minutes'}.';
    await _notifications.zonedSchedule(
      id: notificationId,
      title: 'Nexora class reminder',
      body: body,
      scheduledDate: scheduledDate,
      notificationDetails: _notificationDetails,
      androidScheduleMode: scheduleMode,
      payload: 'student-course-session:$sessionId',
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
    );
  }

  Future<void> cancelStudentCourseSessionReminder(String sessionId) async {
    if (sessionId.trim().isEmpty) return;
    await cancelLessonReminder(
      'student-course-session:$sessionId',
      forgetMapping: true,
    );
  }

  /// Schedule a notification for a teacher lesson.
  ///
  /// [minutesBefore] must be one of:
  /// 0, 5, 10, 15, 30, or 60.
  ///
  /// A value of 0 schedules the notification at lesson start.
  Future<void> scheduleLessonReminder({
    required String lessonId,
    required String lessonTitle,
    required DateTime lessonStartsAt,
    required int minutesBefore,
  }) async {
    await initialize();

    if (!_initialized) {
      throw StateError('Notification service is not initialized.');
    }

    if (lessonId.trim().isEmpty) {
      throw ArgumentError('Lesson ID cannot be empty.');
    }

    if (!_supportedLessonReminderIntervals.contains(minutesBefore)) {
      throw ArgumentError.value(
        minutesBefore,
        'minutesBefore',
        'Unsupported lesson reminder interval.',
      );
    }

    final reminderAt = lessonStartsAt.subtract(
      Duration(minutes: minutesBefore),
    );

    if (!reminderAt.isAfter(DateTime.now())) {
      await cancelLessonReminder(lessonId);

      debugPrint(
        '[NOTIFICATIONS] Lesson reminder time has already passed.',
      );

      return;
    }

    try {
      final notificationId = await _lessonNotificationId(lessonId);

      final scheduledDate = tz.TZDateTime.from(
        reminderAt,
        tz.local,
      );

      var scheduleMode = AndroidScheduleMode.inexactAllowWhileIdle;

      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _notifications.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

        final exactAllowed =
            await android?.canScheduleExactNotifications() ?? false;

        if (exactAllowed) {
          scheduleMode = AndroidScheduleMode.exactAllowWhileIdle;
        } else {
          debugPrint(
            '[NOTIFICATIONS] Exact alarms are unavailable for lesson '
            'reminders. Using inexact scheduling.',
          );
        }
      }

      final title =
          lessonTitle.trim().isEmpty ? 'your lesson' : lessonTitle.trim();

      final body = minutesBefore == 0
          ? '$title starts now.'
          : '$title starts in $minutesBefore '
              '${minutesBefore == 1 ? 'minute' : 'minutes'}.';

      await _notifications.zonedSchedule(
        id: notificationId,
        title: 'Nexora lesson reminder',
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: _notificationDetails,
        androidScheduleMode: scheduleMode,
        payload: 'lesson:$lessonId',
      );

      final pending = await _notifications.pendingNotificationRequests();

      final wasQueued = pending.any(
        (request) => request.id == notificationId,
      );

      if (!wasQueued) {
        throw StateError(
          'The notification plugin did not report lesson reminder '
          '$notificationId as pending.',
        );
      }

      debugPrint(
        '[NOTIFICATIONS] Lesson reminder queued: '
        'id=$notificationId, '
        'at=$scheduledDate, '
        'mode=$scheduleMode, '
        'pending=${pending.length}',
      );
    } catch (error, stackTrace) {
      debugPrint(
        '[NOTIFICATIONS] Scheduling failed for lesson $lessonId: $error',
      );
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  /// Cancel one teacher lesson reminder.
  ///
  /// Set [forgetMapping] to true when the lesson is permanently deleted.
  Future<void> cancelLessonReminder(
    String lessonId, {
    bool forgetMapping = false,
  }) async {
    if (lessonId.trim().isEmpty) {
      return;
    }

    await initialize();

    try {
      final notificationId = await _lessonNotificationId(lessonId);

      if (_initialized) {
        await _notifications.cancel(id: notificationId);
      }

      if (forgetMapping) {
        final preferences = await SharedPreferences.getInstance();
        final mappings = _readLessonNotificationIds(
          preferences.getString(_lessonNotificationIdsKey),
        );

        mappings.remove(_lessonNotificationKey(lessonId));

        await preferences.setString(
          _lessonNotificationIdsKey,
          jsonEncode(mappings),
        );
      }

      debugPrint(
        '[NOTIFICATIONS] Lesson reminder cancelled: '
        'lessonId=$lessonId',
      );
    } catch (error, stackTrace) {
      debugPrint(
        '[NOTIFICATIONS] Lesson reminder cancellation failed: $error',
      );
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  /// Generates a stable key for the current user and lesson.
  String _lessonNotificationKey(String lessonId) {
    final userId = FirebaseAuth.instance.currentUser?.uid ?? 'anonymous';

    return jsonEncode([userId, lessonId]);
  }

  /// Returns a stable notification ID for a lesson.
  ///
  /// Notification IDs are persisted locally and collision-checked.
  /// This keeps lesson notifications separate from task notifications
  /// and the morning-summary notification.
  Future<int> _lessonNotificationId(String lessonId) async {
    final preferences = await SharedPreferences.getInstance();

    final mappings = _readLessonNotificationIds(
      preferences.getString(_lessonNotificationIdsKey),
    );

    final key = _lessonNotificationKey(lessonId);
    final existingId = mappings[key];

    if (existingId != null &&
        !_isLessonNotificationIdUsedByAnotherKey(
          mappings,
          key,
          existingId,
        )) {
      return existingId;
    }

    // Use a stable hash as the starting point.
    var hash = 0x811c9dc5;

    for (final byte in utf8.encode(key)) {
      hash ^= byte;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }

    var notificationId =
        _firstLessonNotificationId + (hash % _lessonNotificationIdRange);

    // Resolve collisions with already assigned lesson IDs.
    var attempts = 0;

    while (_isLessonNotificationIdUsedByAnotherKey(
      mappings,
      key,
      notificationId,
    )) {
      notificationId = _firstLessonNotificationId +
          ((notificationId - _firstLessonNotificationId + 1) %
              _lessonNotificationIdRange);

      attempts++;

      if (attempts >= _lessonNotificationIdRange) {
        throw StateError(
          'No available notification ID remains for this lesson.',
        );
      }
    }

    mappings[key] = notificationId;

    await preferences.setString(
      _lessonNotificationIdsKey,
      jsonEncode(mappings),
    );

    return notificationId;
  }

  bool _isLessonNotificationIdUsedByAnotherKey(
    Map<String, int> mappings,
    String key,
    int notificationId,
  ) {
    return mappings.entries.any(
      (entry) => entry.key != key && entry.value == notificationId,
    );
  }

  Map<String, int> _readLessonNotificationIds(String? encoded) {
    if (encoded == null || encoded.isEmpty) {
      return {};
    }

    try {
      final decoded = jsonDecode(encoded);

      if (decoded is! Map) {
        return {};
      }

      final result = <String, int>{};

      decoded.forEach((key, value) {
        if (key is String &&
            value is int &&
            value >= _firstLessonNotificationId &&
            value <= _lastLessonNotificationId) {
          result[key] = value;
        }
      });

      return result;
    } catch (error) {
      debugPrint(
        '[NOTIFICATIONS] Could not decode lesson notification IDs: $error',
      );

      return {};
    }
  }

  // --------------------------------------------------
  // MORNING SUMMARY
  // Existing daily morning reminder behavior is preserved.
  // --------------------------------------------------

  Future<bool> getMorningSummaryEnabled() async {
    final preferences = await SharedPreferences.getInstance();

    return preferences.getBool(_morningSummaryEnabledKey) ?? true;
  }

  Future<void> setMorningSummaryEnabled(bool enabled) async {
    final preferences = await SharedPreferences.getInstance();

    await preferences.setBool(
      _morningSummaryEnabledKey,
      enabled,
    );

    await initialize();

    if (!_initialized) {
      return;
    }

    if (enabled) {
      final time = await getMorningSummaryTime();

      await _scheduleMorningSummary(
        hour: time.hour,
        minute: time.minute,
      );
    } else {
      await _notifications.cancel(
        id: _morningSummaryNotificationId,
      );
    }
  }

  Future<TimeOfDay> getMorningSummaryTime() async {
    final preferences = await SharedPreferences.getInstance();

    final hour = preferences.getInt(_morningSummaryHourKey) ?? 8;
    final minute = preferences.getInt(_morningSummaryMinuteKey) ?? 0;

    return TimeOfDay(
      hour: hour.clamp(0, 23),
      minute: minute.clamp(0, 59),
    );
  }

  Future<void> setMorningSummaryTime(TimeOfDay time) async {
    final preferences = await SharedPreferences.getInstance();

    await preferences.setInt(
      _morningSummaryHourKey,
      time.hour,
    );

    await preferences.setInt(
      _morningSummaryMinuteKey,
      time.minute,
    );

    final enabled = await getMorningSummaryEnabled();

    if (!enabled) {
      return;
    }

    await initialize();

    if (_initialized) {
      await _scheduleMorningSummary(
        hour: time.hour,
        minute: time.minute,
      );
    }
  }

  /// Show an immediate test notification.
  Future<void> showTestNotification() async {
    await initialize();

    if (!_initialized) {
      return;
    }

    try {
      await _notifications.show(
        id: _morningSummaryNotificationId - 1,
        title: 'Nexora notifications',
        body: 'Your notifications are working correctly.',
        notificationDetails: _notificationDetails,
        payload: 'notification_test',
      );
    } catch (error, stackTrace) {
      debugPrint('[NOTIFICATIONS] Test notification failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> _scheduleMorningSummary({
    required int hour,
    required int minute,
  }) async {
    if (!_initialized) {
      return;
    }

    final now = tz.TZDateTime.now(tz.local);

    var scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    if (!scheduledDate.isAfter(now)) {
      final tomorrow = now.add(const Duration(days: 1));

      scheduledDate = tz.TZDateTime(
        tz.local,
        tomorrow.year,
        tomorrow.month,
        tomorrow.day,
        hour,
        minute,
      );
    }

    var scheduleMode = AndroidScheduleMode.inexactAllowWhileIdle;

    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _notifications.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

      final exactAllowed =
          await android?.canScheduleExactNotifications() ?? false;

      if (exactAllowed) {
        scheduleMode = AndroidScheduleMode.exactAllowWhileIdle;
      }
    }

    await _notifications.zonedSchedule(
      id: _morningSummaryNotificationId,
      title: 'Good morning!',
      body: "Open Nexora to review today's tasks.",
      scheduledDate: scheduledDate,
      notificationDetails: _notificationDetails,
      androidScheduleMode: scheduleMode,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: 'morning_summary',
    );
  }

  /// Generate a stable numeric ID for a task.
  ///
  /// The resulting IDs remain in the lower range, separate from lesson IDs.
  int _taskNotificationId(String taskId) {
    var hash = 0x811c9dc5;

    for (final byte in utf8.encode(taskId)) {
      hash ^= byte;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }

    final id = hash & 0x3fffffff;

    return id == 0 ? 1 : id;
  }

  static const NotificationDetails _notificationDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'studyflow_reminders',
      'Nexora reminders',
      channelDescription:
          'Reminders for Nexora tasks, lessons, and daily planning.',
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
    ),
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    ),
  );

  void _onNotificationResponse(NotificationResponse response) {
    debugPrint(
      '[NOTIFICATIONS] Notification tapped: ${response.payload}',
    );
  }
}
