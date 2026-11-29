import 'package:student_academic_planner/app/app_text.dart';
import 'package:student_academic_planner/widgets/common/nexora_brand_mark.dart';
import 'dart:async';
import '../tasks/personal_task_form_dialog.dart';
import '../tasks/personal_task_details_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../focus/focus_time_screen.dart';
import '../classrooms/academic_classrooms_screen.dart';
import '../../models/study_task.dart';
import '../../services/auth_session_service.dart';
import '../../services/notification_service.dart';
import '../../services/role_data_paths.dart';
import '../../widgets/common/empty_card.dart';
import '../../widgets/tasks/task_tile.dart';
import '../calendar/personal_calendar_screen.dart';
import '../calendar/student_calendar_screen.dart';
import '../calendar/teacher_calendar_screen.dart';
import '../courses/courses_screen.dart';
import '../lessons/lesson_schedule_screen.dart';
import '../settings/notification_settings_screen.dart';
import '../profile/account_profile_screen.dart';
import '../tasks/add_task_dialog.dart';
import 'dashboards/personal_dashboard.dart';
import 'dashboards/student_dashboard.dart';
import 'dashboards/teacher_dashboard.dart';
import '../ai/ai_assistant_screen.dart';
import '../premium/premium_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.userType,
    required this.isDark,
    required this.isThemeSaving,
    required this.onToggleTheme,
    required this.locale,
    required this.onLocaleChanged,
  });

  final String userType;
  final bool isDark;
  final bool isThemeSaving;
  final Future<void> Function() onToggleTheme;
  final Locale locale;
  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _TaskRecord {
  const _TaskRecord({
    required this.id,
    required this.task,
  });

  final String id;
  final StudyTask task;
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  final Set<int> _visitedPageIndices = {0};

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  String _taskFilter = 'All';
  String _taskSearchQuery = '';
  String _taskSort = 'Due date';

  final TextEditingController _taskSearchController = TextEditingController();

  List<_TaskRecord> _taskRecords = [];

  bool _isLoadingTasks = true;
  String? _tasksError;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _tasksSubscription;

  int _taskListenerGeneration = 0;

  List<StudyTask> get _tasks =>
      _taskRecords.map((record) => record.task).toList();

  CollectionReference<Map<String, dynamic>>? get _tasksCollection {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) return null;

    return RoleDataPaths.tasksCollection(
      userId: user.uid,
      role: widget.userType,
    );
  }

  List<_TaskRecord> get _visibleTaskRecords {
    final today = DateUtils.dateOnly(DateTime.now());

    final query = _taskSearchQuery.trim().toLowerCase();

    final queryWords =
        query.split(RegExp(r'\s+')).where((word) => word.isNotEmpty).toList();

    final filteredRecords = _taskRecords.where((record) {
      final task = record.task;
      final dueDay = DateUtils.dateOnly(task.dueDate);

      bool matchesFilter;

      switch (_taskFilter) {
        case 'To do':
          matchesFilter = !task.isDone;
          break;

        case 'Today':
          matchesFilter = !task.isDone && dueDay == today;
          break;

        case 'Upcoming':
          matchesFilter = !task.isDone && dueDay.isAfter(today);
          break;

        case 'Overdue':
          matchesFilter = task.isOverdue;
          break;

        case 'Completed':
          matchesFilter = task.isDone;
          break;

        case 'All':
        default:
          matchesFilter = true;
          break;
      }

      if (!matchesFilter) return false;

      if (queryWords.isEmpty) return true;

      final searchableWords = task.title
          .toLowerCase()
          .split(RegExp(r'[\s\-_.,:;!?()]+'))
          .where((word) => word.isNotEmpty)
          .toList();

      return queryWords.every(
        (queryWord) => searchableWords.any(
          (word) => word.startsWith(queryWord),
        ),
      );
    }).toList();

    switch (_taskSort) {
      case 'Title A-Z':
        filteredRecords.sort(
          (a, b) =>
              a.task.title.toLowerCase().compareTo(b.task.title.toLowerCase()),
        );
        break;

      case 'Priority':
        int priorityRank(TaskPriority priority) {
          switch (priority) {
            case TaskPriority.high:
              return 3;
            case TaskPriority.medium:
              return 2;
            case TaskPriority.low:
              return 1;
          }
        }

        filteredRecords.sort((a, b) {
          final priorityComparison = priorityRank(b.task.priority).compareTo(
            priorityRank(a.task.priority),
          );

          if (priorityComparison != 0) {
            return priorityComparison;
          }

          return a.task.dueDate.compareTo(b.task.dueDate);
        });
        break;

      case 'Due date':
      default:
        filteredRecords.sort(
          (a, b) => a.task.dueDate.compareTo(b.task.dueDate),
        );
        break;
    }

    return filteredRecords;
  }

  @override
  void initState() {
    super.initState();

    unawaited(NotificationService.instance.initialize());

    _listenToTasks();
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.userType != widget.userType) {
      _selectedIndex = 0;
      _visitedPageIndices
        ..clear()
        ..add(0);
      _taskFilter = 'All';
      _taskSearchQuery = '';
      _taskSearchController.clear();
      _taskRecords = [];
      _isLoadingTasks = true;
      _tasksError = null;

      _taskListenerGeneration++;
      _tasksSubscription?.cancel();
      _tasksSubscription = null;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _listenToTasks();
      });
    }
  }

  void _listenToTasks() {
    final generation = ++_taskListenerGeneration;

    _tasksSubscription?.cancel();
    _tasksSubscription = null;

    final collection = _tasksCollection;

    if (collection == null) {
      if (!mounted) return;

      setState(() {
        _taskRecords = [];
        _isLoadingTasks = false;
        _tasksError = 'No signed-in user was found. Please sign in again.';
      });

      return;
    }

    if (mounted) {
      setState(() {
        _taskRecords = [];
        _isLoadingTasks = true;
        _tasksError = null;
      });
    }

    _tasksSubscription = collection.snapshots().listen(
      (snapshot) {
        if (!mounted || generation != _taskListenerGeneration) {
          return;
        }

        final records = snapshot.docs.map((document) {
          return _TaskRecord(
            id: document.id,
            task: _taskFromMap(document.data()),
          );
        }).toList();

        records.sort(
          (a, b) => a.task.dueDate.compareTo(b.task.dueDate),
        );

        setState(() {
          _taskRecords = records;
          _isLoadingTasks = false;
          _tasksError = null;
        });
      },
      onError: (Object error) {
        if (generation != _taskListenerGeneration) return;

        debugPrint('[TASKS] Firestore error: $error');

        if (!mounted) return;

        setState(() {
          _taskRecords = [];
          _isLoadingTasks = false;
          _tasksError = 'Could not load tasks. Check your internet connection '
              'and Firestore security rules.';
        });
      },
    );
  }

  StudyTask _taskFromMap(Map<String, dynamic> data) {
    final rawDueDate = data['dueDate'];

    DateTime dueDate;

    if (rawDueDate is Timestamp) {
      dueDate = rawDueDate.toDate();
    } else if (rawDueDate is DateTime) {
      dueDate = rawDueDate;
    } else if (rawDueDate is String) {
      dueDate = DateTime.tryParse(rawDueDate) ?? DateTime.now();
    } else {
      dueDate = DateTime.now();
    }

    final rawReminderAt = data['reminderAt'];

    DateTime? reminderAt;

    if (rawReminderAt is Timestamp) {
      reminderAt = rawReminderAt.toDate();
    } else if (rawReminderAt is DateTime) {
      reminderAt = rawReminderAt;
    } else if (rawReminderAt is String) {
      reminderAt = DateTime.tryParse(rawReminderAt);
    }

    final rawPriority = data['priority']?.toString();

    final priority = TaskPriority.values.firstWhere(
      (value) => value.name == rawPriority,
      orElse: () => TaskPriority.medium,
    );

    return StudyTask(
      title: data['title'] as String? ?? 'Untitled task',
      course: data['course'] as String? ?? '',
      courseId: data['courseId'] as String?,
      type: data['type'] as String? ?? 'Study',
      notes: data['notes'] as String? ?? '',
      dueDate: dueDate,
      priority: priority,
      isDone: data['isDone'] as bool? ?? false,
      reminderAt: reminderAt,
    );
  }

  Map<String, dynamic> _taskToMap(StudyTask task) {
    return {
      'title': task.title,
      'course': task.course,
      'courseId': task.courseId,
      'type': task.type,
      'notes': task.notes,
      'dueDate': Timestamp.fromDate(task.dueDate),
      'priority': task.priority.name,
      'isDone': task.isDone,
      'reminderAt':
          task.reminderAt == null ? null : Timestamp.fromDate(task.reminderAt!),
    };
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

  Future<String?> _syncTaskReminder(
    String taskId,
    StudyTask task,
  ) async {
    final notificationService = NotificationService.instance;
    final reminderAt = task.reminderAt;

    if (task.isDone || reminderAt == null) {
      await notificationService.cancelTaskReminder(taskId);
      return null;
    }

    if (!reminderAt.isAfter(DateTime.now())) {
      await notificationService.cancelTaskReminder(taskId);

      return 'The task was saved, but the reminder time has passed. '
          'Edit the task to choose a future time.';
    }

    try {
      final remindersEnabled =
          await notificationService.getTaskRemindersEnabled();

      if (!remindersEnabled) {
        await notificationService.cancelTaskReminder(taskId);

        return 'The task was saved, but task reminders are disabled.';
      }

      final permissionGranted = await notificationService.requestPermission();

      if (!permissionGranted) {
        await notificationService.cancelTaskReminder(taskId);

        return 'The task was saved, but notification permission '
            'was not granted. Enable notifications to receive reminders.';
      }

      await notificationService.scheduleTaskReminder(
        taskId: taskId,
        taskTitle: task.title,
        reminderAt: reminderAt,
      );

      return null;
    } catch (error, stackTrace) {
      debugPrint('[TASK REMINDER] Synchronisation failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      await notificationService.cancelTaskReminder(taskId);

      return 'The task was saved, but its reminder could not be '
          'scheduled. Check notification permissions and try again.';
    }
  }

  void _openTasksWithFilter(String filter) {
    _scaffoldKey.currentState?.closeDrawer();
    _taskSearchController.clear();
    final tasksPageIndex = widget.userType == 'teacher' ? 2 : 1;

    setState(() {
      _taskSearchQuery = '';
      _taskFilter = filter;
      _selectedIndex = tasksPageIndex;
      _visitedPageIndices.add(tasksPageIndex);
    });
  }

  @override
  void dispose() {
    _taskListenerGeneration++;
    _tasksSubscription?.cancel();
    _taskSearchController.dispose();
    super.dispose();
  }

  Widget _roleDashboard() {
    switch (widget.userType) {
      case 'student':
        return StudentDashboard(
          tasks: _tasks,
          onViewTasks: () {
            _openTasksWithFilter('All');
          },
          onOpenTasksFilter: _openTasksWithFilter,
          onOpenAssistant: () {
            _selectPage(4);
          },
        );

      case 'teacher':
        return TeacherDashboard(
          tasks: _tasks,
          onViewTasks: () {
            _openTasksWithFilter('All');
          },
          onViewCourses: () {
            _openTeacherCourses();
          },
          onOpenTasksFilter: _openTasksWithFilter,
        );

      case 'personal':
      default:
        return PersonalDashboard(
          tasks: _tasks,
          onViewTasks: () {
            _openTasksWithFilter('All');
          },
          onOpenTasksFilter: _openTasksWithFilter,
        );
    }
  }

  List<Widget> _pagesForCurrentUser() {
    final dashboard = _roleDashboard();

    switch (widget.userType) {
      case 'student':
        return [
          dashboard,
          _tasksPage(),
          _coursesPage(),
          _calendarPage(),
          _assistantPage(),
        ];

      case 'teacher':
        return [
          dashboard,
          AcademicClassroomsScreen(
            userType: widget.userType,
            embedded: true,
          ),
          _tasksPage(),
          _teacherSchedulePage(),
          _teacherMorePage(),
        ];

      case 'personal':
      default:
        return [
          dashboard,
          _tasksPage(),
          _calendarPage(),
        ];
    }
  }

  List<NavigationDestination> _destinationsForCurrentUser() {
    final isArabic = widget.locale.languageCode == 'ar';
    switch (widget.userType) {
      case 'student':
        return [
          NavigationDestination(
            icon: Icon(Icons.grid_view_rounded),
            selectedIcon: Icon(Icons.grid_view_rounded),
            label: isArabic ? 'الرئيسية' : 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.checklist_rounded),
            label: isArabic ? 'المهام' : 'Tasks',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_rounded),
            label: isArabic ? 'المقررات' : 'Courses',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_rounded),
            label: isArabic ? 'التقويم' : 'Calendar',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_awesome_rounded),
            label: isArabic ? 'المساعد الذكي' : 'AI Assistant',
          ),
        ];

      case 'teacher':
        return [
          NavigationDestination(
            icon: Icon(Icons.grid_view_rounded),
            selectedIcon: Icon(Icons.grid_view_rounded),
            label: isArabic ? 'الرئيسية' : 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.groups_2_outlined),
            selectedIcon: Icon(Icons.groups_2_rounded),
            label: isArabic ? 'الفصول' : 'Classes',
          ),
          NavigationDestination(
            icon: Icon(Icons.checklist_rounded),
            selectedIcon: Icon(Icons.checklist_rounded),
            label: isArabic ? 'مهامي' : 'My tasks',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_rounded),
            selectedIcon: Icon(Icons.calendar_month_rounded),
            label: isArabic ? 'الجدول' : 'Schedule',
          ),
          NavigationDestination(
            icon: Icon(Icons.more_horiz_rounded),
            selectedIcon: Icon(Icons.more_horiz_rounded),
            label: isArabic ? 'المزيد' : 'More',
          ),
        ];

      case 'personal':
      default:
        return [
          NavigationDestination(
            icon: Icon(Icons.grid_view_rounded),
            selectedIcon: Icon(Icons.grid_view_rounded),
            label: isArabic ? 'الرئيسية' : 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.checklist_rounded),
            label: isArabic ? 'مهامي' : 'My Tasks',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_rounded),
            label: isArabic ? 'التقويم' : 'Calendar',
          ),
        ];
    }
  }

  void _goHome() {
    _scaffoldKey.currentState?.closeDrawer();
    _selectPage(0);
  }

  void _selectPage(int index) {
    if (!mounted ||
        index < 0 ||
        index >= _destinationsForCurrentUser().length) {
      return;
    }
    if (_selectedIndex == index && _visitedPageIndices.contains(index)) return;

    setState(() {
      _selectedIndex = index;
      _visitedPageIndices.add(index);
    });
  }

  void _selectDrawerPage(int index) {
    _scaffoldKey.currentState?.closeDrawer();
    _selectPage(index);
  }

  void _openNotificationSettings() {
    _scaffoldKey.currentState?.closeDrawer();

    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const NotificationSettingsScreen(),
        ),
      ),
    );
  }

  void _openAccountProfile() {
    _scaffoldKey.currentState?.closeDrawer();
    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const AccountProfileScreen(),
        ),
      ),
    );
  }

// Open the Focus Time / Pomodoro screen.
  void _openFocusTime() {
    _scaffoldKey.currentState?.closeDrawer();

    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const FocusTimeScreen(),
        ),
      ),
    );
  }

  Widget _buildAppDrawer() {
    final destinations = _destinationsForCurrentUser();
    final colors = Theme.of(context).colorScheme;
    final user = FirebaseAuth.instance.currentUser;

    final experienceName = switch (widget.userType) {
      'student' => 'Student',
      'teacher' => 'Teacher',
      _ => 'Personal',
    };

    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              color: colors.primaryContainer,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const NexoraBrandMark(size: 54),
                  const SizedBox(height: 14),
                  AppText(
                    'Nexora',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: colors.onPrimaryContainer,
                        ),
                  ),
                  const SizedBox(height: 4),
                  AppText(
                    '$experienceName workspace',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colors.onPrimaryContainer,
                        ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  ListTile(
                    leading: Icon(Icons.account_circle_outlined,
                        color: colors.primary),
                    title: const AppText('Account information'),
                    subtitle: Text(
                      user?.email ?? localizeUiText('Email unavailable'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _openAccountProfile,
                  ),
                  const Divider(height: 16),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                    child: AppText(
                      widget.locale.languageCode == 'ar'
                          ? 'التنقل'
                          : 'NAVIGATION',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                          ),
                    ),
                  ),
                  for (int index = 0; index < destinations.length; index++)
                    ListTile(
                      selected: _selectedIndex == index,
                      leading: destinations[index].icon,
                      title: AppText(destinations[index].label),
                      trailing: _selectedIndex == index
                          ? Icon(
                              Icons.check_rounded,
                              color: colors.primary,
                            )
                          : null,
                      onTap: () => _selectDrawerPage(index),
                    ),
                  const Divider(height: 24),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                    child: AppText(
                      widget.locale.languageCode == 'ar'
                          ? 'العضوية'
                          : 'MEMBERSHIP',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                          ),
                    ),
                  ),
                  ListTile(
                    leading: Icon(
                      Icons.workspace_premium_rounded,
                      color: colors.primary,
                    ),
                    title: AppText(widget.locale.languageCode == 'ar'
                        ? 'بريميوم'
                        : 'Premium'),
                    subtitle: AppText(widget.locale.languageCode == 'ar'
                        ? 'الخطط والمزايا والفترة التجريبية'
                        : 'Plans, benefits and trial'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      _scaffoldKey.currentState?.closeDrawer();
                      unawaited(
                        Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => const PremiumScreen(),
                          ),
                        ),
                      );
                    },
                  ),
                  if (widget.userType == 'student' ||
                      widget.userType == 'teacher')
                    ListTile(
                      leading: const Icon(Icons.school_rounded),
                      title: AppText(widget.locale.languageCode == 'ar'
                          ? 'الفصول الأكاديمية'
                          : 'Academic Classrooms'),
                      subtitle: AppText(widget.locale.languageCode == 'ar'
                          ? 'فصول رسمية بين المعلمين والطلاب'
                          : 'Official teacher-student classes'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        _scaffoldKey.currentState?.closeDrawer();
                        unawaited(
                          Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => AcademicClassroomsScreen(
                                userType: widget.userType,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ListTile(
                    leading: const Icon(Icons.timer_rounded),
                    title: AppText(widget.locale.languageCode == 'ar'
                        ? 'وقت التركيز'
                        : 'Focus Time'),
                    subtitle: AppText(widget.locale.languageCode == 'ar'
                        ? 'جلسات تركيز واستراحات'
                        : 'Focus sessions and breaks'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _openFocusTime,
                  ),
                  const Divider(height: 28),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                    child: AppText(
                      widget.locale.languageCode == 'ar'
                          ? 'الإعدادات'
                          : 'SETTINGS',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                          ),
                    ),
                  ),
                  SwitchListTile(
                    secondary: Icon(
                      widget.isDark
                          ? Icons.light_mode_rounded
                          : Icons.dark_mode_rounded,
                    ),
                    title: AppText(widget.locale.languageCode == 'ar'
                        ? 'الوضع الداكن'
                        : 'Dark mode'),
                    subtitle: AppText(
                      widget.locale.languageCode == 'ar'
                          ? (widget.isDark ? 'مفعّل' : 'متوقف')
                          : (widget.isDark ? 'Enabled' : 'Disabled'),
                    ),
                    value: widget.isDark,
                    onChanged: widget.isThemeSaving
                        ? null
                        : (value) {
                            if (value != widget.isDark) {
                              unawaited(widget.onToggleTheme());
                            }
                          },
                  ),
                  ListTile(
                    leading: const Icon(Icons.language_rounded),
                    title: AppText(widget.locale.languageCode == 'ar'
                        ? 'اللغة'
                        : 'Language'),
                    subtitle: AppText(widget.locale.languageCode == 'ar'
                        ? 'العربية'
                        : 'English'),
                    onTap: () {
                      _scaffoldKey.currentState?.closeDrawer();
                      showDialog<void>(
                        context: context,
                        builder: (dialogContext) => AlertDialog(
                          title: AppText(widget.locale.languageCode == 'ar'
                              ? 'اختر اللغة'
                              : 'Choose language'),
                          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              RadioListTile<String>(
                                value: 'en',
                                groupValue: widget.locale.languageCode,
                                title: const AppText('English'),
                                onChanged: (value) {
                                  if (value != null)
                                    widget.onLocaleChanged(const Locale('en'));
                                  Navigator.pop(dialogContext);
                                },
                              ),
                              RadioListTile<String>(
                                value: 'ar',
                                groupValue: widget.locale.languageCode,
                                title: const AppText('العربية'),
                                onChanged: (value) {
                                  if (value != null)
                                    widget.onLocaleChanged(const Locale('ar'));
                                  Navigator.pop(dialogContext);
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.notifications_active_rounded,
                    ),
                    title: AppText(widget.locale.languageCode == 'ar'
                        ? 'إعدادات الإشعارات'
                        : 'Notification settings'),
                    subtitle: AppText(widget.locale.languageCode == 'ar'
                        ? 'تذكيرات المهام والتخطيط الصباحي'
                        : 'Task reminders and morning planning'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _openNotificationSettings,
                  ),
                  const Divider(height: 28),
                  ListTile(
                    leading: const Icon(Icons.logout_rounded),
                    title: AppText(widget.locale.languageCode == 'ar'
                        ? 'تسجيل الخروج'
                        : 'Sign out'),
                    onTap: () {
                      _scaffoldKey.currentState?.closeDrawer();
                      unawaited(_signOut());
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _experienceIcon() {
    switch (widget.userType) {
      case 'student':
        return Icons.school_rounded;
      case 'teacher':
        return Icons.co_present_rounded;
      case 'personal':
      default:
        return Icons.checklist_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = _pagesForCurrentUser();
    final destinations = _destinationsForCurrentUser();

    if (_selectedIndex >= pages.length) {
      _selectedIndex = 0;
      _visitedPageIndices.add(0);
    }

    return Scaffold(
      key: _scaffoldKey,
      drawer: _buildAppDrawer(),
      appBar: AppBar(
        leading: IconButton(
          tooltip: localizeUiText('Go to Home'),
          onPressed: _goHome,
          icon: const Icon(Icons.home_rounded),
        ),
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                _experienceIcon(),
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: AppText(
                'Nexora',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.4,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: localizeUiText('Premium plans and benefits'),
            onPressed: () {
              unawaited(
                Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => const PremiumScreen(),
                  ),
                ),
              );
            },
            icon: const Icon(Icons.workspace_premium_rounded),
          ),
          IconButton(
            tooltip: localizeUiText('Open navigation menu'),
            onPressed: () {
              _scaffoldKey.currentState?.openDrawer();
            },
            icon: const Icon(Icons.menu_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: _isLoadingTasks
            ? const Center(
                child: CircularProgressIndicator(),
              )
            : _tasksError != null
                ? _tasksErrorView()
                : IndexedStack(
                    index: _selectedIndex,
                    children: List<Widget>.generate(pages.length, (index) {
                      if (index != _selectedIndex &&
                          !_visitedPageIndices.contains(index)) {
                        return const SizedBox.shrink();
                      }
                      return pages[index];
                    }),
                  ),
      ),
      floatingActionButton:
          _selectedIndex == (widget.userType == 'teacher' ? 2 : 1) &&
                  !_isLoadingTasks &&
                  _tasksError == null
              ? FloatingActionButton.extended(
                  onPressed: () => _addTask(),
                  icon: const Icon(Icons.add_rounded),
                  label: const AppText('Add task'),
                )
              : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _selectPage,
        destinations: destinations,
      ),
    );
  }

  Widget _tasksErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 56,
            ),
            const SizedBox(height: 16),
            const AppText(
              'Unable to load your tasks',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            AppText(
              _tasksError ?? 'Please try again.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _listenToTasks,
              icon: const Icon(Icons.refresh_rounded),
              label: const AppText('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editPersonalTaskById(String taskId) async {
    final index = _taskRecords.indexWhere(
      (record) => record.id == taskId,
    );

    if (index < 0) {
      _showMessage(
        'This task is no longer available. Please refresh and try again.',
      );
      return;
    }

    await _editTask(index);
  }

  Future<void> _deletePersonalTaskById(String taskId) async {
    final index = _taskRecords.indexWhere(
      (record) => record.id == taskId,
    );

    if (index < 0) {
      _showMessage(
        'This task is no longer available. Please refresh and try again.',
      );
      return;
    }

    await _deleteTask(index);
  }

  Future<void> _openPersonalTaskDetails(_TaskRecord record) async {
    final index = _taskRecords.indexWhere(
      (item) => item.id == record.id,
    );

    if (index < 0) {
      _showMessage(
        'This task is no longer available. Please refresh and try again.',
      );
      return;
    }

    final currentRecord = _taskRecords[index];

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PersonalTaskDetailsScreen(
          task: currentRecord.task,
          onEdit: () {
            unawaited(
              _editPersonalTaskById(record.id),
            );
          },
          onToggleCompletion: (isDone) {
            unawaited(
              _updateTaskCompletion(record.id, isDone),
            );
          },
          onDelete: () {
            unawaited(
              _deletePersonalTaskById(record.id),
            );
          },
        ),
      ),
    );
  }

  Widget _tasksPage() {
    final title = switch (widget.userType) {
      'teacher' => 'Teaching tasks',
      'personal' => 'My tasks',
      _ => 'Tasks & assignments',
    };

    final subtitle = switch (widget.userType) {
      'teacher' => 'Organize lessons, grading, and teaching deadlines.',
      'personal' => 'Keep your daily tasks and personal plans organized.',
      _ => 'Keep every deadline under control.',
    };

    final visibleRecords = _visibleTaskRecords;
    final today = DateUtils.dateOnly(DateTime.now());
    final dueTodayCount = _taskRecords.where((record) {
      final task = record.task;
      return !task.isDone && DateUtils.dateOnly(task.dueDate) == today;
    }).length;
    final overdueCount =
        _taskRecords.where((record) => record.task.isOverdue).length;

    const filters = [
      'All',
      'To do',
      'Today',
      'Upcoming',
      'Overdue',
      'Completed',
    ];

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 100),
      children: [
        AppText(
          title,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 6),
        AppText(
          subtitle,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        if (widget.userType == 'teacher') ...[
          const SizedBox(height: 16),
          _TeacherTaskSummary(
            total: _taskRecords.length,
            dueToday: dueTodayCount,
            overdue: overdueCount,
          ),
        ],
        const SizedBox(height: 20),
        TextField(
          controller: _taskSearchController,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            labelText: localizeUiText('Search tasks'),
            hintText: localizeUiText('Search by task title'),
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _taskSearchQuery.isNotEmpty
                ? IconButton(
                    tooltip: localizeUiText('Clear search'),
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      setState(() {
                        _taskSearchController.clear();
                        _taskSearchQuery = '';
                      });
                    },
                  )
                : null,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          onChanged: (value) {
            setState(() {
              _taskSearchQuery = value;
            });
          },
        ),
        const SizedBox(height: 18),
        AppText(
          'Filter tasks',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final filter in filters)
              ChoiceChip(
                label: AppText(filter),
                selected: _taskFilter == filter,
                onSelected: (selected) {
                  if (!selected) return;

                  setState(() {
                    _taskFilter = filter;
                  });
                },
              ),
          ],
        ),
        const SizedBox(height: 20),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            AppText(
              'Sort by:',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            DropdownButton<String>(
              value: _taskSort,
              isDense: true,
              underline: const SizedBox.shrink(),
              items: const [
                DropdownMenuItem(
                  value: 'Due date',
                  child: AppText('Due date'),
                ),
                DropdownMenuItem(
                  value: 'Title A-Z',
                  child: AppText('Title A–Z'),
                ),
                DropdownMenuItem(
                  value: 'Priority',
                  child: AppText('Priority'),
                ),
              ],
              onChanged: (value) {
                if (value == null) return;

                setState(() {
                  _taskSort = value;
                });
              },
            ),
            AppText(
              '${visibleRecords.length} '
              '${visibleRecords.length == 1 ? 'task' : 'tasks'}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_taskRecords.isEmpty)
          EmptyCard(
            icon: Icons.task_alt_rounded,
            title: 'No tasks yet',
            subtitle: widget.userType == 'student'
                ? 'Tap Add task to create your first study task.'
                : 'Tap Add task to create your first task.',
          )
        else if (visibleRecords.isEmpty)
          const EmptyCard(
            icon: Icons.search_off_rounded,
            title: 'No matching tasks',
            subtitle: 'Try another search term or select a different filter.',
          )
        else
          ...visibleRecords.map((record) {
            final originalIndex = _taskRecords.indexOf(record);
            return TaskTile(
              task: record.task,
              showCompletion: true,
              onTap: () {
                if (originalIndex < 0) return;

                if (widget.userType.trim().toLowerCase() == 'personal') {
                  unawaited(
                    _openPersonalTaskDetails(record),
                  );
                } else {
                  unawaited(
                    _editTask(originalIndex),
                  );
                }
              },
              onCompletionChanged: (value) {
                unawaited(
                  _updateTaskCompletion(
                    record.id,
                    value ?? false,
                  ),
                );
              },
              onDelete: () {
                if (originalIndex >= 0) {
                  unawaited(
                    _deleteTask(originalIndex),
                  );
                }
              },
            );
          }),
      ],
    );
  }

  Widget _coursesPage() {
    return CoursesScreen(userType: widget.userType);
  }

  Widget _teacherSchedulePage() {
    return _TeacherScheduleHub(
      lessonsPage: const LessonScheduleScreen(),
      calendarPage: _calendarPage(),
      locale: widget.locale,
    );
  }

  Widget _teacherMorePage() {
    return _TeacherMorePage(
      onOpenClassrooms: _openTeacherClassrooms,
      onOpenCourses: _openTeacherCourses,
      onOpenAssistant: _openTeacherAssistant,
      onOpenFocus: _openFocusTime,
      onOpenNotifications: _openNotificationSettings,
      onOpenAccount: _openAccountProfile,
    );
  }

  void _openTeacherClassrooms() {
    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const AcademicClassroomsScreen(userType: 'teacher'),
        ),
      ),
    );
  }

  void _openTeacherCourses() {
    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(builder: (_) => _coursesPage()),
      ),
    );
  }

  void _openTeacherAssistant() {
    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: AppBar(
              title: const AppText('AI Assistant'),
            ),
            body: SafeArea(child: _assistantPage()),
          ),
        ),
      ),
    );
  }

  void _openTeacherLessons() {
    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const LessonScheduleScreen(),
        ),
      ),
    );
  }

  _TaskRecord? _findTaskRecord(StudyTask task) {
    for (final record in _taskRecords) {
      if (identical(record.task, task)) {
        return record;
      }
    }

    return null;
  }

  Future<void> _editTaskFromCalendar(StudyTask task) async {
    final record = _findTaskRecord(task);

    if (record == null) {
      _showMessage(
        'This task is no longer available. '
        'Please refresh and try again.',
      );
      return;
    }

    final index = _taskRecords.indexOf(record);

    if (index >= 0) {
      await _editTask(index);
    }
  }

  Future<void> _setTaskCompletionFromCalendar(
    StudyTask task,
    bool isDone,
  ) async {
    final record = _findTaskRecord(task);

    if (record == null) {
      _showMessage(
        'This task is no longer available. '
        'Please refresh and try again.',
      );
      return;
    }

    await _updateTaskCompletion(record.id, isDone);
  }

  // Select the appropriate calendar for the active user role.
  Widget _calendarPage() {
    switch (widget.userType.toLowerCase()) {
      case 'teacher':
        return TeacherCalendarScreen(
          tasks: _tasks,
          onAddTask: _addTaskForDate,
          onEditTask: _editTaskFromCalendar,
          onToggleTaskCompletion: _setTaskCompletionFromCalendar,
          onViewTasks: () {
            _openTasksWithFilter('All');
          },
          onViewLessons: () {
            _openTeacherLessons();
          },
        );

      case 'personal':
        return PersonalCalendarScreen(
          tasks: _tasks,
          onAddTask: _addTaskForDate,
          onEditTask: _editTaskFromCalendar,
          onToggleTaskCompletion: _setTaskCompletionFromCalendar,
          onViewTasks: () {
            _openTasksWithFilter('All');
          },
        );

      case 'student':
      default:
        return StudentCalendarScreen(
          tasks: _tasks,
          onAddTask: _addTaskForDate,
          onEditTask: _editTaskFromCalendar,
          onToggleTaskCompletion: _setTaskCompletionFromCalendar,
          onViewTasks: () {
            _openTasksWithFilter('All');
          },
        );
    }
  }

  Future<void> _addTaskForDate(DateTime date) async {
    await _addTask(initialDueDate: date);
  }

  Widget _assistantPage() {
    return AiAssistantScreen(userType: widget.userType);
  }

  Future<void> _addTask({DateTime? initialDueDate}) async {
    final result = await showDialog<StudyTask>(
      context: context,
      builder: (dialogContext) {
        if (widget.userType.trim().toLowerCase() == 'personal') {
          return PersonalTaskFormDialog(
            initialDueDate: initialDueDate,
          );
        }

        return AddTaskDialog(
          initialDueDate: initialDueDate,
        );
      },
    );
    if (result == null || !mounted) return;

    final collection = _tasksCollection;

    if (collection == null) {
      _showMessage('Please sign in before adding a task.');
      return;
    }

    try {
      final document = await collection.add({
        ..._taskToMap(result),
        'createdAt': FieldValue.serverTimestamp(),
      });

      final reminderMessage = await _syncTaskReminder(
        document.id,
        result,
      );

      if (!mounted) return;

      _showMessage(
        reminderMessage ?? 'Task saved successfully.',
      );
    } catch (error, stackTrace) {
      debugPrint('[TASKS] Add error: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      _showMessage('Could not save the task. Please try again.');
    }
  }

  Future<void> _deleteTask(int index) async {
    if (index < 0 || index >= _taskRecords.length) return;

    final record = _taskRecords[index];

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const AppText('Delete task?'),
        content: const AppText(
          'This task will be permanently deleted from your account.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const AppText('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const AppText('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    final collection = _tasksCollection;

    if (collection == null) {
      _showMessage('Please sign in again.');
      return;
    }

    try {
      await collection.doc(record.id).delete();

      await NotificationService.instance.cancelTaskReminder(
        record.id,
      );

      _showMessage('Task deleted successfully.');
    } catch (error, stackTrace) {
      debugPrint('[TASKS] Delete error: $error');
      debugPrintStack(stackTrace: stackTrace);

      _showMessage('Could not delete the task. Please try again.');
    }
  }

  Future<void> _editTask(int index) async {
    if (index < 0 || index >= _taskRecords.length) return;

    final record = _taskRecords[index];
    final existingTask = record.task;

    final updatedTask = await showDialog<StudyTask>(
      context: context,
      builder: (dialogContext) {
        if (widget.userType.trim().toLowerCase() == 'personal') {
          return PersonalTaskFormDialog(
            task: existingTask,
          );
        }

        return AddTaskDialog(
          task: existingTask,
        );
      },
    );
    if (updatedTask == null || !mounted) return;

    final collection = _tasksCollection;

    if (collection == null) {
      _showMessage('Please sign in again.');
      return;
    }

    updatedTask.isDone = existingTask.isDone;

    try {
      await collection.doc(record.id).update(
            _taskToMap(updatedTask),
          );

      final reminderMessage = await _syncTaskReminder(
        record.id,
        updatedTask,
      );

      if (!mounted) return;

      _showMessage(
        reminderMessage ?? 'Task updated successfully.',
      );
    } catch (error, stackTrace) {
      debugPrint('[TASKS] Update error: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      _showMessage('Could not update the task. Please try again.');
    }
  }

  Future<void> _updateTaskCompletion(
    String taskId,
    bool isDone,
  ) async {
    final collection = _tasksCollection;

    if (collection == null) {
      _showMessage('Please sign in again.');
      return;
    }

    _TaskRecord? existingRecord;

    for (final record in _taskRecords) {
      if (record.id == taskId) {
        existingRecord = record;
        break;
      }
    }

    try {
      await collection.doc(taskId).update({
        'isDone': isDone,
      });

      if (existingRecord != null) {
        final original = existingRecord.task;

        final updatedTask = StudyTask(
          title: original.title,
          course: original.course,
          courseId: original.courseId,
          type: original.type,
          notes: original.notes,
          dueDate: original.dueDate,
          priority: original.priority,
          isDone: isDone,
          reminderAt: original.reminderAt,
        );

        final reminderMessage = await _syncTaskReminder(
          taskId,
          updatedTask,
        );

        if (reminderMessage != null) {
          _showMessage(reminderMessage);
        }
      }
    } catch (error, stackTrace) {
      debugPrint('[TASKS] Completion update error: $error');
      debugPrintStack(stackTrace: stackTrace);

      _showMessage(
        'Could not update the task status. Please try again.',
      );
    }
  }

  Future<void> _signOut() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const AppText('Sign out?'),
        content: const AppText(
          'Are you sure you want to sign out of your account?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const AppText('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const AppText('Sign out'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    try {
      await AuthSessionService.instance.signOut();
    } catch (error, stackTrace) {
      debugPrint('[AUTH] Sign-out error: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
        _showMessage('Could not sign out. Please try again.');
      }
    }
  }
}

class _TeacherScheduleHub extends StatelessWidget {
  const _TeacherScheduleHub({
    required this.lessonsPage,
    required this.calendarPage,
    required this.locale,
  });

  final Widget lessonsPage;
  final Widget calendarPage;
  final Locale locale;

  @override
  Widget build(BuildContext context) {
    final isArabic = locale.languageCode == 'ar';
    final colors = Theme.of(context).colorScheme;

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(16),
              ),
              child: TabBar(
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                labelColor: colors.primary,
                unselectedLabelColor: colors.onSurfaceVariant,
                tabs: [
                  Tab(
                    icon: const Icon(Icons.event_available_rounded),
                    text: isArabic ? 'الدروس' : 'Lessons',
                  ),
                  Tab(
                    icon: const Icon(Icons.calendar_month_rounded),
                    text: isArabic ? 'التقويم' : 'Calendar',
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [lessonsPage, calendarPage],
            ),
          ),
        ],
      ),
    );
  }
}

class _TeacherMorePage extends StatelessWidget {
  const _TeacherMorePage({
    required this.onOpenClassrooms,
    required this.onOpenCourses,
    required this.onOpenAssistant,
    required this.onOpenFocus,
    required this.onOpenNotifications,
    required this.onOpenAccount,
  });

  final VoidCallback onOpenClassrooms;
  final VoidCallback onOpenCourses;
  final VoidCallback onOpenAssistant;
  final VoidCallback onOpenFocus;
  final VoidCallback onOpenNotifications;
  final VoidCallback onOpenAccount;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
      children: [
        AppText(
          'Your teaching workspace',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 6),
        AppText(
          'Teaching tools and preferences.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 18),
        const _MoreSectionHeading(
          title: 'Classroom and subjects',
          subtitle: 'Manage your classes and teaching materials.',
        ),
        const SizedBox(height: 10),
        _TeacherMoreDestination(
          title: 'Academic classrooms',
          subtitle: 'Open your teacher-student classrooms',
          icon: Icons.groups_2_rounded,
          onTap: onOpenClassrooms,
        ),
        _TeacherMoreDestination(
          title: 'Subjects',
          subtitle: 'Courses and teaching materials',
          icon: Icons.menu_book_rounded,
          onTap: onOpenCourses,
        ),
        const SizedBox(height: 14),
        const _MoreSectionHeading(
          title: 'Teaching tools',
          subtitle: 'Plan lessons and focus on your work.',
        ),
        const SizedBox(height: 10),
        _TeacherMoreDestination(
          title: 'AI Assistant',
          subtitle: 'Prepare lessons and study materials',
          icon: Icons.auto_awesome_rounded,
          onTap: onOpenAssistant,
        ),
        _TeacherMoreDestination(
          title: 'Focus Time',
          subtitle: 'Start a focused work session',
          icon: Icons.timer_rounded,
          onTap: onOpenFocus,
        ),
        const SizedBox(height: 14),
        const _MoreSectionHeading(
          title: 'Preferences and account',
          subtitle: 'Adjust reminders and review your teacher profile.',
        ),
        const SizedBox(height: 10),
        _TeacherMoreDestination(
          title: 'Notification settings',
          subtitle: 'Choose your reminder preferences',
          icon: Icons.notifications_active_rounded,
          onTap: onOpenNotifications,
        ),
        _TeacherMoreDestination(
          title: 'Account settings',
          subtitle: 'Photo, personal details, and teacher status',
          icon: Icons.manage_accounts_outlined,
          onTap: onOpenAccount,
        ),
      ],
    );
  }
}

class _TeacherMoreDestination extends StatelessWidget {
  const _TeacherMoreDestination({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: colors.primaryContainer,
          foregroundColor: colors.onPrimaryContainer,
          child: Icon(icon),
        ),
        title:
            AppText(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: AppText(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
  }
}

class _MoreSectionHeading extends StatelessWidget {
  const _MoreSectionHeading({
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText(
          title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 3),
        AppText(
          subtitle,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}

class _TeacherTaskSummary extends StatelessWidget {
  const _TeacherTaskSummary({
    required this.total,
    required this.dueToday,
    required this.overdue,
  });

  final int total;
  final int dueToday;
  final int overdue;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    Widget metric(String value, String label, {Color? valueColor}) {
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: valueColor ?? colors.onPrimaryContainer,
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 2),
            AppText(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.onPrimaryContainer.withValues(alpha: .78),
                  ),
            ),
          ],
        ),
      );
    }

    return Card(
      color: colors.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            metric('$total', 'Total tasks'),
            Container(
              width: 1,
              height: 36,
              color: colors.onPrimaryContainer.withValues(alpha: .18),
            ),
            const SizedBox(width: 14),
            metric('$dueToday', 'Due today'),
            Container(
              width: 1,
              height: 36,
              color: colors.onPrimaryContainer.withValues(alpha: .18),
            ),
            const SizedBox(width: 14),
            metric(
              '$overdue',
              'Overdue',
              valueColor:
                  overdue > 0 ? colors.error : colors.onPrimaryContainer,
            ),
          ],
        ),
      ),
    );
  }
}
