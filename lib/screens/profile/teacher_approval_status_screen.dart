import 'package:student_academic_planner/app/app_text.dart';
import 'package:flutter/material.dart';

import '../../services/auth_session_service.dart';

class TeacherApprovalStatusScreen extends StatelessWidget {
  const TeacherApprovalStatusScreen({
    super.key,
    required this.status,
  });

  final String status;

  @override
  Widget build(BuildContext context) {
    final rejected = status == 'rejected' || status == 'suspended';
    final title = rejected
        ? 'Teacher access is unavailable'
        : 'Waiting for administrator approval';
    final message = switch (status) {
      'rejected' =>
        'Your teacher application was rejected. Contact the administrator if you think this was a mistake.',
      'suspended' =>
        'Teacher access has been suspended. Contact the administrator for details.',
      _ =>
        'Your teacher account is pending review. This screen will update automatically after the administrator approves it.',
    };

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    rejected
                        ? Icons.block_outlined
                        : Icons.hourglass_top_rounded,
                    size: 72,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 20),
                  AppText(
                    title,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  AppText(message, textAlign: TextAlign.center),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () async {
                      try {
                        await AuthSessionService.instance.signOut();
                      } catch (_) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: AppText(
                                'Could not sign out. Please try again.'),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.logout_rounded),
                    label: const AppText('Sign out'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
