import 'package:flutter/material.dart';

import '../../models/study_task.dart';
import 'calendar_screen.dart';

class StudentCalendarScreen extends StatelessWidget {
  final List<StudyTask> tasks;
  final Future<void> Function(DateTime date) onAddTask;
  final VoidCallback onViewTasks;
  final Future<void> Function(StudyTask task)? onEditTask;
  final Future<void> Function(StudyTask task, bool isDone)?
      onToggleTaskCompletion;

  const StudentCalendarScreen({
    super.key,
    required this.tasks,
    required this.onAddTask,
    required this.onViewTasks,
    this.onEditTask,
    this.onToggleTaskCompletion,
  });

  @override
  Widget build(BuildContext context) {
    return CalendarScreen(
      tasks: tasks,
      onAddTask: onAddTask,
      onViewTasks: onViewTasks,
      onEditTask: onEditTask,
      onToggleTaskCompletion: onToggleTaskCompletion,
      userType: 'student',
    );
  }
}
