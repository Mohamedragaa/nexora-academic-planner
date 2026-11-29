import 'package:student_academic_planner/app/app_text.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/student_course_session.dart';
import '../../services/notification_service.dart';
import '../../services/role_data_paths.dart';
import 'course_academic_info_dialog.dart';
import 'course_details_screen.dart';
import 'paid_course_library_screen.dart';

enum _CourseDeleteAction { keepTasks, deleteTasks }

class CoursesScreen extends StatefulWidget {
  const CoursesScreen({
    super.key,
    required this.userType,
  });

  final String userType;

  @override
  State<CoursesScreen> createState() => _CoursesScreenState();
}

class _CoursesScreenState extends State<CoursesScreen> {
  // Search courses independently from tasks.
  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';

  CollectionReference<Map<String, dynamic>>? get _coursesCollection {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    return RoleDataPaths.coursesCollection(
      userId: user.uid,
      role: widget.userType,
    );
  }

  CollectionReference<Map<String, dynamic>>? get _tasksCollection {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    return RoleDataPaths.tasksCollection(
      userId: user.uid,
      role: widget.userType,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Add or edit a course.
  Future<void> _showCourseDialog({
    String? courseId,
    String? currentName,
    String? currentMajor,
    String? currentPhase,
    int? currentPriceMinorUnits,
  }) async {
    final collection = _coursesCollection;
    if (collection == null) return;

    final isEditing = courseId != null;

    final result = await showDialog<CourseAcademicInfo>(
      context: context,
      builder: (_) => CourseAcademicInfoDialog(
        initialName: currentName ?? '',
        initialMajor: currentMajor ?? '',
        initialPhase: currentPhase ?? '',
        showPrice: widget.userType.trim().toLowerCase() == 'teacher',
        initialPriceMinorUnits: currentPriceMinorUnits,
      ),
    );

    if (!mounted || result == null) return;

    final courseName = result.name.trim();
    if (courseName.isEmpty) return;

    try {
      final existingCourses = await collection.get();
      final duplicateExists = existingCourses.docs.any((doc) {
        if (doc.id == courseId) return false;

        final existingName = (doc.data()['name'] ?? '').toString().trim();
        return existingName.toLowerCase() == courseName.toLowerCase();
      });

      if (duplicateExists) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: AppText('A course with this name already exists.'),
          ),
        );
        return;
      }

      final now = FieldValue.serverTimestamp();
      if (isEditing) {
        await collection.doc(courseId).update({
          'name': courseName,
          'major': result.major,
          'phase': result.phase,
          if (widget.userType.trim().toLowerCase() == 'teacher')
            'priceMinorUnits': result.priceMinorUnits,
          if (widget.userType.trim().toLowerCase() == 'teacher' &&
              result.priceMinorUnits != null)
            'currency': 'EGP',
          if (widget.userType.trim().toLowerCase() == 'teacher' &&
              result.priceMinorUnits == null)
            'currency': FieldValue.delete(),
          'updatedAt': now,
        });
      } else {
        await collection.add({
          'name': courseName,
          'major': result.major,
          'phase': result.phase,
          if (widget.userType.trim().toLowerCase() == 'teacher')
            'priceMinorUnits': result.priceMinorUnits,
          if (widget.userType.trim().toLowerCase() == 'teacher' &&
              result.priceMinorUnits != null)
            'currency': 'EGP',
          'createdAt': now,
          'updatedAt': now,
        });
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: AppText(
            isEditing
                ? 'Course updated successfully.'
                : 'Course added successfully.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      final message = error is FirebaseException &&
              error.code == 'permission-denied' &&
              result.phase == 'extra'
          ? 'Premium is required to save an extra-semester course. Check that your subscription is active.'
          : 'Could not save course: $error';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: AppText(message)),
      );
    }
  }

  // A task with a courseId is associated only by that stable ID.
  // The course-name fallback is reserved for legacy tasks that have no ID.
  bool _isTaskAssociatedWithCourse({
    required Map<String, dynamic> task,
    required String courseId,
    required String courseName,
  }) {
    final taskCourseId = (task['courseId'] ?? '').toString().trim();
    if (taskCourseId.isNotEmpty) return taskCourseId == courseId;

    final taskCourseName = (task['course'] ?? '').toString().trim();
    return taskCourseName.isNotEmpty &&
        taskCourseName.toLowerCase() == courseName.trim().toLowerCase();
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _findCourseTasks({
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> taskDocs,
    required String courseId,
    required String courseName,
  }) {
    return taskDocs.where((document) {
      return _isTaskAssociatedWithCourse(
        task: document.data(),
        courseId: courseId,
        courseName: courseName,
      );
    }).toList();
  }

  bool _sameTaskIds(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> first,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> second,
  ) {
    if (first.length != second.length) return false;

    final firstIds = first.map((document) => document.id).toSet();
    final secondIds = second.map((document) => document.id).toSet();
    return firstIds.length == secondIds.length &&
        firstIds.containsAll(secondIds);
  }

  // Delete a course after the user chooses whether to keep or delete its tasks.
  Future<void> _deleteCourse({
    required String courseId,
    required String courseName,
  }) async {
    final coursesCollection = _coursesCollection;
    final tasksCollection = _tasksCollection;

    if (coursesCollection == null || tasksCollection == null) {
      _showMessage('Please sign in again before deleting a course.');
      return;
    }

    final courseReference = coursesCollection.doc(courseId);

    try {
      // Load the current tasks first so the confirmation can show an accurate count.
      final courseSnapshot = await courseReference.get();
      if (!mounted) return;

      if (!courseSnapshot.exists) {
        _showMessage('This course no longer exists. Refresh the course list.');
        return;
      }

      final storedCourseName =
          (courseSnapshot.data()?['name'] ?? courseName).toString().trim();
      final initialTaskSnapshot = await tasksCollection.get();
      if (!mounted) return;

      final initialAssociatedTasks = _findCourseTasks(
        taskDocs: initialTaskSnapshot.docs,
        courseId: courseId,
        courseName: storedCourseName,
      );

      final action = await showDialog<_CourseDeleteAction>(
        context: context,
        builder: (dialogContext) {
          final colorScheme = Theme.of(dialogContext).colorScheme;
          final taskCount = initialAssociatedTasks.length;
          final hasTasks = taskCount > 0;

          return AlertDialog(
            title: AppText('Delete "$storedCourseName"?'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  hasTasks
                      ? 'Found $taskCount associated '
                          '${taskCount == 1 ? 'task' : 'tasks'}.'
                      : 'No tasks are currently associated with this course.',
                ),
                const SizedBox(height: 12),
                if (hasTasks) ...[
                  const AppText(
                    'Keep Tasks: the task records and their reminders will '
                    'remain, but their course link will be removed.',
                  ),
                  const SizedBox(height: 8),
                  const AppText(
                    'Delete Course & Tasks: associated tasks will be '
                    'permanently deleted and their scheduled reminders canceled.',
                  ),
                ] else
                  const AppText(
                    'Only the course will be deleted because no associated '
                    'tasks were found.',
                  ),
                const SizedBox(height: 12),
                AppText(
                  'Course PDF files stored separately are not deleted by this action.',
                  style: Theme.of(dialogContext).textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const AppText('Cancel'),
              ),
              if (hasTasks)
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(dialogContext).pop(
                    _CourseDeleteAction.keepTasks,
                  ),
                  icon: const Icon(Icons.link_off_rounded),
                  label: const AppText('Keep Tasks'),
                ),
              FilledButton.icon(
                onPressed: () => Navigator.of(dialogContext).pop(
                  hasTasks
                      ? _CourseDeleteAction.deleteTasks
                      : _CourseDeleteAction.keepTasks,
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: colorScheme.error,
                  foregroundColor: colorScheme.onError,
                ),
                icon: const Icon(Icons.delete_forever_outlined),
                label: AppText(
                    hasTasks ? 'Delete Course & Tasks' : 'Delete Course'),
              ),
            ],
          );
        },
      );

      if (!mounted || action == null) return;

      // Re-read before writing. If tasks changed while the confirmation was open,
      // abort so the user can review the updated count rather than risk surprises.
      final latestCourseSnapshot = await courseReference.get();
      final latestTasksSnapshot = await tasksCollection.get();
      if (!mounted) return;

      if (!latestCourseSnapshot.exists) {
        _showMessage('This course was already deleted.');
        return;
      }

      final latestCourseName =
          (latestCourseSnapshot.data()?['name'] ?? '').toString().trim();
      if (latestCourseName.toLowerCase() != storedCourseName.toLowerCase()) {
        _showMessage(
          'The course changed while the dialog was open. Please try again.',
        );
        return;
      }

      final latestAssociatedTasks = _findCourseTasks(
        taskDocs: latestTasksSnapshot.docs,
        courseId: courseId,
        courseName: latestCourseName,
      );

      if (!_sameTaskIds(initialAssociatedTasks, latestAssociatedTasks)) {
        _showMessage(
          'The task list changed while the dialog was open. '
          'Please try deleting the course again.',
        );
        return;
      }

      final deleteTasks = action == _CourseDeleteAction.deleteTasks;
      final sessionReminderIds = <String>[];
      if (widget.userType.trim().toLowerCase() == 'student') {
        final rawEntries = latestCourseSnapshot.data()?['timetableEntries'];
        if (rawEntries is List) {
          for (final entry in rawEntries.whereType<Map>()) {
            if (entry['weekday'] is! int ||
                entry['startMinutes'] is! int ||
                entry['reminderMinutesBefore'] is! int) {
              continue;
            }
            sessionReminderIds.add(
              StudentCourseSession.fromMap(
                courseId: courseId,
                courseName: latestCourseName,
                data: Map<Object?, Object?>.from(entry),
              ).reminderId,
            );
          }
        }
      }
      await _commitCourseDeletion(
        courseReference: courseReference,
        associatedTasks: latestAssociatedTasks,
        deleteTasks: deleteTasks,
        sessionReminderIds: sessionReminderIds,
      );

      if (!mounted) return;
      _showMessage(
        deleteTasks && latestAssociatedTasks.isNotEmpty
            ? 'Deleted the course and ${latestAssociatedTasks.length} associated '
                '${latestAssociatedTasks.length == 1 ? 'task.' : 'tasks.'}'
            : latestAssociatedTasks.isNotEmpty
                ? 'Course deleted. Tasks were kept and detached from the course.'
                : 'Course deleted successfully.',
      );
    } catch (error, stackTrace) {
      debugPrint('[COURSES] Delete course error: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;

      _showMessage(
        'Could not complete course deletion. Check your connection and try again.',
      );
    }
  }

  // Keep Firestore batches below the 500-write limit. The course itself is
  // deleted in the last batch so it is not removed before task processing finishes.
  Future<void> _commitCourseDeletion({
    required DocumentReference<Map<String, dynamic>> courseReference,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> associatedTasks,
    required bool deleteTasks,
    required List<String> sessionReminderIds,
  }) async {
    if (associatedTasks.isEmpty) {
      await courseReference.delete();
      await _cancelSessionReminders(sessionReminderIds);
      return;
    }

    const maxTaskWritesPerBatch = 450;

    for (var start = 0;
        start < associatedTasks.length;
        start += maxTaskWritesPerBatch) {
      final end = (start + maxTaskWritesPerBatch < associatedTasks.length)
          ? start + maxTaskWritesPerBatch
          : associatedTasks.length;
      final batchTasks = associatedTasks.sublist(start, end);
      final isLastBatch = end == associatedTasks.length;
      final batch = FirebaseFirestore.instance.batch();

      for (final taskDocument in batchTasks) {
        if (deleteTasks) {
          batch.delete(taskDocument.reference);
        } else {
          // Remove both fields so the task is no longer associated with a
          // course by ID or by the legacy course-name fallback.
          batch.update(taskDocument.reference, {
            'courseId': FieldValue.delete(),
            'course': '',
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      }

      if (isLastBatch) {
        batch.delete(courseReference);
      }

      await batch.commit();

      // A kept task keeps its reminder. A deleted task must not leave a
      // scheduled notification on the device.
      if (deleteTasks) {
        for (final taskDocument in batchTasks) {
          await NotificationService.instance
              .cancelTaskReminder(taskDocument.id);
        }
      }
    }
    await _cancelSessionReminders(sessionReminderIds);
  }

  Future<void> _cancelSessionReminders(List<String> reminderIds) async {
    for (final reminderId in reminderIds) {
      await NotificationService.instance
          .cancelStudentCourseSessionReminder(reminderId);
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

  // Open a course and display its details.
  void _openCourse({
    required String courseId,
    required String courseName,
  }) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CourseDetailsScreen(
          courseId: courseId,
          courseName: courseName,
          userType: widget.userType,
        ),
      ),
    );
  }

  // Clear the course search.
  void _clearSearch() {
    setState(() {
      _searchController.clear();
      _searchQuery = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final coursesCollection = _coursesCollection;
    final tasksCollection = _tasksCollection;

    if (coursesCollection == null || tasksCollection == null) {
      return const Center(
        child: AppText('Please sign in to view your courses.'),
      );
    }

    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: coursesCollection.snapshots(),
          builder: (context, coursesSnapshot) {
            if (coursesSnapshot.hasError) {
              debugPrint(
                '[COURSES] Could not load courses: ${coursesSnapshot.error}',
              );
              return _ErrorView(
                message:
                    'Could not load courses. Check your connection and try again.',
              );
            }

            if (coursesSnapshot.connectionState == ConnectionState.waiting &&
                !coursesSnapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final courseDocs = coursesSnapshot.data?.docs.toList() ?? [];
            courseDocs.sort((a, b) {
              final nameA = (a.data()['name'] ?? '').toString().toLowerCase();
              final nameB = (b.data()['name'] ?? '').toString().toLowerCase();
              return nameA.compareTo(nameB);
            });

            // Search only course names, independent from tasks.
            final query = _searchQuery.trim().toLowerCase();
            final filteredCourseDocs = query.isEmpty
                ? courseDocs
                : courseDocs.where((document) {
                    final name = (document.data()['name'] ?? '')
                        .toString()
                        .trim()
                        .toLowerCase();
                    final major = (document.data()['major'] ?? '')
                        .toString()
                        .trim()
                        .toLowerCase();
                    return name.contains(query) || major.contains(query);
                  }).toList();

            return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: tasksCollection.snapshots(),
              builder: (context, tasksSnapshot) {
                if (tasksSnapshot.hasError) {
                  debugPrint(
                    '[COURSES] Could not load tasks: ${tasksSnapshot.error}',
                  );
                  return _ErrorView(
                    message:
                        'Could not load tasks. Check your connection and try again.',
                  );
                }

                if (tasksSnapshot.connectionState == ConnectionState.waiting &&
                    !tasksSnapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final taskDocs = tasksSnapshot.data?.docs ?? [];
                var totalTasks = 0;
                var completedTasks = 0;
                final Map<String, int> totalByCourseId = {};
                final Map<String, int> completedByCourseId = {};
                final Map<String, int> totalByCourseName = {};
                final Map<String, int> completedByCourseName = {};

                for (final taskDocument in taskDocs) {
                  final task = taskDocument.data();
                  totalTasks++;
                  final isDone = task['isDone'] == true;
                  if (isDone) completedTasks++;

                  final courseId = (task['courseId'] ?? '').toString().trim();
                  final courseName = (task['course'] ?? '').toString().trim();

                  if (courseId.isNotEmpty) {
                    totalByCourseId[courseId] =
                        (totalByCourseId[courseId] ?? 0) + 1;
                    if (isDone) {
                      completedByCourseId[courseId] =
                          (completedByCourseId[courseId] ?? 0) + 1;
                    }
                  } else if (courseName.isNotEmpty) {
                    // Count only legacy tasks without an ID in the name fallback.
                    final normalizedName = courseName.toLowerCase();
                    totalByCourseName[normalizedName] =
                        (totalByCourseName[normalizedName] ?? 0) + 1;
                    if (isDone) {
                      completedByCourseName[normalizedName] =
                          (completedByCourseName[normalizedName] ?? 0) + 1;
                    }
                  }
                }

                final pendingTasks = totalTasks - completedTasks;
                final overallProgress =
                    totalTasks == 0 ? 0.0 : completedTasks / totalTasks;

                return CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
                      sliver: SliverToBoxAdapter(
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  AppText(
                                    'My Courses',
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineMedium
                                        ?.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 6),
                                  AppText(
                                    'Manage your subjects and study progress.',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            if (widget.userType == 'student' ||
                                widget.userType == 'teacher')
                              IconButton(
                                tooltip: localizeUiText(
                                  widget.userType == 'teacher'
                                      ? 'My paid PDFs'
                                      : 'Paid PDF courses',
                                ),
                                onPressed: () {
                                  Navigator.of(context).push<void>(
                                    MaterialPageRoute<void>(
                                      builder: (_) => PaidCourseLibraryScreen(
                                        userType: widget.userType,
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.picture_as_pdf_rounded),
                              ),
                            FilledButton.icon(
                              onPressed: () => _showCourseDialog(),
                              icon: const Icon(Icons.add_rounded),
                              label: const AppText('Add'),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Overall academic overview still includes all saved tasks.
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                      sliver: SliverToBoxAdapter(
                        child: _OverviewCard(
                          totalCourses: courseDocs.length,
                          totalTasks: totalTasks,
                          completedTasks: completedTasks,
                          pendingTasks: pendingTasks,
                          progress: overallProgress,
                        ),
                      ),
                    ),

                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                      sliver: SliverToBoxAdapter(
                        child: TextField(
                          controller: _searchController,
                          textInputAction: TextInputAction.search,
                          textCapitalization: TextCapitalization.none,
                          decoration: InputDecoration(
                            labelText: localizeUiText('Search courses'),
                            hintText: localizeUiText('Enter a course name'),
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    tooltip: localizeUiText('Clear search'),
                                    onPressed: _clearSearch,
                                    icon: const Icon(Icons.close_rounded),
                                  )
                                : null,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onChanged: (value) {
                            setState(() => _searchQuery = value);
                          },
                        ),
                      ),
                    ),

                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      sliver: SliverToBoxAdapter(
                        child: Row(
                          children: [
                            Expanded(
                              child: AppText(
                                'Your Subjects',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                            ),
                            AppText(
                              '${filteredCourseDocs.length} '
                              '${filteredCourseDocs.length == 1 ? 'course' : 'courses'}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    if (courseDocs.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: _EmptyCoursesView(
                          onAdd: () => _showCourseDialog(),
                        ),
                      )
                    else if (filteredCourseDocs.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: _NoMatchingCoursesView(
                          query: _searchQuery,
                          onClear: _clearSearch,
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final courseDocument = filteredCourseDocs[index];
                              final course = courseDocument.data();
                              final courseName =
                                  (course['name'] ?? 'Untitled Course')
                                      .toString();
                              final courseMajor =
                                  (course['major'] ?? '').toString();
                              final coursePhase =
                                  (course['phase'] ?? '').toString();
                              final coursePrice = course['priceMinorUnits']
                                      is num
                                  ? (course['priceMinorUnits'] as num).toInt()
                                  : null;
                              final normalizedName =
                                  courseName.trim().toLowerCase();

                              final totalForId =
                                  totalByCourseId[courseDocument.id] ?? 0;
                              final completedForId =
                                  completedByCourseId[courseDocument.id] ?? 0;
                              final totalForName =
                                  totalByCourseName[normalizedName] ?? 0;
                              final completedForName =
                                  completedByCourseName[normalizedName] ?? 0;

                              // A course can have both ID-linked and legacy tasks.
                              final courseTotal = totalForId + totalForName;
                              final courseCompleted =
                                  completedForId + completedForName;
                              final coursePending =
                                  courseTotal - courseCompleted;
                              final progress = courseTotal == 0
                                  ? 0.0
                                  : courseCompleted / courseTotal;

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: _CourseCard(
                                  courseName: courseName,
                                  major: courseMajor,
                                  phase: coursePhase,
                                  priceMinorUnits: coursePrice,
                                  totalTasks: courseTotal,
                                  completedTasks: courseCompleted,
                                  pendingTasks: coursePending,
                                  progress: progress,
                                  onOpen: () => _openCourse(
                                    courseId: courseDocument.id,
                                    courseName: courseName,
                                  ),
                                  onEdit: () => _showCourseDialog(
                                    courseId: courseDocument.id,
                                    currentName: courseName,
                                    currentMajor: courseMajor,
                                    currentPhase: coursePhase,
                                    currentPriceMinorUnits: coursePrice,
                                  ),
                                  onDelete: () => _deleteCourse(
                                    courseId: courseDocument.id,
                                    courseName: courseName,
                                  ),
                                ),
                              );
                            },
                            childCount: filteredCourseDocs.length,
                          ),
                        ),
                      ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

// Overall academic statistics.
class _OverviewCard extends StatelessWidget {
  const _OverviewCard({
    required this.totalCourses,
    required this.totalTasks,
    required this.completedTasks,
    required this.pendingTasks,
    required this.progress,
  });

  final int totalCourses;
  final int totalTasks;
  final int completedTasks;
  final int pendingTasks;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      elevation: 0,
      color: colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.school_rounded,
                  size: 30,
                  color: colorScheme.onPrimaryContainer,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppText(
                    'Academic Overview',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onPrimaryContainer,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _OverviewStat(
                    title: 'Courses',
                    value: totalCourses.toString(),
                    icon: Icons.menu_book_rounded,
                  ),
                ),
                Expanded(
                  child: _OverviewStat(
                    title: 'Total Tasks',
                    value: totalTasks.toString(),
                    icon: Icons.assignment_outlined,
                  ),
                ),
                Expanded(
                  child: _OverviewStat(
                    title: 'Completed',
                    value: completedTasks.toString(),
                    icon: Icons.check_circle_outline_rounded,
                  ),
                ),
                Expanded(
                  child: _OverviewStat(
                    title: 'Pending',
                    value: pendingTasks.toString(),
                    icon: Icons.pending_actions_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: AppText(
                    'Overall Task Completion',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onPrimaryContainer,
                        ),
                  ),
                ),
                AppText(
                  '${(progress * 100).round()}%',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onPrimaryContainer,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 9,
                backgroundColor:
                    colorScheme.onPrimaryContainer.withValues(alpha: 0.15),
                valueColor: AlwaysStoppedAnimation<Color>(
                  colorScheme.onPrimaryContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverviewStat extends StatelessWidget {
  const _OverviewStat({
    required this.title,
    required this.value,
    required this.icon,
  });

  final String title;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        Icon(icon, color: colorScheme.onPrimaryContainer, size: 22),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: AppText(
            value,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colorScheme.onPrimaryContainer,
                ),
          ),
        ),
        const SizedBox(height: 4),
        AppText(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colorScheme.onPrimaryContainer,
              ),
        ),
      ],
    );
  }
}

enum _CourseCardAction { edit, delete }

// Individual course card.
class _CourseCard extends StatelessWidget {
  const _CourseCard({
    required this.courseName,
    required this.major,
    required this.phase,
    this.priceMinorUnits,
    required this.totalTasks,
    required this.completedTasks,
    required this.pendingTasks,
    required this.progress,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
  });

  final String courseName;
  final String major;
  final String phase;
  final int? priceMinorUnits;
  final int totalTasks;
  final int completedTasks;
  final int pendingTasks;
  final double progress;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final accent = switch (phase) {
      'second' => colorScheme.secondary,
      'extra' => colorScheme.tertiary,
      _ => colorScheme.primary,
    };

    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: .45),
        ),
      ),
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.menu_book_rounded,
                      color: accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppText(
                            courseName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          if (major.trim().isNotEmpty || phase.isNotEmpty) ...[
                            const SizedBox(height: 5),
                            AppText(
                              [
                                if (major.trim().isNotEmpty) major.trim(),
                                if (phase == 'first') 'Semester 1',
                                if (phase == 'second') 'Semester 2',
                                if (phase == 'extra') 'Extra semester',
                              ].join(' • '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: colorScheme.primary),
                            ),
                          ],
                          if (phase == 'extra') ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.workspace_premium_rounded,
                                    size: 15,
                                    color: colorScheme.onPrimaryContainer,
                                  ),
                                  const SizedBox(width: 5),
                                  AppText(
                                    'PREMIUM ACCESS',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: colorScheme.onPrimaryContainer,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: .4,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  PopupMenuButton<_CourseCardAction>(
                    tooltip: localizeUiText('Course options'),
                    onSelected: (action) {
                      switch (action) {
                        case _CourseCardAction.edit:
                          onEdit();
                          break;
                        case _CourseCardAction.delete:
                          onDelete();
                          break;
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: _CourseCardAction.edit,
                        child: Row(
                          children: [
                            const Icon(Icons.edit_outlined, size: 20),
                            const SizedBox(width: 10),
                            AppText(localizeUiText('Edit course')),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: _CourseCardAction.delete,
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                              color: colorScheme.error,
                            ),
                            const SizedBox(width: 10),
                            AppText(localizeUiText('Delete course')),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (priceMinorUnits != null && priceMinorUnits! > 0) ...[
                const SizedBox(height: 10),
                AppText(
                  'Course price: EGP ${(priceMinorUnits! / 100).toStringAsFixed(2)}',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: AppText(
                      'Task Progress',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                  AppText(
                    '${(progress * 100).round()}%',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.primary,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(value: progress, minHeight: 8),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: _CourseStat(
                      title: 'Total',
                      value: totalTasks,
                      icon: Icons.assignment_outlined,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _CourseStat(
                      title: 'Completed',
                      value: completedTasks,
                      icon: Icons.check_circle_outline_rounded,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _CourseStat(
                      title: 'Pending',
                      value: pendingTasks,
                      icon: Icons.pending_actions_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: AppText(
                  'Tap to open course  →',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colorScheme.primary,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CourseStat extends StatelessWidget {
  const _CourseStat({
    required this.title,
    required this.value,
    required this.icon,
  });

  final String title;
  final int value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(icon, size: 20, color: colorScheme.primary),
          const SizedBox(height: 6),
          AppText(
            value.toString(),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 3),
          AppText(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}

// Shown when the user has no courses.
class _EmptyCoursesView extends StatelessWidget {
  const _EmptyCoursesView({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.menu_book_rounded,
                size: 44,
                color: colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 20),
            AppText(
              'No Courses Yet',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 10),
            AppText(
              'Add your university courses to organize your tasks '
              'and track your academic progress.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded),
              label: const AppText('Add Your First Course'),
            ),
          ],
        ),
      ),
    );
  }
}

// Shown when courses exist but the search finds no matches.
class _NoMatchingCoursesView extends StatelessWidget {
  const _NoMatchingCoursesView({
    required this.query,
    required this.onClear,
  });

  final String query;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_off_rounded,
              size: 56,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            AppText(
              'No matching courses',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            AppText(
              'No course matches "$query". Try another name.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onClear,
              icon: const Icon(Icons.close_rounded),
              label: const AppText('Clear search'),
            ),
          ],
        ),
      ),
    );
  }
}

// Error state.
class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, size: 48),
            const SizedBox(height: 12),
            AppText(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
