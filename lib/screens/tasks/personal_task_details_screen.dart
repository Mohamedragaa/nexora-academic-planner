import 'package:student_academic_planner/app/app_text.dart';
import 'package:flutter/material.dart';

import '../../models/study_task.dart';

/// Personal-only task details view. All data changes are delegated to HomeScreen.
class PersonalTaskDetailsScreen extends StatelessWidget {
  const PersonalTaskDetailsScreen({
    super.key,
    required this.task,
    required this.onEdit,
    required this.onToggleCompletion,
    required this.onDelete,
  });

  final StudyTask task;
  final VoidCallback onEdit;
  final ValueChanged<bool> onToggleCompletion;
  final VoidCallback onDelete;

  static const _sage = Color(0xFF56866D);
  static const _olive = Color(0xFF315C49);
  static const _cream = Color(0xFFF4F3E8);

  String _priorityLabel(TaskPriority priority) {
    switch (priority) {
      case TaskPriority.high:
        return 'High';
      case TaskPriority.medium:
        return 'Medium';
      case TaskPriority.low:
        return 'Low';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final background = dark ? colors.surface : _cream;
    final card = dark ? colors.surfaceContainerLow : Colors.white;
    final text = dark ? colors.onSurface : _olive;
    final dueDate =
        MaterialLocalizations.of(context).formatMediumDate(task.dueDate);
    final dueTime = TimeOfDay.fromDateTime(task.dueDate).format(context);
    final reminderAt = task.reminderAt;

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        title: const AppText('Task details'),
        actions: [
          IconButton(
            tooltip: localizeUiText('Edit task'),
            onPressed: () => _closeThen(context, onEdit),
            icon: const Icon(Icons.edit_outlined),
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'edit') _closeThen(context, onEdit);
              if (value == 'delete') _closeThen(context, onDelete);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: AppText('Edit task')),
              PopupMenuItem(value: 'delete', child: AppText('Delete task')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 30),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: _sage.withValues(alpha: .18)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: _sage.withValues(alpha: .14),
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: const Icon(Icons.task_alt_rounded,
                        color: _sage, size: 29),
                  ),
                  const SizedBox(height: 18),
                  AppText(
                    task.title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: text,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _StatusPill(
                        label: task.isDone ? 'Completed' : 'To do',
                        color: task.isDone ? _sage : colors.tertiary,
                      ),
                      _StatusPill(
                        label: _priorityLabel(task.priority),
                        color: task.priority == TaskPriority.high
                            ? colors.error
                            : _sage,
                      ),
                      _StatusPill(label: task.type, color: _olive),
                    ],
                  ),
                  const SizedBox(height: 22),
                  _DetailsRow(
                    icon: Icons.calendar_month_rounded,
                    title: 'Due date',
                    value: dueDate,
                  ),
                  const SizedBox(height: 15),
                  _DetailsRow(
                    icon: Icons.schedule_rounded,
                    title: 'Due time',
                    value: dueTime,
                  ),
                  if (task.course.trim().isNotEmpty) ...[
                    const SizedBox(height: 15),
                    _DetailsRow(
                      icon: Icons.menu_book_rounded,
                      title: 'Course',
                      value: task.course,
                    ),
                  ],
                  if (reminderAt != null) ...[
                    const SizedBox(height: 15),
                    _DetailsRow(
                      icon: Icons.notifications_active_outlined,
                      title: 'Reminder',
                      value:
                          '${MaterialLocalizations.of(context).formatMediumDate(reminderAt)} · ${TimeOfDay.fromDateTime(reminderAt).format(context)}',
                    ),
                  ],
                  if (task.notes.trim().isNotEmpty) ...[
                    const SizedBox(height: 22),
                    AppText(
                      'Notes',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: text,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: dark
                            ? colors.surfaceContainerHighest
                            : const Color(0xFFF7F7F1),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: SelectableText(task.notes),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () =>
                  _closeThen(context, () => onToggleCompletion(!task.isDone)),
              style: FilledButton.styleFrom(
                backgroundColor: _sage,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
              icon: Icon(task.isDone
                  ? Icons.undo_rounded
                  : Icons.check_circle_outline_rounded),
              label:
                  AppText(task.isDone ? 'Mark as to do' : 'Mark as completed'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => _closeThen(context, onEdit),
              icon: const Icon(Icons.edit_outlined),
              label: const AppText('Edit task'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _olive,
                padding: const EdgeInsets.symmetric(vertical: 14),
                side: BorderSide(color: _sage.withValues(alpha: .5)),
              ),
            ),
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: () => _closeThen(context, onDelete),
              icon: const Icon(Icons.delete_outline_rounded),
              label: const AppText('Delete task'),
              style: TextButton.styleFrom(foregroundColor: colors.error),
            ),
          ],
        ),
      ),
    );
  }

  void _closeThen(BuildContext context, VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }
}

class _DetailsRow extends StatelessWidget {
  const _DetailsRow({
    required this.icon,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: colors.primaryContainer.withValues(alpha: .55),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: colors.primary, size: 21),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(title,
                  style: Theme.of(context)
                      .textTheme
                      .labelMedium
                      ?.copyWith(color: colors.onSurfaceVariant)),
              const SizedBox(height: 3),
              AppText(value,
                  style: Theme.of(context)
                      .textTheme
                      .bodyLarge
                      ?.copyWith(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(30),
      ),
      child: AppText(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
      ),
    );
  }
}
