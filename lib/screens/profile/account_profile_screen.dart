import 'dart:typed_data';

import 'package:appwrite/appwrite.dart' as appwrite;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../app/app_text.dart';
import '../../services/appwrite_service.dart';

class AccountProfileScreen extends StatefulWidget {
  const AccountProfileScreen({super.key});

  @override
  State<AccountProfileScreen> createState() => _AccountProfileScreenState();
}

class _AccountProfileScreenState extends State<AccountProfileScreen> {
  bool _isSaving = false;
  final ImagePicker _imagePicker = ImagePicker();
  final Map<String, Future<Uint8List?>> _avatarDownloads = {};

  Future<Uint8List?> _downloadAvatar(String fileId) async {
    try {
      return await AppwriteService.instance.storage.getFileDownload(
        bucketId: AppwriteService.bucketId,
        fileId: fileId,
      );
    } catch (error) {
      debugPrint('[PROFILE] Avatar download failed: $error');
      return null;
    }
  }

  Future<void> _changeAvatar(User user, String? currentFileId) async {
    if (_isSaving) return;
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const AppText('Choose from gallery'),
              onTap: () => Navigator.pop(context, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const AppText('Take a photo'),
              onTap: () => Navigator.pop(context, 'camera'),
            ),
            if (currentFileId != null && currentFileId.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded),
                title: const AppText('Remove profile photo'),
                onTap: () => Navigator.pop(context, 'remove'),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;

    setState(() => _isSaving = true);
    String? uploadedFileId;
    try {
      if (action == 'remove') {
        await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
          {
            'avatarFileId': FieldValue.delete(),
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
        if (currentFileId != null && currentFileId.isNotEmpty) {
          await AppwriteService.instance.storage
              .deleteFile(
                bucketId: AppwriteService.bucketId,
                fileId: currentFileId,
              )
              .catchError((_) {});
        }
        _avatarDownloads.remove(currentFileId);
        if (mounted) _showMessage('Profile photo removed.');
        return;
      }

      final image = await _imagePicker.pickImage(
        source: action == 'camera' ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 900,
        maxHeight: 900,
        imageQuality: 82,
      );
      if (image == null) return;
      if (await image.length() > 5 * 1024 * 1024) {
        if (mounted) _showMessage('Profile photo must be under 5 MB.');
        return;
      }

      final appwriteUser = await AppwriteService.instance.account.get();
      final uploaded = await AppwriteService.instance.storage.createFile(
        bucketId: AppwriteService.bucketId,
        fileId: appwrite.ID.unique(),
        file: appwrite.InputFile.fromPath(
          path: image.path,
          filename: image.name,
          contentType: image.mimeType ?? 'image/jpeg',
        ),
        permissions: [
          appwrite.Permission.read(appwrite.Role.user(appwriteUser.$id)),
          appwrite.Permission.update(appwrite.Role.user(appwriteUser.$id)),
          appwrite.Permission.delete(appwrite.Role.user(appwriteUser.$id)),
        ],
      );
      uploadedFileId = uploaded.$id;

      await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
        {
          'avatarFileId': uploadedFileId,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      if (currentFileId != null &&
          currentFileId.isNotEmpty &&
          currentFileId != uploadedFileId) {
        await AppwriteService.instance.storage
            .deleteFile(
              bucketId: AppwriteService.bucketId,
              fileId: currentFileId,
            )
            .catchError((_) {});
      }
      _avatarDownloads.remove(currentFileId);
      _avatarDownloads.remove(uploadedFileId);
      if (mounted) _showMessage('Profile photo updated.');
    } catch (error, stackTrace) {
      debugPrint('[PROFILE] Avatar update failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (uploadedFileId != null) {
        await AppwriteService.instance.storage
            .deleteFile(
              bucketId: AppwriteService.bucketId,
              fileId: uploadedFileId,
            )
            .catchError((_) {});
      }
      if (mounted) _showMessage('Could not update your profile photo.');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  DateTime? _dateFromValue(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  String _dateLabel(BuildContext context, DateTime? value) {
    if (value == null) return localizeUiText('Not provided');
    return MaterialLocalizations.of(context).formatMediumDate(value);
  }

  String _roleLabel(Object? value) {
    return switch (value) {
      'student' => localizeUiText('Student'),
      'teacher' => localizeUiText('Teacher'),
      'personal' => localizeUiText('Personal'),
      _ => localizeUiText('Not provided'),
    };
  }

  String _teacherStatusLabel(Object? value) {
    return switch (value) {
      'approved' => localizeUiText('Approved'),
      'rejected' => localizeUiText('Rejected'),
      'suspended' => localizeUiText('Suspended'),
      _ => localizeUiText('Pending approval'),
    };
  }

  String _nameFromAuth(User user) => user.displayName?.trim() ?? '';

  Future<void> _editProfile({
    required User user,
    required Map<String, dynamic> profile,
  }) async {
    final authNameParts = _nameFromAuth(user)
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    final firstName = TextEditingController(
      text: (profile['firstName'] as String?) ??
          (authNameParts.isEmpty ? '' : authNameParts.first),
    );
    final lastName = TextEditingController(
      text: (profile['lastName'] as String?) ??
          (authNameParts.length < 2 ? '' : authNameParts.skip(1).join(' ')),
    );
    DateTime? birthDate = _dateFromValue(profile['dateOfBirth']);
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const AppText('Edit personal information'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: firstName,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: localizeUiText('First name'),
                    ),
                    validator: (value) => (value ?? '').trim().isEmpty
                        ? localizeUiText('Enter your first name.')
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: lastName,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: localizeUiText('Last name'),
                    ),
                    validator: (value) => (value ?? '').trim().isEmpty
                        ? localizeUiText('Enter your last name.')
                        : null,
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final now = DateTime.now();
                        final selected = await showDatePicker(
                          context: dialogContext,
                          initialDate: birthDate ?? DateTime(now.year - 18),
                          firstDate: DateTime(1900),
                          lastDate: DateTime(now.year, now.month, now.day),
                        );
                        if (selected != null) {
                          setDialogState(() {
                            birthDate = DateTime(
                              selected.year,
                              selected.month,
                              selected.day,
                            );
                          });
                        }
                      },
                      icon: const Icon(Icons.cake_outlined),
                      label: AppText(
                        birthDate == null
                            ? 'Add date of birth (optional)'
                            : MaterialLocalizations.of(context)
                                .formatMediumDate(birthDate!),
                      ),
                    ),
                  ),
                  if (birthDate != null)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: () => setDialogState(() => birthDate = null),
                        child: const AppText('Clear date'),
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
              child: const AppText('Save changes'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      final first = firstName.text.trim();
      final last = lastName.text.trim();
      final displayName = '$first $last';
      setState(() => _isSaving = true);
      try {
        await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
          {
            'firstName': first,
            'lastName': last,
            'displayName': displayName,
            'dateOfBirth':
                birthDate == null ? null : Timestamp.fromDate(birthDate!),
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
        try {
          await user.updateDisplayName(displayName);
        } catch (error) {
          debugPrint(
              '[PROFILE] Could not update Firebase display name: $error');
        }
        if (mounted) _showMessage('Profile updated.');
      } catch (error, stackTrace) {
        debugPrint('[PROFILE] Update failed: $error');
        debugPrintStack(stackTrace: stackTrace);
        if (mounted) _showMessage('Could not update your profile. Try again.');
      } finally {
        if (mounted) setState(() => _isSaving = false);
      }
    }

    firstName.dispose();
    lastName.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: AppText(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const Scaffold(
        body: Center(child: AppText('Please sign in to view your account.')),
      );
    }

    final colors = Theme.of(context).colorScheme;
    final profileStream = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .snapshots();

    return Scaffold(
      appBar: AppBar(title: const AppText('Account information')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: profileStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: AppText(
                  'Could not load your account information.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final profile = snapshot.data?.data() ?? const <String, dynamic>{};
          final authNameParts = _nameFromAuth(user)
              .split(RegExp(r'\s+'))
              .where((part) => part.isNotEmpty)
              .toList();
          final firstName = (profile['firstName'] as String?) ??
              (authNameParts.isEmpty ? '' : authNameParts.first);
          final lastName = (profile['lastName'] as String?) ??
              (authNameParts.length < 2 ? '' : authNameParts.skip(1).join(' '));
          final fullName = '$firstName $lastName'.trim();
          final birthDate = _dateFromValue(profile['dateOfBirth']);
          final createdAt = _dateFromValue(profile['createdAt']);
          final avatarFileId = profile['avatarFileId'] is String
              ? profile['avatarFileId'] as String
              : '';
          final avatarFuture = avatarFileId.isEmpty
              ? null
              : _avatarDownloads.putIfAbsent(
                  avatarFileId,
                  () => _downloadAvatar(avatarFileId),
                );

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
            children: [
              Card(
                elevation: 0,
                color: colors.primaryContainer,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          FutureBuilder<Uint8List?>(
                            future: avatarFuture,
                            builder: (context, snapshot) {
                              final bytes = snapshot.data;
                              return CircleAvatar(
                                radius: 34,
                                backgroundColor:
                                    colors.surface.withValues(alpha: .8),
                                foregroundColor: colors.primary,
                                backgroundImage:
                                    bytes == null ? null : MemoryImage(bytes),
                                child: bytes != null
                                    ? null
                                    : Text(
                                        fullName.isEmpty
                                            ? '?'
                                            : fullName.characters.first
                                                .toUpperCase(),
                                        style: const TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                              );
                            },
                          ),
                          PositionedDirectional(
                            bottom: -3,
                            end: -4,
                            child: Material(
                              color: colors.primary,
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: _isSaving
                                    ? null
                                    : () => _changeAvatar(
                                          user,
                                          avatarFileId.isEmpty
                                              ? null
                                              : avatarFileId,
                                        ),
                                child: Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: Icon(
                                    Icons.edit_rounded,
                                    size: 14,
                                    color: colors.onPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AppText(
                              fullName.isEmpty ? 'Your account' : fullName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(
                                    color: colors.onPrimaryContainer,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              user.email ??
                                  localizeUiText('Email unavailable'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: colors.onPrimaryContainer),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: AppText(
                      'Personal information',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _isSaving
                        ? null
                        : () => _editProfile(user: user, profile: profile),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const AppText('Edit'),
                  ),
                ],
              ),
              Card(
                elevation: 0,
                color: colors.surfaceContainerLow,
                child: Column(
                  children: [
                    _AccountInfoTile(
                      icon: Icons.person_outline_rounded,
                      label: 'First name',
                      value: firstName.isEmpty
                          ? localizeUiText('Not provided')
                          : firstName,
                    ),
                    _AccountInfoTile(
                      icon: Icons.person_outline_rounded,
                      label: 'Last name',
                      value: lastName.isEmpty
                          ? localizeUiText('Not provided')
                          : lastName,
                    ),
                    _AccountInfoTile(
                      icon: Icons.cake_outlined,
                      label: 'Date of birth',
                      value: _dateLabel(context, birthDate),
                    ),
                    _AccountInfoTile(
                      icon: Icons.manage_accounts_outlined,
                      label: 'Account type',
                      value: _roleLabel(profile['userType']),
                    ),
                    if (profile['userType'] == 'teacher')
                      _AccountInfoTile(
                        icon: Icons.verified_user_outlined,
                        label: 'Teacher status',
                        value: _teacherStatusLabel(profile['teacherStatus']),
                      ),
                    _AccountInfoTile(
                      icon: Icons.email_outlined,
                      label: 'Signed in with',
                      value:
                          user.email ?? localizeUiText('Email unavailable'),
                    ),
                    _AccountInfoTile(
                      icon: user.emailVerified
                          ? Icons.verified_outlined
                          : Icons.mark_email_unread_outlined,
                      label: 'Email status',
                      value: localizeUiText(
                        user.emailVerified ? 'Verified' : 'Not verified',
                      ),
                      isLast: createdAt == null,
                    ),
                    if (createdAt != null)
                      _AccountInfoTile(
                        icon: Icons.calendar_today_outlined,
                        label: 'Account created',
                        value: _dateLabel(context, createdAt),
                        isLast: true,
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AccountInfoTile extends StatelessWidget {
  const _AccountInfoTile({
    required this.icon,
    required this.label,
    required this.value,
    this.isLast = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        ListTile(
          leading: Icon(icon, color: colors.primary),
          title: AppText(label, style: Theme.of(context).textTheme.bodySmall),
          subtitle: AppText(
            value,
            style: Theme.of(context)
                .textTheme
                .bodyLarge
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        if (!isLast)
          Divider(
            height: 1,
            indent: 68,
            endIndent: 16,
            color: colors.outlineVariant.withValues(alpha: .5),
          ),
      ],
    );
  }
}
