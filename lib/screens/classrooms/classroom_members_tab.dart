import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_text.dart';
import '../../models/academic_classroom.dart';
import '../../models/classroom_member.dart';
import '../../services/academic_classroom_service.dart';

class ClassroomMembersTab extends StatefulWidget {
  const ClassroomMembersTab({
    super.key,
    required this.classroom,
    required this.isTeacher,
    required this.onMessage,
  });

  final AcademicClassroom classroom;
  final bool isTeacher;
  final ValueChanged<String> onMessage;

  @override
  State<ClassroomMembersTab> createState() => _ClassroomMembersTabState();
}

class _ClassroomMembersTabState extends State<ClassroomMembersTab> {
  final _service = AcademicClassroomService();
  bool _working = false;
  late String _joinCode;

  @override
  void initState() {
    super.initState();
    _joinCode = widget.classroom.currentJoinCode;
  }

  Future<void> _rotateCode() async {
    setState(() => _working = true);
    try {
      final code = await _service.rotateInviteCode(widget.classroom.id);
      if (!mounted) return;
      setState(() => _joinCode = code);
      widget
          .onMessage('Invitation code renewed. The previous code is inactive.');
    } catch (error) {
      widget.onMessage(error.toString());
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _removeMember(ClassroomMember member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const AppText('Remove student?'),
        content: const AppText(
            'They will lose access to this classroom and its materials.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const AppText('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const AppText('Remove')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _service.removeStudent(
        classroomId: widget.classroom.id,
        studentId: member.userId,
      );
      widget.onMessage('Student removed from the classroom.');
    } catch (error) {
      widget.onMessage(error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Column(
      children: [
        if (widget.isTeacher)
          Card(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            elevation: 0,
            color: colors.primaryContainer,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: colors.surface.withValues(alpha: .72),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.key_rounded,
                          color: colors.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AppText(
                              'Class invitation',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 3),
                            AppText(
                              'Share this code with your students.',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: colors.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surface.withValues(alpha: .72),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: SelectableText(
                            _joinCode.isEmpty
                                ? 'Create or renew the invitation code'
                                : _joinCode,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  color: colors.onPrimaryContainer,
                                  letterSpacing: 1.5,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ),
                      ),
                      if (_joinCode.isNotEmpty)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(start: 8),
                          child: IconButton.filledTonal(
                            tooltip: localizeUiText('Copy invitation code'),
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: _joinCode),
                              );
                              widget.onMessage('Invitation code copied.');
                            },
                            icon: const Icon(Icons.copy_rounded),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                      onPressed: _working ? null : _rotateCode,
                      icon: _working
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh_rounded),
                      label: AppText(
                        _joinCode.isEmpty ? 'Create code' : 'Renew code',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: StreamBuilder<List<ClassroomMember>>(
            stream: _service.watchMembers(widget.classroom.id),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Center(
                    child: AppText('Could not load classroom members.'));
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final members = snapshot.data!
                  .where((member) => member.status == 'active')
                  .toList();
              if (members.isEmpty) {
                return const Center(child: AppText('No active members yet.'));
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                itemCount: members.length + 1,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(2, 4, 2, 2),
                      child: Row(
                        children: [
                          Expanded(
                            child: AppText(
                              'Class members',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: AppText(
                              '${members.length}',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(
                                    color: colors.onPrimaryContainer,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  final member = members[index - 1];
                  final isOwner = member.isOwner;
                  final name = member.displayName.isNotEmpty
                      ? member.displayName
                      : 'Student ${member.userId.substring(0, member.userId.length > 8 ? 8 : member.userId.length)}';
                  return Card(
                    elevation: 0,
                    color: isOwner
                        ? colors.primaryContainer
                        : colors.surfaceContainerLow,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(
                        color: colors.outlineVariant.withValues(alpha: .35),
                      ),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsetsDirectional.only(
                        start: 14,
                        end: 8,
                      ),
                      leading: CircleAvatar(
                        backgroundColor: isOwner
                            ? colors.surface.withValues(alpha: .8)
                            : colors.secondaryContainer,
                        foregroundColor: isOwner
                            ? colors.primary
                            : colors.onSecondaryContainer,
                        child: Icon(
                          isOwner
                              ? Icons.school_outlined
                              : Icons.person_outline_rounded,
                        ),
                      ),
                      title: AppText(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AppText(isOwner ? 'Teacher' : 'Student'),
                          const SizedBox(height: 3),
                          AppText(
                            member.joinedAt == null
                                ? 'Join date unavailable'
                                : 'Joined on ${MaterialLocalizations.of(context).formatMediumDate(member.joinedAt!)}',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                      trailing: widget.isTeacher && !isOwner
                          ? IconButton(
                              tooltip: localizeUiText('Remove student'),
                              onPressed: () => _removeMember(member),
                              style: IconButton.styleFrom(
                                foregroundColor: colors.error,
                                backgroundColor: colors.errorContainer,
                              ),
                              icon: const Icon(Icons.person_remove_outlined),
                            )
                          : null,
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
