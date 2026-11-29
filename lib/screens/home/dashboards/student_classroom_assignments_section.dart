import 'package:student_academic_planner/app/app_text.dart';
import 'package:flutter/material.dart';

import '../../../models/academic_classroom.dart';
import '../../../models/classroom_assignment.dart';
import '../../../screens/classrooms/academic_classroom_detail_screen.dart';
import '../../../services/academic_classroom_assignment_service.dart';
import '../../../services/academic_classroom_service.dart';
import '../../../widgets/common/empty_card.dart';
import 'dashboard_components.dart';

class StudentClassroomAssignmentsSection extends StatelessWidget {
  const StudentClassroomAssignmentsSection({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<AcademicClassroom>>(
      stream: AcademicClassroomService().watchMyClassrooms(),
      builder: (context, classroomsSnapshot) {
        if (classroomsSnapshot.hasError) {
          return const EmptyCard(
            icon: Icons.cloud_off_outlined,
            title: 'Classroom assignments unavailable',
            subtitle: 'Open Academic Classrooms to try again.',
          );
        }
        if (!classroomsSnapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final classrooms = classroomsSnapshot.data!;
        if (classrooms.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const DashboardSectionHeader(title: 'Classroom assignments'),
            const SizedBox(height: 12),
            for (final classroom in classrooms)
              _ClassroomAssignmentPreview(classroom: classroom),
          ],
        );
      },
    );
  }
}

class _ClassroomAssignmentPreview extends StatelessWidget {
  const _ClassroomAssignmentPreview({required this.classroom});

  final AcademicClassroom classroom;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ClassroomAssignment>>(
      stream:
          AcademicClassroomAssignmentService().watchAssignments(classroom.id),
      builder: (context, assignmentsSnapshot) {
        if (assignmentsSnapshot.hasError || !assignmentsSnapshot.hasData) {
          return const SizedBox.shrink();
        }
        final now = DateTime.now();
        final allAssignments = assignmentsSnapshot.data!;
        final upcoming = allAssignments
            .where((assignment) => assignment.dueAt.isAfter(now))
            .take(3);
        final recentPast = allAssignments
            .where((assignment) => !assignment.dueAt.isAfter(now))
            .toList()
          ..sort((a, b) => b.dueAt.compareTo(a.dueAt));
        final assignments = [...upcoming, ...recentPast.take(2)];
        if (assignments.isEmpty) return const SizedBox.shrink();

        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          elevation: 0,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  classroom.name,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                for (final assignment in assignments)
                  _AssignmentPreviewRow(
                    classroom: classroom,
                    assignment: assignment,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AssignmentPreviewRow extends StatelessWidget {
  const _AssignmentPreviewRow({
    required this.classroom,
    required this.assignment,
  });

  final AcademicClassroom classroom;
  final ClassroomAssignment assignment;

  @override
  Widget build(BuildContext context) {
    final service = AcademicClassroomAssignmentService();
    return StreamBuilder<ClassroomSubmission?>(
      stream: service.watchMySubmission(
        classroomId: classroom.id,
        assignmentId: assignment.id,
      ),
      builder: (context, submissionSnapshot) {
        final submission = submissionSnapshot.data;
        final colors = Theme.of(context).colorScheme;
        final overdue = assignment.dueAt.isBefore(DateTime.now());
        final submittedLate = submission?.submittedAt != null &&
            submission!.submittedAt!.isAfter(assignment.dueAt);
        final status = submission?.graded == true
            ? 'Graded · ${submission!.grade?.toStringAsFixed(1) ?? '—'} / 100'
            : submission != null
                ? submittedLate
                    ? 'Submitted late'
                    : 'Submitted'
                : overdue
                    ? 'Past due'
                    : 'Due ${MaterialLocalizations.of(context).formatMediumDate(assignment.dueAt)}';
        return ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          leading: Icon(
            submission?.graded == true
                ? Icons.task_alt_rounded
                : submission != null
                    ? Icons.check_circle_outline_rounded
                    : overdue
                        ? Icons.warning_amber_rounded
                        : Icons.assignment_outlined,
            color: submission != null
                ? colors.tertiary
                : overdue
                    ? colors.error
                    : colors.primary,
          ),
          title: AppText(assignment.title,
              maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: AppText(status),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => AcademicClassroomDetailScreen(
                classroom: classroom,
                initialTab: 2,
              ),
            ),
          ),
        );
      },
    );
  }
}
