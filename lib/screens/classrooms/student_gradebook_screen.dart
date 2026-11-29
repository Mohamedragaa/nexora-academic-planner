import 'dart:async';

import 'package:flutter/material.dart';
import 'package:student_academic_planner/app/app_text.dart';

import '../../models/academic_classroom.dart';
import '../../models/classroom_assignment.dart';
import '../../screens/classrooms/academic_classroom_detail_screen.dart';
import '../../services/academic_classroom_assignment_service.dart';
import '../../services/academic_classroom_service.dart';
import '../../widgets/common/empty_card.dart';

class StudentGradebookScreen extends StatelessWidget {
  const StudentGradebookScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const AppText('Class gradebook')),
      body: StreamBuilder<List<AcademicClassroom>>(
        stream: AcademicClassroomService().watchMyClassrooms(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const EmptyCard(
              icon: Icons.cloud_off_outlined,
              title: 'Gradebook unavailable',
              subtitle: 'Check your connection and try again.',
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final classrooms = snapshot.data!;
          if (classrooms.isEmpty) {
            return const EmptyCard(
              icon: Icons.menu_book_outlined,
              title: 'No classrooms yet',
              subtitle: 'Join a classroom to see assignments and grades.',
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: AppText(
                  'Grades and feedback from your classroom assignments.',
                ),
              ),
              for (final classroom in classrooms)
                _ClassroomGradebookCard(
                  key: ValueKey(classroom.id),
                  classroom: classroom,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _ClassroomGradebookCard extends StatefulWidget {
  const _ClassroomGradebookCard({super.key, required this.classroom});

  final AcademicClassroom classroom;

  @override
  State<_ClassroomGradebookCard> createState() =>
      _ClassroomGradebookCardState();
}

class _ClassroomGradebookCardState extends State<_ClassroomGradebookCard> {
  final _assignmentService = AcademicClassroomAssignmentService();
  StreamSubscription<List<ClassroomAssignment>>? _assignmentsSubscription;
  final Map<String, StreamSubscription<ClassroomSubmission?>>
      _submissionSubscriptions = {};
  final Map<String, ClassroomSubmission?> _submissions = {};
  final Set<String> _loadedSubmissionIds = {};

  List<ClassroomAssignment> _assignments = const [];
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _assignmentsSubscription = _assignmentService
        .watchAssignments(widget.classroom.id)
        .listen(_onAssignments, onError: (Object error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    });
  }

  void _onAssignments(List<ClassroomAssignment> assignments) {
    final assignmentIds =
        assignments.map((assignment) => assignment.id).toSet();
    for (final id in _submissionSubscriptions.keys.toList()) {
      if (!assignmentIds.contains(id)) {
        _submissionSubscriptions.remove(id)?.cancel();
        _submissions.remove(id);
        _loadedSubmissionIds.remove(id);
      }
    }
    for (final assignment in assignments) {
      if (_submissionSubscriptions.containsKey(assignment.id)) continue;
      _submissionSubscriptions[assignment.id] = _assignmentService
          .watchMySubmission(
        classroomId: widget.classroom.id,
        assignmentId: assignment.id,
      )
          .listen((submission) {
        if (!mounted) return;
        setState(() {
          _submissions[assignment.id] = submission;
          _loadedSubmissionIds.add(assignment.id);
        });
      }, onError: (_) {
        if (!mounted) return;
        setState(() => _loadedSubmissionIds.add(assignment.id));
      });
    }
    if (!mounted) return;
    setState(() {
      _assignments = assignments;
      _error = null;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _assignmentsSubscription?.cancel();
    for (final subscription in _submissionSubscriptions.values) {
      subscription.cancel();
    }
    super.dispose();
  }

  void _openAssignment() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AcademicClassroomDetailScreen(
          classroom: widget.classroom,
          initialTab: 2,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    if (_error != null) {
      return Card(
        child: ListTile(
          leading: const Icon(Icons.cloud_off_outlined),
          title: AppText(widget.classroom.name),
          subtitle: const AppText('Could not load classroom assignments.'),
        ),
      );
    }

    final gradedSubmissions = _submissions.values
        .where((submission) =>
            submission?.graded == true && submission?.grade != null)
        .cast<ClassroomSubmission>()
        .toList(growable: false);
    final average = gradedSubmissions.isEmpty
        ? null
        : gradedSubmissions.fold<double>(
              0,
              (total, submission) => total + submission.grade!,
            ) /
            gradedSubmissions.length;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: true,
        leading: CircleAvatar(
          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
          child: Icon(
            Icons.school_rounded,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        title: AppText(
          widget.classroom.name,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: AppText(
          average == null
              ? 'No grades yet · ${_assignments.length} assignments'
              : 'Average ${average.toStringAsFixed(1)} / 100 · '
                  '${gradedSubmissions.length} graded',
        ),
        children: [
          if (_assignments.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: AppText('No assignments in this classroom yet.'),
            )
          else
            for (final assignment in _assignments)
              _buildAssignmentRow(context, assignment),
        ],
      ),
    );
  }

  Widget _buildAssignmentRow(
    BuildContext context,
    ClassroomAssignment assignment,
  ) {
    final submission = _submissions[assignment.id];
    final loaded = _loadedSubmissionIds.contains(assignment.id);
    final colors = Theme.of(context).colorScheme;
    final dueDate = MaterialLocalizations.of(context).formatMediumDate(
      assignment.dueAt,
    );
    final status = !loaded
        ? 'Loading submission…'
        : submission?.graded == true
            ? 'Graded'
            : submission != null
                ? submission.submittedAt?.isAfter(assignment.dueAt) == true
                    ? 'Submitted late'
                    : 'Submitted'
                : assignment.dueAt.isBefore(DateTime.now())
                    ? 'Past due'
                    : 'Due $dueDate';
    final icon = submission?.graded == true
        ? Icons.task_alt_rounded
        : submission != null
            ? Icons.check_circle_outline_rounded
            : assignment.dueAt.isBefore(DateTime.now())
                ? Icons.warning_amber_rounded
                : Icons.assignment_outlined;
    final grade = submission?.graded == true ? submission?.grade : null;

    return ListTile(
      onTap: _openAssignment,
      leading: Icon(icon, color: submission != null ? colors.tertiary : null),
      title: AppText(assignment.title,
          maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText(status),
          if (submission?.feedback.trim().isNotEmpty == true) ...[
            const SizedBox(height: 3),
            AppText(
              'Feedback: ${submission!.feedback.trim()}',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          ],
        ],
      ),
      trailing: grade == null
          ? const Icon(Icons.chevron_right_rounded)
          : AppText(
              grade.toStringAsFixed(1),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: colors.primary,
              ),
            ),
    );
  }
}
