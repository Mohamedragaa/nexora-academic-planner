enum TaskPriority {
  low,
  medium,
  high,
}

class StudyTask {
  StudyTask({
    required this.title,
    required this.course,
    required this.type,
    required this.dueDate,
    this.courseId,
    this.notes = '',
    this.priority = TaskPriority.medium,
    this.isDone = false,
    this.reminderAt,
  });

  String title;

  // Keep the course name for compatibility with existing tasks.
  String course;

  // Store the Firestore document ID of the selected course.
  // Nullable to support personal tasks and older tasks.
  String? courseId;

  String type;

  // The deadline of the task.
  DateTime dueDate;

  // Optional task notes.
  String notes;

  // Task priority.
  TaskPriority priority;

  // Completion status.
  bool isDone;

  // Optional date and time for a local notification reminder.
  // Null means that no reminder has been configured.
  DateTime? reminderAt;

  bool get isOverdue {
    final now = DateTime.now();

    return !isDone && dueDate.isBefore(now) && !_isSameDay(dueDate, now);
  }

  static bool _isSameDay(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }
}
