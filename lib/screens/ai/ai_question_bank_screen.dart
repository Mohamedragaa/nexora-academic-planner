import 'package:student_academic_planner/app/app_text.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

/// Persistent, role-scoped library of AI-generated teacher quizzes and exams.
///
/// Records are kept under:
/// users/{uid}/roles/{role}/ai_quizzes/{quizId}
class AiQuestionBankScreen extends StatefulWidget {
  const AiQuestionBankScreen({
    super.key,
    required this.role,
  });

  final String role;

  @override
  State<AiQuestionBankScreen> createState() => _AiQuestionBankScreenState();
}

class _AiQuestionBankScreenState extends State<AiQuestionBankScreen> {
  int _streamRevision = 0;

  CollectionReference<Map<String, dynamic>>? get _collection {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    return FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('roles')
        .doc(widget.role.toLowerCase())
        .collection('ai_quizzes');
  }

  void _retryLoading() => setState(() => _streamRevision++);

  Future<void> _showQuiz(
      BuildContext context, Map<String, dynamic> data) async {
    final title = (data['title'] ?? 'Saved quiz').toString();
    final content = (data['content'] ?? '').toString();
    final difficulty = (data['difficulty'] ?? 'Not specified').toString();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: AppText(title),
        content: SizedBox(
          width: MediaQuery.sizeOf(context).width * 0.82,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Chip(label: AppText('Difficulty: $difficulty')),
                const SizedBox(height: 12),
                SelectableText(content),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const AppText('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteQuiz(
    BuildContext context,
    DocumentReference<Map<String, dynamic>> reference,
    String title,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const AppText('Delete saved quiz?'),
        content: AppText(
            'Delete "$title" from your Question Bank? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const AppText('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const AppText('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await reference.delete();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: AppText('Quiz deleted from Question Bank.')),
      );
    } catch (error, stackTrace) {
      debugPrint('[QUESTION BANK] Delete failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: AppText(
                'Could not delete this quiz. Check your connection and try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final collection = _collection;
    final colors = Theme.of(context).colorScheme;

    if (collection == null) {
      return Scaffold(
        appBar: AppBar(title: const AppText('Question Bank')),
        body: const Center(
            child: AppText('Please sign in to open your Question Bank.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const AppText('Question Bank'),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        key: ValueKey(_streamRevision),
        stream: collection.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.cloud_off_rounded,
                          size: 48, color: colors.error),
                      const SizedBox(height: 12),
                      const AppText(
                        'Could not load the Question Bank.',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      const AppText(
                        'Check your connection and try again.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: _retryLoading,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const AppText('Try again'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data?.docs.toList() ??
              <QueryDocumentSnapshot<Map<String, dynamic>>>[];
          docs.sort((a, b) {
            final aDate = a.data()['createdAt'];
            final bDate = b.data()['createdAt'];
            final aMillis =
                aDate is Timestamp ? aDate.millisecondsSinceEpoch : 0;
            final bMillis =
                bDate is Timestamp ? bDate.millisecondsSinceEpoch : 0;
            return bMillis.compareTo(aMillis);
          });

          if (docs.isEmpty) {
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.library_books_outlined,
                          size: 64, color: colors.primary),
                      const SizedBox(height: 16),
                      AppText(
                        'Your Question Bank is empty',
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.w800),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      const AppText(
                        'Create a quiz or exam in Nexora AI Assistant, then tap “Save to Question Bank” below its answer.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final document = docs[index];
              final data = document.data();
              final title = (data['title'] ?? 'Saved quiz').toString();
              final difficulty =
                  (data['difficulty'] ?? 'Not specified').toString();
              final content = (data['content'] ?? '').toString();
              final preview = content.replaceAll(RegExp(r'\s+'), ' ').trim();

              return Card(
                elevation: 0,
                child: ListTile(
                  contentPadding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                  leading: CircleAvatar(
                    backgroundColor: colors.primaryContainer,
                    child: Icon(Icons.quiz_outlined,
                        color: colors.onPrimaryContainer),
                  ),
                  title: AppText(title,
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText('Difficulty: $difficulty'),
                        const SizedBox(height: 4),
                        AppText(preview,
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                  onTap: () => _showQuiz(context, data),
                  trailing: PopupMenuButton<String>(
                    tooltip: localizeUiText('Quiz actions'),
                    onSelected: (value) {
                      if (value == 'open') {
                        _showQuiz(context, data);
                      }
                      if (value == 'delete') {
                        _deleteQuiz(context, document.reference, title);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'open', child: AppText('Open quiz')),
                      PopupMenuItem(
                          value: 'delete', child: AppText('Delete quiz')),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
