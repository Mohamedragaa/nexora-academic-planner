import 'package:student_academic_planner/app/app_text.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/academic_classroom.dart';
import '../../models/classroom_post.dart';
import '../../services/academic_classroom_assignment_service.dart';
import '../../services/academic_classroom_content_service.dart';
import '../../services/academic_classroom_service.dart';
import 'classroom_assignments_tab.dart';
import 'classroom_members_tab.dart';

enum _CreateContent { announcement, material, assignment }

class AcademicClassroomDetailScreen extends StatefulWidget {
  const AcademicClassroomDetailScreen({
    super.key,
    required this.classroom,
    this.initialTab = 0,
  });

  final AcademicClassroom classroom;
  final int initialTab;

  @override
  State<AcademicClassroomDetailScreen> createState() =>
      _AcademicClassroomDetailScreenState();
}

class _AcademicClassroomDetailScreenState
    extends State<AcademicClassroomDetailScreen> {
  final _classroomService = AcademicClassroomService();
  final _contentService = AcademicClassroomContentService();

  bool get _canPost =>
      FirebaseAuth.instance.currentUser?.uid == widget.classroom.ownerId;

  @override
  void initState() {
    super.initState();
    _classroomService.markClassroomSeen(widget.classroom.id).catchError((_) {});
    if (_canPost) {
      _classroomService
          .ensureOwnerAppwriteId(widget.classroom.id)
          .catchError((_) {});
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: AppText(message)));
  }

  Future<void> _showCreatePostMenu() async {
    final kind = await showModalBottomSheet<_CreateContent>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.campaign_outlined),
              title: const AppText('Post an announcement'),
              onTap: () => Navigator.pop(context, _CreateContent.announcement),
            ),
            ListTile(
              leading: const Icon(Icons.link_rounded),
              title: const AppText('Share a material link'),
              onTap: () => Navigator.pop(context, _CreateContent.material),
            ),
            ListTile(
              leading: const Icon(Icons.post_add_rounded),
              title: const AppText('Create an assignment'),
              onTap: () => Navigator.pop(context, _CreateContent.assignment),
            ),
          ],
        ),
      ),
    );
    if (kind == null || !mounted) return;
    if (kind == _CreateContent.assignment) {
      await _createAssignment();
    } else {
      await _createPost(
        kind == _CreateContent.material
            ? ClassroomPostKind.material
            : ClassroomPostKind.announcement,
      );
    }
  }

  Future<void> _createPost(ClassroomPostKind kind) async {
    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController();
    final bodyController = TextEditingController();
    final linkController = TextEditingController();
    final isMaterial = kind == ClassroomPostKind.material;
    var category = 'General';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: AppText(
              isMaterial ? 'Share a material link' : 'New announcement'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: titleController,
                    maxLength: 120,
                    decoration: InputDecoration(
                      labelText: localizeUiText(
                        isMaterial ? 'Material title' : 'Title',
                      ),
                    ),
                    validator: (value) => (value ?? '').trim().isEmpty
                        ? 'A title is required.'
                        : null,
                  ),
                  if (isMaterial) ...[
                    DropdownButtonFormField<String>(
                      value: category,
                      decoration: InputDecoration(
                        labelText: localizeUiText('Category'),
                      ),
                      items: const [
                        'General',
                        'Lectures',
                        'Slides',
                        'Notes',
                        'References'
                      ]
                          .map((value) => DropdownMenuItem(
                                value: value,
                                child: AppText(value),
                              ))
                          .toList(),
                      onChanged: (value) => setDialogState(() {
                        category = value ?? 'General';
                      }),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: linkController,
                      keyboardType: TextInputType.url,
                      decoration: InputDecoration(
                        labelText: localizeUiText('Secure link (https://)'),
                      ),
                      validator: (value) {
                        final uri = Uri.tryParse((value ?? '').trim());
                        return uri == null ||
                                uri.scheme != 'https' ||
                                uri.host.isEmpty
                            ? 'Enter a valid https:// link.'
                            : null;
                      },
                    ),
                  ],
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: bodyController,
                    minLines: isMaterial ? 2 : 3,
                    maxLines: 6,
                    maxLength: 5000,
                    decoration: InputDecoration(
                      alignLabelWithHint: true,
                      labelText: localizeUiText(
                        isMaterial ? 'Description (optional)' : 'Message',
                      ),
                    ),
                    validator: (value) =>
                        !isMaterial && (value ?? '').trim().isEmpty
                            ? 'Write a message for the announcement.'
                            : null,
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
              child: const AppText('Publish'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      try {
        if (isMaterial) {
          await _contentService.addMaterialLink(
            classroomId: widget.classroom.id,
            title: titleController.text,
            description: bodyController.text,
            linkUrl: linkController.text,
            category: category,
          );
        } else {
          await _contentService.addAnnouncement(
            classroomId: widget.classroom.id,
            title: titleController.text,
            body: bodyController.text,
          );
        }
        _showMessage(
            isMaterial ? 'Material link shared.' : 'Announcement published.');
      } catch (error) {
        _showMessage(
            error.toString().replaceFirst('Invalid argument(s): ', ''));
      }
    }

    titleController.dispose();
    bodyController.dispose();
    linkController.dispose();
  }

  Future<void> _createAssignment() async {
    final formKey = GlobalKey<FormState>();
    final title = TextEditingController();
    final description = TextEditingController();
    var dueAt = DateTime.now().add(const Duration(days: 7));
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const AppText('Create an assignment'),
            content: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: title,
                      maxLength: 120,
                      decoration: InputDecoration(
                        labelText: localizeUiText('Assignment title'),
                      ),
                      validator: (value) => (value ?? '').trim().isEmpty
                          ? 'Enter an assignment title.'
                          : null,
                    ),
                    TextFormField(
                      controller: description,
                      minLines: 3,
                      maxLines: 6,
                      maxLength: 5000,
                      decoration: InputDecoration(
                        labelText: localizeUiText('Instructions'),
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final now = DateTime.now();
                        final selected = await showDatePicker(
                          context: context,
                          initialDate: dueAt,
                          firstDate: DateTime(now.year, now.month, now.day),
                          lastDate: DateTime(now.year + 4),
                        );
                        if (selected != null) {
                          setDialogState(() => dueAt = DateTime(
                                selected.year,
                                selected.month,
                                selected.day,
                                23,
                                59,
                              ));
                        }
                      },
                      icon: const Icon(Icons.event_outlined),
                      label: AppText(
                        'Due ${MaterialLocalizations.of(context).formatMediumDate(dueAt)}',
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
                child: const AppText('Publish'),
              ),
            ],
          ),
        ),
      );
      if (confirmed != true) return;
      await AcademicClassroomAssignmentService().createAssignment(
        classroomId: widget.classroom.id,
        title: title.text,
        description: description.text,
        dueAt: dueAt,
      );
      _showMessage('Assignment published.');
    } catch (error) {
      _showMessage(error.toString().replaceFirst('Invalid argument(s): ', ''));
    } finally {
      title.dispose();
      description.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final classroom = widget.classroom;
    final theme = Theme.of(context);
    return DefaultTabController(
      length: 3,
      initialIndex: widget.initialTab.clamp(0, 2).toInt(),
      child: Builder(
        builder: (tabContext) => Scaffold(
          appBar: AppBar(
            title: AppText(classroom.name,
                maxLines: 1, overflow: TextOverflow.ellipsis),
            actions: [
              IconButton(
                tooltip: localizeUiText('Settings'),
                onPressed: () => Navigator.of(tabContext).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => _ClassroomSettingsScreen(
                      classroom: classroom,
                      isTeacher: _canPost,
                      onMessage: _showMessage,
                      onOpenMembers: () => Navigator.of(tabContext).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => Scaffold(
                            appBar: AppBar(
                              title: const AppText('Members and invitations'),
                            ),
                            body: ClassroomMembersTab(
                              classroom: classroom,
                              isTeacher: _canPost,
                              onMessage: _showMessage,
                            ),
                          ),
                        ),
                      ),
                      onOpenAssignments: () {
                        Navigator.of(tabContext).pop();
                        DefaultTabController.of(tabContext).animateTo(2);
                      },
                    ),
                  ),
                ),
                icon: const Icon(Icons.settings_outlined),
              ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(88),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color:
                        Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: TabBar(
                    dividerColor: Colors.transparent,
                    indicatorSize: TabBarIndicatorSize.tab,
                    indicator: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    labelColor: Theme.of(context).colorScheme.primary,
                    unselectedLabelColor:
                        Theme.of(context).colorScheme.onSurfaceVariant,
                    labelStyle: const TextStyle(fontWeight: FontWeight.w700),
                    tabs: const [
                      Tab(
                        icon: Icon(Icons.dynamic_feed_outlined),
                        child: AppText('Stream'),
                      ),
                      Tab(
                        icon: Icon(Icons.menu_book_outlined),
                        child: AppText('Materials'),
                      ),
                      Tab(
                        icon: Icon(Icons.assignment_outlined),
                        child: AppText('Assignments'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          body: Column(
            children: [
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      theme.colorScheme.primaryContainer,
                      theme.colorScheme.secondaryContainer,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(classroom.subject,
                        style: theme.textTheme.titleMedium),
                    if (classroom.description.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      AppText(classroom.description),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _ClassroomPostsTab(
                      classroomId: classroom.id,
                      isMaterial: false,
                      onCopyLink: _copyLink,
                    ),
                    _ClassroomPostsTab(
                      classroomId: classroom.id,
                      isMaterial: true,
                      onCopyLink: _copyLink,
                    ),
                    ClassroomAssignmentsTab(
                      classroom: classroom,
                      isTeacher: _canPost,
                      onMessage: _showMessage,
                    ),
                  ],
                ),
              ),
            ],
          ),
          floatingActionButton: _canPost
              ? FloatingActionButton.extended(
                  onPressed: _showCreatePostMenu,
                  icon: const Icon(Icons.add_rounded),
                  label: const AppText('Create'),
                )
              : null,
        ),
      ),
    );
  }

  Future<void> _copyLink(String link) async {
    await Clipboard.setData(ClipboardData(text: link));
    _showMessage('Link copied.');
  }
}

class _ClassroomSettingsScreen extends StatelessWidget {
  const _ClassroomSettingsScreen({
    required this.classroom,
    required this.isTeacher,
    required this.onMessage,
    required this.onOpenMembers,
    required this.onOpenAssignments,
  });

  final AcademicClassroom classroom;
  final bool isTeacher;
  final ValueChanged<String> onMessage;
  final VoidCallback onOpenMembers;
  final VoidCallback onOpenAssignments;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const AppText('Classroom settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          AppText(
            'Classroom information',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Card(
            elevation: 0,
            color: colors.primaryContainer,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    classroom.name,
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  if (classroom.subject.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    AppText(classroom.subject),
                  ],
                  if (classroom.description.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    AppText(classroom.description),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          AppText(
            'People and access',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          _ClassroomSettingsTile(
            icon: Icons.people_alt_outlined,
            title: 'Members and invitations',
            subtitle: isTeacher
                ? 'Manage students and the invitation code.'
                : 'View the people in this classroom.',
            onTap: onOpenMembers,
          ),
          const SizedBox(height: 18),
          AppText(
            'Notifications',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          _ClassroomSettingsTile(
            icon: Icons.notifications_active_outlined,
            title: 'Assignment reminders',
            subtitle: 'Choose a reminder for each assignment deadline.',
            onTap: onOpenAssignments,
          ),
        ],
      ),
    );
  }
}

class _ClassroomSettingsTile extends StatelessWidget {
  const _ClassroomSettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: .4)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsetsDirectional.fromSTEB(14, 6, 10, 6),
        leading: CircleAvatar(
          backgroundColor: colors.secondaryContainer,
          foregroundColor: colors.onSecondaryContainer,
          child: Icon(icon),
        ),
        title:
            AppText(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: AppText(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
  }
}

class _ClassroomPostsTab extends StatelessWidget {
  const _ClassroomPostsTab({
    required this.classroomId,
    required this.isMaterial,
    required this.onCopyLink,
  });

  final String classroomId;
  final bool isMaterial;
  final ValueChanged<String> onCopyLink;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ClassroomPost>>(
      stream: AcademicClassroomContentService().watchPosts(classroomId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const _ContentMessage(
            icon: Icons.lock_outline_rounded,
            message:
                'Could not load classroom posts. Check the classroom rules.',
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final posts = snapshot.data!
            .where((post) =>
                post.kind ==
                (isMaterial
                    ? ClassroomPostKind.material
                    : ClassroomPostKind.announcement))
            .toList();
        return _PostList(
          posts: posts,
          emptyMessage: isMaterial
              ? 'Shared materials will appear here.'
              : 'Announcements from your teacher will appear here.',
          onCopyLink: onCopyLink,
          filterMaterials: isMaterial,
        );
      },
    );
  }
}

class _PostList extends StatefulWidget {
  const _PostList({
    required this.posts,
    required this.emptyMessage,
    required this.onCopyLink,
    this.filterMaterials = false,
  });

  final List<ClassroomPost> posts;
  final String emptyMessage;
  final ValueChanged<String> onCopyLink;
  final bool filterMaterials;

  @override
  State<_PostList> createState() => _PostListState();
}

class _PostListState extends State<_PostList> {
  String _search = '';
  String _category = 'All';

  @override
  Widget build(BuildContext context) {
    final posts = widget.posts.where((post) {
      final matchesText = post.title.toLowerCase().contains(_search) ||
          post.body.toLowerCase().contains(_search);
      final matchesCategory = _category == 'All' || post.category == _category;
      return matchesText && matchesCategory;
    }).toList();
    if (widget.posts.isEmpty) {
      return _ContentMessage(
        icon: Icons.inbox_outlined,
        message: widget.emptyMessage,
      );
    }
    return Column(
      children: [
        if (widget.filterMaterials) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: localizeUiText('Search materials'),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (value) =>
                  setState(() => _search = value.trim().toLowerCase()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final category in const [
                  'All',
                  'General',
                  'Lectures',
                  'Slides',
                  'Notes',
                  'References'
                ])
                  ChoiceChip(
                    label: AppText(category),
                    selected: _category == category,
                    onSelected: (_) => setState(() => _category = category),
                  ),
              ],
            ),
          ),
        ],
        if (posts.isEmpty)
          Expanded(
            child: _ContentMessage(
              icon: Icons.search_off_rounded,
              message: widget.filterMaterials
                  ? 'No materials match your search.'
                  : widget.emptyMessage,
            ),
          )
        else
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
              itemCount: posts.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final post = posts[index];
                final isMaterial = post.kind == ClassroomPostKind.material;
                final colors = Theme.of(context).colorScheme;
                return Card(
                  elevation: 0,
                  color: isMaterial
                      ? colors.secondaryContainer
                      : colors.primaryContainer,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: colors.outlineVariant.withValues(alpha: .35),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: colors.surface.withValues(alpha: .72),
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(
                                isMaterial
                                    ? Icons.menu_book_outlined
                                    : Icons.campaign_outlined,
                                color: isMaterial
                                    ? colors.secondary
                                    : colors.primary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: AppText(
                                post.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ),
                            if (isMaterial) Chip(label: AppText(post.category)),
                          ],
                        ),
                        if (post.body.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          AppText(post.body),
                        ],
                        if (post.linkUrl != null) ...[
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: () => widget.onCopyLink(post.linkUrl!),
                            icon: const Icon(Icons.copy_rounded),
                            label: const AppText('Copy material link'),
                          ),
                        ],
                        if (post.createdAt != null) ...[
                          const SizedBox(height: 10),
                          AppText(
                            MaterialLocalizations.of(context)
                                .formatMediumDate(post.createdAt!),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _ContentMessage extends StatelessWidget {
  const _ContentMessage({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            AppText(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
