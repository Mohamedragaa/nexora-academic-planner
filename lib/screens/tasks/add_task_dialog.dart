import 'package:student_academic_planner/app/app_text.dart';
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/study_task.dart';
import '../../services/role_data_paths.dart';

class _CourseOption {
  const _CourseOption({
    required this.id,
    required this.name,
    this.isDeleted = false,
  });

  final String id;
  final String name;
  final bool isDeleted;
}

const String _deletedCourseChoice = '__studyflow_deleted_course__';

class AddTaskDialog extends StatefulWidget {
  const AddTaskDialog({
    super.key,
    this.task,
    this.initialDueDate,
  });

  final StudyTask? task;
  final DateTime? initialDueDate;

  @override
  State<AddTaskDialog> createState() => _AddTaskDialogState();
}

class _AddTaskDialogState extends State<AddTaskDialog> {
  final _formKey = GlobalKey<FormState>();

  final _titleController = TextEditingController();
  final _notesController = TextEditingController();

  late String _type;
  late TaskPriority _priority;
  late DateTime _dueDate;

  String? _selectedCourse;
  String? _selectedCourseId;

  String _userType = 'student';

  bool _isSaving = false;
  bool _isLoadingProfile = true;

  String? _profileError;

  // Null means that the task has no reminder configured.
  DateTime? _reminderAt;
  Timer? _countdownTimer;

  bool get _isEditing => widget.task != null;

  CollectionReference<Map<String, dynamic>>? get _coursesCollection {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) return null;

    return RoleDataPaths.coursesCollection(
      userId: user.uid,
      role: _userType,
    );
  }

  // Students and teachers must select a course.
  // Personal users can create tasks without a course.
  bool get _requiresCourse {
    if (_userType == 'student' || _userType == 'teacher') {
      return true;
    }

    final oldCourse = widget.task?.course.trim() ?? '';

    return _isEditing && oldCourse.isNotEmpty;
  }

  List<String> get _availableTaskTypes {
    final List<String> types;

    switch (_userType) {
      case 'teacher':
        types = [
          'Lesson Planning',
          'Grading',
          'Teaching',
          'Meeting',
          'Other',
        ];
        break;

      case 'personal':
        types = [
          'Personal',
          'Work',
          'Shopping',
          'Health',
          'Other',
        ];
        break;

      case 'student':
      default:
        types = [
          'Assignment',
          'Exam',
          'Study',
        ];
        break;
    }

    if (!types.contains(_type)) {
      types.add(_type);
    }

    return types;
  }

  String _defaultTaskType(String userType) {
    switch (userType) {
      case 'teacher':
        return 'Lesson Planning';

      case 'personal':
        return 'Personal';

      case 'student':
      default:
        return 'Assignment';
    }
  }

  @override
  void initState() {
    super.initState();

    final task = widget.task;

    _titleController.text = task?.title ?? '';
    _notesController.text = task?.notes ?? '';

    _selectedCourse =
        task?.course.trim().isNotEmpty == true ? task!.course.trim() : null;

    _selectedCourseId = task?.courseId;

    _type = task?.type ?? 'Assignment';
    _priority = task?.priority ?? TaskPriority.medium;

    // Preserve the original reminder when editing a task.
    _reminderAt = task?.reminderAt;
    _startCountdownTimer();

    // When opened from the calendar, use its selected date.
    // When editing, preserve the task's original date.
    _dueDate = task?.dueDate ??
        widget.initialDueDate ??
        DateTime.now().add(const Duration(days: 1));

    _loadUserProfile();
  }

  Future<void> _loadUserProfile() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      if (!mounted) return;

      setState(() {
        _isLoadingProfile = false;
        _profileError = 'Please sign in again.';
      });

      return;
    }

    try {
      final document = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      if (!mounted) return;

      final data = document.data();
      final storedType = data?['userType'];

      const validTypes = {
        'student',
        'teacher',
        'personal',
      };

      if (storedType is! String || !validTypes.contains(storedType)) {
        setState(() {
          _isLoadingProfile = false;
          _profileError = 'Your experience could not be identified. '
              'Please check your profile settings.';
        });

        return;
      }

      setState(() {
        _userType = storedType;

        if (!_isEditing) {
          _type = _defaultTaskType(storedType);
        }

        _isLoadingProfile = false;
        _profileError = null;
      });
    } catch (error, stackTrace) {
      debugPrint('[ADD TASK] Profile loading error: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      setState(() {
        _isLoadingProfile = false;
        _profileError = 'Could not load your profile. '
            'Check your connection and try again.';
      });
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _titleController.dispose();
    _notesController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingProfile) {
      return AlertDialog(
        title: const AppText('Loading'),
        content: const SizedBox(
          height: 80,
          child: Center(
            child: CircularProgressIndicator(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const AppText('Cancel'),
          ),
        ],
      );
    }

    if (_profileError != null) {
      return AlertDialog(
        title: const AppText('Unable to load profile'),
        content: AppText(_profileError!),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const AppText('Cancel'),
          ),
          FilledButton.icon(
            onPressed: _isSaving
                ? null
                : () {
                    setState(() {
                      _isLoadingProfile = true;
                      _profileError = null;
                    });

                    _loadUserProfile();
                  },
            icon: const Icon(Icons.refresh_rounded),
            label: const AppText('Retry'),
          ),
        ],
      );
    }

    final collection = _coursesCollection;

    return AlertDialog(
      title: AppText(_isEditing ? 'Edit task' : 'Add task'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Task title.
              TextFormField(
                controller: _titleController,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: localizeUiText('Task title'),
                  prefixIcon: Icon(Icons.edit_note_rounded),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter a task title.';
                  }

                  return null;
                },
              ),

              // Course selection.
              if (_requiresCourse) ...[
                const SizedBox(height: 12),
                if (collection == null)
                  const Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppText(
                      'Please sign in again to load your courses.',
                    ),
                  )
                else
                  StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: collection.snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const AppText(
                              'Could not load courses. '
                              'Check your connection.',
                            ),
                            TextButton.icon(
                              onPressed: () => setState(() {}),
                              icon: const Icon(Icons.refresh_rounded),
                              label: const AppText('Retry'),
                            ),
                          ],
                        );
                      }

                      if (snapshot.connectionState == ConnectionState.waiting &&
                          !snapshot.hasData) {
                        return const Padding(
                          padding: EdgeInsets.all(12),
                          child: Center(
                            child: CircularProgressIndicator(),
                          ),
                        );
                      }

                      // Keep both the Firestore ID and course name.
                      final courses = snapshot.data?.docs
                              .map((document) {
                                final rawName = document.data()['name'];

                                final name =
                                    rawName is String ? rawName.trim() : '';

                                if (name.isEmpty) {
                                  return null;
                                }

                                return _CourseOption(
                                  id: document.id,
                                  name: name,
                                );
                              })
                              .whereType<_CourseOption>()
                              .toList() ??
                          <_CourseOption>[];

                      courses.sort(
                        (a, b) => a.name
                            .toLowerCase()
                            .compareTo(b.name.toLowerCase()),
                      );

                      final oldCourse = widget.task?.course.trim() ?? '';
                      final oldCourseId = widget.task?.courseId;

                      final oldCourseExists =
                          oldCourseId != null && oldCourseId.isNotEmpty
                              ? courses.any(
                                  (course) => course.id == oldCourseId,
                                )
                              : courses.any(
                                  (course) => course.name == oldCourse,
                                );

                      final availableCourses = [...courses];

                      // Keep a deleted course visible while editing.
                      if (oldCourse.isNotEmpty && !oldCourseExists) {
                        availableCourses.add(
                          _CourseOption(
                            id: oldCourseId?.isNotEmpty == true
                                ? oldCourseId!
                                : _deletedCourseChoice,
                            name: oldCourse,
                            isDeleted: true,
                          ),
                        );
                      }

                      String? selectedValue;

                      if (_selectedCourseId != null &&
                          availableCourses.any(
                            (course) => course.id == _selectedCourseId,
                          )) {
                        selectedValue = _selectedCourseId;
                      } else if (_selectedCourse?.isNotEmpty == true) {
                        final matchingCourses = availableCourses.where(
                          (course) =>
                              !course.isDeleted &&
                              course.name == _selectedCourse,
                        );

                        if (matchingCourses.isNotEmpty) {
                          selectedValue = matchingCourses.first.id;
                        } else {
                          final deletedCourses = availableCourses.where(
                            (course) =>
                                course.isDeleted &&
                                course.name == _selectedCourse,
                          );

                          if (deletedCourses.isNotEmpty) {
                            selectedValue = deletedCourses.first.id;
                          }
                        }
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          DropdownButtonFormField<String>(
                            key: ValueKey(
                              availableCourses
                                  .map(
                                    (course) => '${course.id}:${course.name}',
                                  )
                                  .join('|'),
                            ),
                            initialValue: selectedValue,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: localizeUiText('Course'),
                              prefixIcon: Icon(
                                Icons.menu_book_rounded,
                              ),
                            ),
                            hint: const AppText('Select a course'),
                            items: availableCourses.map((course) {
                              return DropdownMenuItem<String>(
                                value: course.id,
                                child: AppText(
                                  course.isDeleted
                                      ? '${course.name} (no longer available)'
                                      : course.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }).toList(),
                            onChanged: _isSaving
                                ? null
                                : (value) {
                                    if (value == null) return;

                                    final selectedCourse =
                                        availableCourses.firstWhere(
                                      (course) => course.id == value,
                                    );

                                    setState(() {
                                      _selectedCourseId = selectedCourse.id;
                                      _selectedCourse = selectedCourse.name;
                                    });
                                  },
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Please select a course.';
                              }

                              return null;
                            },
                          ),
                          if (courses.isEmpty) ...[
                            const SizedBox(height: 8),
                            const AppText(
                              'You have no saved courses yet. '
                              'Add a course from the Courses tab first.',
                              style: TextStyle(fontSize: 12),
                            ),
                          ],
                          if (oldCourse.isNotEmpty && !oldCourseExists) ...[
                            const SizedBox(height: 6),
                            const AppText(
                              'This task uses a course that is no '
                              'longer in your course list. You can '
                              'select another course.',
                              style: TextStyle(fontSize: 12),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
              ],

              const SizedBox(height: 12),

              // Task category.
              DropdownButtonFormField<String>(
                key: ValueKey(_userType),
                initialValue: _type,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: localizeUiText('Category'),
                  prefixIcon: Icon(Icons.category_outlined),
                ),
                items: _availableTaskTypes.map((type) {
                  return DropdownMenuItem<String>(
                    value: type,
                    child: AppText(type),
                  );
                }).toList(),
                onChanged: _isSaving
                    ? null
                    : (value) {
                        if (value != null) {
                          setState(() {
                            _type = value;
                          });
                        }
                      },
              ),

              const SizedBox(height: 12),

              // Priority.
              DropdownButtonFormField<TaskPriority>(
                initialValue: _priority,
                decoration: InputDecoration(
                  labelText: localizeUiText('Priority'),
                  prefixIcon: Icon(Icons.flag_outlined),
                ),
                items: const [
                  DropdownMenuItem(
                    value: TaskPriority.high,
                    child: AppText('High'),
                  ),
                  DropdownMenuItem(
                    value: TaskPriority.medium,
                    child: AppText('Medium'),
                  ),
                  DropdownMenuItem(
                    value: TaskPriority.low,
                    child: AppText('Low'),
                  ),
                ],
                onChanged: _isSaving
                    ? null
                    : (value) {
                        if (value != null) {
                          setState(() {
                            _priority = value;
                          });
                        }
                      },
              ),

              const SizedBox(height: 12),

              // Optional notes.
              TextFormField(
                controller: _notesController,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: localizeUiText('Notes (optional)'),
                  prefixIcon: Icon(Icons.notes_rounded),
                  alignLabelWithHint: true,
                ),
              ),

              const SizedBox(height: 12),

              // Due date.
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_month_rounded),
                label: AppText('Due: ${_formatDate(_dueDate)}'),
                onPressed: _isSaving ? null : _pickDate,
              ),

              const SizedBox(height: 12),

              // Optional task reminder.
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const AppText('Task reminder'),
                subtitle: AppText(
                  _reminderAt == null
                      ? 'Get a notification at a time you choose.'
                      : 'Reminder: ${_formatDateTime(_reminderAt!)}',
                ),
                secondary: const Icon(
                  Icons.notifications_active_outlined,
                ),
                value: _reminderAt != null,
                onChanged: _isSaving
                    ? null
                    : (enabled) async {
                        if (!enabled) {
                          setState(() {
                            _reminderAt = null;
                          });
                        } else {
                          await _pickReminderDateTime();
                        }
                      },
              ),

              if (_reminderAt != null) ...[
                const SizedBox(height: 4),
                _buildReminderCountdown(),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.schedule_rounded,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppText(
                        _formatDateTime(_reminderAt!),
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                    TextButton(
                      onPressed: _isSaving ? null : _pickReminderDateTime,
                      child: const AppText('Change'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          child: const AppText('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _isSaving ? null : _saveTask,
          icon: _isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                  ),
                )
              : Icon(
                  _isEditing ? Icons.save_rounded : Icons.add_rounded,
                ),
          label: AppText(
            _isSaving
                ? 'Saving...'
                : (_isEditing ? 'Save changes' : 'Save task'),
          ),
        ),
      ],
    );
  }

  // Suggest one hour before the due date, or one hour from now
  // if the suggested time has already passed.
  DateTime _suggestedReminderDateTime() {
    final suggested = _dueDate.subtract(const Duration(hours: 1));

    if (suggested.isAfter(DateTime.now())) {
      return suggested;
    }

    return DateTime.now().add(const Duration(hours: 1));
  }

  // Let the user choose a future reminder date and time.
  Future<void> _pickReminderDateTime() async {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);

    var initialReminder = _reminderAt ?? _suggestedReminderDateTime();

    // DatePicker's initial date must not be before its first date.
    if (DateUtils.dateOnly(initialReminder).isBefore(today)) {
      initialReminder = _suggestedReminderDateTime();

      if (DateUtils.dateOnly(initialReminder).isBefore(today)) {
        initialReminder = now.add(const Duration(hours: 1));
      }
    }

    final selectedDate = await showDatePicker(
      context: context,
      initialDate: DateUtils.dateOnly(initialReminder),
      firstDate: today,
      lastDate: DateTime(now.year + 10, 12, 31),
      helpText: 'Select reminder date',
    );

    if (selectedDate == null || !mounted) return;

    final selectedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initialReminder),
      helpText: 'Select reminder time',
    );

    if (selectedTime == null || !mounted) return;

    final selectedReminder = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      selectedTime.hour,
      selectedTime.minute,
    );

    if (!selectedReminder.isAfter(DateTime.now())) {
      _showMessage(
        'Choose a reminder time in the future.',
      );
      return;
    }

    setState(() {
      _reminderAt = selectedReminder;
    });
    _startCountdownTimer();
  }

  void _startCountdownTimer() {
    _countdownTimer?.cancel();
    if (_reminderAt == null) return;

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) {
        _countdownTimer?.cancel();
        return;
      }
      setState(() {});
      if (!_reminderAt!.isAfter(DateTime.now())) {
        _countdownTimer?.cancel();
      }
    });
  }

  Widget _buildReminderCountdown() {
    final remaining = _reminderAt!.difference(DateTime.now());
    if (remaining.isNegative || remaining == Duration.zero) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const AppText('Reminder time has arrived.'),
      );
    }

    var totalSeconds = remaining.inSeconds;
    final weeks = totalSeconds ~/ Duration.secondsPerDay ~/ 7;
    totalSeconds -= weeks * 7 * Duration.secondsPerDay;
    final days = totalSeconds ~/ Duration.secondsPerDay;
    totalSeconds -= days * Duration.secondsPerDay;
    final hours = totalSeconds ~/ Duration.secondsPerHour;
    totalSeconds -= hours * Duration.secondsPerHour;
    final minutes = totalSeconds ~/ Duration.secondsPerMinute;
    final seconds = totalSeconds % Duration.secondsPerMinute;

    final parts = <String>[];
    if (weeks > 0) parts.add('$weeks ${weeks == 1 ? 'week' : 'weeks'}');
    if (days > 0 || weeks > 0) parts.add('$days ${days == 1 ? 'day' : 'days'}');
    parts.add('$hours ${hours == 1 ? 'hour' : 'hours'}');
    parts.add('$minutes ${minutes == 1 ? 'minute' : 'minutes'}');
    parts.add('$seconds ${seconds == 1 ? 'second' : 'seconds'}');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context)
            .colorScheme
            .primaryContainer
            .withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.hourglass_bottom_rounded,
                  size: 18, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 6),
              const AppText('Time remaining',
                  style: TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 6),
          AppText(parts.join('  ·  '),
              style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();

    final selected = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 10),
    );

    if (selected != null && mounted) {
      setState(() {
        _dueDate = selected;
      });
    }
  }

  Future<void> _saveTask() async {
    if (_isSaving) return;

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    if (_reminderAt != null && !_reminderAt!.isAfter(DateTime.now())) {
      _showMessage(
        'The reminder time has passed. Choose a future time '
        'or turn the reminder off.',
      );
      return;
    }

    final requiresCourse = _requiresCourse;

    String course = requiresCourse ? (_selectedCourse?.trim() ?? '') : '';

    String? courseId;

    if (requiresCourse && course.isEmpty) {
      _showMessage('Please select a course.');
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      if (requiresCourse) {
        final collection = _coursesCollection;

        if (collection == null) {
          _showMessage('Please sign in again.');
          return;
        }

        // Verify that the selected course still exists.
        final currentCourses = await collection.get();

        if (!mounted) return;

        final selectedId = _selectedCourseId;

        QueryDocumentSnapshot<Map<String, dynamic>>? selectedDocument;

        if (selectedId != null && selectedId != _deletedCourseChoice) {
          for (final document in currentCourses.docs) {
            if (document.id != selectedId) continue;

            final rawName = document.data()['name'];
            final name = rawName is String ? rawName.trim() : '';

            if (name.isNotEmpty) {
              selectedDocument = document;
            }

            break;
          }
        }

        // Legacy task support: look up the course by name.
        if (selectedDocument == null && selectedId == null) {
          for (final document in currentCourses.docs) {
            final rawName = document.data()['name'];
            final name = rawName is String ? rawName.trim() : '';

            if (name == course && name.isNotEmpty) {
              selectedDocument = document;
              break;
            }
          }
        }

        final oldCourse = widget.task?.course.trim() ?? '';

        final hasSelectedId =
            selectedId != null && selectedId != _deletedCourseChoice;

        final selectedIdStillExists = hasSelectedId &&
            currentCourses.docs.any(
              (document) => document.id == selectedId,
            );

        final selectedNameStillExists = currentCourses.docs.any(
          (document) {
            final rawName = document.data()['name'];
            final name = rawName is String ? rawName.trim() : '';

            return name == course && name.isNotEmpty;
          },
        );

        final isDeletedSelection = selectedId == _deletedCourseChoice ||
            (hasSelectedId && !selectedIdStillExists) ||
            (selectedId == null && !selectedNameStillExists);

        // Preserve an existing association when its course was deleted.
        final editingWithDeletedCourse = _isEditing &&
            oldCourse.isNotEmpty &&
            oldCourse == course &&
            isDeletedSelection;

        if (selectedDocument != null) {
          final rawName = selectedDocument.data()['name'];

          course = rawName is String ? rawName.trim() : '';
          courseId = selectedDocument.id;
        } else if (editingWithDeletedCourse) {
          course = oldCourse;
          courseId = widget.task?.courseId;
        } else {
          _showMessage(
            'This course no longer exists. '
            'Please select another course.',
          );

          return;
        }
      }

      final existingTask = widget.task;

      final updatedTask = StudyTask(
        title: _titleController.text.trim(),
        course: course,
        courseId: courseId,
        type: _type,
        dueDate: _dueDate,
        notes: _notesController.text.trim(),
        priority: _priority,
        isDone: existingTask?.isDone ?? false,

        // Keep the optional reminder with the task.
        reminderAt: _reminderAt,
      );

      if (!mounted) return;

      Navigator.pop(context, updatedTask);
    } catch (error, stackTrace) {
      debugPrint('[ADD TASK] Save validation error: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      _showMessage(
        requiresCourse
            ? 'Could not verify the selected course. Please try again.'
            : 'Could not prepare the task. Please try again.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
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
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  String _formatDateTime(DateTime date) {
    final dateText = _formatDate(date);

    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');

    return '$dateText at $hour:$minute';
  }
}
