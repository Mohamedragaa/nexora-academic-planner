import 'package:student_academic_planner/app/app_text.dart';
import 'package:flutter/material.dart';

import '../../models/study_task.dart';

/// Personal-only task form. Student and Teacher keep using AddTaskDialog.
class PersonalTaskFormDialog extends StatefulWidget {
  const PersonalTaskFormDialog({
    super.key,
    this.task,
    this.initialDueDate,
  });

  final StudyTask? task;
  final DateTime? initialDueDate;

  @override
  State<PersonalTaskFormDialog> createState() => _PersonalTaskFormDialogState();
}

class _PersonalTaskFormDialogState extends State<PersonalTaskFormDialog> {
  static const _defaultCategories = <String>[
    'Personal',
    'Study',
    'Work',
    'Health',
    'Errands',
    'Other',
  ];

  static const _sage = Color(0xFF56866D);
  static const _olive = Color(0xFF315C49);
  static const _cream = Color(0xFFF7F5EF);

  late final TextEditingController _titleController;
  late final TextEditingController _notesController;
  late DateTime _dueDate;
  late TaskPriority _priority;
  late String _category;
  int _reminderChoice = -1;
  DateTime? _originalReminderAt;
  bool _saving = false;

  bool get _isEditing => widget.task != null;

  List<String> get _categories {
    final existing = widget.task?.type.trim() ?? '';
    return [
      ..._defaultCategories,
      if (existing.isNotEmpty && !_defaultCategories.contains(existing))
        existing,
    ];
  }

  @override
  void initState() {
    super.initState();
    final task = widget.task;
    _titleController = TextEditingController(text: task?.title ?? '');
    _notesController = TextEditingController(text: task?.notes ?? '');
    _dueDate = task?.dueDate ?? widget.initialDueDate ?? DateTime.now();
    _priority = task?.priority ?? TaskPriority.medium;
    final existingCategory = task?.type.trim() ?? '';
    _category = existingCategory.isEmpty ? 'Personal' : existingCategory;
    _originalReminderAt = task?.reminderAt;
    final reminderMinutes = _getReminderMinutes(task?.reminderAt, _dueDate);
    if (reminderMinutes != null) {
      _reminderChoice = reminderMinutes;
    } else if (task?.reminderAt != null) {
      _reminderChoice = -2;
    } else {
      _reminderChoice = -1;
    }
  }

  int? _getReminderMinutes(DateTime? reminderAt, DateTime dueDate) {
    if (reminderAt == null) return null;
    final difference = dueDate.difference(reminderAt).inMinutes;
    const options = <int>[5, 10, 15, 30, 60];
    if (options.contains(difference)) return difference;
    return null;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Choose due date',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _dueDate = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _dueDate.hour,
        _dueDate.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dueDate),
      helpText: 'Choose due time',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _dueDate = DateTime(
        _dueDate.year,
        _dueDate.month,
        _dueDate.day,
        picked.hour,
        picked.minute,
      );
    });
  }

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

  void _save() {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: AppText('Enter a task name first.')),
      );
      return;
    }

    setState(() => _saving = true);
    final reminderAt = _reminderChoice == -1
        ? null
        : _reminderChoice == -2
            ? _originalReminderAt
            : _dueDate.subtract(Duration(minutes: _reminderChoice));

    final task = StudyTask(
      title: title,
      course: widget.task?.course ?? '',
      courseId: widget.task?.courseId,
      type: _category,
      notes: _notesController.text.trim(),
      dueDate: _dueDate,
      priority: _priority,
      isDone: widget.task?.isDone ?? false,
      reminderAt: reminderAt,
    );

    Navigator.of(context).pop(task);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final colors = theme.colorScheme;
    final surface = dark ? colors.surface : _cream;
    final fieldFill = dark ? colors.surfaceContainerHighest : Colors.white;
    final labelColor = dark ? colors.onSurfaceVariant : _olive;
    final dateLabel =
        MaterialLocalizations.of(context).formatMediumDate(_dueDate);
    final timeLabel = TimeOfDay.fromDateTime(_dueDate).format(context);

    return AlertDialog(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      titlePadding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
      contentPadding: const EdgeInsets.fromLTRB(22, 8, 22, 12),
      actionsPadding: const EdgeInsets.fromLTRB(22, 0, 22, 20),
      title: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: _sage.withValues(alpha: .14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              _isEditing ? Icons.edit_note_rounded : Icons.add_task_rounded,
              color: _sage,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: AppText(
              _isEditing ? 'Edit personal task' : 'Add new task',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: dark ? colors.onSurface : _olive,
              ),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              TextField(
                controller: _titleController,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: _inputDecoration(
                  label: 'Task name',
                  hint: 'What do you need to do?',
                  icon: Icons.checklist_rounded,
                  fill: fieldFill,
                ),
                onSubmitted: (_) => _save(),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<TaskPriority>(
                initialValue: _priority,
                decoration: _inputDecoration(
                  label: 'Priority',
                  icon: Icons.flag_rounded,
                  fill: fieldFill,
                ),
                items: TaskPriority.values.map((priority) {
                  return DropdownMenuItem<TaskPriority>(
                    value: priority,
                    child: AppText(_priorityLabel(priority)),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _priority = value);
                },
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: _inputDecoration(
                  label: 'Category',
                  icon: Icons.category_outlined,
                  fill: fieldFill,
                ),
                items: _categories.map((category) {
                  return DropdownMenuItem<String>(
                    value: category,
                    child: AppText(category),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _category = value);
                },
              ),
              const SizedBox(height: 18),
              AppText(
                'Due date',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: labelColor,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _SelectionButton(
                      icon: Icons.calendar_month_rounded,
                      label: dateLabel,
                      onPressed: _pickDate,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SelectionButton(
                      icon: Icons.schedule_rounded,
                      label: timeLabel,
                      onPressed: _pickTime,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                initialValue: _reminderChoice,
                decoration: _inputDecoration(
                  label: 'Reminder',
                  icon: Icons.notifications_active_outlined,
                  fill: fieldFill,
                ),
                items: [
                  const DropdownMenuItem<int>(
                      value: -1, child: AppText('No reminder')),
                  if (_reminderChoice == -2)
                    const DropdownMenuItem<int>(
                      value: -2,
                      child: AppText('Keep existing custom reminder'),
                    ),
                  const DropdownMenuItem<int>(
                      value: 5, child: AppText('5 minutes before')),
                  const DropdownMenuItem<int>(
                      value: 10, child: AppText('10 minutes before')),
                  const DropdownMenuItem<int>(
                      value: 15, child: AppText('15 minutes before')),
                  const DropdownMenuItem<int>(
                      value: 30, child: AppText('30 minutes before')),
                  const DropdownMenuItem<int>(
                      value: 60, child: AppText('1 hour before')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _reminderChoice = value);
                },
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _notesController,
                minLines: 2,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: _inputDecoration(
                  label: 'Notes (optional)',
                  hint: 'Add a detail or small reminder...',
                  icon: Icons.notes_rounded,
                  fill: fieldFill,
                  alignIconTop: true,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const AppText('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _saving ? null : _save,
          style: FilledButton.styleFrom(
            backgroundColor: _sage,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          ),
          icon: Icon(_isEditing ? Icons.save_rounded : Icons.add_rounded),
          label: AppText(_isEditing ? 'Save changes' : 'Add task'),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
    required Color fill,
    String? hint,
    bool alignIconTop = false,
  }) {
    return InputDecoration(
      labelText: localizeUiText(label),
      hintText: hint == null ? null : localizeUiText(hint),
      prefixIcon: Padding(
        padding: EdgeInsets.only(top: alignIconTop ? 12 : 0),
        child: Icon(icon, color: _sage),
      ),
      filled: true,
      fillColor: fill,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: _sage.withValues(alpha: .22)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _sage, width: 1.5),
      ),
    );
  }
}

class _SelectionButton extends StatelessWidget {
  const _SelectionButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: AppText(label, maxLines: 2, overflow: TextOverflow.ellipsis),
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.primary,
        alignment: AlignmentDirectional.centerStart,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
