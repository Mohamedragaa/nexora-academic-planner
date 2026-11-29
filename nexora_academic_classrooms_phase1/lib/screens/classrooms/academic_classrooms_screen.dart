import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/academic_classroom.dart';
import '../../services/academic_classroom_service.dart';

/// Entry point for official teacher/student classrooms.
class AcademicClassroomsScreen extends StatefulWidget {
  const AcademicClassroomsScreen({
    super.key,
    required this.userType,
  });

  final String userType;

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
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _createClassroom() async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController();
    final subjectController = TextEditingController();
    final descriptionController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Create classroom'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Classroom name',
                    hintText: 'e.g. Software Engineering â€“ Group 1',
                  ),
                  validator: (value) => (value ?? '').trim().length < 3
                      ? 'Enter at least 3 characters.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: subjectController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Subject'),
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? 'Subject is required.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: descriptionController,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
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
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Create'),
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
        title: const Text('Classroom created'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${classroom.name} is ready. Share this code with your students.'),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(dialogContext).colorScheme.surfaceContainerHighest,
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
            const Text(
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
                  const SnackBar(content: Text('Invitation code copied.')),
                );
              }
            },
            icon: const Icon(Icons.copy_rounded),
            label: const Text('Copy code'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Future<void> _joinClassroom() async {
    final formKey = GlobalKey<FormState>();
    final codeController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Join a classroom'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: codeController,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            enableSuggestions: false,
            maxLength: 16,
            decoration: const InputDecoration(
              labelText: 'Invitation code',
              hintText: 'Enter the 16-character code',
            ),
            validator: (value) => (value ?? '').trim().length != 16
                ? 'The code must contain 16 characters.'
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Join'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      codeController.dispose();
      return;
    }

    setState(() => _isWorking = true);
    try {
      final classroom = await _service.joinClassroom(codeController.text);
      _showMessage('You joined ${classroom.name}.');
    } catch (error) {
      _showMessage(_friendlyError(error));
    } finally {
      codeController.dispose();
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
    return message.replaceFirst('Bad state: ', '').replaceFirst('Invalid argument(s): ', '');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Academic Classrooms'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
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
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
            children: [
              Text(
                _isTeacher ? 'Your teaching spaces' : 'Your learning spaces',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _isTeacher
                    ? 'Manage the official classrooms you own.'
                    : 'Open a classroom to continue learning with your teacher.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),
              for (final classroom in classrooms)
                _ClassroomCard(classroom: classroom),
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
        label: Text(_isTeacher ? 'Create classroom' : 'Join classroom'),
      ),
    );
  }
}

class _ClassroomCard extends StatelessWidget {
  const _ClassroomCard({required this.classroom});

  final AcademicClassroom classroom;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(classroom.name),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Subject: ${classroom.subject}'),
                if (classroom.description.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(classroom.description),
                ],
                const SizedBox(height: 12),
                const Text('Classroom details and learning tools will appear here.'),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.school_rounded, color: colors.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      classroom.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      classroom.subject,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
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
            Text(
              isTeacher ? 'No classrooms yet' : 'No classrooms joined',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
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
              label: Text(isTeacher ? 'Create classroom' : 'Join classroom'),
            ),
          ],
        ),
      ),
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
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
