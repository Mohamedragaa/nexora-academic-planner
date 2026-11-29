import 'package:student_academic_planner/app/app_text.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/notification_service.dart';
import '../../services/role_data_paths.dart';
import '../../services/student_course_schedule_service.dart';
import '../../models/student_course_session.dart';
import 'course_materials_section.dart';

class CourseDetailsScreen extends StatelessWidget {
  final String courseId;
  final String courseName;

  /// Optional for backward compatibility with existing navigation.
  /// When omitted, the role is read from the signed-in user's profile.
  final String? userType;

  const CourseDetailsScreen({
    super.key,
    required this.courseId,
    required this.courseName,
    this.userType,
  });

  CollectionReference<Map<String, dynamic>> _tasksCollection({
    required String userId,
    required String role,
  }) {
    return RoleDataPaths.tasksCollection(
      userId: userId,
      role: role,
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const AppText('Course Details')),
        body: const Center(
          child: AppText('Please sign in to view this course.'),
        ),
      );
    }

    // New callers can pass the already-resolved role. Older callers are
    // supported by listening to the role stored in the user's profile.
    if (userType != null) {
      try {
        return _buildRoleWorkspace(
          context,
          userId: user.uid,
          role: RoleDataPaths.normalizeRole(userType!),
        );
      } on ArgumentError {
        return _profileErrorScaffold(
          message: 'Your selected experience is invalid. Please select '
              'Student, Teacher, or Personal again.',
        );
      }
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots(),
      builder: (context, profileSnapshot) {
        if (profileSnapshot.hasError) {
          return _profileErrorScaffold(
            message: 'Unable to load your profile. Check your connection '
                'and Firestore security rules.',
          );
        }

        if (profileSnapshot.connectionState == ConnectionState.waiting &&
            !profileSnapshot.hasData) {
          return Scaffold(
            appBar: AppBar(title: const AppText('Course Details')),
            body: const Center(child: CircularProgressIndicator()),
          );
        }

        final profile = profileSnapshot.data?.data();
        final storedRole = profile?['userType'];

        if (storedRole is! String ||
            !RoleDataPaths.supportedRoles.contains(storedRole)) {
          return _profileErrorScaffold(
            message: 'Your experience could not be identified. Please '
                'select an experience from your profile settings.',
          );
        }

        return _buildRoleWorkspace(
          context,
          userId: user.uid,
          role: storedRole,
        );
      },
    );
  }

  Widget _profileErrorScaffold({required String message}) {
    return Scaffold(
      appBar: AppBar(title: const AppText('Course Details')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: AppText(message, textAlign: TextAlign.center),
        ),
      ),
    );
  }

  Widget _buildRoleWorkspace(
    BuildContext context, {
    required String userId,
    required String role,
  }) {
    return Scaffold(
      appBar: AppBar(
        title: AppText(
          courseName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _tasksCollection(userId: userId, role: role).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 48),
                    const SizedBox(height: 12),
                    const AppText(
                      'Unable to load course tasks.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back),
                      label: const AppText('Back'),
                    ),
                  ],
                ),
              ),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final allTasks = snapshot.data?.docs ?? [];

          // Use courseId as the primary association. Fall back to the course
          // name only for tasks that predate the courseId field.
          final normalizedCourseName = courseName.trim().toLowerCase();
          final courseTasks = allTasks.where((document) {
            final data = document.data();
            final taskCourseId = (data['courseId'] ?? '').toString().trim();
            final taskCourseName =
                (data['course'] ?? '').toString().trim().toLowerCase();

            if (taskCourseId.isNotEmpty) {
              return taskCourseId == courseId;
            }
            return taskCourseName == normalizedCourseName;
          }).toList();

          final completedTasks = courseTasks.where((document) {
            return document.data()['isDone'] == true;
          }).length;
          final totalTasks = courseTasks.length;
          final progress = totalTasks == 0 ? 0.0 : completedTasks / totalTasks;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildCourseHeader(
                context,
                progress: progress,
                completedTasks: completedTasks,
                totalTasks: totalTasks,
              ),
              if (role == 'student') ...[
                const SizedBox(height: 12),
                _CourseScheduleSection(
                  userId: userId,
                  courseId: courseId,
                  role: role,
                ),
              ],
              const SizedBox(height: 20),
              _buildMaterialsCard(userType: role),
              const SizedBox(height: 24),
              _buildTasksHeader(
                context,
                completedTasks: completedTasks,
                totalTasks: totalTasks,
              ),
              const SizedBox(height: 12),
              if (courseTasks.isEmpty)
                _buildEmptyTasksState(context)
              else
                ...courseTasks.map((document) {
                  return _buildTaskCard(context, document);
                }),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }

  // --------------------------------------------------
  // Course overview and progress
  // --------------------------------------------------

  Widget _buildCourseHeader(
    BuildContext context, {
    required double progress,
    required int completedTasks,
    required int totalTasks,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final percentage = (progress * 100).round();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.menu_book_rounded,
                    size: 28,
                    color: colors.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(
                        courseName,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      AppText(
                        'Course Overview',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                AppText(
                  'Task Progress',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                AppText(
                  '$percentage%',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 9,
                backgroundColor: colors.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 12),
            AppText(
              '$completedTasks of $totalTasks tasks completed',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------
  // Course materials
  // --------------------------------------------------

  Widget _buildMaterialsCard({required String userType}) {
    return CourseMaterialsSection(
      courseId: courseId,
      userType: userType,
    );
  }

  // --------------------------------------------------
  // Tasks section
  // --------------------------------------------------

  Widget _buildTasksHeader(
    BuildContext context, {
    required int completedTasks,
    required int totalTasks,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Row(
      children: [
        Icon(Icons.task_alt_rounded, color: colors.primary, size: 25),
        const SizedBox(width: 10),
        Expanded(
          child: AppText(
            'Course Tasks',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(20),
          ),
          child: AppText(
            '$completedTasks/$totalTasks',
            style: theme.textTheme.labelLarge?.copyWith(
              color: colors.onPrimaryContainer,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyTasksState(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            Icon(Icons.checklist_rounded,
                size: 46, color: colors.onSurfaceVariant),
            const SizedBox(height: 12),
            AppText(
              'No Tasks Yet',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            AppText(
              'Tasks associated with this course will appear here.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTaskCard(
    BuildContext context,
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final data = document.data();

    final title = (data['title'] ?? 'Untitled Task').toString();
    final type = (data['type'] ?? '').toString();
    final priority = (data['priority'] ?? '').toString();
    final notes = (data['notes'] ?? '').toString();
    final isDone = data['isDone'] == true;
    final dueDate = _parseDateTime(data['dueDate']);

    final details = <String>[];
    if (type.trim().isNotEmpty) details.add(type);
    if (priority.trim().isNotEmpty) details.add('Priority: $priority');
    if (dueDate != null) details.add('Due: ${_formatDate(dueDate)}');

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Checkbox(
          value: isDone,
          onChanged: (value) {
            if (value == null) return;
            _toggleTaskCompletion(context, document.reference, data, value);
          },
        ),
        title: AppText(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
            decoration: isDone ? TextDecoration.lineThrough : null,
            color: isDone ? colors.onSurfaceVariant : null,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (details.isNotEmpty) ...[
              const SizedBox(height: 5),
              AppText(details.join(' • ')),
            ],
            if (notes.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              AppText(notes, maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
          ],
        ),
        isThreeLine: notes.trim().isNotEmpty,
      ),
    );
  }

  // --------------------------------------------------
  // Task completion and reminder synchronization
  // --------------------------------------------------

  Future<void> _toggleTaskCompletion(
    BuildContext context,
    DocumentReference<Map<String, dynamic>> taskReference,
    Map<String, dynamic> taskData,
    bool isDone,
  ) async {
    try {
      await taskReference.update({'isDone': isDone});
    } catch (error, stackTrace) {
      debugPrint('[COURSE TASKS] Completion update failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!context.mounted) return;
      _showMessage(
        context,
        'Could not update task: '
        '${error.toString().replaceFirst('Exception: ', '')}',
      );
      return;
    }

    // Keep the existing reminder behaviour in sync with task completion.
    try {
      final notificationService = NotificationService.instance;
      final reminderAt = _parseDateTime(taskData['reminderAt']);

      if (isDone || reminderAt == null) {
        await notificationService.cancelTaskReminder(taskReference.id);
        return;
      }

      if (!reminderAt.isAfter(DateTime.now())) {
        await notificationService.cancelTaskReminder(taskReference.id);
        if (context.mounted) {
          _showMessage(
            context,
            'Task reopened, but its reminder time has passed. '
            'Edit the task to choose a new time.',
          );
        }
        return;
      }

      final remindersEnabled =
          await notificationService.getTaskRemindersEnabled();
      if (!remindersEnabled) {
        await notificationService.cancelTaskReminder(taskReference.id);
        return;
      }

      final permissionGranted = await notificationService.requestPermission();
      if (!permissionGranted) {
        await notificationService.cancelTaskReminder(taskReference.id);
        if (context.mounted) {
          _showMessage(
            context,
            'Task status updated, but notification permission '
            'was not granted.',
          );
        }
        return;
      }

      await notificationService.scheduleTaskReminder(
        taskId: taskReference.id,
        taskTitle: (taskData['title'] ?? 'Untitled task').toString(),
        reminderAt: reminderAt,
      );
    } catch (error, stackTrace) {
      debugPrint('[COURSE TASKS] Reminder synchronisation failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (context.mounted) {
        _showMessage(
          context,
          'Task status was updated, but its reminder could not '
          'be updated. Check notification settings.',
        );
      }
    }
  }

  void _showMessage(BuildContext context, String message) {
    if (!context.mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: AppText(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  // --------------------------------------------------
  // Date helpers
  // --------------------------------------------------

  DateTime? _parseDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();
    return '$day/$month/$year';
  }
}

class _CourseScheduleSection extends StatelessWidget {
  const _CourseScheduleSection({
    required this.userId,
    required this.courseId,
    required this.role,
  });

  final String userId;
  final String courseId;
  final String role;

  static const _weekdays = <int, String>{
    DateTime.monday: 'Monday',
    DateTime.tuesday: 'Tuesday',
    DateTime.wednesday: 'Wednesday',
    DateTime.thursday: 'Thursday',
    DateTime.friday: 'Friday',
    DateTime.saturday: 'Saturday',
    DateTime.sunday: 'Sunday',
  };

  Future<void> _clearSchedule(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const AppText('Clear course timetable?'),
        content: const AppText(
          'This removes the weekly meeting times for this course. The course and its tasks will remain.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const AppText('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const AppText('Clear timetable'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await StudentCourseScheduleService().clearCourseSchedule(courseId);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: AppText('Course timetable cleared.')),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: AppText('Could not clear timetable: $error')),
      );
    }
  }

  Future<void> _editSession(
    BuildContext context,
    StudentCourseSession session,
  ) async {
    final updated = await showDialog<StudentCourseSession>(
      context: context,
      builder: (_) => _EditStudentCourseSessionDialog(session: session),
    );
    if (updated == null || !context.mounted) return;
    try {
      await StudentCourseScheduleService().updateSession(
        previous: session,
        updated: updated,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: AppText('Class session updated.')),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: AppText('Could not save class session: $error')),
      );
    }
  }

  Future<void> _deleteSession(
    BuildContext context,
    StudentCourseSession session,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const AppText('Delete class session?'),
        content: const AppText(
            'This removes only this meeting from your timetable.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const AppText('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const AppText('Delete session'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await StudentCourseScheduleService().deleteSession(session);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: AppText('Class session deleted.')),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: AppText('Could not delete class session: $error')),
      );
    }
  }

  Future<void> _configureReminder(
    BuildContext context,
    StudentCourseSession session,
  ) async {
    const off = -1;
    const choices = <int>[off, 0, 5, 10, 15, 30, 60];
    final selected = await showDialog<int>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const AppText('Class reminder'),
        children: [
          for (final minutes in choices)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, minutes),
              child: Row(
                children: [
                  Icon(
                    (session.reminderMinutesBefore ?? off) == minutes
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: Theme.of(dialogContext).colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppText(switch (minutes) {
                      off => 'No reminder',
                      0 => 'At class time',
                      _ => '$minutes minutes before',
                    }),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    if (selected == null || !context.mounted) return;
    final minutesBefore = selected == off ? null : selected;
    try {
      if (minutesBefore != null) {
        final allowed = await NotificationService.instance.requestPermission();
        if (!allowed) {
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content:
                  AppText('Allow notifications to receive class reminders.'),
            ),
          );
          return;
        }
      }
      await StudentCourseScheduleService().setSessionReminder(
        session: session,
        minutesBefore: minutesBefore,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: AppText(
            minutesBefore == null
                ? 'Class reminder turned off.'
                : 'Weekly class reminder saved.',
          ),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: AppText('Could not save class reminder: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final courses = RoleDataPaths.coursesCollection(
      userId: userId,
      role: role,
    );
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: courses.doc(courseId).snapshots(),
      builder: (context, snapshot) {
        final courseData = snapshot.data?.data();
        final raw = courseData?['timetableEntries'];
        if (raw is! List || raw.isEmpty) return const SizedBox.shrink();
        final courseName = courseData?['name'] is String
            ? courseData!['name'] as String
            : 'Course';
        final entries = raw
            .whereType<Map>()
            .where((entry) =>
                entry['weekday'] is int &&
                entry['weekday'] >= DateTime.monday &&
                entry['weekday'] <= DateTime.sunday &&
                entry['startMinutes'] is int &&
                entry['startMinutes'] >= 0 &&
                entry['startMinutes'] < 24 * 60 &&
                (entry['endMinutes'] == null ||
                    (entry['endMinutes'] is int &&
                        entry['endMinutes'] > entry['startMinutes'] &&
                        entry['endMinutes'] < 24 * 60)))
            .map((entry) => StudentCourseSession.fromMap(
                  courseId: courseId,
                  courseName: courseName,
                  data: Map<Object?, Object?>.from(entry),
                ))
            .toList()
          ..sort((a, b) {
            final dayOrder = a.weekday.compareTo(b.weekday);
            return dayOrder == 0
                ? a.startMinutes.compareTo(b.startMinutes)
                : dayOrder;
          });

        String formatTime(int minutes) => TimeOfDay(
              hour: minutes ~/ 60,
              minute: minutes % 60,
            ).format(context);

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.calendar_month_outlined),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppText(
                        'Weekly timetable',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton(
                      tooltip: localizeUiText('Clear timetable'),
                      onPressed: () => _clearSchedule(context),
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                  ],
                ),
                for (final session in entries)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    onTap: () => _editSession(context, session),
                    title: AppText(
                      _weekdays[session.weekday] ?? 'Class session',
                    ),
                    subtitle: AppText(
                      [
                        if (session.endMinutes != null)
                          '${formatTime(session.startMinutes)} – ${formatTime(session.endMinutes!)}'
                        else
                          formatTime(session.startMinutes),
                        if (session.location.trim().isNotEmpty)
                          session.location.trim(),
                        _reminderLabel(session.reminderMinutesBefore),
                      ].join(' · '),
                    ),
                    trailing: PopupMenuButton<String>(
                      tooltip: localizeUiText('Session options'),
                      onSelected: (action) {
                        switch (action) {
                          case 'reminder':
                            _configureReminder(context, session);
                            break;
                          case 'edit':
                            _editSession(context, session);
                            break;
                          case 'delete':
                            _deleteSession(context, session);
                            break;
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'reminder',
                          child: AppText('Class reminder'),
                        ),
                        const PopupMenuItem(
                          value: 'edit',
                          child: AppText('Edit class session'),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: AppText('Delete session'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _reminderLabel(int? minutesBefore) {
    if (minutesBefore == null) return 'Reminder off';
    if (minutesBefore == 0) return 'Reminder at class time';
    return 'Reminder $minutesBefore minutes before';
  }
}

class _EditStudentCourseSessionDialog extends StatefulWidget {
  const _EditStudentCourseSessionDialog({required this.session});

  final StudentCourseSession session;

  @override
  State<_EditStudentCourseSessionDialog> createState() =>
      _EditStudentCourseSessionDialogState();
}

class _EditStudentCourseSessionDialogState
    extends State<_EditStudentCourseSessionDialog> {
  static const _weekdays = <int, String>{
    DateTime.monday: 'Monday',
    DateTime.tuesday: 'Tuesday',
    DateTime.wednesday: 'Wednesday',
    DateTime.thursday: 'Thursday',
    DateTime.friday: 'Friday',
    DateTime.saturday: 'Saturday',
    DateTime.sunday: 'Sunday',
  };

  late int _weekday;
  late int _startMinutes;
  int? _endMinutes;
  late final TextEditingController _locationController;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _weekday = widget.session.weekday;
    _startMinutes = widget.session.startMinutes;
    _endMinutes = widget.session.endMinutes;
    _locationController = TextEditingController(text: widget.session.location);
  }

  @override
  void dispose() {
    _locationController.dispose();
    super.dispose();
  }

  TimeOfDay _timeOf(int minutes) =>
      TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);

  Future<void> _pickTime({required bool isStart}) async {
    final initial = isStart ? _startMinutes : (_endMinutes ?? _startMinutes);
    final value = await showTimePicker(
      context: context,
      initialTime: _timeOf(initial),
    );
    if (value == null || !mounted) return;
    setState(() {
      final minutes = value.hour * 60 + value.minute;
      if (isStart) {
        _startMinutes = minutes;
      } else {
        _endMinutes = minutes;
      }
      _validationError = null;
    });
  }

  void _save() {
    if (_endMinutes != null && _endMinutes! <= _startMinutes) {
      setState(() => _validationError = 'End time must be after start time.');
      return;
    }
    Navigator.pop(
      context,
      StudentCourseSession(
        courseId: widget.session.courseId,
        courseName: widget.session.courseName,
        weekday: _weekday,
        startMinutes: _startMinutes,
        endMinutes: _endMinutes,
        location: _locationController.text.trim(),
        reminderMinutesBefore: widget.session.reminderMinutesBefore,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    String format(int minutes) => _timeOf(minutes).format(context);
    return AlertDialog(
      title: const AppText('Edit class session'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<int>(
              initialValue: _weekday,
              decoration: const InputDecoration(labelText: 'Weekday'),
              items: _weekdays.entries
                  .map((entry) => DropdownMenuItem<int>(
                        value: entry.key,
                        child: AppText(entry.value),
                      ))
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => _weekday = value);
              },
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => _pickTime(isStart: true),
              icon: const Icon(Icons.access_time_rounded),
              label: AppText('Starts ${format(_startMinutes)}'),
            ),
            Row(
              children: [
                Expanded(
                  child: AppText(_endMinutes == null
                      ? 'No end time'
                      : 'Ends ${format(_endMinutes!)}'),
                ),
                TextButton(
                  onPressed: () {
                    if (_endMinutes == null) {
                      final defaultEnd =
                          (_startMinutes + 50).clamp(0, 1439).toInt();
                      if (defaultEnd <= _startMinutes) {
                        setState(() => _validationError =
                            'Choose an end time after the start time.');
                        return;
                      }
                      setState(() => _endMinutes = defaultEnd);
                    } else {
                      setState(() => _endMinutes = null);
                    }
                  },
                  child:
                      AppText(_endMinutes == null ? 'Add end time' : 'Remove'),
                ),
              ],
            ),
            if (_endMinutes != null)
              OutlinedButton.icon(
                onPressed: () => _pickTime(isStart: false),
                icon: const Icon(Icons.access_time_rounded),
                label: AppText('Choose end time: ${format(_endMinutes!)}'),
              ),
            const SizedBox(height: 8),
            TextField(
              controller: _locationController,
              decoration: const InputDecoration(labelText: 'Room or location'),
              textCapitalization: TextCapitalization.words,
            ),
            if (_validationError != null) ...[
              const SizedBox(height: 8),
              AppText(
                _validationError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const AppText('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const AppText('Save changes')),
      ],
    );
  }
}
