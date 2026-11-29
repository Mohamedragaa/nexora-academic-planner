import 'package:student_academic_planner/app/app_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/academic_classroom.dart';
import '../../services/academic_classroom_service.dart';
import 'academic_classroom_detail_screen.dart';

/// Entry point for official teacher/student classrooms.
class AcademicClassroomsScreen extends StatefulWidget {
  const AcademicClassroomsScreen({
    super.key,
    required this.userType,
    this.embedded = false,
  });

  final String userType;
  final bool embedded;

  @override
  State<AcademicClassroomsScreen> createState() =>
      _AcademicClassroomsScreenState();
}

class _AcademicClassroomsScreenState extends State<AcademicClassroomsScreen> {
  final AcademicClassroomService _service = AcademicClassroomService();
  bool _isWorking = false;

  bool get _isTeacher => widget.userType.trim().toLowerCase() == 'teacher';

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: AppText(message)));
  }

  Future<void> _createClassroom() async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController();
    final subjectController = TextEditingController();
    final descriptionController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const AppText('Create classroom'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: localizeUiText('Classroom name'),
                    hintText: localizeUiText(
                        'e.g. Software Engineering â€“ Group 1'),
                  ),
                  validator: (value) => (value ?? '').trim().length < 3
                      ? 'Enter at least 3 characters.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: subjectController,
                  textCapitalization: TextCapitalization.words,
                  decoration:
                      InputDecoration(labelText: localizeUiText('Subject')),
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? 'Subject is required.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: descriptionController,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: localizeUiText('Description (optional)'),
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const AppText('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const AppText('Create'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      nameController.dispose();
      subjectController.dispose();
      descriptionController.dispose();
      return;
    }

    setState(() => _isWorking = true);
    try {
      final result = await _service.createClassroom(
        name: nameController.text,
        subject: subjectController.text,
        description: descriptionController.text,
      );
      if (!mounted) return;
      await _showCreatedCode(result.classroom, result.joinCode);
    } catch (error) {
      _showMessage(_friendlyError(error));
    } finally {
      nameController.dispose();
      subjectController.dispose();
      descriptionController.dispose();
      if (mounted) setState(() => _isWorking = false);
    }
  }

  Future<void> _showCreatedCode(
    AcademicClassroom classroom,
    String joinCode,
  ) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const AppText('Classroom created'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText(
                '${classroom.name} is ready. Share this code with your students.'),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color:
                    Theme.of(dialogContext).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(14),
              ),
              child: SelectableText(
                joinCode,
                textAlign: TextAlign.center,
                style: Theme.of(dialogContext).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2,
                    ),
              ),
            ),
            const SizedBox(height: 8),
            const AppText(
              'Keep this invitation code private. Anyone who has it can request to join.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: joinCode));
              if (dialogContext.mounted) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(content: AppText('Invitation code copied.')),
                );
              }
            },
            icon: const Icon(Icons.copy_rounded),
            label: const AppText('Copy code'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const AppText('Done'),
          ),
        ],
      ),
    );
  }

  Future<void> _joinClassroom() async {
    final code = await showDialog<String>(
      context: context,
      builder: (_) => const _JoinClassroomDialog(),
    );

    if (code == null || !mounted) return;

    setState(() => _isWorking = true);
    try {
      final classroom = await _service.joinClassroom(code);
      _showMessage('You joined ${classroom.name}.');
    } catch (error) {
      _showMessage(_friendlyError(error));
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  String _friendlyError(Object error) {
    final message = error.toString();
    if (message.contains('permission-denied')) {
      return 'Access denied by Firestore Rules. Apply the Academic Classrooms rules first.';
    }
    if (message.contains('Teacher access is not approved')) {
      return 'This teacher account is not approved yet. Contact the Nexora administrator.';
    }
    return message
        .replaceFirst('Bad state: ', '')
        .replaceFirst('Invalid argument(s): ', '');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(
              title: const AppText('Academic Classrooms'),
              actions: [
                IconButton(
                  tooltip: localizeUiText('Refresh'),
                  onPressed: _isWorking ? null : () => setState(() {}),
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
      body: StreamBuilder<List<AcademicClassroom>>(
        stream: _service.watchMyClassrooms(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _ErrorState(
              message: _friendlyError(snapshot.error!),
              onRetry: () => setState(() {}),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final classrooms = snapshot.data ?? const <AcademicClassroom>[];
          if (classrooms.isEmpty) {
            return _EmptyClassrooms(
              isTeacher: _isTeacher,
              onPrimaryAction: _isTeacher ? _createClassroom : _joinClassroom,
            );
          }

          return ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              widget.embedded ? 18 : 12,
              16,
              widget.embedded ? 24 : 100,
            ),
            children: [
              AppText(
                _isTeacher ? 'Your teaching spaces' : 'Your learning spaces',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              AppText(
                _isTeacher
                    ? 'Manage the official classrooms you own.'
                    : 'Open a classroom to continue learning with your teacher.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),
              for (final classroom in classrooms)
                _ClassroomCard(
                  classroom: classroom,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AcademicClassroomDetailScreen(
                        classroom: classroom,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isWorking
            ? null
            : (_isTeacher ? _createClassroom : _joinClassroom),
        icon: _isWorking
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(_isTeacher ? Icons.add_rounded : Icons.login_rounded),
        label: AppText(_isTeacher ? 'Create classroom' : 'Join classroom'),
      ),
    );
  }
}

class _ClassroomCard extends StatelessWidget {
  const _ClassroomCard({required this.classroom, required this.onTap});

  final AcademicClassroom classroom;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: colors.outlineVariant.withValues(alpha: .45),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [colors.primaryContainer, colors.secondaryContainer],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: colors.surface.withValues(alpha: .72),
                        borderRadius: BorderRadius.circular(17),
                      ),
                      child: Icon(
                        Icons.school_rounded,
                        color: colors.primary,
                      ),
                    ),
                    const Spacer(),
                    if (classroom.hasUnreadUpdate)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surface.withValues(alpha: .68),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.fiber_manual_record_rounded,
                              size: 9,
                              color: colors.primary,
                            ),
                            const SizedBox(width: 6),
                            AppText(
                              'New update',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: colors.onSurface,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                AppText(
                  classroom.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 9),
                if (classroom.subject.trim().isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surface.withValues(alpha: .68),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.menu_book_rounded,
                          size: 16,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: AppText(
                            classroom.subject,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (classroom.description.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  AppText(
                    classroom.description.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                  ),
                ],
                const SizedBox(height: 16),
                Divider(
                  height: 1,
                  color: colors.onSurface.withValues(alpha: .12),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: AppText(
                        'Open classroom',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 19,
                      color: colors.primary,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyClassrooms extends StatelessWidget {
  const _EmptyClassrooms({
    required this.isTeacher,
    required this.onPrimaryAction,
  });

  final bool isTeacher;
  final VoidCallback onPrimaryAction;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.school_outlined,
                size: 42,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 20),
            AppText(
              isTeacher ? 'No classrooms yet' : 'No classrooms joined',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 8),
            AppText(
              isTeacher
                  ? 'Create your first classroom and invite your students with a secure code.'
                  : 'Enter the invitation code shared by your teacher to join a classroom.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: onPrimaryAction,
              icon: Icon(isTeacher ? Icons.add_rounded : Icons.login_rounded),
              label: AppText(isTeacher ? 'Create classroom' : 'Join classroom'),
            ),
          ],
        ),
      ),
    );
  }
}

class _JoinClassroomDialog extends StatefulWidget {
  const _JoinClassroomDialog();

  @override
  State<_JoinClassroomDialog> createState() => _JoinClassroomDialogState();
}

class _JoinClassroomDialogState extends State<_JoinClassroomDialog> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const AppText('Join a classroom'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _codeController,
          textCapitalization: TextCapitalization.characters,
          autocorrect: false,
          enableSuggestions: false,
          maxLength: 16,
          decoration: InputDecoration(
            labelText: localizeUiText('Invitation code'),
            hintText: localizeUiText('Enter the 16-character code'),
          ),
          validator: (value) => (value ?? '').trim().length != 16
              ? 'The code must contain 16 characters.'
              : null,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const AppText('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.pop(context, _codeController.text);
            }
          },
          child: const AppText('Join'),
        ),
      ],
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 48),
            const SizedBox(height: 12),
            AppText(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const AppText('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
