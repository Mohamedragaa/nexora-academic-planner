import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/app_text.dart';
import '../../models/academic_classroom.dart';
import '../../models/classroom_assignment.dart';
import '../../services/academic_classroom_assignment_service.dart';
import '../../services/notification_service.dart';

class ClassroomAssignmentsTab extends StatelessWidget {
  const ClassroomAssignmentsTab({
    super.key,
    required this.classroom,
    required this.isTeacher,
    required this.onMessage,
  });

  final AcademicClassroom classroom;
  final bool isTeacher;
  final ValueChanged<String> onMessage;

  @override
  Widget build(BuildContext context) {
    final service = AcademicClassroomAssignmentService();
    return StreamBuilder<List<ClassroomAssignment>>(
      stream: service.watchAssignments(classroom.id),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const _AssignmentEmpty(
            icon: Icons.lock_outline_rounded,
            message: 'Could not load assignments. Check the classroom rules.',
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final assignments = snapshot.data!;
        if (assignments.isEmpty) {
          return const _AssignmentEmpty(
            icon: Icons.assignment_outlined,
            message: 'Assignments from your teacher will appear here.',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          itemCount: assignments.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final assignment = assignments[index];
            if (isTeacher) {
              return _AssignmentCard(
                assignment: assignment,
                classroomId: classroom.id,
                onMessage: onMessage,
                onTap: () => _showSubmissions(
                  context,
                  service,
                  assignment,
                  classroom.id,
                  onMessage,
                ),
              );
            }
            return StreamBuilder<ClassroomSubmission?>(
              stream: service.watchMySubmission(
                classroomId: classroom.id,
                assignmentId: assignment.id,
              ),
              builder: (context, submissionSnapshot) => _AssignmentCard(
                assignment: assignment,
                classroomId: classroom.id,
                submitted: submissionSnapshot.data != null,
                graded: submissionSnapshot.data?.graded ?? false,
                grade: submissionSnapshot.data?.grade,
                submittedAt: submissionSnapshot.data?.submittedAt,
                feedback: submissionSnapshot.data?.feedback,
                onMessage: onMessage,
                onTap: () => _showSubmitDialog(
                  context,
                  service,
                  assignment,
                  classroom.id,
                  submissionSnapshot.data,
                  onMessage,
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showSubmitDialog(
    BuildContext context,
    AcademicClassroomAssignmentService service,
    ClassroomAssignment assignment,
    String classroomId,
    ClassroomSubmission? current,
    ValueChanged<String> onMessage,
  ) async {
    final formKey = GlobalKey<FormState>();
    final response = TextEditingController(text: current?.responseText ?? '');
    final link = TextEditingController(text: current?.linkUrl ?? '');
    PlatformFile? selectedFile;
    var working = false;
    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: AppText(
                current == null ? 'Submit assignment' : 'Update submission'),
            content: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _AssignmentDeadlineNotice(dueAt: assignment.dueAt),
                    const SizedBox(height: 12),
                    if (assignment.description.isNotEmpty)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: AppText(assignment.description),
                        ),
                      ),
                    TextFormField(
                      controller: response,
                      minLines: 3,
                      maxLines: 6,
                      maxLength: 5000,
                      decoration: InputDecoration(
                        labelText: localizeUiText('Your response (optional)'),
                        alignLabelWithHint: true,
                      ),
                    ),
                    TextFormField(
                      controller: link,
                      keyboardType: TextInputType.url,
                      decoration: InputDecoration(
                        labelText: localizeUiText('Secure link (optional)'),
                      ),
                      validator: (value) {
                        if ((value ?? '').trim().isEmpty) return null;
                        final uri = Uri.tryParse(value!.trim());
                        return uri == null ||
                                uri.scheme != 'https' ||
                                uri.host.isEmpty
                            ? 'Use a valid https:// link.'
                            : null;
                      },
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: working
                          ? null
                          : () async {
                              final picked = await FilePicker.pickFiles(
                                type: FileType.custom,
                                allowedExtensions: const [
                                  'pdf',
                                  'png',
                                  'jpg',
                                  'jpeg'
                                ],
                                withData: true,
                              );
                              if (picked != null && picked.files.isNotEmpty) {
                                setDialogState(
                                    () => selectedFile = picked.files.first);
                              }
                            },
                      icon: const Icon(Icons.attach_file_rounded),
                      label: AppText(
                          selectedFile?.name ?? 'Attach a file (10 MB max)'),
                    ),
                    if (current?.graded == true) ...[
                      const SizedBox(height: 12),
                      AppText(
                          'Grade: ${current!.grade?.toStringAsFixed(1) ?? '—'} / 100'),
                      if (current.feedback.isNotEmpty)
                        AppText('Teacher feedback: ${current.feedback}'),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: working ? null : () => Navigator.pop(dialogContext),
                child: const AppText('Cancel'),
              ),
              FilledButton(
                onPressed: working || current?.graded == true
                    ? null
                    : () async {
                        if (!(formKey.currentState?.validate() ?? false))
                          return;
                        setDialogState(() => working = true);
                        try {
                          await service.submit(
                            classroomId: classroomId,
                            assignment: assignment,
                            responseText: response.text,
                            linkUrl: link.text,
                            fileBytes: selectedFile?.bytes,
                            fileName: selectedFile?.name,
                          );
                          final preferences =
                              await SharedPreferences.getInstance();
                          final reminderKey = _reminderPreferenceKey(
                            classroomId,
                            assignment.id,
                          );
                          if ((preferences.getInt(reminderKey) ?? 0) > 0) {
                            try {
                              await NotificationService.instance
                                  .cancelClassroomAssignmentReminder(
                                classroomId: classroomId,
                                assignmentId: assignment.id,
                              );
                            } catch (_) {}
                          }
                          await preferences.setInt(reminderKey, 0);
                          if (dialogContext.mounted)
                            Navigator.pop(dialogContext);
                          onMessage('Assignment submitted.');
                        } catch (error) {
                          setDialogState(() => working = false);
                          onMessage(error
                              .toString()
                              .replaceFirst('Invalid argument(s): ', ''));
                        }
                      },
                child: AppText(working ? 'Submitting…' : 'Submit'),
              ),
            ],
          ),
        ),
      );
    } finally {
      response.dispose();
      link.dispose();
    }
  }

  Future<void> _showSubmissions(
    BuildContext context,
    AcademicClassroomAssignmentService service,
    ClassroomAssignment assignment,
    String classroomId,
    ValueChanged<String> onMessage,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .75,
        maxChildSize: .95,
        builder: (context, controller) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: AppText(
                'Submissions · ${assignment.title}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            Expanded(
              child: StreamBuilder<List<ClassroomSubmission>>(
                stream: service.watchSubmissions(
                  classroomId: classroomId,
                  assignmentId: assignment.id,
                ),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final submissions = snapshot.data!;
                  if (submissions.isEmpty) {
                    return const _AssignmentEmpty(
                      icon: Icons.inbox_outlined,
                      message: 'No submissions yet.',
                    );
                  }
                  return ListView.builder(
                    controller: controller,
                    padding: const EdgeInsets.all(16),
                    itemCount: submissions.length,
                    itemBuilder: (context, index) {
                      final submission = submissions[index];
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppText(
                                  'Student ${submission.userId.substring(0, submission.userId.length > 8 ? 8 : submission.userId.length)}',
                                  style:
                                      Theme.of(context).textTheme.titleMedium),
                              if (submission.responseText.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: AppText(submission.responseText),
                                ),
                              if (submission.linkUrl.isNotEmpty)
                                TextButton.icon(
                                  onPressed: () => Clipboard.setData(
                                    ClipboardData(text: submission.linkUrl),
                                  ),
                                  icon: const Icon(Icons.copy_rounded),
                                  label: const AppText('Copy student link'),
                                ),
                              if (submission.fileId.isNotEmpty)
                                TextButton.icon(
                                  onPressed: () async {
                                    try {
                                      final bytes =
                                          await service.downloadSubmissionFile(
                                              submission.fileId);
                                      await FilePicker.saveFile(
                                        fileName: submission.fileName,
                                        bytes: bytes,
                                      );
                                    } catch (error) {
                                      onMessage(error.toString());
                                    }
                                  },
                                  icon: const Icon(Icons.download_rounded),
                                  label: AppText(submission.fileName.isEmpty
                                      ? 'Download file'
                                      : submission.fileName),
                                ),
                              if (submission.graded)
                                AppText(
                                    'Grade: ${submission.grade?.toStringAsFixed(1) ?? '—'} / 100'),
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: FilledButton.tonalIcon(
                                  onPressed: submission.graded
                                      ? null
                                      : () => _showGradeDialog(
                                            context,
                                            service,
                                            classroomId,
                                            assignment.id,
                                            submission,
                                            onMessage,
                                          ),
                                  icon: const Icon(Icons.rate_review_outlined),
                                  label: AppText(
                                      submission.graded ? 'Graded' : 'Grade'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showGradeDialog(
    BuildContext context,
    AcademicClassroomAssignmentService service,
    String classroomId,
    String assignmentId,
    ClassroomSubmission submission,
    ValueChanged<String> onMessage,
  ) async {
    final formKey = GlobalKey<FormState>();
    final grade = TextEditingController();
    final feedback = TextEditingController();
    try {
      final result = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const AppText('Review submission'),
          scrollable: true,
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: grade,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                      labelText: localizeUiText('Grade out of 100')),
                  validator: (value) {
                    final score = double.tryParse((value ?? '').trim());
                    return score == null || score < 0 || score > 100
                        ? 'Enter a grade from 0 to 100.'
                        : null;
                  },
                ),
                TextFormField(
                  controller: feedback,
                  minLines: 2,
                  maxLines: 4,
                  maxLength: 2000,
                  decoration: InputDecoration(
                      labelText: localizeUiText('Feedback (optional)')),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const AppText('Cancel')),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false)
                  Navigator.pop(context, true);
              },
              child: const AppText('Save grade'),
            ),
          ],
        ),
      );
      if (result == true) {
        await service.grade(
          classroomId: classroomId,
          assignmentId: assignmentId,
          studentId: submission.userId,
          grade: double.parse(grade.text),
          feedback: feedback.text,
        );
        onMessage('Grade saved.');
      }
    } finally {
      grade.dispose();
      feedback.dispose();
    }
  }
}

class _AssignmentCard extends StatelessWidget {
  const _AssignmentCard({
    required this.assignment,
    required this.classroomId,
    required this.onTap,
    required this.onMessage,
    this.submitted = false,
    this.graded = false,
    this.grade,
    this.submittedAt,
    this.feedback,
  });

  final ClassroomAssignment assignment;
  final String classroomId;
  final VoidCallback onTap;
  final ValueChanged<String> onMessage;
  final bool submitted;
  final bool graded;
  final double? grade;
  final DateTime? submittedAt;
  final String? feedback;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final overdue = assignment.dueAt.isBefore(DateTime.now());
    final submittedLate =
        submittedAt != null && submittedAt!.isAfter(assignment.dueAt);
    final late = overdue && !submitted;
    final cardColor = late
        ? colors.errorContainer
        : (submitted || graded)
            ? colors.tertiaryContainer
            : colors.secondaryContainer;
    final statusColor = late
        ? colors.onErrorContainer
        : (submitted || graded)
            ? colors.onTertiaryContainer
            : colors.onSecondaryContainer;
    final status = graded
        ? 'Graded · ${grade?.toStringAsFixed(1) ?? '—'} / 100'
        : submitted
            ? submittedLate
                ? 'Submitted late'
                : 'Submitted'
            : late
                ? 'Past due'
                : 'Due ${MaterialLocalizations.of(context).formatMediumDate(assignment.dueAt)}';
    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      color: cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: colors.outlineVariant.withValues(alpha: .35),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colors.surface.withValues(alpha: .72),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.assignment_outlined,
                  color: late ? colors.error : colors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(assignment.title,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    if (assignment.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      AppText(assignment.description,
                          maxLines: 2, overflow: TextOverflow.ellipsis),
                    ],
                    const SizedBox(height: 6),
                    AppText(
                      status,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: statusColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (submitted && submittedAt != null) ...[
                      const SizedBox(height: 4),
                      AppText(
                        'Submitted ${MaterialLocalizations.of(context).formatMediumDate(submittedAt!)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: statusColor,
                        ),
                      ),
                    ],
                    if (graded && (feedback ?? '').trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      AppText(
                        'Teacher feedback: ${feedback!.trim()}',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: statusColor,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              _AssignmentReminderControl(
                key: ValueKey('reminder-${assignment.id}-$submitted'),
                assignment: assignment,
                classroomId: classroomId,
                submitted: submitted,
                onMessage: onMessage,
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

class _AssignmentDeadlineNotice extends StatelessWidget {
  const _AssignmentDeadlineNotice({required this.dueAt});

  final DateTime dueAt;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final overdue = dueAt.isBefore(DateTime.now());
    final date = MaterialLocalizations.of(context).formatMediumDate(dueAt);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: overdue ? colors.errorContainer : colors.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            overdue ? Icons.warning_amber_rounded : Icons.event_outlined,
            color:
                overdue ? colors.onErrorContainer : colors.onSecondaryContainer,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: AppText(
              overdue ? 'Deadline passed · $date' : 'Due $date',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: overdue
                        ? colors.onErrorContainer
                        : colors.onSecondaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

String _reminderPreferenceKey(String classroomId, String assignmentId) =>
    'nexora.classroom.reminder.${FirebaseAuth.instance.currentUser?.uid ?? 'signed-out'}.$classroomId.$assignmentId';

class _AssignmentReminderControl extends StatefulWidget {
  const _AssignmentReminderControl({
    super.key,
    required this.assignment,
    required this.classroomId,
    required this.submitted,
    required this.onMessage,
  });

  final ClassroomAssignment assignment;
  final String classroomId;
  final bool submitted;
  final ValueChanged<String> onMessage;

  @override
  State<_AssignmentReminderControl> createState() =>
      _AssignmentReminderControlState();
}

class _AssignmentReminderControlState
    extends State<_AssignmentReminderControl> {
  int _minutesBefore = 0;
  bool _working = false;

  @override
  void initState() {
    super.initState();
    _restoreReminder();
  }

  Future<void> _restoreReminder() async {
    final preferences = await SharedPreferences.getInstance();
    final minutes = preferences.getInt(
          _reminderPreferenceKey(widget.classroomId, widget.assignment.id),
        ) ??
        0;
    if (!mounted) return;
    setState(() => _minutesBefore = minutes);
    if (minutes > 0 && !widget.submitted) {
      try {
        await NotificationService.instance.scheduleClassroomAssignmentReminder(
          classroomId: widget.classroomId,
          assignmentId: widget.assignment.id,
          title: widget.assignment.title,
          dueAt: widget.assignment.dueAt,
          minutesBefore: minutes,
        );
      } catch (_) {
        await preferences.setInt(
          _reminderPreferenceKey(widget.classroomId, widget.assignment.id),
          0,
        );
        if (mounted) setState(() => _minutesBefore = 0);
      }
    }
  }

  Future<void> _chooseReminder() async {
    final selected = await showModalBottomSheet<int>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(title: AppText('Remind me before the deadline')),
            for (final option in const <(int, String)>[
              (1440, '1 day before'),
              (60, '1 hour before'),
              (30, '30 minutes before'),
              (0, 'Turn reminder off'),
            ])
              ListTile(
                leading: Icon(_minutesBefore == option.$1
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded),
                title: AppText(option.$2),
                onTap: () => Navigator.pop(context, option.$1),
              ),
          ],
        ),
      ),
    );
    if (selected == null) return;
    setState(() => _working = true);
    try {
      if (selected == 0 || widget.submitted) {
        await NotificationService.instance.cancelClassroomAssignmentReminder(
          classroomId: widget.classroomId,
          assignmentId: widget.assignment.id,
        );
        await _savePreference(0);
      } else {
        final permissionGranted =
            await NotificationService.instance.requestPermission();
        if (!permissionGranted) {
          throw StateError(
            'Allow notifications to receive assignment reminders.',
          );
        }
        await NotificationService.instance.scheduleClassroomAssignmentReminder(
          classroomId: widget.classroomId,
          assignmentId: widget.assignment.id,
          title: widget.assignment.title,
          dueAt: widget.assignment.dueAt,
          minutesBefore: selected,
        );
        await _savePreference(selected);
      }
      if (mounted) setState(() => _minutesBefore = selected);
      widget.onMessage(selected == 0
          ? 'Assignment reminder turned off.'
          : 'Assignment reminder set.');
    } catch (error) {
      widget.onMessage(error.toString());
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _savePreference(int value) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setInt(
      _reminderPreferenceKey(widget.classroomId, widget.assignment.id),
      value,
    );
  }

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: localizeUiText('Set assignment reminder'),
        onPressed: _working || widget.submitted ? null : _chooseReminder,
        icon: _working
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(_minutesBefore > 0
                ? Icons.notifications_active_outlined
                : Icons.notifications_none_outlined),
      );
}

class _AssignmentEmpty extends StatelessWidget {
  const _AssignmentEmpty({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon,
                  size: 46, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 12),
              AppText(message, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
}
