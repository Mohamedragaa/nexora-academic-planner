import 'package:student_academic_planner/app/app_text.dart';
import 'package:flutter/material.dart';

import '../../models/lesson_schedule.dart';

/// Form used to create or edit a teacher lesson.
///
/// This widget only manages the form UI.
/// Firestore operations are handled by LessonScheduleService.
class LessonFormDialog extends StatefulWidget {
  const LessonFormDialog({
    super.key,
    required this.courses,
    this.lesson,
  });

  final List<LessonCourseOption> courses;
  final LessonSchedule? lesson;

  @override
  State<LessonFormDialog> createState() => _LessonFormDialogState();
}

class _LessonFormDialogState extends State<LessonFormDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _titleController;
  late final TextEditingController _locationController;
  late final TextEditingController _onlineLinkController;
  late final TextEditingController _notesController;

  late DateTime _lessonDate;
  late DateTime _startsAt;
  late DateTime _endsAt;

  String? _selectedCourseId;
  int? _reminderMinutesBefore;

  String? _validationError;

  bool get _isEditing => widget.lesson != null;

  @override
  void initState() {
    super.initState();

    final existingLesson = widget.lesson;
    final now = DateTime.now();

    // Use the next whole hour as the default start time.
    final defaultStart = DateTime(
      now.year,
      now.month,
      now.day,
      now.hour + 1,
    );

    _startsAt = existingLesson?.startsAt ?? defaultStart;

    _endsAt = existingLesson?.endsAt ?? _startsAt.add(const Duration(hours: 1));

    _lessonDate = DateUtils.dateOnly(_startsAt);

    _titleController = TextEditingController(
      text: existingLesson?.title ?? '',
    );

    _locationController = TextEditingController(
      text: existingLesson?.location ?? '',
    );

    _onlineLinkController = TextEditingController(
      text: existingLesson?.onlineLink ?? '',
    );

    _notesController = TextEditingController(
      text: existingLesson?.notes ?? '',
    );

    _reminderMinutesBefore = existingLesson?.reminderMinutesBefore;

    // Only allow selection of subjects that currently exist.
    final existingCourseId = existingLesson?.courseId ?? '';

    final courseExists = widget.courses.any(
      (course) => course.id == existingCourseId,
    );

    _selectedCourseId =
        courseExists && existingCourseId.isNotEmpty ? existingCourseId : null;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _onlineLinkController.dispose();
    _notesController.dispose();

    super.dispose();
  }

  DateTime _combineDateAndTime(
    DateTime date,
    TimeOfDay time,
  ) {
    return DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
  }

  Future<void> _selectDate() async {
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: _lessonDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Select lesson date',
    );

    if (selectedDate == null || !mounted) {
      return;
    }

    setState(() {
      _lessonDate = DateUtils.dateOnly(selectedDate);

      final startTime = TimeOfDay.fromDateTime(_startsAt);
      final endTime = TimeOfDay.fromDateTime(_endsAt);

      _startsAt = _combineDateAndTime(
        _lessonDate,
        startTime,
      );

      _endsAt = _combineDateAndTime(
        _lessonDate,
        endTime,
      );

      _validationError = null;
    });
  }

  Future<void> _selectTime({
    required bool isStartTime,
  }) async {
    final currentTime = TimeOfDay.fromDateTime(
      isStartTime ? _startsAt : _endsAt,
    );

    final selectedTime = await showTimePicker(
      context: context,
      initialTime: currentTime,
      helpText:
          isStartTime ? 'Select lesson start time' : 'Select lesson end time',
    );

    if (selectedTime == null || !mounted) {
      return;
    }

    setState(() {
      final selectedDateTime = _combineDateAndTime(
        _lessonDate,
        selectedTime,
      );

      if (isStartTime) {
        _startsAt = selectedDateTime;
      } else {
        _endsAt = selectedDateTime;
      }

      _validationError = null;
    });
  }

  String _formatDate(DateTime date) {
    final localizations = MaterialLocalizations.of(context);

    return localizations.formatMediumDate(date);
  }

  String _formatTime(DateTime date) {
    return TimeOfDay.fromDateTime(date).format(context);
  }

  String? _validateOnlineLink(String? value) {
    final link = (value ?? '').trim();

    if (link.isEmpty) {
      return null;
    }

    final uri = Uri.tryParse(link);

    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      return 'Enter a valid link starting with http:// or https://';
    }

    return null;
  }

  void _saveLesson() {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (!_endsAt.isAfter(_startsAt)) {
      setState(() {
        _validationError = 'The end time must be after the start time.';
      });

      return;
    }

    LessonCourseOption? selectedCourse;

    for (final course in widget.courses) {
      if (course.id == _selectedCourseId) {
        selectedCourse = course;
        break;
      }
    }

    final existingLesson = widget.lesson;

    final result = LessonSchedule(
      id: existingLesson?.id ?? '',
      title: _titleController.text.trim(),
      courseId: selectedCourse?.id ?? '',
      courseName: selectedCourse?.name ?? '',
      startsAt: _startsAt,
      endsAt: _endsAt,
      location: _locationController.text.trim(),
      onlineLink: _onlineLinkController.text.trim(),
      notes: _notesController.text.trim(),
      reminderMinutesBefore: _reminderMinutesBefore,
    );

    Navigator.of(context).pop(result);
  }

  Widget _buildSectionTitle({
    required IconData icon,
    required String title,
  }) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(
            icon,
            size: 21,
            color: colors.primary,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: AppText(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateSelector() {
    return OutlinedButton.icon(
      onPressed: _selectDate,
      icon: const Icon(Icons.calendar_month_rounded),
      label: AppText(_formatDate(_lessonDate)),
      style: OutlinedButton.styleFrom(
        alignment: AlignmentDirectional.centerStart,
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 15,
        ),
      ),
    );
  }

  Widget _buildTimeSelector({
    required String label,
    required DateTime value,
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    final colors = Theme.of(context).colorScheme;

    return Expanded(
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 14,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 20,
              color: colors.primary,
            ),
            const SizedBox(height: 7),
            AppText(
              label,
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 4),
            AppText(
              _formatTime(value),
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReminderSelector() {
    const reminderOptions = <int, String>{
      -1: 'No reminder',
      0: 'At lesson start',
      5: '5 minutes before',
      10: '10 minutes before',
      15: '15 minutes before',
      30: '30 minutes before',
      60: '1 hour before',
    };

    return DropdownButtonFormField<int>(
      initialValue: _reminderMinutesBefore ?? -1,
      decoration: InputDecoration(
        labelText: localizeUiText('Lesson reminder'),
        prefixIcon: Icon(Icons.notifications_active_outlined),
        border: OutlineInputBorder(),
      ),
      items: reminderOptions.entries.map((entry) {
        return DropdownMenuItem<int>(
          value: entry.key,
          child: AppText(entry.value),
        );
      }).toList(),
      onChanged: (value) {
        setState(() {
          _reminderMinutesBefore = value == null || value == -1 ? null : value;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final existingCourseIsMissing =
        (widget.lesson?.courseId.isNotEmpty ?? false) &&
            _selectedCourseId == null;

    return AlertDialog(
      icon: Icon(
        _isEditing
            ? Icons.edit_calendar_rounded
            : Icons.event_available_rounded,
        color: colors.primary,
        size: 30,
      ),
      title: AppText(
        _isEditing ? 'Edit Lesson' : 'Schedule a Lesson',
        textAlign: TextAlign.center,
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _titleController,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  maxLength: 200,
                  decoration: InputDecoration(
                    labelText: localizeUiText('Lesson title *'),
                    hintText:
                        localizeUiText('e.g. Introduction to programming'),
                    prefixIcon: Icon(Icons.menu_book_rounded),
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Enter a lesson title.';
                    }

                    return null;
                  },
                ),
                const SizedBox(height: 14),
                _buildSectionTitle(
                  icon: Icons.school_outlined,
                  title: 'Subject',
                ),
                DropdownButtonFormField<String>(
                  initialValue: _selectedCourseId ?? '',
                  decoration: InputDecoration(
                    labelText: localizeUiText('Related subject'),
                    prefixIcon: Icon(Icons.library_books_outlined),
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<String>(
                      value: '',
                      child: AppText('No subject selected'),
                    ),
                    ...widget.courses.map(
                      (course) => DropdownMenuItem<String>(
                        value: course.id,
                        child: AppText(
                          course.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _selectedCourseId =
                          value == null || value.isEmpty ? null : value;
                    });
                  },
                ),
                if (widget.courses.isEmpty) ...[
                  const SizedBox(height: 8),
                  AppText(
                    'You can schedule a lesson without a subject. '
                    'Add subjects first to link lessons to them.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                  ),
                ],
                if (existingCourseIsMissing) ...[
                  const SizedBox(height: 8),
                  AppText(
                    'The previously linked subject is no longer available. '
                    'Choose another subject or save without one.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.error,
                        ),
                  ),
                ],
                const SizedBox(height: 24),
                _buildSectionTitle(
                  icon: Icons.schedule_rounded,
                  title: 'Date and time',
                ),
                _buildDateSelector(),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _buildTimeSelector(
                      label: 'Starts',
                      value: _startsAt,
                      icon: Icons.play_circle_outline_rounded,
                      onPressed: () => _selectTime(
                        isStartTime: true,
                      ),
                    ),
                    const SizedBox(width: 10),
                    _buildTimeSelector(
                      label: 'Ends',
                      value: _endsAt,
                      icon: Icons.stop_circle_outlined,
                      onPressed: () => _selectTime(
                        isStartTime: false,
                      ),
                    ),
                  ],
                ),
                if (_validationError != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colors.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: AppText(
                      _validationError!,
                      style: TextStyle(
                        color: colors.onErrorContainer,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                _buildSectionTitle(
                  icon: Icons.place_outlined,
                  title: 'Location',
                ),
                TextFormField(
                  controller: _locationController,
                  textCapitalization: TextCapitalization.sentences,
                  maxLength: 300,
                  decoration: InputDecoration(
                    labelText: localizeUiText('Classroom or location'),
                    hintText: localizeUiText('e.g. Room 204'),
                    prefixIcon: Icon(Icons.location_on_outlined),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _onlineLinkController,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.next,
                  maxLength: 2048,
                  decoration: InputDecoration(
                    labelText: localizeUiText('Online meeting link'),
                    hintText: localizeUiText('https://...'),
                    prefixIcon: Icon(Icons.video_call_outlined),
                    border: OutlineInputBorder(),
                    helperText: localizeUiText(
                        'Optional. Use a complete http:// or https:// URL.'),
                  ),
                  validator: _validateOnlineLink,
                ),
                const SizedBox(height: 22),
                _buildSectionTitle(
                  icon: Icons.notes_rounded,
                  title: 'Preparation notes',
                ),
                TextFormField(
                  controller: _notesController,
                  textCapitalization: TextCapitalization.sentences,
                  minLines: 3,
                  maxLines: 5,
                  maxLength: 5000,
                  decoration: InputDecoration(
                    labelText: localizeUiText('Notes'),
                    hintText: localizeUiText(
                        'What should you prepare for this lesson?'),
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                _buildReminderSelector(),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const AppText('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _saveLesson,
          icon: Icon(
            _isEditing ? Icons.save_rounded : Icons.add_rounded,
          ),
          label: AppText(
            _isEditing ? 'Save Changes' : 'Add Lesson',
          ),
        ),
      ],
    );
  }
}
