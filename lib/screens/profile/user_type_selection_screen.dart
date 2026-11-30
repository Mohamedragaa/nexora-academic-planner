import 'package:student_academic_planner/app/app_text.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class UserTypeSelectionScreen extends StatefulWidget {
  const UserTypeSelectionScreen({super.key});

  @override
  State<UserTypeSelectionScreen> createState() =>
      _UserTypeSelectionScreenState();
}

class _UserTypeSelectionScreenState extends State<UserTypeSelectionScreen> {
  String? _selectedUserType;
  bool _isSaving = false;
  final _applicationFormKey = GlobalKey<FormState>();
  final _institutionController = TextEditingController();
  final _facultyController = TextEditingController();
  final _departmentController = TextEditingController();
  final _titleController = TextEditingController();
  final _institutionalEmailController = TextEditingController();
  final _officialProfileController = TextEditingController();

  @override
  void dispose() {
    _institutionController.dispose();
    _facultyController.dispose();
    _departmentController.dispose();
    _titleController.dispose();
    _institutionalEmailController.dispose();
    _officialProfileController.dispose();
    super.dispose();
  }

  final List<_UserTypeOption> _options = const [
    _UserTypeOption(
      value: 'student',
      title: 'Student',
      subtitle: 'Organize your courses, assignments, and exams.',
      icon: Icons.school_rounded,
    ),
    _UserTypeOption(
      value: 'teacher',
      title: 'Teacher',
      subtitle: 'Organize your lessons, teaching tasks, and schedule.',
      icon: Icons.co_present_rounded,
    ),
    _UserTypeOption(
      value: 'personal',
      title: 'Personal',
      subtitle: 'Manage your daily tasks, goals, and personal plans.',
      icon: Icons.checklist_rounded,
    ),
  ];

  // Save the selected account type securely.
  Future<void> _continue() async {
    if (_isSaving) return;

    final selectedType = _selectedUserType;

    if (selectedType == null) {
      _showMessage('Please select an experience first.');
      return;
    }

    if (!['student', 'teacher', 'personal'].contains(selectedType)) {
      _showMessage('Invalid account type.');
      return;
    }

    if (selectedType == 'teacher' &&
        !(_applicationFormKey.currentState?.validate() ?? false)) {
      return;
    }

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      _showMessage('Please sign in before continuing.');
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final userRef =
          FirebaseFirestore.instance.collection('users').doc(user.uid);

      await FirebaseFirestore.instance.runTransaction(
        (transaction) async {
          final snapshot = await transaction.get(userRef);
          final existingData = snapshot.data() ?? const <String, dynamic>{};

          // If a profile already exists, never overwrite its role.
          if (snapshot.exists) {
            final existingType = existingData['userType'];

            if (existingType != null) {
              if (existingType == selectedType) {
                throw StateError(
                  'Your account type has already been saved.',
                );
              }

              throw StateError(
                'Your account already has a different account type. '
                'Please contact the Nexora administrator.',
              );
            }

            // Do not overwrite an existing profile containing
            // unrelated fields.
            const allowedLegacyFields = {
              'createdAt',
              'updatedAt',
              'firstName',
              'lastName',
              'displayName',
              'dateOfBirth',
            };

            if (existingData.keys.any(
              (key) => !allowedLegacyFields.contains(key),
            )) {
              throw StateError(
                'Your account profile already exists. '
                'Please contact the Nexora administrator.',
              );
            }
          }

          final authNameParts = (user.displayName ?? '')
              .trim()
              .split(RegExp(r'\s+'))
              .where((part) => part.isNotEmpty)
              .toList();
          final firstName = existingData['firstName'] is String
              ? existingData['firstName'] as String
              : (authNameParts.isEmpty ? '' : authNameParts.first);
          final lastName = existingData['lastName'] is String
              ? existingData['lastName'] as String
              : (authNameParts.length < 2
                  ? ''
                  : authNameParts.skip(1).join(' '));
          final displayName = '$firstName $lastName'.trim();

          final profileData = <String, dynamic>{
            'userType': selectedType,
            'firstName': firstName,
            'lastName': lastName,
            'displayName': displayName,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          };

          // Every new teacher account starts as pending.
          if (selectedType == 'teacher') {
            profileData['teacherStatus'] = 'pending';
            profileData.addAll({
              'teacherInstitution': _institutionController.text.trim(),
              'teacherFaculty': _facultyController.text.trim(),
              'teacherDepartment': _departmentController.text.trim(),
              'teacherTitle': _titleController.text.trim(),
              'teacherInstitutionalEmail':
                  _institutionalEmailController.text.trim(),
              'teacherOfficialProfileUrl': _officialProfileController.text.trim(),
            });
          }

          transaction.set(
            userRef,
            profileData,
            SetOptions(merge: true),
          );
        },
      );

      if (!mounted) return;

      _showMessage(
        selectedType == 'teacher'
            ? 'Your teacher account has been submitted for approval.'
            : 'Your experience has been saved successfully.',
      );
    } on StateError catch (error) {
      if (!mounted) return;

      _showMessage(error.message.toString());
    } catch (error, stackTrace) {
      debugPrint('[USER TYPE] Save failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      _showMessage(
        'Could not save your selection. Please try again.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 480,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Icon(
                      Icons.dashboard_customize_rounded,
                      size: 42,
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(height: 28),
                  AppText(
                    'Choose Your Experience',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  AppText(
                    'Tell us how you want to use your planner. '
                    'Your choice sets up your Nexora workspace.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: colors.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 32),
                  ..._options.map(
                    (option) => Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _buildOptionCard(
                        option: option,
                        colors: colors,
                        theme: theme,
                      ),
                    ),
                  ),
                  if (_selectedUserType == 'teacher') ...[
                    const SizedBox(height: 4),
                    _buildTeacherApplicationForm(theme, colors),
                    const SizedBox(height: 16),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 54,
                    child: FilledButton(
                      onPressed: _isSaving ? null : _continue,
                      child: _isSaving
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                AppText(
                                  'Continue',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                SizedBox(width: 8),
                                Icon(Icons.arrow_forward_rounded),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  AppText(
                    'Your account type is protected to keep '
                    'your permissions and academic data secure.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTeacherApplicationForm(ThemeData theme, ColorScheme colors) {
    return Form(
      key: _applicationFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppText(
            'Teacher verification details',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          AppText(
            'Provide your workplace details. An administrator will review them. Do not enter a national ID number here.',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          _applicationField(
              _institutionController, 'University or institution'),
          _applicationField(_facultyController, 'Faculty or school'),
          _applicationField(_departmentController, 'Department or subject'),
          _applicationField(
              _titleController, 'Job title (for example, lecturer)'),
          _applicationField(
              _institutionalEmailController, 'Institutional email',
              email: true),
          _applicationField(
              _officialProfileController,
              'Official staff profile URL (optional)',
              optional: true),
        ],
      ),
    );
  }

  Widget _applicationField(TextEditingController controller, String label,
      {bool email = false, bool optional = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        controller: controller,
        keyboardType: email ? TextInputType.emailAddress : TextInputType.text,
        textCapitalization:
            email ? TextCapitalization.none : TextCapitalization.words,
        maxLength: email
            ? 254
            : label.contains('URL')
                ? 500
                : label.contains('Job title')
                    ? 120
                    : 160,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        validator: (value) {
          final text = value?.trim() ?? '';
          if (optional && text.isEmpty) return null;
          if (text.isEmpty) return 'Required';
          if (email &&
              (!text.contains('@') || !text.split('@').last.contains('.'))) {
            return 'Enter a valid email address';
          }
          if (label.contains('URL')) {
            final uri = Uri.tryParse(text);
            if (uri == null ||
                !const {'http', 'https'}.contains(uri.scheme) ||
                uri.host.isEmpty) {
              return 'Enter a valid URL';
            }
          }
          return null;
        },
      ),
    );
  }

  Widget _buildOptionCard({
    required _UserTypeOption option,
    required ColorScheme colors,
    required ThemeData theme,
  }) {
    final isSelected = _selectedUserType == option.value;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: _isSaving
            ? null
            : () {
                setState(() {
                  _selectedUserType = option.value;
                });
              },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isSelected
                ? colors.primaryContainer.withValues(alpha: 0.45)
                : colors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected ? colors.primary : colors.outlineVariant,
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  option.icon,
                  size: 28,
                  color: colors.primary,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      option.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    AppText(
                      option.subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Icon(
                isSelected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: isSelected ? colors.primary : colors.onSurfaceVariant,
                size: 26,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UserTypeOption {
  const _UserTypeOption({
    required this.value,
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String value;
  final String title;
  final String subtitle;
  final IconData icon;
}
