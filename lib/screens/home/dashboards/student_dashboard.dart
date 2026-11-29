import 'package:student_academic_planner/app/app_text.dart';
import 'package:flutter/material.dart';

import '../../../models/study_task.dart';
import '../../../screens/classrooms/student_gradebook_screen.dart';
import '../../../widgets/common/empty_card.dart';
import '../../../widgets/tasks/task_tile.dart';
import 'dashboard_components.dart';
import 'student_classroom_assignments_section.dart';

class StudentDashboard extends StatelessWidget {
  const StudentDashboard({
    super.key,
    required this.tasks,
    required this.onViewTasks,
    required this.onOpenAssistant,
    required this.onOpenTasksFilter,
  });

  final List<StudyTask> tasks;
  final VoidCallback onViewTasks;
  final VoidCallback onOpenAssistant;
  final ValueChanged<String> onOpenTasksFilter;

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());

    final completed = tasks.where((task) => task.isDone).length;
    final pending = tasks.length - completed;

    final overdue = tasks.where((task) {
      final dueDay = DateUtils.dateOnly(task.dueDate);
      return !task.isDone && dueDay.isBefore(today);
    }).length;

    final progress = tasks.isEmpty ? 0.0 : completed / tasks.length;

    final completedTasks = tasks.where((task) => task.isDone).toList()
      ..sort(
        (a, b) => b.dueDate.compareTo(a.dueDate),
      );

    final displayedCompletedTasks = completedTasks.take(3).toList();

    final welcomeSubtitle = tasks.isEmpty
        ? 'Start with your first task and build a study routine '
            'that works for you.'
        : 'Keep your courses, assignments, and study schedule '
            'under control.';

    final upcomingEmptyTitle = tasks.isEmpty
        ? 'No tasks yet'
        : overdue > 0
            ? 'No upcoming tasks'
            : 'You are all caught up!';

    final upcomingEmptySubtitle = tasks.isEmpty
        ? 'Add your first study task to get started.'
        : overdue > 0
            ? 'You have $overdue overdue '
                '${overdue == 1 ? 'task' : 'tasks'}. '
                'Open Tasks to review their deadlines.'
            : 'Add a task when you have something new to do.';

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 100),
      children: [
        // Welcome card and overall study progress.
        DashboardWelcomeCard(
          eyebrow: 'STUDENT WORKSPACE',
          title: 'Welcome back! 👋',
          subtitle: welcomeSubtitle,
          icon: Icons.school_rounded,
          progress: progress,
          progressLabel: tasks.isEmpty
              ? 'No tasks added yet'
              : '$completed of ${tasks.length} tasks completed',
        ),

        const SizedBox(height: 24),

        const DashboardSectionHeader(
          title: 'Your academic overview',
        ),

        const SizedBox(height: 12),

        // First row: all tasks and tasks to do.
        Row(
          children: [
            Expanded(
              child: DashboardStatCard(
                title: 'Total tasks',
                value: '${tasks.length}',
                icon: Icons.assignment_rounded,
                color: const Color(0xFF6750A4),
                onTap: () => onOpenTasksFilter('All'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DashboardStatCard(
                title: 'To do',
                value: '$pending',
                icon: Icons.schedule_rounded,
                color: const Color(0xFFE69A36),
                onTap: () => onOpenTasksFilter('To do'),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // Second row: completed and overdue tasks.
        Row(
          children: [
            Expanded(
              child: DashboardStatCard(
                title: 'Completed',
                value: '$completed',
                icon: Icons.task_alt_rounded,
                color: const Color(0xFF2E9B70),
                onTap: () => onOpenTasksFilter('Completed'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DashboardStatCard(
                title: 'Overdue',
                value: '$overdue',
                icon: Icons.warning_amber_rounded,
                color: const Color(0xFFD9534F),
                onTap: () => onOpenTasksFilter('Overdue'),
              ),
            ),
          ],
        ),

        const SizedBox(height: 24),

        // Weekly calendar and tasks for the selected date.
        _WeeklyCalendarSection(
          tasks: tasks,
          onViewAll: onViewTasks,
        ),

        const SizedBox(height: 24),

        // Upcoming tasks, sorted by due date.
        UpcomingTasksSection(
          tasks: tasks,
          onViewAll: onViewTasks,
          emptyTitle: upcomingEmptyTitle,
          emptySubtitle: upcomingEmptySubtitle,
        ),

        const SizedBox(height: 24),

        const StudentClassroomAssignmentsSection(),

        const SizedBox(height: 10),

        DashboardActionCard(
          title: 'Class gradebook',
          subtitle: 'Review your grades and teacher feedback.',
          icon: Icons.grade_rounded,
          onTap: () => Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => const StudentGradebookScreen(),
            ),
          ),
        ),

        const SizedBox(height: 24),

        // Recently due completed tasks.
        DashboardSectionHeader(
          title: 'Completed tasks',
          actionLabel: 'View all',
          onAction: () => onOpenTasksFilter('Completed'),
        ),

        const SizedBox(height: 12),

        if (displayedCompletedTasks.isEmpty)
          const EmptyCard(
            icon: Icons.task_alt_rounded,
            title: 'No completed tasks yet',
            subtitle: 'Tasks you complete will appear here.',
          )
        else
          ...displayedCompletedTasks.map(
            (task) => TaskTile(
              task: task,
              onTap: () => onOpenTasksFilter('Completed'),
            ),
          ),

        const SizedBox(height: 22),

        // Smart Study Planner entry point.
        DashboardActionCard(
          title: 'Smart Study Planner',
          subtitle: 'Plan study sessions and prepare for your exams.',
          icon: Icons.auto_awesome_rounded,
          onTap: onOpenAssistant,
        ),
      ],
    );
  }
}

// Weekly calendar displayed on the student dashboard.
class _WeeklyCalendarSection extends StatefulWidget {
  const _WeeklyCalendarSection({
    required this.tasks,
    required this.onViewAll,
  });

  final List<StudyTask> tasks;
  final VoidCallback onViewAll;

  @override
  State<_WeeklyCalendarSection> createState() => _WeeklyCalendarSectionState();
}

class _WeeklyCalendarSectionState extends State<_WeeklyCalendarSection> {
  late DateTime _selectedDate;

  static const List<String> _weekdays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static const List<String> _weekdayNames = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static const List<String> _months = [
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

  @override
  void initState() {
    super.initState();
    _selectedDate = DateUtils.dateOnly(DateTime.now());
  }

  // Calculate the Saturday at the beginning of the selected week.
  DateTime get _weekStart {
    // DateTime.weekday: Monday = 1 ... Saturday = 6, Sunday = 7.
    final daysSinceSaturday = (_selectedDate.weekday + 1) % 7;

    return DateUtils.dateOnly(
      _selectedDate.subtract(Duration(days: daysSinceSaturday)),
    );
  }

  // Generate seven dates beginning on Saturday.
  List<DateTime> get _weekDays {
    return List.generate(
      7,
      (index) => _weekStart.add(Duration(days: index)),
    );
  }

  // Return tasks due on the selected date.
  List<StudyTask> get _selectedDayTasks {
    final result = widget.tasks.where((task) {
      return DateUtils.isSameDay(task.dueDate, _selectedDate);
    }).toList();

    result.sort((a, b) => a.dueDate.compareTo(b.dueDate));

    return result;
  }

  // Count tasks due on a particular date.
  int _taskCountForDate(DateTime date) {
    return widget.tasks.where((task) {
      return DateUtils.isSameDay(task.dueDate, date);
    }).length;
  }

  String _formatMonth(DateTime date) {
    return '${_months[date.month - 1]} ${date.year}';
  }

  String _formatSelectedDate(DateTime date) {
    final weekday = _weekdayNames[date.weekday - 1];
    final month = _months[date.month - 1];

    return '$weekday, ${date.day} $month';
  }

  void _changeWeek(int amount) {
    setState(() {
      _selectedDate = DateUtils.dateOnly(
        _selectedDate.add(Duration(days: amount * 7)),
      );
    });
  }

  void _selectDate(DateTime date) {
    setState(() {
      _selectedDate = DateUtils.dateOnly(date);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final today = DateUtils.dateOnly(DateTime.now());
    final selectedTasks = _selectedDayTasks;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const DashboardSectionHeader(
          title: 'Weekly calendar',
        ),
        const SizedBox(height: 12),
        Card(
          elevation: 0,
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Month label and week navigation.
                Row(
                  children: [
                    Icon(
                      Icons.calendar_month_rounded,
                      color: colorScheme.primary,
                      size: 25,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppText(
                        _formatMonth(_selectedDate),
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                      ),
                    ),
                    IconButton(
                      tooltip: localizeUiText('Previous week'),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _changeWeek(-1),
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    IconButton(
                      tooltip: localizeUiText('Next week'),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _changeWeek(1),
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // Seven day cells, beginning on Saturday.
                Row(
                  children: _weekDays.map((date) {
                    final isSelected = DateUtils.isSameDay(
                      date,
                      _selectedDate,
                    );

                    final isToday = DateUtils.isSameDay(
                      date,
                      today,
                    );

                    final taskCount = _taskCountForDate(date);

                    final backgroundColor = isSelected
                        ? colorScheme.primary
                        : isToday
                            ? colorScheme.primaryContainer
                            : Colors.transparent;

                    final foregroundColor = isSelected
                        ? colorScheme.onPrimary
                        : isToday
                            ? colorScheme.onPrimaryContainer
                            : colorScheme.onSurface;

                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(13),
                            onTap: () => _selectDate(date),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                vertical: 10,
                                horizontal: 1,
                              ),
                              decoration: BoxDecoration(
                                color: backgroundColor,
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: isSelected
                                      ? colorScheme.primary
                                      : isToday
                                          ? colorScheme.primary
                                          : colorScheme.outlineVariant
                                              .withValues(alpha: 0.45),
                                  width: isSelected || isToday ? 1.4 : 0.7,
                                ),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AppText(
                                    _weekdays[date.weekday - 1],
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: foregroundColor,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  AppText(
                                    '${date.day}',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: foregroundColor,
                                    ),
                                  ),
                                  const SizedBox(height: 7),

                                  // Show the number of tasks for the day.
                                  Container(
                                    constraints: const BoxConstraints(
                                      minWidth: 19,
                                      minHeight: 19,
                                    ),
                                    alignment: Alignment.center,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: taskCount > 0
                                          ? isSelected
                                              ? colorScheme.onPrimary
                                                  .withValues(alpha: 0.18)
                                              : colorScheme.secondaryContainer
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: AppText(
                                      taskCount > 0
                                          ? taskCount > 99
                                              ? '99+'
                                              : '$taskCount'
                                          : ' ',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: isSelected
                                            ? colorScheme.onPrimary
                                            : colorScheme.onSecondaryContainer,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),

                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 16),

                // Selected day heading and number of tasks.
                Row(
                  children: [
                    Expanded(
                      child: AppText(
                        _formatSelectedDate(_selectedDate),
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: AppText(
                        '${selectedTasks.length} '
                        '${selectedTasks.length == 1 ? 'task' : 'tasks'}',
                        style:
                            Theme.of(context).textTheme.labelMedium?.copyWith(
                                  color: colorScheme.onSecondaryContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Empty state for the selected date.
                if (selectedTasks.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 22,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.event_available_rounded,
                          size: 36,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 10),
                        AppText(
                          'No tasks for this day',
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        const SizedBox(height: 4),
                        AppText(
                          'Select another date to see its tasks.',
                          textAlign: TextAlign.center,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                        ),
                      ],
                    ),
                  )

                // Tasks due on the selected date.
                else
                  ...selectedTasks.map(
                    (task) => _CalendarTaskRow(
                      task: task,
                      onTap: widget.onViewAll,
                    ),
                  ),

                const SizedBox(height: 12),

                // Navigate to the Tasks tab.
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: widget.onViewAll,
                    icon: const Icon(Icons.checklist_rounded),
                    label: const AppText('View all tasks'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// Compact task row inside the weekly calendar.
class _CalendarTaskRow extends StatelessWidget {
  const _CalendarTaskRow({
    required this.task,
    required this.onTap,
  });

  final StudyTask task;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    final priorityColor = switch (task.priority) {
      TaskPriority.high => colorScheme.error,
      TaskPriority.medium => const Color(0xFFE69A36),
      TaskPriority.low => colorScheme.tertiary,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                // Completion indicator.
                Icon(
                  task.isDone
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: task.isDone
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                  size: 22,
                ),

                const SizedBox(width: 10),

                // Task information.
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(
                        task.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              decoration: task.isDone
                                  ? TextDecoration.lineThrough
                                  : null,
                              color: task.isDone
                                  ? colorScheme.onSurfaceVariant
                                  : colorScheme.onSurface,
                            ),
                      ),
                      if (task.type.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        AppText(
                          task.type,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(width: 8),

                // Priority indicator.
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: priorityColor,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
