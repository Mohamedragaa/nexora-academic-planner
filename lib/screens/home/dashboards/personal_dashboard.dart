import 'package:student_academic_planner/app/app_text.dart';
import 'package:flutter/material.dart';

import '../../../models/study_task.dart';

/// Sage & Cream dashboard for the Personal workspace.
///
/// This dashboard intentionally only uses the callbacks already exposed by
/// HomeScreen, so Student and Teacher navigation remain untouched.
class PersonalDashboard extends StatelessWidget {
  const PersonalDashboard({
    super.key,
    required this.tasks,
    required this.onViewTasks,
    this.onOpenTasksFilter,
  });

  final List<StudyTask> tasks;
  final VoidCallback onViewTasks;
  final ValueChanged<String>? onOpenTasksFilter;

  static const Color _background = Color(0xFFF4F3E8);
  static const Color _card = Color(0xFFFFFEF9);
  static const Color _green = Color(0xFF56866D);
  static const Color _greenDark = Color(0xFF315C49);
  static const Color _greenMuted = Color(0xFF829D85);
  static const Color _softGreen = Color(0xFFE5EBDD);
  static const Color _softPink = Color(0xFFF8E6E6);
  static const Color _softLavender = Color(0xFFEDE6F4);
  static const Color _ink = Color(0xFF26392E);
  static const Color _mutedInk = Color(0xFF6E7B70);

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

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
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colors = theme.colorScheme;
    final today = _dateOnly(DateTime.now());

    final completed = tasks.where((task) => task.isDone).length;
    final pending = tasks.where((task) => !task.isDone).length;
    final dueToday = tasks.where((task) {
      return !task.isDone && _dateOnly(task.dueDate) == today;
    }).toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    final overdue = tasks.where((task) {
      return !task.isDone && _dateOnly(task.dueDate).isBefore(today);
    }).length;
    final upcoming = tasks.where((task) {
      return !task.isDone && _dateOnly(task.dueDate).isAfter(today);
    }).toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    final progress = tasks.isEmpty ? 0.0 : completed / tasks.length;

    final pageBackground = isDark ? colors.surface : _background;
    final cardColor = isDark ? colors.surfaceContainerLow : _card;
    final primaryText = isDark ? colors.onSurface : _ink;
    final secondaryText = isDark ? colors.onSurfaceVariant : _mutedInk;

    return Container(
      color: pageBackground,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 34),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _PersonalHeader(
              primaryText: primaryText,
              secondaryText: secondaryText,
              isDark: isDark,
            ),
            const SizedBox(height: 20),
            _PersonalHeroCard(
              allTasks: tasks.length,
              pendingTasks: pending,
              completedTasks: completed,
              progress: progress,
              onTap: onViewTasks,
            ),
            const SizedBox(height: 22),
            _SectionHeading(
              title: 'Your overview',
              subtitle: 'A little clarity for the day ahead.',
              textColor: primaryText,
              secondaryColor: secondaryText,
            ),
            const SizedBox(height: 13),
            LayoutBuilder(
              builder: (context, constraints) {
                const gap = 12.0;
                final cardWidth = (constraints.maxWidth - gap) / 2;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    _MetricCard(
                      width: cardWidth,
                      title: 'Due today',
                      value: dueToday.length,
                      caption: dueToday.isEmpty
                          ? 'Room to breathe'
                          : 'Keep your focus',
                      icon: Icons.today_rounded,
                      background: _softGreen,
                      foreground: _greenDark,
                      onTap: () => _openFilter('Today'),
                    ),
                    _MetricCard(
                      width: cardWidth,
                      title: 'Overdue',
                      value: overdue,
                      caption: overdue == 0
                          ? 'You are up to date'
                          : 'Needs attention',
                      icon: Icons.schedule_rounded,
                      background: _softPink,
                      foreground: const Color(0xFF9D5558),
                      onTap: () => _openFilter('Overdue'),
                    ),
                    _MetricCard(
                      width: cardWidth,
                      title: 'All tasks',
                      value: tasks.length,
                      caption: 'Your personal list',
                      icon: Icons.checklist_rounded,
                      background: isDark
                          ? colors.surfaceContainerHighest
                          : const Color(0xFFE9F0E3),
                      foreground: isDark ? colors.onSurface : _greenDark,
                      onTap: () => _openFilter('All'),
                    ),
                    _MetricCard(
                      width: cardWidth,
                      title: 'Completed',
                      value: completed,
                      caption: 'Every step counts',
                      icon: Icons.task_alt_rounded,
                      background: _softLavender,
                      foreground: const Color(0xFF6C5C86),
                      onTap: () => _openFilter('Completed'),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 26),
            _SectionHeading(
              title: "Today's tasks",
              subtitle: dueToday.isEmpty
                  ? 'Nothing is due today. Enjoy the breathing room.'
                  : '${dueToday.length} ${dueToday.length == 1 ? 'task' : 'tasks'} on your list today.',
              textColor: primaryText,
              secondaryColor: secondaryText,
              trailing: TextButton.icon(
                onPressed: () => _openFilter('Today'),
                icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                label: const AppText('View all'),
              ),
            ),
            const SizedBox(height: 12),
            if (dueToday.isEmpty)
              _EmptyPanel(
                icon: Icons.spa_rounded,
                title: 'A clear day starts here',
                message: tasks.isEmpty
                    ? 'Add your first personal task and make a plan that feels right for you.'
                    : 'You have no unfinished tasks due today. You can plan ahead whenever you are ready.',
                background: cardColor,
                foreground: primaryText,
                secondary: secondaryText,
                actionLabel:
                    tasks.isEmpty ? 'Create your first task' : 'Open my tasks',
                onAction: onViewTasks,
              )
            else
              ...dueToday.take(4).map(
                    (task) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _TaskPreviewCard(
                        task: task,
                        background: cardColor,
                        foreground: primaryText,
                        secondary: secondaryText,
                        accent: _green,
                        onTap: () => _openFilter('Today'),
                      ),
                    ),
                  ),
            const SizedBox(height: 18),
            _SectionHeading(
              title: 'Coming up',
              subtitle: upcoming.isEmpty
                  ? 'Your next steps will show up here.'
                  : 'A quick look at what is ahead.',
              textColor: primaryText,
              secondaryColor: secondaryText,
              trailing: TextButton.icon(
                onPressed: () => _openFilter('Upcoming'),
                icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                label: const AppText('View all'),
              ),
            ),
            const SizedBox(height: 12),
            if (upcoming.isEmpty)
              _CompactEmptyPanel(
                text: 'No upcoming tasks right now.',
                background: cardColor,
                foreground: secondaryText,
              )
            else
              ...upcoming.take(3).map(
                    (task) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _TaskPreviewCard(
                        task: task,
                        background: cardColor,
                        foreground: primaryText,
                        secondary: secondaryText,
                        accent: _greenMuted,
                        onTap: () => _openFilter('Upcoming'),
                      ),
                    ),
                  ),
            const SizedBox(height: 18),
            _ProgressPanel(
              completed: completed,
              total: tasks.length,
              progress: progress,
              background: cardColor,
              foreground: primaryText,
              secondary: secondaryText,
              onTap: () => _openFilter('Completed'),
            ),
            const SizedBox(height: 18),
            _QuickActionsPanel(
              background: cardColor,
              foreground: primaryText,
              secondary: secondaryText,
              onAllTasks: () => _openFilter('All'),
              onToday: () => _openFilter('Today'),
              onToDo: () => _openFilter('To do'),
              onOverdue: () => _openFilter('Overdue'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PersonalHeader extends StatelessWidget {
  const _PersonalHeader({
    required this.primaryText,
    required this.secondaryText,
    required this.isDark,
  });

  final Color primaryText;
  final Color secondaryText;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Good morning'
        : hour < 17
            ? 'Good afternoon'
            : 'Good evening';

    return Row(
      children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF344E41) : const Color(0xFFE1E9D9),
            borderRadius: BorderRadius.circular(17),
          ),
          child: Icon(
            Icons.spa_rounded,
            color: isDark ? const Color(0xFFE4EBDD) : const Color(0xFF315C49),
            size: 27,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(
                '$greeting 👋',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: primaryText,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 3),
              AppText(
                'Your personal space, at your own pace.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: secondaryText,
                    ),
              ),
            ],
          ),
        ),
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: .08)
                : Colors.white.withValues(alpha: .75),
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.notifications_none_rounded, color: primaryText),
        ),
      ],
    );
  }
}

class _PersonalHeroCard extends StatelessWidget {
  const _PersonalHeroCard({
    required this.allTasks,
    required this.pendingTasks,
    required this.completedTasks,
    required this.progress,
    required this.onTap,
  });

  final int allTasks;
  final int pendingTasks;
  final int completedTasks;
  final double progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(28),
        child: Ink(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF527D63), Color(0xFF315C49)],
            ),
            borderRadius: BorderRadius.circular(28),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -8,
                top: -16,
                child: Icon(
                  Icons.spa_rounded,
                  size: 116,
                  color: Colors.white.withValues(alpha: .08),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: AppText(
                          'Make room for what matters',
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    height: 1.2,
                                  ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 65,
                        height: 65,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CircularProgressIndicator(
                              value: progress,
                              strokeWidth: 5,
                              backgroundColor:
                                  Colors.white.withValues(alpha: .2),
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                  Color(0xFFDDE8D5)),
                            ),
                            Center(
                              child: AppText(
                                '${(progress * 100).round()}%',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  AppText(
                    'Small steps make a meaningful day.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: .84),
                        ),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      _HeroMetric(label: 'All tasks', value: '$allTasks'),
                      const _HeroDivider(),
                      _HeroMetric(label: 'To do', value: '$pendingTasks'),
                      const _HeroDivider(),
                      _HeroMetric(label: 'Completed', value: '$completedTasks'),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      AppText(
                        'View your task list',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.arrow_forward_rounded,
                          color: Colors.white, size: 18),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText(
            value,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                ),
          ),
          const SizedBox(height: 2),
          AppText(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Colors.white.withValues(alpha: .82),
                ),
          ),
        ],
      ),
    );
  }
}

class _HeroDivider extends StatelessWidget {
  const _HeroDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 35,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      color: Colors.white.withValues(alpha: .28),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    required this.subtitle,
    required this.textColor,
    required this.secondaryColor,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final Color textColor;
  final Color secondaryColor;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(
                title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: textColor,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -.2,
                    ),
              ),
              const SizedBox(height: 4),
              AppText(
                subtitle,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: secondaryColor,
                    ),
              ),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.width,
    required this.title,
    required this.value,
    required this.caption,
    required this.icon,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  final double width;
  final String title;
  final int value;
  final String caption;
  final IconData icon;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(23),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(23),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: AppText(
                        title,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: foreground,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    Icon(icon,
                        color: foreground.withValues(alpha: .85), size: 20),
                  ],
                ),
                const SizedBox(height: 12),
                AppText(
                  '$value',
                  style: Theme.of(context).textTheme.displaySmall?.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.w900,
                        height: 1,
                      ),
                ),
                const SizedBox(height: 9),
                AppText(
                  caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: foreground.withValues(alpha: .85),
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

class _TaskPreviewCard extends StatelessWidget {
  const _TaskPreviewCard({
    required this.task,
    required this.background,
    required this.foreground,
    required this.secondary,
    required this.accent,
    required this.onTap,
  });

  final StudyTask task;
  final Color background;
  final Color foreground;
  final Color secondary;
  final Color accent;
  final VoidCallback onTap;

  String _priorityLabel() {
    switch (task.priority) {
      case TaskPriority.high:
        return 'High priority';
      case TaskPriority.medium:
        return 'Medium priority';
      case TaskPriority.low:
        return 'Low priority';
    }
  }

  @override
  Widget build(BuildContext context) {
    final timeLabel = TimeOfDay.fromDateTime(task.dueDate).format(context);
    final subtitleParts = <String>[];
    if (task.course.trim().isNotEmpty) subtitleParts.add(task.course.trim());
    subtitleParts.add(_priorityLabel());

    return Material(
      color: background,
      borderRadius: BorderRadius.circular(21),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(21),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(21),
            border: Border.all(color: accent.withValues(alpha: .2)),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.circle_outlined, color: accent, size: 21),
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
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: foreground,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 5),
                    AppText(
                      subtitleParts.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: secondary,
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Icon(Icons.schedule_rounded, size: 16, color: secondary),
                  const SizedBox(height: 4),
                  AppText(
                    timeLabel,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: foreground,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({
    required this.icon,
    required this.title,
    required this.message,
    required this.background,
    required this.foreground,
    required this.secondary,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final Color background;
  final Color foreground;
  final Color secondary;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: const BoxDecoration(
              color: Color(0xFFE5EBDD),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: const Color(0xFF315C49), size: 28),
          ),
          const SizedBox(height: 13),
          AppText(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 6),
          AppText(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: secondary,
                  height: 1.4,
                ),
          ),
          const SizedBox(height: 16),
          FilledButton.tonal(
            onPressed: onAction,
            child: AppText(actionLabel),
          ),
        ],
      ),
    );
  }
}

class _CompactEmptyPanel extends StatelessWidget {
  const _CompactEmptyPanel({
    required this.text,
    required this.background,
    required this.foreground,
  });

  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(Icons.event_available_rounded, color: foreground),
          const SizedBox(width: 10),
          Expanded(
            child: AppText(
              text,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: foreground,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressPanel extends StatelessWidget {
  const _ProgressPanel({
    required this.completed,
    required this.total,
    required this.progress,
    required this.background,
    required this.foreground,
    required this.secondary,
    required this.onTap,
  });

  final int completed;
  final int total;
  final double progress;
  final Color background;
  final Color foreground;
  final Color secondary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(23),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(23),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              SizedBox(
                width: 54,
                height: 54,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: progress,
                      strokeWidth: 5,
                      backgroundColor: const Color(0xFFE4EBDD),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                          Color(0xFF56866D)),
                    ),
                    const Center(
                      child: Icon(
                        Icons.check_rounded,
                        color: Color(0xFF315C49),
                        size: 23,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      'Your progress',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: foreground,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 4),
                    AppText(
                      total == 0
                          ? 'Every good plan starts with one small step.'
                          : '$completed of $total tasks completed.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: secondary,
                          ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: secondary),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionsPanel extends StatelessWidget {
  const _QuickActionsPanel({
    required this.background,
    required this.foreground,
    required this.secondary,
    required this.onAllTasks,
    required this.onToday,
    required this.onToDo,
    required this.onOverdue,
  });

  final Color background;
  final Color foreground;
  final Color secondary;
  final VoidCallback onAllTasks;
  final VoidCallback onToday;
  final VoidCallback onToDo;
  final VoidCallback onOverdue;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(23),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText(
            'Quick actions',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 5),
          AppText(
            'Jump straight to what needs your attention.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: secondary,
                ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _QuickActionChip(
                icon: Icons.list_alt_rounded,
                label: 'All tasks',
                onTap: onAllTasks,
              ),
              _QuickActionChip(
                icon: Icons.today_rounded,
                label: 'Due today',
                onTap: onToday,
              ),
              _QuickActionChip(
                icon: Icons.pending_actions_rounded,
                label: 'To do',
                onTap: onToDo,
              ),
              _QuickActionChip(
                icon: Icons.warning_amber_rounded,
                label: 'Overdue',
                onTap: onOverdue,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickActionChip extends StatelessWidget {
  const _QuickActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(icon, size: 17, color: const Color(0xFF315C49)),
      label: AppText(label),
      onPressed: onTap,
      backgroundColor: const Color(0xFFE5EBDD),
      labelStyle: const TextStyle(
        color: Color(0xFF315C49),
        fontWeight: FontWeight.w700,
      ),
      side: BorderSide.none,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
    );
  }
}
