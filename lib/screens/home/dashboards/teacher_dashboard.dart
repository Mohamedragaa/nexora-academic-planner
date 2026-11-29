import 'package:student_academic_planner/app/app_text.dart';
import 'package:flutter/material.dart';

import '../../../models/study_task.dart';

/// A teacher-focused dashboard built on the task and subject features that
/// already exist in StudyFlow. Lesson scheduling will be connected in a later
/// step; this screen does not pretend that task records are lesson events.
class TeacherDashboard extends StatelessWidget {
  const TeacherDashboard({
    super.key,
    required this.tasks,
    required this.onViewTasks,
    required this.onViewCourses,
    this.onOpenTasksFilter,
  });

  final List<StudyTask> tasks;
  final VoidCallback onViewTasks;
  final VoidCallback onViewCourses;
  final ValueChanged<String>? onOpenTasksFilter;

  static const Color _teal = Color(0xFF2AA889);
  static const Color _blue = Color(0xFF4779A8);
  static const Color _amber = Color(0xFFE3A348);
  static const Color _red = Color(0xFFD65E5E);

  void _openFilter(String filter) {
    final callback = onOpenTasksFilter;
    if (callback != null) {
      callback(filter);
    } else {
      onViewTasks();
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);

    final completedTasks = tasks.where((task) => task.isDone).toList()
      ..sort((a, b) => b.dueDate.compareTo(a.dueDate));
    final openTasks = tasks.where((task) => !task.isDone).toList();

    final dueToday = openTasks.where((task) {
      return DateUtils.dateOnly(task.dueDate) == today;
    }).toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));

    final overdue = openTasks.where((task) {
      return DateUtils.dateOnly(task.dueDate).isBefore(today);
    }).toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));

    final upcoming = openTasks.where((task) {
      return DateUtils.dateOnly(task.dueDate).isAfter(today);
    }).toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));

    final lessonPlanningCount = _openTaskCount('Lesson Planning');
    final gradingCount = _openTaskCount('Grading');
    final teachingCount = _openTaskCount('Teaching');
    final meetingCount = _openTaskCount('Meeting');

    final progress = tasks.isEmpty ? 0.0 : completedTasks.length / tasks.length;
    final displayedToday = dueToday.take(3).toList();
    final displayedUpcoming = upcoming.take(3).toList();
    final displayedCompleted = completedTasks.take(2).toList();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 108),
      children: [
        _TeacherHero(
          greeting: _greetingFor(now),
          dateLabel: _formatLongDate(now),
          taskCount: tasks.length,
          completedCount: completedTasks.length,
          progress: progress,
          onViewTasks: onViewTasks,
        ),
        const SizedBox(height: 24),
        const _SectionTitle(
          title: 'Your teaching overview',
          subtitle: 'A clear view of your workload and deadlines.',
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                title: 'Open tasks',
                value: '${openTasks.length}',
                caption: 'Need attention',
                icon: Icons.assignment_outlined,
                accent: _blue,
                onTap: () => _openFilter('To do'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MetricCard(
                title: 'Due today',
                value: '${dueToday.length}',
                caption: 'Today’s priorities',
                icon: Icons.today_rounded,
                accent: _amber,
                onTap: () => _openFilter('Today'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                title: 'Completed',
                value: '${completedTasks.length}',
                caption: 'Finished tasks',
                icon: Icons.task_alt_rounded,
                accent: _teal,
                onTap: () => _openFilter('Completed'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MetricCard(
                title: 'Overdue',
                value: '${overdue.length}',
                caption: 'Past the due date',
                icon: Icons.warning_amber_rounded,
                accent: _red,
                onTap: () => _openFilter('Overdue'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 26),
        const _SectionTitle(
          title: 'Teaching focus areas',
          subtitle: 'Open task counts across your main responsibilities.',
        ),
        const SizedBox(height: 12),
        _FocusAreaCard(
          items: [
            _FocusAreaData(
              title: 'Lesson planning',
              count: lessonPlanningCount,
              icon: Icons.edit_calendar_rounded,
              color: _blue,
            ),
            _FocusAreaData(
              title: 'Grading',
              count: gradingCount,
              icon: Icons.rate_review_outlined,
              color: _amber,
            ),
            _FocusAreaData(
              title: 'Teaching',
              count: teachingCount,
              icon: Icons.co_present_rounded,
              color: _teal,
            ),
            _FocusAreaData(
              title: 'Meetings',
              count: meetingCount,
              icon: Icons.groups_2_outlined,
              color: _red,
            ),
          ],
        ),
        const SizedBox(height: 26),
        _SectionTitle(
          title: 'Today’s focus',
          subtitle: 'Teaching tasks scheduled for today.',
          actionLabel: 'View tasks',
          onAction: () => _openFilter('Today'),
        ),
        const SizedBox(height: 12),
        if (displayedToday.isEmpty)
          const _EmptyTeachingState(
            icon: Icons.event_available_rounded,
            title: 'You’re clear for today',
            message: 'There are no open teaching tasks due today. '
                'Use the task list to prepare for what’s coming next.',
          )
        else
          ...displayedToday.map(
            (task) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _TeachingTaskCard(
                task: task,
                highlight: true,
                onTap: () => _openFilter('Today'),
              ),
            ),
          ),
        const SizedBox(height: 16),
        _SectionTitle(
          title: 'Coming up',
          subtitle: 'Upcoming tasks, ordered by due date.',
          actionLabel: 'View all',
          onAction: onViewTasks,
        ),
        const SizedBox(height: 12),
        if (displayedUpcoming.isEmpty)
          const _EmptyTeachingState(
            icon: Icons.event_note_rounded,
            title: 'Nothing scheduled ahead yet',
            message:
                'Your future teaching tasks will appear here when you add them.',
          )
        else
          ...displayedUpcoming.map(
            (task) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _TeachingTaskCard(
                task: task,
                onTap: onViewTasks,
              ),
            ),
          ),
        if (displayedCompleted.isNotEmpty) ...[
          const SizedBox(height: 16),
          _SectionTitle(
            title: 'Recently completed',
            subtitle: 'A quick look at work you have finished.',
            actionLabel: 'See all',
            onAction: () => _openFilter('Completed'),
          ),
          const SizedBox(height: 12),
          ...displayedCompleted.map(
            (task) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _TeachingTaskCard(
                task: task,
                completed: true,
                onTap: () => _openFilter('Completed'),
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),
        const _SectionTitle(
          title: 'Quick access',
          subtitle: 'Jump straight into your teaching workspace.',
        ),
        const SizedBox(height: 12),
        _QuickAccessCard(
          title: 'Teaching subjects',
          subtitle: 'Open your subjects and their course materials.',
          icon: Icons.menu_book_rounded,
          accent: _teal,
          onTap: onViewCourses,
        ),
        const SizedBox(height: 10),
        _QuickAccessCard(
          title: 'Manage teaching tasks',
          subtitle: 'Plan lessons, track grading, and manage deadlines.',
          icon: Icons.post_add_rounded,
          accent: _blue,
          onTap: onViewTasks,
        ),
      ],
    );
  }

  int _openTaskCount(String type) {
    return tasks.where((task) {
      return !task.isDone &&
          task.type.trim().toLowerCase() == type.toLowerCase();
    }).length;
  }

  static String _greetingFor(DateTime now) {
    if (now.hour < 12) return 'Good morning';
    if (now.hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  static String _formatLongDate(DateTime date) {
    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${weekdays[date.weekday - 1]}, ${months[date.month - 1]} ${date.day}';
  }
}

class _TeacherHero extends StatelessWidget {
  const _TeacherHero({
    required this.greeting,
    required this.dateLabel,
    required this.taskCount,
    required this.completedCount,
    required this.progress,
    required this.onViewTasks,
  });

  final String greeting;
  final String dateLabel;
  final int taskCount;
  final int completedCount;
  final double progress;
  final VoidCallback onViewTasks;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 380;

    return Container(
      padding: EdgeInsets.all(compact ? 16 : 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF173B4D), Color(0xFF236E70)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF173B4D).withValues(alpha: 0.18),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(14),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.18)),
                ),
                child: const Icon(
                  Icons.co_present_rounded,
                  color: Colors.white,
                  size: 25,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      'TEACHING WORKSPACE',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.74),
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.15,
                          ),
                    ),
                    const SizedBox(height: 4),
                    AppText(
                      dateLabel,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          AppText(
            '$greeting! 👋',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                ),
          ),
          const SizedBox(height: 6),
          AppText(
            'Plan classes, tasks, and lessons in one place.',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.86),
                  height: 1.4,
                ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _HeroNumber(
                  label: 'TOTAL TASKS',
                  value: '$taskCount',
                ),
              ),
              Container(
                height: 38,
                width: 1,
                color: Colors.white.withValues(alpha: 0.22),
              ),
              Expanded(
                child: _HeroNumber(
                  label: 'COMPLETED',
                  value: '$completedCount',
                ),
              ),
              Container(
                height: 38,
                width: 1,
                color: Colors.white.withValues(alpha: 0.22),
              ),
              Expanded(
                child: _HeroNumber(
                  label: 'PROGRESS',
                  value: '${(progress * 100).round()}%',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: Colors.white.withValues(alpha: 0.2),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(Color(0xFF74E0BE)),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onViewTasks,
              icon: const Icon(Icons.add_task_rounded),
              label: const AppText('Manage teaching tasks'),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF173B4D),
                padding: const EdgeInsets.symmetric(vertical: 12),
                textStyle: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroNumber extends StatelessWidget {
  const _HeroNumber({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 3),
          AppText(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.72),
                  fontSize: 9,
                  letterSpacing: 0.45,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(
                title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              AppText(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(width: 8),
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              visualDensity: VisualDensity.compact,
            ),
            child: AppText(actionLabel!),
          ),
        ],
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    required this.caption,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  final String title;
  final String value;
  final String caption;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Material(
      color: colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          constraints: const BoxConstraints(minHeight: 126),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: colors.outlineVariant.withValues(alpha: 0.65)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: accent, size: 21),
                  ),
                  const Spacer(),
                  Icon(Icons.arrow_outward_rounded,
                      size: 16, color: colors.onSurfaceVariant),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  AppText(
                    value,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          height: 1,
                        ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: AppText(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              AppText(
                caption,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FocusAreaData {
  const _FocusAreaData({
    required this.title,
    required this.count,
    required this.icon,
    required this.color,
  });

  final String title;
  final int count;
  final IconData icon;
  final Color color;
}

class _FocusAreaCard extends StatelessWidget {
  const _FocusAreaCard({required this.items});

  final List<_FocusAreaData> items;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border:
            Border.all(color: colors.outlineVariant.withValues(alpha: 0.65)),
      ),
      child: Column(
        children: [
          for (var index = 0; index < items.length; index++) ...[
            if (index > 0)
              Divider(
                height: 1,
                indent: 16,
                endIndent: 16,
                color: colors.outlineVariant.withValues(alpha: 0.55),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: items[index].color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(items[index].icon,
                        color: items[index].color, size: 21),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppText(
                      items[index].title,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  Container(
                    constraints: const BoxConstraints(minWidth: 34),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: items[index].color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: AppText(
                      '${items[index].count}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: items[index].color,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded,
                    size: 16, color: colors.onSurfaceVariant),
                const SizedBox(width: 7),
                Expanded(
                  child: AppText(
                    'Counts show open tasks in each teaching category.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TeachingTaskCard extends StatelessWidget {
  const _TeachingTaskCard({
    required this.task,
    required this.onTap,
    this.highlight = false,
    this.completed = false,
  });

  final StudyTask task;
  final VoidCallback onTap;
  final bool highlight;
  final bool completed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent =
        completed ? const Color(0xFF2AA889) : _categoryColor(task.type);
    final icon =
        completed ? Icons.check_circle_rounded : _categoryIcon(task.type);

    return Material(
      color: highlight
          ? accent.withValues(alpha: 0.075)
          : colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: highlight
                  ? accent.withValues(alpha: 0.35)
                  : colors.outlineVariant.withValues(alpha: 0.65),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: accent, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        decoration:
                            completed ? TextDecoration.lineThrough : null,
                        color: completed ? colors.onSurfaceVariant : null,
                      ),
                    ),
                    const SizedBox(height: 5),
                    AppText(
                      task.course.trim().isEmpty
                          ? task.type
                          : '${task.course}  •  ${task.type}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Wrap(
                      spacing: 7,
                      runSpacing: 6,
                      children: [
                        _InfoChip(
                          icon: Icons.calendar_today_rounded,
                          label: _formatDate(task.dueDate),
                        ),
                        if (!completed)
                          _InfoChip(
                            icon: Icons.flag_outlined,
                            label: _priorityLabel(task.priority),
                            color: _priorityColor(task.priority),
                          )
                        else
                          const _InfoChip(
                            icon: Icons.done_rounded,
                            label: 'Completed',
                            color: Color(0xFF2AA889),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }

  static Color _categoryColor(String type) {
    switch (type.trim().toLowerCase()) {
      case 'lesson planning':
        return const Color(0xFF4779A8);
      case 'grading':
        return const Color(0xFFE3A348);
      case 'teaching':
        return const Color(0xFF2AA889);
      case 'meeting':
        return const Color(0xFF8A70B5);
      default:
        return const Color(0xFF5D8994);
    }
  }

  static IconData _categoryIcon(String type) {
    switch (type.trim().toLowerCase()) {
      case 'lesson planning':
        return Icons.edit_calendar_rounded;
      case 'grading':
        return Icons.rate_review_outlined;
      case 'teaching':
        return Icons.co_present_rounded;
      case 'meeting':
        return Icons.groups_2_outlined;
      default:
        return Icons.assignment_outlined;
    }
  }

  static String _priorityLabel(TaskPriority priority) {
    switch (priority) {
      case TaskPriority.low:
        return 'Low priority';
      case TaskPriority.medium:
        return 'Medium priority';
      case TaskPriority.high:
        return 'High priority';
    }
  }

  static Color _priorityColor(TaskPriority priority) {
    switch (priority) {
      case TaskPriority.low:
        return const Color(0xFF2E9B70);
      case TaskPriority.medium:
        return const Color(0xFFB07B2C);
      case TaskPriority.high:
        return const Color(0xFFD9534F);
    }
  }

  static String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({
    required this.icon,
    required this.label,
    this.color,
  });

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final accent = color ?? colors.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: accent),
          const SizedBox(width: 5),
          AppText(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}

class _EmptyTeachingState extends StatelessWidget {
  const _EmptyTeachingState({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border:
            Border.all(color: colors.outlineVariant.withValues(alpha: 0.65)),
      ),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFF2AA889).withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: const Color(0xFF2AA889), size: 26),
          ),
          const SizedBox(height: 12),
          AppText(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 5),
          AppText(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.35,
                ),
          ),
        ],
      ),
    );
  }
}

class _QuickAccessCard extends StatelessWidget {
  const _QuickAccessCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Material(
      color: colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: colors.outlineVariant.withValues(alpha: 0.65)),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: accent, size: 24),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      title,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 4),
                    AppText(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                            height: 1.3,
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.arrow_forward_ios_rounded,
                  size: 15, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
