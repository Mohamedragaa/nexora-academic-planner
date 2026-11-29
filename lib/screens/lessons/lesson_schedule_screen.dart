import 'package:student_academic_planner/app/app_text.dart';
import 'package:flutter/material.dart';

import '../../models/lesson_schedule.dart';
import '../../services/lesson_schedule_service.dart';
import '../../services/notification_service.dart';
import '../../widgets/lessons/lesson_form_dialog.dart';

/// Teacher's lesson schedule.
///
/// Responsibilities:
/// - Display lessons stored in Firestore.
/// - Create, edit, and delete lessons.
/// - Synchronize lesson reminders with local notifications.
class LessonScheduleScreen extends StatefulWidget {
  const LessonScheduleScreen({super.key});

  @override
  State<LessonScheduleScreen> createState() => _LessonScheduleScreenState();
}

class _LessonScheduleScreenState extends State<LessonScheduleScreen> {
  final LessonScheduleService _service = LessonScheduleService.instance;

  late Stream<List<LessonSchedule>> _lessonsStream;

  @override
  void initState() {
    super.initState();
    _listenToLessons();
  }

  void _listenToLessons() {
    try {
      _lessonsStream = _service.watchLessons();
    } catch (error, stackTrace) {
      debugPrint('[LESSONS] Could not start lesson stream: $error');
      debugPrintStack(stackTrace: stackTrace);

      _lessonsStream = Stream<List<LessonSchedule>>.error(
        error,
        stackTrace,
      );
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: AppText(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  String _formatDate(DateTime date) {
    return MaterialLocalizations.of(context).formatMediumDate(date);
  }

  String _formatTime(DateTime date) {
    return TimeOfDay.fromDateTime(date).format(context);
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);

    if (hours == 0) {
      return '$minutes min';
    }

    if (minutes == 0) {
      return '$hours ${hours == 1 ? 'hour' : 'hours'}';
    }

    return '$hours h $minutes min';
  }

  String _lessonStatus(LessonSchedule lesson) {
    final now = DateTime.now();

    if (!lesson.endsAt.isAfter(now)) {
      return 'Past lesson';
    }

    if (!lesson.startsAt.isAfter(now)) {
      return 'In progress';
    }

    return 'Upcoming';
  }

  /// Synchronizes a saved lesson with its local notification.
  ///
  /// The lesson is already saved in Firestore before this method runs.
  /// Notification failures therefore do not undo the saved lesson.
  Future<String?> _syncLessonReminder(
    LessonSchedule lesson, {
    required bool hadPreviousReminder,
  }) async {
    final reminderMinutes = lesson.reminderMinutesBefore;

    // If the reminder was removed, cancel its previous notification.
    if (reminderMinutes == null) {
      if (hadPreviousReminder) {
        await NotificationService.instance.cancelLessonReminder(
          lesson.id,
        );
      }

      return null;
    }

    final reminderAt = lesson.startsAt.subtract(
      Duration(minutes: reminderMinutes),
    );

    // A reminder cannot be scheduled in the past.
    if (!reminderAt.isAfter(DateTime.now())) {
      await NotificationService.instance.cancelLessonReminder(
        lesson.id,
      );

      return 'The lesson was saved, but its reminder time has passed. '
          'Edit the lesson to select a future reminder time.';
    }

    try {
      final permissionGranted =
          await NotificationService.instance.requestPermission();

      if (!permissionGranted) {
        await NotificationService.instance.cancelLessonReminder(
          lesson.id,
        );

        return 'The lesson was saved, but notification permission '
            'was not granted. Enable notifications to receive reminders.';
      }

      await NotificationService.instance.scheduleLessonReminder(
        lessonId: lesson.id,
        lessonTitle: lesson.title,
        lessonStartsAt: lesson.startsAt,
        minutesBefore: reminderMinutes,
      );

      return null;
    } catch (error, stackTrace) {
      debugPrint(
        '[LESSON REMINDER] Could not schedule reminder: $error',
      );
      debugPrintStack(stackTrace: stackTrace);

      await NotificationService.instance.cancelLessonReminder(
        lesson.id,
      );

      return 'The lesson was saved, but its reminder could not '
          'be scheduled. Check notification settings and try again.';
    }
  }

  /// Opens the lesson form, saves the lesson, then synchronizes reminders.
  Future<void> _openLessonForm({
    LessonSchedule? lesson,
  }) async {
    List<LessonCourseOption> courses;

    try {
      courses = await _service.getCourseOptions();
    } catch (error, stackTrace) {
      debugPrint('[LESSONS] Could not load subjects: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      _showMessage(
        'Could not load subjects. Check your connection and try again.',
      );
      return;
    }

    if (!mounted) return;

    final result = await showDialog<LessonSchedule>(
      context: context,
      builder: (dialogContext) {
        return LessonFormDialog(
          courses: courses,
          lesson: lesson,
        );
      },
    );

    if (result == null || !mounted) return;

    late final LessonSchedule savedLesson;
    late final String successMessage;

    try {
      if (lesson == null) {
        final lessonId = await _service.addLesson(
          lesson: result,
        );

        savedLesson = result.copyWith(id: lessonId);
        successMessage = 'Lesson scheduled successfully.';
      } else {
        await _service.updateLesson(
          lesson: result,
        );

        savedLesson = result;
        successMessage = 'Lesson updated successfully.';
      }
    } catch (error, stackTrace) {
      debugPrint('[LESSONS] Save failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      _showMessage(
        'Could not save the lesson. Check your connection and try again.',
      );
      return;
    }

    final reminderMessage = await _syncLessonReminder(
      savedLesson,
      hadPreviousReminder: lesson?.reminderMinutesBefore != null,
    );

    if (!mounted) return;

    _showMessage(
      reminderMessage == null
          ? successMessage
          : '$successMessage $reminderMessage',
    );
  }

  /// Confirms deletion, removes the lesson, and cancels its reminder.
  Future<void> _deleteLesson(LessonSchedule lesson) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final colors = Theme.of(dialogContext).colorScheme;

        return AlertDialog(
          icon: Icon(
            Icons.delete_outline_rounded,
            color: colors.error,
            size: 32,
          ),
          title: const AppText('Delete lesson?'),
          content: AppText(
            'Are you sure you want to delete "${lesson.title}"? '
            'This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const AppText('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              style: FilledButton.styleFrom(
                backgroundColor: colors.error,
                foregroundColor: colors.onError,
              ),
              child: const AppText('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    try {
      await _service.deleteLesson(
        lessonId: lesson.id,
      );

      // Remove the local notification and its saved ID mapping.
      await NotificationService.instance.cancelLessonReminder(
        lesson.id,
        forgetMapping: true,
      );

      if (!mounted) return;

      _showMessage('Lesson deleted successfully.');
    } catch (error, stackTrace) {
      debugPrint('[LESSONS] Delete failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      _showMessage(
        'Could not delete the lesson. Please try again.',
      );
    }
  }

  Widget _buildOverview({
    required List<LessonSchedule> lessons,
  }) {
    final colors = Theme.of(context).colorScheme;
    final now = DateTime.now();

    final upcomingCount = lessons.where((lesson) {
      return lesson.endsAt.isAfter(now);
    }).length;

    final todayCount = lessons.where((lesson) {
      return DateUtils.isSameDay(lesson.startsAt, now) &&
          lesson.endsAt.isAfter(now);
    }).length;

    return Card(
      elevation: 0,
      color: colors.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.calendar_month_rounded,
                  size: 29,
                  color: colors.onPrimaryContainer,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppText(
                    'Your Teaching Schedule',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: colors.onPrimaryContainer,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            AppText(
              'Organize your lessons, subjects, and preparation time.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.onPrimaryContainer,
                  ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _OverviewItem(
                    icon: Icons.event_note_rounded,
                    label: 'All lessons',
                    value: lessons.length,
                  ),
                ),
                Expanded(
                  child: _OverviewItem(
                    icon: Icons.upcoming_rounded,
                    label: 'Remaining',
                    value: upcomingCount,
                  ),
                ),
                Expanded(
                  child: _OverviewItem(
                    icon: Icons.today_rounded,
                    label: 'Today',
                    value: todayCount,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final colors = Theme.of(context).colorScheme;

    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            Container(
              width: 82,
              height: 82,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.event_available_rounded,
                size: 42,
                color: colors.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 18),
            AppText(
              'No lessons scheduled yet',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 8),
            AppText(
              'Create your first lesson and organize its date, '
              'time, subject, location, and preparation notes.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => _openLessonForm(),
              icon: const Icon(Icons.add_rounded),
              label: const AppText('Schedule your first lesson'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(
    Object error, {
    required bool canRetry,
  }) {
    final colors = Theme.of(context).colorScheme;
    debugPrint('[LESSONS] Schedule load failed: $error');

    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(
              Icons.cloud_off_rounded,
              size: 48,
              color: colors.error,
            ),
            const SizedBox(height: 12),
            AppText(
              'Could not load the lesson schedule.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 8),
            AppText(
              'Check your internet connection and Firestore rules, '
              'then try again.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: canRetry
                  ? () {
                      setState(_listenToLessons);
                    }
                  : null,
              icon: const Icon(Icons.refresh_rounded),
              label: const AppText('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLessonList(
    List<LessonSchedule> lessons,
  ) {
    final now = DateTime.now();

    final upcoming =
        lessons.where((lesson) => lesson.endsAt.isAfter(now)).toList();

    final past = lessons.where((lesson) => !lesson.endsAt.isAfter(now)).toList()
      ..sort(
        (first, second) => second.startsAt.compareTo(first.startsAt),
      );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (upcoming.isNotEmpty) ...[
          AppText(
            'Upcoming lessons',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 12),
          ...upcoming.map(
            (lesson) => _LessonCard(
              lesson: lesson,
              status: _lessonStatus(lesson),
              dateLabel: _formatDate(lesson.startsAt),
              startLabel: _formatTime(lesson.startsAt),
              endLabel: _formatTime(lesson.endsAt),
              durationLabel: _formatDuration(lesson.duration),
              onEdit: () => _openLessonForm(lesson: lesson),
              onDelete: () => _deleteLesson(lesson),
            ),
          ),
        ],
        if (past.isNotEmpty) ...[
          const SizedBox(height: 12),
          AppText(
            'Previous lessons',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 12),
          ...past.map(
            (lesson) => _LessonCard(
              lesson: lesson,
              status: _lessonStatus(lesson),
              dateLabel: _formatDate(lesson.startsAt),
              startLabel: _formatTime(lesson.startsAt),
              endLabel: _formatTime(lesson.endsAt),
              durationLabel: _formatDuration(lesson.duration),
              onEdit: () => _openLessonForm(lesson: lesson),
              onDelete: () => _deleteLesson(lesson),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return StreamBuilder<List<LessonSchedule>>(
      stream: _lessonsStream,
      builder: (context, snapshot) {
        final lessons = snapshot.data ?? const <LessonSchedule>[];

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(
                        'Lesson Schedule',
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 6),
                      AppText(
                        'Plan and manage your teaching sessions.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                IconButton.filledTonal(
                  tooltip: localizeUiText('Schedule a lesson'),
                  onPressed: () => _openLessonForm(),
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (snapshot.hasError)
              _buildErrorState(
                snapshot.error!,
                canRetry: true,
              )
            else if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData)
              const Padding(
                padding: EdgeInsets.all(48),
                child: Center(
                  child: CircularProgressIndicator(),
                ),
              )
            else ...[
              _buildOverview(lessons: lessons),
              const SizedBox(height: 24),
              if (lessons.isEmpty)
                _buildEmptyState()
              else
                _buildLessonList(lessons),
            ],
          ],
        );
      },
    );
  }
}

class _OverviewItem extends StatelessWidget {
  const _OverviewItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Column(
      children: [
        Icon(
          icon,
          size: 23,
          color: colors.onPrimaryContainer,
        ),
        const SizedBox(height: 7),
        AppText(
          '$value',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: colors.onPrimaryContainer,
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 3),
        AppText(
          label,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colors.onPrimaryContainer,
              ),
        ),
      ],
    );
  }
}

class _LessonCard extends StatelessWidget {
  const _LessonCard({
    required this.lesson,
    required this.status,
    required this.dateLabel,
    required this.startLabel,
    required this.endLabel,
    required this.durationLabel,
    required this.onEdit,
    required this.onDelete,
  });

  final LessonSchedule lesson;
  final String status;
  final String dateLabel;
  final String startLabel;
  final String endLabel;
  final String durationLabel;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final isPast = status == 'Past lesson';
    final isInProgress = status == 'In progress';

    final statusColor = isPast
        ? colors.onSurfaceVariant
        : isInProgress
            ? colors.tertiary
            : colors.primary;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.menu_book_rounded,
                    color: colors.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(
                        lesson.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                      ),
                      if (lesson.courseName.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        AppText(
                          lesson.courseName,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: AppText(
                          status,
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: statusColor,
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: localizeUiText('Lesson options'),
                  onSelected: (value) {
                    if (value == 'edit') {
                      onEdit();
                    } else if (value == 'delete') {
                      onDelete();
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem<String>(
                      value: 'edit',
                      child: ListTile(
                        leading: Icon(Icons.edit_outlined),
                        title: AppText('Edit lesson'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'delete',
                      child: ListTile(
                        leading: Icon(Icons.delete_outline_rounded),
                        title: AppText('Delete lesson'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 18),
            _LessonDetailRow(
              icon: Icons.calendar_today_rounded,
              text: dateLabel,
            ),
            const SizedBox(height: 9),
            _LessonDetailRow(
              icon: Icons.schedule_rounded,
              text: '$startLabel – $endLabel · $durationLabel',
            ),
            if (lesson.location.isNotEmpty) ...[
              const SizedBox(height: 9),
              _LessonDetailRow(
                icon: Icons.location_on_outlined,
                text: lesson.location,
              ),
            ],
            if (lesson.onlineLink.isNotEmpty) ...[
              const SizedBox(height: 9),
              _LessonDetailRow(
                icon: Icons.video_call_outlined,
                text: lesson.onlineLink,
              ),
            ],
            if (lesson.reminderMinutesBefore != null) ...[
              const SizedBox(height: 9),
              _LessonDetailRow(
                icon: Icons.notifications_active_outlined,
                text: lesson.reminderMinutesBefore == 0
                    ? 'Reminder at lesson start'
                    : '${lesson.reminderMinutesBefore} minutes before',
              ),
            ],
            if (lesson.notes.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest.withValues(
                    alpha: 0.45,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.notes_rounded,
                          size: 17,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 7),
                        AppText(
                          'Preparation notes',
                          style:
                              Theme.of(context).textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    AppText(lesson.notes),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: onEdit,
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 18,
                ),
                label: const AppText('Manage lesson'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LessonDetailRow extends StatelessWidget {
  const _LessonDetailRow({
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 18,
          color: colors.primary,
        ),
        const SizedBox(width: 9),
        Expanded(
          child: SelectableText(
            localizeUiText(text),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.onSurface,
                ),
          ),
        ),
      ],
    );
  }
}
