import 'package:student_academic_planner/app/app_text.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/lesson_schedule.dart';
import '../../models/study_task.dart';
import '../../models/academic_classroom.dart';
import '../../models/classroom_assignment.dart';
import '../../models/student_course_session.dart';
import '../../services/academic_classroom_assignment_service.dart';
import '../../services/academic_classroom_service.dart';
import '../../services/lesson_schedule_service.dart';
import '../../services/student_course_schedule_service.dart';
import '../classrooms/academic_classroom_detail_screen.dart';
import '../courses/course_details_screen.dart';

class _ClassroomAssignmentEvent {
  const _ClassroomAssignmentEvent({
    required this.classroom,
    required this.assignment,
  });

  final AcademicClassroom classroom;
  final ClassroomAssignment assignment;
}

/// Nexora calendar colors. Calendar data and lesson/task flows remain unchanged.
abstract final class _NexoraCalendarColors {
  static const Color navy = Color(0xFF111831);
  static const Color navySoft = Color(0xFF263C82);
  static const Color blue = Color(0xFF4F6BFF);
  static const Color violet = Color(0xFF8057E8);
  static const Color background = Color(0xFFF4F6FC);
  static const Color card = Color(0xFFFFFFFF);
  static const Color blueTint = Color(0xFFEDF1FF);
  static const Color violetTint = Color(0xFFF2EDFF);
  static const Color green = Color(0xFF209B73);
  static const Color red = Color(0xFFE15D6A);
  static const Color amber = Color(0xFFD99A36);
}

enum _CalendarView { week, month }

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({
    super.key,
    required this.tasks,
    required this.onAddTask,
    required this.onViewTasks,
    this.onEditTask,
    this.onToggleTaskCompletion,
    this.userType = 'student',
    this.onViewLessons,
  });

  final List<StudyTask> tasks;
  final Future<void> Function(DateTime date) onAddTask;
  final VoidCallback onViewTasks;

  final Future<void> Function(StudyTask task)? onEditTask;
  final Future<void> Function(StudyTask task, bool isDone)?
      onToggleTaskCompletion;

  /// The active StudyFlow experience.
  final String userType;

  /// Opens the teacher's lesson management screen.
  final VoidCallback? onViewLessons;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _selectedDate;
  late DateTime _visibleMonth;

  _CalendarView _view = _CalendarView.week;
  String _selectedTaskFilter = 'All';

  List<LessonSchedule> _lessons = [];
  bool _isLoadingLessons = false;
  Object? _lessonsError;

  StreamSubscription<List<LessonSchedule>>? _lessonsSubscription;
  int _lessonListenerGeneration = 0;
  StreamSubscription<List<AcademicClassroom>>? _classroomsSubscription;
  final Map<String, StreamSubscription<List<ClassroomAssignment>>>
      _assignmentSubscriptions = {};
  final Map<String, List<_ClassroomAssignmentEvent>> _assignmentsByClassroom =
      {};
  int _classroomListenerGeneration = 0;
  StreamSubscription<List<StudentCourseSession>>? _courseSessionsSubscription;
  List<StudentCourseSession> _courseSessions = [];

  static const List<String> _weekdays = [
    'Sat',
    'Sun',
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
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

    final today = DateUtils.dateOnly(DateTime.now());

    _selectedDate = today;
    _visibleMonth = DateTime(today.year, today.month);

    _listenToLessons();
    _listenToClassroomAssignments();
    _listenToCourseSessions();
  }

  @override
  void didUpdateWidget(covariant CalendarScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.userType != widget.userType) {
      _listenToLessons();
      _listenToClassroomAssignments();
      _listenToCourseSessions();
    }
  }

  @override
  void dispose() {
    _lessonListenerGeneration++;
    _lessonsSubscription?.cancel();
    _classroomListenerGeneration++;
    _classroomsSubscription?.cancel();
    for (final subscription in _assignmentSubscriptions.values) {
      subscription.cancel();
    }
    _courseSessionsSubscription?.cancel();
    super.dispose();
  }

  /// Loads lessons only for the teacher experience.
  ///
  /// Teacher lessons use their own collection. Student timetable sessions
  /// and classroom assignments are loaded by separate listeners.
  void _listenToLessons() {
    final generation = ++_lessonListenerGeneration;

    debugPrint(
      '[CALENDAR DEBUG] Starting lesson listener; '
      'userType=${widget.userType}, isTeacher=$_isTeacher',
    );

    _lessonsSubscription?.cancel();
    _lessonsSubscription = null;

    _lessons = [];
    _lessonsError = null;

    if (!_isTeacher) {
      _isLoadingLessons = false;
      return;
    }

    _isLoadingLessons = true;

    try {
      _lessonsSubscription =
          LessonScheduleService.instance.watchLessons().listen(
        (lessons) {
          if (!mounted || generation != _lessonListenerGeneration) {
            return;
          }

          debugPrint(
            '[CALENDAR DEBUG] Received ${lessons.length} lessons: '
            '${lessons.map((lesson) => '${lesson.title} | ${lesson.startsAt.toIso8601String()}').toList()}',
          );

          setState(() {
            _lessons = lessons;
            _isLoadingLessons = false;
            _lessonsError = null;
          });
        },
        onError: (Object error) {
          if (!mounted || generation != _lessonListenerGeneration) {
            return;
          }

          setState(() {
            _lessons = [];
            _isLoadingLessons = false;
            _lessonsError = error;
          });

          debugPrint('[CALENDAR] Could not load lessons: $error');
        },
      );
    } catch (error) {
      _isLoadingLessons = false;
      _lessonsError = error;

      debugPrint('[CALENDAR] Could not start lesson listener: $error');
    }
  }

  void _listenToClassroomAssignments() {
    final generation = ++_classroomListenerGeneration;
    _classroomsSubscription?.cancel();
    _classroomsSubscription = null;
    for (final subscription in _assignmentSubscriptions.values) {
      subscription.cancel();
    }
    _assignmentSubscriptions.clear();
    _assignmentsByClassroom.clear();

    if (!_isStudent) return;

    _classroomsSubscription =
        AcademicClassroomService().watchMyClassrooms().listen((classrooms) {
      if (!mounted || generation != _classroomListenerGeneration) return;
      final classroomIds = classrooms.map((classroom) => classroom.id).toSet();

      for (final classroomId in _assignmentSubscriptions.keys.toList()) {
        if (!classroomIds.contains(classroomId)) {
          _assignmentSubscriptions.remove(classroomId)?.cancel();
          _assignmentsByClassroom.remove(classroomId);
        }
      }

      for (final classroom in classrooms) {
        if (_assignmentSubscriptions.containsKey(classroom.id)) continue;
        _assignmentSubscriptions[classroom.id] =
            AcademicClassroomAssignmentService()
                .watchAssignments(classroom.id)
                .listen((assignments) {
          if (!mounted || generation != _classroomListenerGeneration) return;
          setState(() {
            _assignmentsByClassroom[classroom.id] = assignments
                .map((assignment) => _ClassroomAssignmentEvent(
                      classroom: classroom,
                      assignment: assignment,
                    ))
                .toList(growable: false);
          });
        }, onError: (Object error) {
          debugPrint(
            '[CALENDAR] Could not load classroom assignments: $error',
          );
        });
      }
      setState(() {});
    }, onError: (Object error) {
      if (!mounted || generation != _classroomListenerGeneration) return;
      debugPrint('[CALENDAR] Could not load student classrooms: $error');
    });
  }

  void _listenToCourseSessions() {
    _courseSessionsSubscription?.cancel();
    _courseSessionsSubscription = null;
    _courseSessions = [];
    if (!_isStudent) return;

    _courseSessionsSubscription =
        StudentCourseScheduleService().watchSessions().listen(
      (sessions) {
        if (!mounted || !_isStudent) return;
        setState(() => _courseSessions = sessions);
      },
      onError: (Object error) {
        if (!mounted) return;
        setState(() => _courseSessions = []);
        debugPrint(
            '[CALENDAR] Could not load student course timetable: $error');
      },
    );
  }

  DateTime get _firstDayOfMonth =>
      DateTime(_visibleMonth.year, _visibleMonth.month, 1);

  int get _daysInMonth =>
      DateTime(_visibleMonth.year, _visibleMonth.month + 1, 0).day;

  // Saturday is the first day of the week.
  int get _startingOffset => (_firstDayOfMonth.weekday + 1) % 7;

  int get _calendarCellCount {
    final totalDays = _startingOffset + _daysInMonth;
    return ((totalDays + 6) ~/ 7) * 7;
  }

  List<DateTime> get _weekDates {
    final offset = (_selectedDate.weekday + 1) % 7;

    final saturday = DateUtils.dateOnly(
      _selectedDate.subtract(Duration(days: offset)),
    );

    return List.generate(
      7,
      (index) => saturday.add(Duration(days: index)),
    );
  }

  List<StudyTask> get _selectedDayTasks {
    final result = widget.tasks.where((task) {
      return DateUtils.isSameDay(task.dueDate, _selectedDate);
    }).toList();

    result.sort((a, b) => a.dueDate.compareTo(b.dueDate));

    return result;
  }

  List<LessonSchedule> get _selectedDayLessons {
    final result = _lessons.where((lesson) {
      return DateUtils.isSameDay(lesson.startsAt, _selectedDate);
    }).toList();

    result.sort((a, b) => a.startsAt.compareTo(b.startsAt));

    return result;
  }

  List<StudyTask> get _visibleSelectedDayTasks {
    switch (_selectedTaskFilter) {
      case 'Open':
        return _selectedDayTasks.where((task) => !task.isDone).toList();

      case 'Done':
        return _selectedDayTasks.where((task) => task.isDone).toList();

      case 'All':
      default:
        return _selectedDayTasks;
    }
  }

  int get _openTasksForSelectedDay =>
      _selectedDayTasks.where((task) => !task.isDone).length;

  int get _completedTasksForSelectedDay =>
      _selectedDayTasks.where((task) => task.isDone).length;

  int get _overdueTasksForSelectedDay =>
      _selectedDayTasks.where((task) => task.isOverdue).length;

  List<StudyTask> get _tasksInSelectedWeek {
    final firstDay = DateUtils.dateOnly(_weekDates.first);
    final lastDay = DateUtils.dateOnly(_weekDates.last);

    return widget.tasks.where((task) {
      final dueDay = DateUtils.dateOnly(task.dueDate);

      return !dueDay.isBefore(firstDay) && !dueDay.isAfter(lastDay);
    }).toList();
  }

  List<LessonSchedule> get _lessonsInSelectedWeek {
    final firstDay = DateUtils.dateOnly(_weekDates.first);
    final lastDay = DateUtils.dateOnly(_weekDates.last);

    return _lessons.where((lesson) {
      final startDay = DateUtils.dateOnly(lesson.startsAt);

      return !startDay.isBefore(firstDay) && !startDay.isAfter(lastDay);
    }).toList();
  }

  int get _openTasksThisWeek =>
      _tasksInSelectedWeek.where((task) => !task.isDone).length;

  int get _completedTasksThisWeek =>
      _tasksInSelectedWeek.where((task) => task.isDone).length;

  List<StudyTask> _tasksForDate(DateTime date) {
    return widget.tasks.where((task) {
      return DateUtils.isSameDay(task.dueDate, date);
    }).toList();
  }

  List<LessonSchedule> _lessonsForDate(DateTime date) {
    if (!_isTeacher) {
      return [];
    }

    final matchingLessons = _lessons.where((lesson) {
      return DateUtils.isSameDay(
        DateUtils.dateOnly(lesson.startsAt),
        DateUtils.dateOnly(date),
      );
    }).toList();

    if (matchingLessons.isNotEmpty) {
      debugPrint(
        '[CALENDAR DEBUG] Matching lesson(s) for '
        '${DateUtils.dateOnly(date).toIso8601String()}: '
        '${matchingLessons.map((lesson) => lesson.title).toList()}',
      );
    }

    return matchingLessons;
  }

  String _formatMonth(DateTime date) =>
      '${_months[date.month - 1]} ${date.year}';

  String _formatDate(DateTime date) =>
      '${_weekdayName(date)}, ${date.day} ${_months[date.month - 1]} ${date.year}';

  String _weekdayName(DateTime date) => _weekdays[(date.weekday + 1) % 7];

  String get _weekRangeLabel {
    final first = _weekDates.first;
    final last = _weekDates.last;

    if (first.year != last.year) {
      return '${first.day} ${_months[first.month - 1]} ${first.year} – '
          '${last.day} ${_months[last.month - 1]} ${last.year}';
    }

    if (first.month != last.month) {
      return '${first.day} ${_months[first.month - 1]} – '
          '${last.day} ${_months[last.month - 1]} ${last.year}';
    }

    return '${first.day}–${last.day} '
        '${_months[first.month - 1]} ${first.year}';
  }

  void _changeWeek(int difference) {
    final targetDate = DateUtils.dateOnly(
      _selectedDate.add(Duration(days: difference * 7)),
    );

    setState(() {
      _selectedDate = targetDate;
      _visibleMonth = DateTime(targetDate.year, targetDate.month);
      _selectedTaskFilter = 'All';
    });
  }

  void _changeMonth(int difference) {
    final targetMonth = DateTime(
      _visibleMonth.year,
      _visibleMonth.month + difference,
      1,
    );

    final lastDay = DateTime(
      targetMonth.year,
      targetMonth.month + 1,
      0,
    ).day;

    final validDay = _selectedDate.day > lastDay ? lastDay : _selectedDate.day;

    setState(() {
      _visibleMonth = targetMonth;
      _selectedDate = DateTime(targetMonth.year, targetMonth.month, validDay);
      _selectedTaskFilter = 'All';
    });
  }

  void _goToToday() {
    final today = DateUtils.dateOnly(DateTime.now());

    setState(() {
      _selectedDate = today;
      _visibleMonth = DateTime(today.year, today.month);
      _selectedTaskFilter = 'All';
    });
  }

  void _selectDate(DateTime date) {
    final selected = DateUtils.dateOnly(date);

    setState(() {
      _selectedDate = selected;
      _visibleMonth = DateTime(selected.year, selected.month);
      _selectedTaskFilter = 'All';
    });
  }

  void _handleTaskTap(StudyTask task) {
    final callback = widget.onEditTask;

    if (callback != null) {
      callback(task);
    } else {
      widget.onViewTasks();
    }
  }

  void _handleTaskCompletion(StudyTask task, bool isDone) {
    final callback = widget.onToggleTaskCompletion;

    if (callback != null) {
      callback(task, isDone);
    }
  }

  bool get _isTeacher => widget.userType.trim().toLowerCase() == 'teacher';

  bool get _isStudent => widget.userType.trim().toLowerCase() == 'student';

  List<_ClassroomAssignmentEvent> get _classroomAssignments =>
      _assignmentsByClassroom.values.expand((events) => events).toList();

  List<_ClassroomAssignmentEvent> _assignmentsForDate(DateTime date) {
    final matching = _classroomAssignments
        .where((event) => DateUtils.isSameDay(event.assignment.dueAt, date))
        .toList();
    matching.sort((a, b) => a.assignment.dueAt.compareTo(b.assignment.dueAt));
    return matching;
  }

  List<_ClassroomAssignmentEvent> get _selectedDayAssignments =>
      _assignmentsForDate(_selectedDate);

  List<StudentCourseSession> _courseSessionsForDate(DateTime date) {
    final sessions = _courseSessions
        .where((session) => session.weekday == date.weekday)
        .toList();
    sessions.sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
    return sessions;
  }

  List<StudentCourseSession> get _selectedDayCourseSessions =>
      _courseSessionsForDate(_selectedDate);

  String _lessonStatus(LessonSchedule lesson) {
    final now = DateTime.now();

    if (!lesson.endsAt.isAfter(now)) {
      return 'Completed time';
    }

    if (!lesson.startsAt.isAfter(now)) {
      return 'In progress';
    }

    return 'Upcoming';
  }

  void _showLessonDetails(LessonSchedule lesson) {
    final colors = Theme.of(context).colorScheme;

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: Icon(
            Icons.event_available_rounded,
            color: colors.primary,
            size: 30,
          ),
          title: AppText(lesson.title),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (lesson.courseName.isNotEmpty) ...[
                  _LessonDetailLine(
                    icon: Icons.menu_book_rounded,
                    label: lesson.courseName,
                  ),
                  const SizedBox(height: 12),
                ],
                _LessonDetailLine(
                  icon: Icons.calendar_today_rounded,
                  label: _formatDate(lesson.startsAt),
                ),
                const SizedBox(height: 12),
                _LessonDetailLine(
                  icon: Icons.schedule_rounded,
                  label:
                      '${TimeOfDay.fromDateTime(lesson.startsAt).format(context)}'
                      ' – '
                      '${TimeOfDay.fromDateTime(lesson.endsAt).format(context)}',
                ),
                const SizedBox(height: 12),
                _LessonDetailLine(
                  icon: Icons.info_outline_rounded,
                  label: _lessonStatus(lesson),
                ),
                if (lesson.location.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _LessonDetailLine(
                    icon: Icons.location_on_outlined,
                    label: lesson.location,
                  ),
                ],
                if (lesson.onlineLink.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _LessonDetailLine(
                    icon: Icons.video_call_outlined,
                    label: lesson.onlineLink,
                  ),
                ],
                if (lesson.reminderMinutesBefore != null) ...[
                  const SizedBox(height: 12),
                  _LessonDetailLine(
                    icon: Icons.notifications_active_outlined,
                    label: lesson.reminderMinutesBefore == 0
                        ? 'Reminder at lesson start'
                        : '${lesson.reminderMinutesBefore} minutes before',
                  ),
                ],
                if (lesson.notes.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  AppText(
                    'Preparation notes',
                    style: Theme.of(dialogContext)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  AppText(lesson.notes),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const AppText('Close'),
            ),
            if (widget.onViewLessons != null)
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  widget.onViewLessons!();
                },
                icon: const Icon(Icons.edit_calendar_rounded),
                label: const AppText('Manage lessons'),
              ),
          ],
        );
      },
    );
  }

  Widget _buildCalendarHero(BuildContext context, DateTime today) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final subtitle = _view == _CalendarView.week
        ? 'WEEKLY PLANNER  •  SATURDAY START'
        : 'MONTHLY PLANNER  •  STAY ON TRACK';

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? const [Color(0xFF171D38), Color(0xFF202D59), Color(0xFF352B70)]
              : const [
                  _NexoraCalendarColors.navy,
                  _NexoraCalendarColors.navySoft,
                  Color(0xFF5141A1),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: _NexoraCalendarColors.blue.withValues(
              alpha: isDark ? 0.08 : 0.15,
            ),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            top: -48,
            right: -28,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.055),
              ),
            ),
          ),
          Positioned(
            bottom: -72,
            right: 42,
            child: Container(
              width: 135,
              height: 135,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.07),
                  width: 20,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.11),
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                  child: const Icon(
                    Icons.calendar_month_rounded,
                    color: Color(0xFFB9C5FF),
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(
                        'Calendar',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.55,
                        ),
                      ),
                      const SizedBox(height: 6),
                      AppText(
                        _formatDate(today),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.78),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 9),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: AppText(
                          subtitle,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: const Color(0xFFD9DEFF),
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.45,
                            fontSize: 9,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: Color(0xFFB9C5FF),
                    size: 23,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildViewSelector(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colors = theme.colorScheme;

    return Row(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isDark ? colors.surfaceContainerLow : Colors.white,
              borderRadius: BorderRadius.circular(17),
              border: Border.all(
                color: colors.outlineVariant.withValues(alpha: 0.42),
              ),
            ),
            child: SegmentedButton<_CalendarView>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment<_CalendarView>(
                  value: _CalendarView.week,
                  icon: Icon(Icons.view_week_rounded, size: 18),
                  label: AppText('Week'),
                ),
                ButtonSegment<_CalendarView>(
                  value: _CalendarView.month,
                  icon: Icon(Icons.calendar_month_rounded, size: 18),
                  label: AppText('Month'),
                ),
              ],
              selected: {_view},
              style: ButtonStyle(
                padding: const WidgetStatePropertyAll(
                  EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
                textStyle: const WidgetStatePropertyAll(
                  TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
                backgroundColor: WidgetStateProperty.resolveWith((states) {
                  return states.contains(WidgetState.selected)
                      ? _NexoraCalendarColors.navy
                      : Colors.transparent;
                }),
                foregroundColor: WidgetStateProperty.resolveWith((states) {
                  return states.contains(WidgetState.selected)
                      ? Colors.white
                      : colors.onSurfaceVariant;
                }),
                side: const WidgetStatePropertyAll(
                  BorderSide(color: Colors.transparent),
                ),
                shape: WidgetStatePropertyAll(
                  RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
              ),
              onSelectionChanged: (selection) {
                if (selection.isEmpty) return;
                setState(() {
                  _view = selection.first;
                  _visibleMonth =
                      DateTime(_selectedDate.year, _selectedDate.month);
                });
              },
            ),
          ),
        ),
        const SizedBox(width: 9),
        SizedBox(
          height: 52,
          width: 52,
          child: IconButton.filled(
            tooltip: localizeUiText('Go to today'),
            onPressed: _goToToday,
            style: IconButton.styleFrom(
              backgroundColor: _NexoraCalendarColors.blue,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            icon: const Icon(Icons.today_rounded),
          ),
        ),
      ],
    );
  }

  Widget _buildWeeklyCalendar(BuildContext context, DateTime today) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 13, 12, 13),
      decoration: BoxDecoration(
        color: isDark ? colors.surfaceContainerLow : _NexoraCalendarColors.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.42),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              _CalendarArrowButton(
                tooltip: localizeUiText('Previous week'),
                icon: Icons.chevron_left_rounded,
                onPressed: () => _changeWeek(-1),
              ),
              Expanded(
                child: Column(
                  children: [
                    AppText(
                      'Weekly view',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    AppText(
                      _weekRangeLabel,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              _CalendarArrowButton(
                tooltip: localizeUiText('Next week'),
                icon: Icons.chevron_right_rounded,
                onPressed: () => _changeWeek(1),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: _weekDates.map((date) {
              final isSelected = DateUtils.isSameDay(date, _selectedDate);
              final isToday = DateUtils.isSameDay(date, today);
              final dayTasks = _tasksForDate(date);
              final dayLessons = _lessonsForDate(date);
              final dayAssignments = _assignmentsForDate(date);
              final daySessions = _courseSessionsForDate(date);
              final openCount = dayTasks.where((task) => !task.isDone).length;
              final doneCount = dayTasks.where((task) => task.isDone).length;
              final hasOverdue = dayTasks.any((task) => task.isOverdue);
              final hasLessons = dayLessons.isNotEmpty;
              final hasAssignments = dayAssignments.isNotEmpty;
              final hasCourseSessions = daySessions.isNotEmpty;

              final background = isSelected
                  ? _NexoraCalendarColors.navy
                  : isToday
                      ? (isDark
                          ? _NexoraCalendarColors.blue.withValues(alpha: 0.22)
                          : _NexoraCalendarColors.blueTint)
                      : Colors.transparent;
              final foreground = isSelected
                  ? Colors.white
                  : isToday
                      ? _NexoraCalendarColors.blue
                      : colors.onSurface;

              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Material(
                    color: background,
                    borderRadius: BorderRadius.circular(15),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(15),
                      onTap: () => _selectDate(date),
                      child: Container(
                        height: 91,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: isSelected
                                ? _NexoraCalendarColors.navy
                                : isToday
                                    ? _NexoraCalendarColors.blue
                                    : colors.outlineVariant
                                        .withValues(alpha: 0.42),
                            width: isSelected || isToday ? 1.25 : 0.7,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 1,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AppText(
                              _weekdayName(date),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: foreground,
                              ),
                            ),
                            const SizedBox(height: 7),
                            AppText(
                              '${date.day}',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: isSelected || isToday
                                    ? FontWeight.w900
                                    : FontWeight.w600,
                                color: foreground,
                              ),
                            ),
                            const SizedBox(height: 7),
                            if (dayTasks.isEmpty &&
                                !hasLessons &&
                                !hasAssignments &&
                                !hasCourseSessions)
                              const SizedBox(height: 6)
                            else
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (hasOverdue)
                                    const _TinyDot(
                                        color: _NexoraCalendarColors.red),
                                  if (openCount > 0)
                                    _TinyDot(
                                      color: isSelected
                                          ? const Color(0xFFB9C5FF)
                                          : _NexoraCalendarColors.blue,
                                    ),
                                  if (doneCount > 0)
                                    _TinyDot(
                                      color: isSelected
                                          ? const Color(0xFF71DAB8)
                                          : _NexoraCalendarColors.green,
                                    ),
                                  if (hasLessons)
                                    _TinyDot(
                                      color: isSelected
                                          ? const Color(0xFFE1D7FF)
                                          : _NexoraCalendarColors.violet,
                                    ),
                                  if (hasAssignments)
                                    _TinyDot(
                                      color: isSelected
                                          ? const Color(0xFFFFD58A)
                                          : _NexoraCalendarColors.amber,
                                    ),
                                  if (hasCourseSessions)
                                    _TinyDot(
                                      color: isSelected
                                          ? const Color(0xFFE1D7FF)
                                          : _NexoraCalendarColors.violet,
                                    ),
                                ],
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
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  label: 'Tasks',
                  value: _tasksInSelectedWeek.length,
                  icon: Icons.task_alt_rounded,
                  color: _NexoraCalendarColors.blue,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatTile(
                  label: 'Open',
                  value: _openTasksThisWeek,
                  icon: Icons.pending_actions_rounded,
                  color: _NexoraCalendarColors.violet,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatTile(
                  label: 'Done',
                  value: _completedTasksThisWeek,
                  icon: Icons.check_circle_outline_rounded,
                  color: _NexoraCalendarColors.green,
                ),
              ),
            ],
          ),
          if (_isTeacher) ...[
            const SizedBox(height: 13),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              decoration: BoxDecoration(
                color: isDark
                    ? colors.surfaceContainerHighest.withValues(alpha: 0.25)
                    : _NexoraCalendarColors.violetTint,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.event_available_rounded,
                    size: 19,
                    color: _NexoraCalendarColors.violet,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AppText(
                      '${_lessonsInSelectedWeek.length} scheduled '
                      '${_lessonsInSelectedWeek.length == 1 ? 'lesson' : 'lessons'} this week',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 7,
            children: [
              const _CalendarLegendItem(
                color: _NexoraCalendarColors.blue,
                label: 'Open task',
              ),
              const _CalendarLegendItem(
                color: _NexoraCalendarColors.green,
                label: 'Completed task',
              ),
              if (_isStudent)
                const _CalendarLegendItem(
                  color: _NexoraCalendarColors.amber,
                  label: 'Classroom assignment',
                ),
              if (_isStudent)
                const _CalendarLegendItem(
                  color: _NexoraCalendarColors.violet,
                  label: 'Class session',
                ),
              if (_isTeacher)
                const _CalendarLegendItem(
                  color: _NexoraCalendarColors.violet,
                  label: 'Lesson',
                ),
              const _CalendarLegendItem(
                color: _NexoraCalendarColors.red,
                label: 'Overdue',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMonthlyCalendar(BuildContext context, DateTime today) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? colors.surfaceContainerLow : _NexoraCalendarColors.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.42),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      _formatMonth(_visibleMonth),
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 4),
                    AppText(
                      'Select a day to review your plans',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              _CalendarArrowButton(
                tooltip: localizeUiText('Previous month'),
                icon: Icons.chevron_left_rounded,
                onPressed: () => _changeMonth(-1),
              ),
              const SizedBox(width: 5),
              _CalendarArrowButton(
                tooltip: localizeUiText('Next month'),
                icon: Icons.chevron_right_rounded,
                onPressed: () => _changeMonth(1),
              ),
            ],
          ),
          const SizedBox(height: 19),
          Row(
            children: _weekdays.map((weekday) {
              return Expanded(
                child: Center(
                  child: AppText(
                    weekday,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: weekday == 'Sat'
                          ? _NexoraCalendarColors.blue
                          : colors.onSurfaceVariant,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 11),
          LayoutBuilder(
            builder: (context, constraints) {
              const crossAxisCount = 7;
              const crossAxisSpacing = 4.0;
              final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
              final targetCellHeight = (70 * scale).clamp(70, 112).toDouble();
              final cellWidth = (constraints.maxWidth - crossAxisSpacing * 6) /
                  crossAxisCount;
              final aspectRatio =
                  (cellWidth / targetCellHeight).clamp(0.35, 0.62).toDouble();
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _calendarCellCount,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: crossAxisSpacing,
                  childAspectRatio: aspectRatio,
                ),
                itemBuilder: (context, index) {
                  final dayNumber = index - _startingOffset + 1;
                  if (dayNumber < 1 || dayNumber > _daysInMonth) {
                    return const SizedBox.shrink();
                  }

                  final date = DateTime(
                    _visibleMonth.year,
                    _visibleMonth.month,
                    dayNumber,
                  );
                  final isSelected = DateUtils.isSameDay(date, _selectedDate);
                  final isToday = DateUtils.isSameDay(date, today);
                  final tasks = _tasksForDate(date);
                  final dayLessons = _lessonsForDate(date);
                  final dayAssignments = _assignmentsForDate(date);
                  final daySessions = _courseSessionsForDate(date);
                  final lessonCount = dayLessons.length;
                  final hasLessons = lessonCount > 0;
                  final hasAssignments = dayAssignments.isNotEmpty;
                  final hasCourseSessions = daySessions.isNotEmpty;
                  final taskCount = tasks.length;
                  final hasOverdue = tasks.any((task) => task.isOverdue);
                  final hasOpen = tasks.any((task) => !task.isDone);
                  final hasDone = tasks.any((task) => task.isDone);

                  final background = isSelected
                      ? _NexoraCalendarColors.navy
                      : isToday
                          ? (isDark
                              ? _NexoraCalendarColors.blue
                                  .withValues(alpha: 0.22)
                              : _NexoraCalendarColors.blueTint)
                          : Colors.transparent;
                  final foreground = isSelected
                      ? Colors.white
                      : isToday
                          ? _NexoraCalendarColors.blue
                          : colors.onSurface;
                  final lessonColor = isSelected
                      ? const Color(0xFFE1D7FF)
                      : _NexoraCalendarColors.violet;

                  return Material(
                    color: background,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _selectDate(date),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? _NexoraCalendarColors.navy
                                : isToday
                                    ? _NexoraCalendarColors.blue
                                    : colors.outlineVariant
                                        .withValues(alpha: 0.38),
                            width: isSelected || isToday ? 1.25 : 0.65,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: 3,
                          horizontal: 1,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.center,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AppText(
                                '$dayNumber',
                                style: TextStyle(
                                  fontWeight: isSelected || isToday
                                      ? FontWeight.w900
                                      : FontWeight.w600,
                                  fontSize: 13,
                                  color: foreground,
                                ),
                              ),
                              if (taskCount > 0) ...[
                                const SizedBox(height: 3),
                                Container(
                                  constraints: const BoxConstraints(
                                    minWidth: 17,
                                    minHeight: 16,
                                  ),
                                  alignment: Alignment.center,
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 3),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? Colors.white.withValues(alpha: 0.16)
                                        : (isDark
                                            ? _NexoraCalendarColors.violet
                                                .withValues(alpha: 0.22)
                                            : _NexoraCalendarColors.violetTint),
                                    borderRadius: BorderRadius.circular(7),
                                  ),
                                  child: AppText(
                                    taskCount > 99 ? '99+' : '$taskCount',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w900,
                                      color: isSelected
                                          ? Colors.white
                                          : _NexoraCalendarColors.violet,
                                    ),
                                  ),
                                ),
                              ],
                              if (hasOverdue ||
                                  hasOpen ||
                                  hasDone ||
                                  hasAssignments ||
                                  hasCourseSessions) ...[
                                const SizedBox(height: 2),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (hasOverdue)
                                      const _TinyDot(
                                          color: _NexoraCalendarColors.red),
                                    if (hasOpen)
                                      _TinyDot(
                                        color: isSelected
                                            ? const Color(0xFFB9C5FF)
                                            : _NexoraCalendarColors.blue,
                                      ),
                                    if (hasDone)
                                      _TinyDot(
                                        color: isSelected
                                            ? const Color(0xFF71DAB8)
                                            : _NexoraCalendarColors.green,
                                      ),
                                    if (hasAssignments)
                                      _TinyDot(
                                        color: isSelected
                                            ? const Color(0xFFFFD58A)
                                            : _NexoraCalendarColors.amber,
                                      ),
                                    if (hasCourseSessions)
                                      _TinyDot(
                                        color: isSelected
                                            ? const Color(0xFFE1D7FF)
                                            : _NexoraCalendarColors.violet,
                                      ),
                                  ],
                                ),
                              ],
                              if (hasLessons) ...[
                                const SizedBox(height: 2),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? Colors.white.withValues(alpha: 0.13)
                                        : (isDark
                                            ? _NexoraCalendarColors.violet
                                                .withValues(alpha: 0.20)
                                            : _NexoraCalendarColors.violetTint),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.event_available_rounded,
                                        size: 12,
                                        color: lessonColor,
                                      ),
                                      if (lessonCount > 1) ...[
                                        const SizedBox(width: 2),
                                        AppText(
                                          '$lessonCount',
                                          style: TextStyle(
                                            fontSize: 8,
                                            fontWeight: FontWeight.w900,
                                            color: isSelected
                                                ? Colors.white
                                                : _NexoraCalendarColors.violet,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
            decoration: BoxDecoration(
              color: isDark
                  ? colors.surfaceContainerHighest.withValues(alpha: 0.25)
                  : _NexoraCalendarColors.background,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Wrap(
              spacing: 13,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                const _CalendarLegendItem(
                  color: _NexoraCalendarColors.green,
                  label: 'Completed task',
                ),
                const _CalendarLegendItem(
                  color: _NexoraCalendarColors.blue,
                  label: 'Open task',
                ),
                if (_isTeacher)
                  const _CalendarLegendItem(
                    color: _NexoraCalendarColors.violet,
                    label: 'Scheduled lesson',
                  ),
                if (_isStudent)
                  const _CalendarLegendItem(
                    color: _NexoraCalendarColors.amber,
                    label: 'Classroom assignment',
                  ),
                if (_isStudent)
                  const _CalendarLegendItem(
                    color: _NexoraCalendarColors.violet,
                    label: 'Class session',
                  ),
                const _CalendarLegendItem(
                  color: _NexoraCalendarColors.red,
                  label: 'Overdue',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedDaySummary(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: isDark ? colors.surfaceContainerLow : _NexoraCalendarColors.card,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.42),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 43,
                height: 43,
                decoration: BoxDecoration(
                  color: _NexoraCalendarColors.blueTint,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.event_note_rounded,
                  color: _NexoraCalendarColors.blue,
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      'Selected day',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    AppText(
                      _formatDate(_selectedDate),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _DayStat(
                label: 'Total tasks',
                value: _selectedDayTasks.length,
                color: _NexoraCalendarColors.blue,
              ),
              _DayStat(
                label: 'Open',
                value: _openTasksForSelectedDay,
                color: _NexoraCalendarColors.violet,
              ),
              _DayStat(
                label: 'Completed',
                value: _completedTasksForSelectedDay,
                color: _NexoraCalendarColors.green,
              ),
              _DayStat(
                label: 'Overdue',
                value: _overdueTasksForSelectedDay,
                color: _NexoraCalendarColors.red,
              ),
              if (_isStudent)
                _DayStat(
                  label: 'Classroom assignments',
                  value: _selectedDayAssignments.length,
                  color: _NexoraCalendarColors.amber,
                ),
              if (_isStudent)
                _DayStat(
                  label: 'Class sessions',
                  value: _selectedDayCourseSessions.length,
                  color: _NexoraCalendarColors.violet,
                ),
              if (_isTeacher)
                _DayStat(
                  label: 'Lessons',
                  value: _selectedDayLessons.length,
                  color: _NexoraCalendarColors.violet,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedDayLessons(BuildContext context) {
    if (!_isTeacher) {
      return const SizedBox.shrink();
    }

    final colors = Theme.of(context).colorScheme;
    final lessons = _selectedDayLessons;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: AppText(
                'Lessons for this day',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
            if (widget.onViewLessons != null)
              TextButton.icon(
                onPressed: widget.onViewLessons,
                icon: const Icon(Icons.edit_calendar_rounded, size: 18),
                label: const AppText('Manage'),
              ),
          ],
        ),
        if (_isLoadingLessons)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: LinearProgressIndicator(),
          )
        else if (_lessonsError != null)
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: colors.error,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppText(
                      'Could not load lesson dates. '
                      'Open Lesson Schedule to try again.\n'
                      '$_lessonsError',
                      style: TextStyle(color: colors.error),
                    ),
                  ),
                ],
              ),
            ),
          )
        else if (lessons.isEmpty)
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  const Icon(
                    Icons.event_available_rounded,
                    size: 30,
                    color: _NexoraCalendarColors.violet,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppText(
                      'No lessons scheduled for this day.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          ...lessons.map(
            (lesson) => _CalendarLessonCard(
              lesson: lesson,
              onTap: () => _showLessonDetails(lesson),
            ),
          ),
      ],
    );
  }

  Widget _buildSelectedDayAssignments(BuildContext context) {
    final assignments = _selectedDayAssignments;
    if (!_isStudent || assignments.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText(
          'Classroom assignments for this day',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
              ),
        ),
        const SizedBox(height: 12),
        for (final event in assignments)
          _CalendarClassroomAssignmentCard(event: event),
      ],
    );
  }

  Widget _buildSelectedDayCourseSessions(BuildContext context) {
    final sessions = _selectedDayCourseSessions;
    if (!_isStudent || sessions.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText(
          'Class timetable',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
              ),
        ),
        const SizedBox(height: 12),
        for (final session in sessions)
          _CalendarCourseSessionCard(session: session),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    final allTasks = _selectedDayTasks;
    final visibleTasks = _visibleSelectedDayTasks;
    final selectedAssignments = _selectedDayAssignments;
    final selectedCourseSessions = _selectedDayCourseSessions;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return ColoredBox(
      color: isDark ? colors.surface : _NexoraCalendarColors.background,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 108),
        children: [
          _buildCalendarHero(context, today),
          const SizedBox(height: 18),
          _buildViewSelector(context),
          const SizedBox(height: 14),
          if (_view == _CalendarView.week)
            _buildWeeklyCalendar(context, today)
          else
            _buildMonthlyCalendar(context, today),
          const SizedBox(height: 20),
          _buildSelectedDaySummary(context),
          if (_isTeacher) ...[
            const SizedBox(height: 17),
            _buildSelectedDayLessons(context),
          ],
          if (selectedAssignments.isNotEmpty) ...[
            const SizedBox(height: 20),
            _buildSelectedDayAssignments(context),
          ],
          if (selectedCourseSessions.isNotEmpty) ...[
            const SizedBox(height: 20),
            _buildSelectedDayCourseSessions(context),
          ],
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      'Tasks for this day',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.35,
                      ),
                    ),
                    const SizedBox(height: 5),
                    AppText(
                      'Manage your plans and deadlines.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: isDark ? colors.surfaceContainerLow : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: colors.outlineVariant.withValues(alpha: 0.42),
                  ),
                ),
                child: AppText(
                  '${allTasks.length} total',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _TaskFilterChip(
                label: 'All',
                count: allTasks.length,
                selected: _selectedTaskFilter == 'All',
                onSelected: () => setState(() => _selectedTaskFilter = 'All'),
              ),
              _TaskFilterChip(
                label: 'Open',
                count: _openTasksForSelectedDay,
                selected: _selectedTaskFilter == 'Open',
                onSelected: () => setState(() => _selectedTaskFilter = 'Open'),
              ),
              _TaskFilterChip(
                label: 'Done',
                count: _completedTasksForSelectedDay,
                selected: _selectedTaskFilter == 'Done',
                onSelected: () => setState(() => _selectedTaskFilter = 'Done'),
              ),
            ],
          ),
          const SizedBox(height: 13),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => widget.onAddTask(_selectedDate),
              icon: const Icon(Icons.add_rounded),
              label: const AppText('Add task for this day'),
              style: FilledButton.styleFrom(
                backgroundColor: _NexoraCalendarColors.navy,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(height: 13),
          if (allTasks.isEmpty &&
              selectedAssignments.isEmpty &&
              selectedCourseSessions.isEmpty)
            const _EmptyCalendarDay()
          else if (visibleTasks.isEmpty && allTasks.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
              decoration: BoxDecoration(
                color: isDark ? colors.surfaceContainerLow : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: colors.outlineVariant.withValues(alpha: 0.4),
                ),
              ),
              child: AppText(
                _selectedTaskFilter == 'Open'
                    ? 'No open tasks for this day.'
                    : 'No completed tasks for this day.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            )
          else
            ...visibleTasks.map(
              (task) => _CalendarTaskCard(
                task: task,
                onEdit: () => _handleTaskTap(task),
                onToggle: widget.onToggleTaskCompletion == null
                    ? null
                    : (isDone) => _handleTaskCompletion(task, isDone),
              ),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: widget.onViewTasks,
            icon: const Icon(Icons.checklist_rounded),
            label: const AppText('View all tasks'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _NexoraCalendarColors.blue,
              side: BorderSide(
                color: _NexoraCalendarColors.blue.withValues(alpha: 0.5),
              ),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              textStyle: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

class _CalendarCourseSessionCard extends StatelessWidget {
  const _CalendarCourseSessionCard({required this.session});

  final StudentCourseSession session;

  @override
  Widget build(BuildContext context) {
    String formatTime(int minutes) => TimeOfDay(
          hour: minutes ~/ 60,
          minute: minutes % 60,
        ).format(context);

    final timeLabel = session.endMinutes == null
        ? formatTime(session.startMinutes)
        : '${formatTime(session.startMinutes)} – ${formatTime(session.endMinutes!)}';
    final details = [
      timeLabel,
      if (session.location.trim().isNotEmpty) session.location.trim(),
    ].join(' · ');

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      child: ListTile(
        leading: const Icon(
          Icons.menu_book_rounded,
          color: _NexoraCalendarColors.violet,
        ),
        title: AppText(
          session.courseName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: AppText(details),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => CourseDetailsScreen(
              courseId: session.courseId,
              courseName: session.courseName,
              userType: 'student',
            ),
          ),
        ),
      ),
    );
  }
}

class _CalendarClassroomAssignmentCard extends StatelessWidget {
  const _CalendarClassroomAssignmentCard({required this.event});

  final _ClassroomAssignmentEvent event;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dueDate = MaterialLocalizations.of(context)
        .formatMediumDate(event.assignment.dueAt);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      child: ListTile(
        leading: const Icon(
          Icons.assignment_outlined,
          color: _NexoraCalendarColors.amber,
        ),
        title: AppText(
          event.assignment.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: AppText('${event.classroom.name} · Due $dueDate'),
        trailing: Icon(Icons.chevron_right_rounded, color: colors.primary),
        onTap: () => Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => AcademicClassroomDetailScreen(
              classroom: event.classroom,
              initialTab: 2,
            ),
          ),
        ),
      ),
    );
  }
}

class _CalendarLessonCard extends StatelessWidget {
  const _CalendarLessonCard({
    required this.lesson,
    required this.onTap,
  });

  final LessonSchedule lesson;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final start = TimeOfDay.fromDateTime(lesson.startsAt).format(context);
    final end = TimeOfDay.fromDateTime(lesson.endsAt).format(context);

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isDark
            ? Theme.of(context).colorScheme.surfaceContainerLow
            : Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.42),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 5,
                constraints: const BoxConstraints(minHeight: 65),
                decoration: BoxDecoration(
                  color: _NexoraCalendarColors.violet,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      '$start – $end',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: _NexoraCalendarColors.violet,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 5),
                    AppText(
                      lesson.title,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    if (lesson.courseName.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      AppText(
                        lesson.courseName,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                      ),
                    ],
                    if (lesson.location.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      AppText(
                        lesson.location,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                      ),
                    ],
                    if (lesson.reminderMinutesBefore != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.notifications_active_outlined,
                            size: 14,
                            color: _NexoraCalendarColors.violet,
                          ),
                          const SizedBox(width: 5),
                          AppText(
                            lesson.reminderMinutesBefore == 0
                                ? 'Reminder at start'
                                : '${lesson.reminderMinutesBefore} min reminder',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: _NexoraCalendarColors.violet,
                                ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LessonDetailLine extends StatelessWidget {
  const _LessonDetailLine({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    Theme.of(context).colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 19,
          color: _NexoraCalendarColors.violet,
        ),
        const SizedBox(width: 10),
        Expanded(child: SelectableText(localizeUiText(label))),
      ],
    );
  }
}

class _CalendarArrowButton extends StatelessWidget {
  const _CalendarArrowButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: localizeUiText(tooltip),
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: isDark
            ? Theme.of(context).colorScheme.surfaceContainerHighest
            : _NexoraCalendarColors.background,
        foregroundColor: _NexoraCalendarColors.blue,
        minimumSize: const Size(38, 38),
        fixedSize: const Size(38, 38),
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      icon: Icon(icon, size: 22),
    );
  }
}

class _TaskFilterChip extends StatelessWidget {
  const _TaskFilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ChoiceChip(
      label: AppText('$label ($count)'),
      selected: selected,
      onSelected: (_) => onSelected(),
      showCheckmark: false,
      backgroundColor: isDark ? colors.surfaceContainerLow : Colors.white,
      selectedColor: _NexoraCalendarColors.navy,
      labelStyle: TextStyle(
        color: selected ? Colors.white : colors.onSurfaceVariant,
        fontWeight: FontWeight.w800,
        fontSize: 12,
      ),
      side: BorderSide(
        color: selected
            ? _NexoraCalendarColors.navy
            : colors.outlineVariant.withValues(alpha: 0.5),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final int value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
      decoration: BoxDecoration(
        color: isDark
            ? colors.surfaceContainerHighest.withValues(alpha: 0.30)
            : color.withValues(alpha: 0.075),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                AppText(
                  '$value',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                AppText(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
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

class _DayStat extends StatelessWidget {
  const _DayStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 11),
      decoration: BoxDecoration(
        color: isDark
            ? colors.surfaceContainerHighest.withValues(alpha: 0.28)
            : color.withValues(alpha: 0.075),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText(
            '$value',
            style: theme.textTheme.titleMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          AppText(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _TinyDot extends StatelessWidget {
  const _TinyDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 5,
      height: 5,
      margin: const EdgeInsets.symmetric(horizontal: 1),
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
      ),
    );
  }
}

class _CalendarLegendItem extends StatelessWidget {
  const _CalendarLegendItem({
    required this.color,
    required this.label,
  });

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 5),
        AppText(
          label,
          style: Theme.of(context).textTheme.labelSmall,
        ),
      ],
    );
  }
}

class _EmptyCalendarDay extends StatelessWidget {
  const _EmptyCalendarDay();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: isDark ? colors.surfaceContainerLow : Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.42),
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              color: _NexoraCalendarColors.blueTint,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(
              Icons.event_available_rounded,
              size: 32,
              color: _NexoraCalendarColors.blue,
            ),
          ),
          const SizedBox(height: 14),
          AppText(
            'No tasks for this day',
            style: theme.textTheme.titleMedium?.copyWith(
              color: colors.onSurface,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          AppText(
            'Add a task to start planning this day.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _CalendarTaskCard extends StatelessWidget {
  const _CalendarTaskCard({
    required this.task,
    required this.onEdit,
    required this.onToggle,
  });

  final StudyTask task;
  final VoidCallback onEdit;
  final ValueChanged<bool>? onToggle;

  Color _priorityColor(ColorScheme colors) {
    switch (task.priority) {
      case TaskPriority.high:
        return _NexoraCalendarColors.red;
      case TaskPriority.medium:
        return _NexoraCalendarColors.amber;
      case TaskPriority.low:
        return _NexoraCalendarColors.blue;
    }
  }

  String _priorityLabel() {
    switch (task.priority) {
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
    final isDark = theme.brightness == Brightness.dark;
    final priorityColor = _priorityColor(colors);
    final accent = task.isDone
        ? _NexoraCalendarColors.green
        : task.isOverdue
            ? _NexoraCalendarColors.red
            : _NexoraCalendarColors.blue;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isDark ? colors.surfaceContainerLow : Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.42),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 11, 9, 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Checkbox(
              value: task.isDone,
              onChanged: onToggle == null
                  ? null
                  : (value) => onToggle!(value ?? false),
              activeColor: _NexoraCalendarColors.green,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(5),
              ),
              visualDensity: VisualDensity.compact,
            ),
            Expanded(
              child: InkWell(
                onTap: onEdit,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 4, horizontal: 3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(
                        task.title.trim().isEmpty
                            ? 'Untitled task'
                            : task.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: task.isDone
                              ? colors.onSurfaceVariant
                              : colors.onSurface,
                          fontWeight: FontWeight.w800,
                          decoration:
                              task.isDone ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      if (task.course.trim().isNotEmpty ||
                          task.type.trim().isNotEmpty) ...[
                        const SizedBox(height: 5),
                        AppText(
                          [
                            if (task.course.trim().isNotEmpty)
                              task.course.trim(),
                            if (task.type.trim().isNotEmpty) task.type.trim(),
                          ].join(' • '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: 9),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _TaskInfoChip(
                            icon: Icons.flag_outlined,
                            label: _priorityLabel(),
                            color: priorityColor,
                          ),
                          if (task.isOverdue)
                            const _TaskInfoChip(
                              icon: Icons.warning_amber_rounded,
                              label: 'Overdue',
                              color: _NexoraCalendarColors.red,
                            ),
                          if (task.reminderAt != null)
                            _TaskInfoChip(
                              icon: Icons.notifications_active_outlined,
                              label: TimeOfDay.fromDateTime(task.reminderAt!)
                                  .format(context),
                              color: accent,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 3),
            IconButton(
              tooltip: localizeUiText('Edit task'),
              onPressed: onEdit,
              style: IconButton.styleFrom(
                foregroundColor: accent,
                backgroundColor: accent.withValues(alpha: 0.10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.edit_outlined, size: 19),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskInfoChip extends StatelessWidget {
  const _TaskInfoChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: isDark
            ? color.withValues(alpha: 0.16)
            : color.withValues(alpha: 0.095),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: color.withValues(alpha: 0.10)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          AppText(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w800,
                ),
          ),
        ],
      ),
    );
  }
}
