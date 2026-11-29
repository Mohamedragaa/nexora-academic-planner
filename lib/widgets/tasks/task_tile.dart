import 'package:student_academic_planner/app/app_text.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/study_task.dart';

class TaskTile extends StatefulWidget {
  const TaskTile({
    super.key,
    required this.task,
    this.onTap,
    this.showCompletion = false,
    this.onCompletionChanged,
    this.onDelete,
  });

  final StudyTask task;
  final VoidCallback? onTap;
  final bool showCompletion;
  final ValueChanged<bool?>? onCompletionChanged;
  final VoidCallback? onDelete;

  @override
  State<TaskTile> createState() => _TaskTileState();
}

class _TaskTileState extends State<TaskTile> {
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _startCountdownTimer();
  }

  @override
  void didUpdateWidget(covariant TaskTile oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.task.reminderAt != widget.task.reminderAt ||
        oldWidget.task.isDone != widget.task.isDone) {
      _startCountdownTimer();
    }
  }

  void _startCountdownTimer() {
    _countdownTimer?.cancel();
    _countdownTimer = null;

    final reminderAt = widget.task.reminderAt;

    if (widget.task.isDone ||
        reminderAt == null ||
        !reminderAt.isAfter(DateTime.now())) {
      return;
    }

    _countdownTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) {
        if (!mounted) return;

        if (!reminderAt.isAfter(DateTime.now())) {
          _countdownTimer?.cancel();
          _countdownTimer = null;
        }

        setState(() {});
      },
    );
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  IconData _iconForType(String type) {
    return switch (type) {
      'Exam' => Icons.school_rounded,
      'Study' => Icons.menu_book_rounded,
      _ => Icons.assignment_rounded,
    };
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  String _formatRemaining(Duration remaining) {
    if (remaining.isNegative || remaining == Duration.zero) {
      return '0s';
    }

    final days = remaining.inDays;
    final hours = remaining.inHours % 24;
    final minutes = remaining.inMinutes % 60;
    final seconds = remaining.inSeconds % 60;

    if (days > 0) {
      if (hours > 0) {
        return '${days}d ${hours}h';
      }

      return '${days}d';
    }

    if (remaining.inHours > 0) {
      if (minutes > 0) {
        return '${remaining.inHours}h ${minutes}m';
      }

      return '${remaining.inHours}h';
    }

    if (remaining.inMinutes > 0) {
      if (seconds > 0) {
        return '${remaining.inMinutes}m ${seconds}s';
      }

      return '${remaining.inMinutes}m';
    }

    return '${remaining.inSeconds}s';
  }

  String _priorityLabel(TaskPriority priority) {
    return switch (priority) {
      TaskPriority.high => 'High',
      TaskPriority.medium => 'Medium',
      TaskPriority.low => 'Low',
    };
  }

  Color _priorityColor(TaskPriority priority) {
    return switch (priority) {
      TaskPriority.high => Colors.red,
      TaskPriority.medium => Colors.orange,
      TaskPriority.low => Colors.green,
    };
  }

  String _reminderLabel(DateTime? reminderAt, bool isDone) {
    if (reminderAt == null) {
      return 'No reminder';
    }

    if (isDone) {
      return 'Reminder off (completed)';
    }

    final remaining = reminderAt.difference(DateTime.now());

    if (remaining <= Duration.zero) {
      return 'Reminder time passed';
    }

    return 'Reminder: ${_formatRemaining(remaining)} left';
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final theme = Theme.of(context);
    final overdue = task.isOverdue;
    final priorityColor = _priorityColor(task.priority);

    final reminderAt = task.reminderAt;

    final reminderActive = !task.isDone &&
        reminderAt != null &&
        reminderAt.isAfter(DateTime.now());

    final reminderColor = reminderActive
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 7,
          ),
          leading: widget.showCompletion
              ? Checkbox(
                  value: task.isDone,
                  onChanged: widget.onCompletionChanged,
                )
              : Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    _iconForType(task.type),
                    color: theme.colorScheme.onSecondaryContainer,
                  ),
                ),
          title: AppText(
            task.title,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              decoration: task.isDone ? TextDecoration.lineThrough : null,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                AppText(
                  widget.showCompletion
                      ? '${task.course} • ${task.type}'
                      : '${task.course} • ${_formatDate(task.dueDate)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (widget.showCompletion) ...[
                  const SizedBox(height: 3),
                  AppText(
                    'Due ${_formatDate(task.dueDate)}',
                    style: TextStyle(
                      color: overdue
                          ? Colors.red
                          : theme.colorScheme.onSurfaceVariant,
                      fontWeight: overdue ? FontWeight.w700 : FontWeight.normal,
                    ),
                  ),
                ],
                const SizedBox(height: 7),
                Wrap(
                  spacing: 6,
                  runSpacing: 5,
                  children: [
                    _buildBadge(
                      label: _priorityLabel(task.priority),
                      color: priorityColor,
                    ),
                    _buildBadge(
                      label: _reminderLabel(
                        reminderAt,
                        task.isDone,
                      ),
                      color: reminderColor,
                      icon: reminderActive
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_off_outlined,
                    ),
                    if (overdue)
                      _buildBadge(
                        label: 'Overdue',
                        color: Colors.red,
                        icon: Icons.warning_amber_rounded,
                      ),
                  ],
                ),
                if (widget.showCompletion && task.notes.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  AppText(
                    task.notes,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          trailing: widget.showCompletion
              ? IconButton(
                  tooltip: localizeUiText('Delete task'),
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: widget.onDelete,
                )
              : Icon(
                  Icons.chevron_right_rounded,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
          onTap: widget.onTap,
        ),
      ),
    );
  }

  Widget _buildBadge({
    required String label,
    required Color color,
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: color.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: 13,
              color: color,
            ),
            const SizedBox(width: 3),
          ],
          AppText(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
