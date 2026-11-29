import 'package:student_academic_planner/app/app_text.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../services/auth_session_service.dart';
import '../../services/teacher_approval_admin_service.dart';

class AdminTeacherApprovalScreen extends StatefulWidget {
  const AdminTeacherApprovalScreen({super.key});

  @override
  State<AdminTeacherApprovalScreen> createState() =>
      _AdminTeacherApprovalScreenState();
}

class _AdminTeacherApprovalScreenState
    extends State<AdminTeacherApprovalScreen> {
  final _service = TeacherApprovalAdminService();
  late Future<List<PendingTeacherApplication>> _applicationsFuture;
  String? _workingUid;

  @override
  void initState() {
    super.initState();
    _applicationsFuture = _service.listPendingTeachers();
  }

  Future<void> _refresh() async {
    final future = _service.listPendingTeachers();
    setState(() {
      _applicationsFuture = future;
    });
    try {
      await future;
    } catch (_) {
      // FutureBuilder renders the error state.
    }
  }

  Future<void> _updateStatus(
    PendingTeacherApplication application,
    String status,
  ) async {
    final action = status == 'approved' ? 'approve' : 'reject';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: AppText(
            '${action[0].toUpperCase()}${action.substring(1)} teacher?'),
        content: AppText(
          'You are about to $action ${application.email.isEmpty ? application.uid : application.email}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const AppText('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: AppText(action[0].toUpperCase() + action.substring(1)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _workingUid = application.uid);
    try {
      await _service.setTeacherStatus(
        uid: application.uid,
        status: status,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: AppText(status == 'approved'
              ? 'Teacher approved.'
              : 'Teacher application rejected.'),
        ),
      );
      _refresh();
    } on FirebaseException catch (error) {
      if (!mounted) return;
      debugPrint('[TEACHER APPROVAL] Status update failed: $error');
      final message = switch (error.code) {
        'permission-denied' =>
          'The server did not recognize this account as an administrator.',
        'unavailable' ||
        'deadline-exceeded' =>
          'Could not reach the server. Check your connection and try again.',
        _ => 'Could not update this teacher application. Try again.',
      };
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: AppText(message)),
      );
    } catch (error) {
      if (!mounted) return;
      debugPrint('[TEACHER APPROVAL] Status update failed: $error');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              AppText('Could not update this teacher application. Try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _workingUid = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const AppText('Teacher approvals'),
        actions: [
          IconButton(
            tooltip: localizeUiText('Refresh applications'),
            onPressed: _workingUid == null ? _refresh : null,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: localizeUiText('Sign out'),
            onPressed: () async {
              try {
                await AuthSessionService.instance.signOut();
              } catch (error) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: AppText('Could not sign out: $error')),
                );
              }
            },
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: FutureBuilder<List<PendingTeacherApplication>>(
        future: _applicationsFuture,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _AdminStateMessage(
              icon: Icons.cloud_off_rounded,
              message: _friendlyError(snapshot.error!),
              action: OutlinedButton.icon(
                onPressed: _refresh,
                icon: const Icon(Icons.refresh_rounded),
                label: const AppText('Try again'),
              ),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final applications = snapshot.data ?? const [];
          if (applications.isEmpty) {
            return const _AdminStateMessage(
              icon: Icons.verified_user_outlined,
              message: 'There are no pending teacher applications.',
            );
          }
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: applications.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final application = applications[index];
                final isWorking = _workingUid == application.uid;
                final isBusy = _workingUid != null;
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText(
                          application.displayName.isEmpty
                              ? 'Teacher application'
                              : application.displayName,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        SelectableText(
                          application.email.isEmpty
                              ? application.uid
                              : application.email,
                        ),
                        if (application.createdAt != null) ...[
                          const SizedBox(height: 4),
                          AppText(
                            'Submitted ${MaterialLocalizations.of(context).formatMediumDate(application.createdAt!)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: isBusy
                                    ? null
                                    : () =>
                                        _updateStatus(application, 'rejected'),
                                icon: const Icon(Icons.close_rounded),
                                label: const AppText('Reject'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: isBusy
                                    ? null
                                    : () =>
                                        _updateStatus(application, 'approved'),
                                icon: isWorking
                                    ? const SizedBox.square(
                                        dimension: 16,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2),
                                      )
                                    : const Icon(Icons.check_rounded),
                                label: const AppText('Approve'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  String _friendlyError(Object error) {
    if (error is FirebaseException) {
      if (error.code == 'permission-denied') {
        return 'This account does not have administrator permission.';
      }
      if (error.code == 'unavailable' || error.code == 'deadline-exceeded') {
        return 'Firestore is unavailable. Check your internet connection and try again.';
      }
      return 'Could not load teacher applications. Try again.';
    }
    return 'Could not load teacher applications. Check the network and try again.';
  }
}

class _AdminStateMessage extends StatelessWidget {
  const _AdminStateMessage({
    required this.icon,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon,
                  size: 48, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 12),
              AppText(message, textAlign: TextAlign.center),
              if (action != null) ...[
                const SizedBox(height: 12),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
