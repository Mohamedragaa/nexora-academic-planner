import 'package:student_academic_planner/app/app_text.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/notification_service.dart';

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({
    super.key,
  });

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  bool _isLoading = true;
  bool _isBusy = false;

  bool _taskRemindersEnabled = true;
  bool _morningSummaryEnabled = true;

  TimeOfDay _morningTime = const TimeOfDay(
    hour: 8,
    minute: 0,
  );

  String? _loadError;

  NotificationService get _notificationService => NotificationService.instance;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

// Load saved notification preferences.
  Future<void> _loadSettings() async {
    try {
      await _notificationService.initialize();

      final taskRemindersEnabled =
          await _notificationService.getTaskRemindersEnabled();

      final morningSummaryEnabled =
          await _notificationService.getMorningSummaryEnabled();

      final morningTime = await _notificationService.getMorningSummaryTime();

      if (!mounted) return;

      setState(() {
        _taskRemindersEnabled = taskRemindersEnabled;
        _morningSummaryEnabled = morningSummaryEnabled;
        _morningTime = morningTime;
        _loadError = null;
        _isLoading = false;
      });
    } catch (error, stackTrace) {
      debugPrint(
        '[NOTIFICATION SETTINGS] Loading error: $error',
      );
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      setState(() {
        _loadError = 'Could not load notification settings.';
        _isLoading = false;
      });
    }
  }

// Request permission from the operating system.
  Future<bool> _requestPermission() async {
    if (_isBusy) return false;

    setState(() {
      _isBusy = true;
    });

    try {
      final granted = await _notificationService.requestPermission();

      if (!mounted) return false;

      _showMessage(
        granted
            ? 'Notification permission granted.'
            : 'Notification permission was not granted.',
      );

      return granted;
    } catch (error, stackTrace) {
      debugPrint(
        '[NOTIFICATION SETTINGS] Permission error: $error',
      );
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
        _showMessage(
          'Could not request notification permission.',
        );
      }

      return false;
    } finally {
      if (mounted) {
        setState(() {
          _isBusy = false;
        });
      }
    }
  }

// Enable or disable reminders for individual tasks.
  Future<void> _changeTaskReminders(bool enabled) async {
    if (_isBusy) return;

    setState(() {
      _isBusy = true;
    });

    try {
      if (enabled) {
        final permissionGranted =
            await _notificationService.requestPermission();

        if (!permissionGranted) {
          if (mounted) {
            _showMessage(
              'Allow notifications before enabling task reminders.',
            );
          }

          return;
        }
      }

      await _notificationService.setTaskRemindersEnabled(
        enabled,
      );

      if (enabled) {
        final scheduledCount = await _rescheduleExistingTaskReminders();

        if (!mounted) return;

        setState(() {
          _taskRemindersEnabled = true;
        });

        _showMessage(
          'Task reminders enabled. '
          '$scheduledCount existing '
          '${scheduledCount == 1 ? 'reminder was' : 'reminders were'} '
          'scheduled.',
        );
      } else {
        if (!mounted) return;

        setState(() {
          _taskRemindersEnabled = false;
        });

        _showMessage(
          'Task reminders disabled. '
          'Your saved tasks have not been deleted.',
        );
      }
    } catch (error, stackTrace) {
      debugPrint(
        '[NOTIFICATION SETTINGS] Task reminder error: $error',
      );
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
        _showMessage(
          'Could not update task reminder settings.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isBusy = false;
        });
      }
    }
  }

// Re-create future reminders using the data saved in Firestore.
  Future<int> _rescheduleExistingTaskReminders() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw StateError('No signed-in user was found.');
    }

    final snapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('tasks')
        .get();

    var scheduledCount = 0;

    for (final document in snapshot.docs) {
      final data = document.data();

      final rawReminder = data['reminderAt'];

      DateTime? reminderAt;

      if (rawReminder is Timestamp) {
        reminderAt = rawReminder.toDate();
      } else if (rawReminder is DateTime) {
        reminderAt = rawReminder;
      } else if (rawReminder is String) {
        reminderAt = DateTime.tryParse(rawReminder);
      }

      final isDone = data['isDone'] == true;

      // Remove obsolete reminders for completed tasks,
      // tasks without a reminder, or reminders in the past.
      if (isDone || reminderAt == null || !reminderAt.isAfter(DateTime.now())) {
        await _notificationService.cancelTaskReminder(
          document.id,
        );

        continue;
      }

      final rawTitle = data['title'];

      final title = rawTitle is String ? rawTitle : 'Untitled task';

      await _notificationService.scheduleTaskReminder(
        taskId: document.id,
        taskTitle: title,
        reminderAt: reminderAt,
      );

      scheduledCount++;
    }

    return scheduledCount;
  }

// Enable or disable the daily morning reminder.
  Future<void> _changeMorningSummary(bool enabled) async {
    if (_isBusy) return;

    setState(() {
      _isBusy = true;
    });

    try {
      if (enabled) {
        final permissionGranted =
            await _notificationService.requestPermission();

        if (!permissionGranted) {
          if (mounted) {
            _showMessage(
              'Allow notifications before enabling the morning reminder.',
            );
          }

          return;
        }
      }

      await _notificationService.setMorningSummaryEnabled(
        enabled,
      );

      if (!mounted) return;

      setState(() {
        _morningSummaryEnabled = enabled;
      });

      _showMessage(
        enabled ? 'Morning reminder enabled.' : 'Morning reminder disabled.',
      );
    } catch (error, stackTrace) {
      debugPrint(
        '[NOTIFICATION SETTINGS] Morning reminder error: $error',
      );
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
        _showMessage(
          'Could not update the morning reminder.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isBusy = false;
        });
      }
    }
  }

// Change the daily reminder time.
  Future<void> _changeMorningTime() async {
    if (_isBusy) return;

    final selectedTime = await showTimePicker(
      context: context,
      initialTime: _morningTime,
      helpText: 'Choose morning reminder time',
    );

    if (selectedTime == null || !mounted) return;

    setState(() {
      _isBusy = true;
    });

    try {
      await _notificationService.setMorningSummaryTime(
        selectedTime,
      );

      if (!mounted) return;

      setState(() {
        _morningTime = selectedTime;
      });

      _showMessage(
        'Morning reminder time updated.',
      );
    } catch (error, stackTrace) {
      debugPrint(
        '[NOTIFICATION SETTINGS] Time update error: $error',
      );
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
        _showMessage(
          'Could not update the reminder time.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isBusy = false;
        });
      }
    }
  }

// Display a test notification.
  Future<void> _sendTestNotification() async {
    if (_isBusy) return;

    setState(() {
      _isBusy = true;
    });

    try {
      final permissionGranted = await _notificationService.requestPermission();

      if (!permissionGranted) {
        if (mounted) {
          _showMessage(
            'Allow notification permission before sending a test.',
          );
        }

        return;
      }

      await _notificationService.showTestNotification();

      if (mounted) {
        _showMessage(
          'Test notification requested. Check your notification panel.',
        );
      }
    } catch (error, stackTrace) {
      debugPrint(
        '[NOTIFICATION SETTINGS] Test error: $error',
      );
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
        _showMessage(
          'Could not send the test notification.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isBusy = false;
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
      appBar: AppBar(
        title: const AppText(
          'Notification settings',
          style: TextStyle(
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(),
              )
            : _loadError != null
                ? _buildErrorView()
                : ListView(
                    padding: const EdgeInsets.fromLTRB(
                      18,
                      18,
                      18,
                      32,
                    ),
                    children: [
                      // Introduction.
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 54,
                              height: 54,
                              decoration: BoxDecoration(
                                color: colors.surface,
                                borderRadius: BorderRadius.circular(17),
                              ),
                              child: Icon(
                                Icons.notifications_active_rounded,
                                size: 29,
                                color: colors.primary,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  AppText(
                                    'Stay on track',
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      color: colors.onPrimaryContainer,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  AppText(
                                    'Choose when Nexora should '
                                    'remind you about your plans.',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: colors.onPrimaryContainer,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Task reminders.
                      AppText(
                        'TASK REMINDERS',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                        ),
                      ),

                      const SizedBox(height: 10),

                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: SwitchListTile(
                          secondary: const Icon(
                            Icons.task_alt_rounded,
                          ),
                          title: const AppText(
                            'Task reminders',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: const AppText(
                            'Receive notifications at the reminder '
                            'time configured for each task.',
                          ),
                          value: _taskRemindersEnabled,
                          onChanged: _isBusy ? null : _changeTaskReminders,
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Morning reminder.
                      AppText(
                        'DAILY PLANNING',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                        ),
                      ),

                      const SizedBox(height: 10),

                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            SwitchListTile(
                              secondary: const Icon(
                                Icons.wb_sunny_outlined,
                              ),
                              title: const AppText(
                                'Morning reminder',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: const AppText(
                                'A daily reminder to open Nexora '
                                'and review today’s tasks.',
                              ),
                              value: _morningSummaryEnabled,
                              onChanged: _isBusy ? null : _changeMorningSummary,
                            ),
                            const Divider(height: 1),
                            ListTile(
                              leading: const Icon(
                                Icons.schedule_rounded,
                              ),
                              title: const AppText(
                                'Reminder time',
                              ),
                              subtitle: AppText(
                                _morningTime.format(context),
                              ),
                              trailing: const Icon(
                                Icons.chevron_right_rounded,
                              ),
                              enabled: !_isBusy,
                              onTap: _isBusy ? null : _changeMorningTime,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 10),

                      AppText(
                        'The morning reminder is scheduled daily. '
                        'It asks you to review your tasks; it does not '
                        'yet contain a live list of task titles.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          height: 1.5,
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Permissions and diagnostics.
                      AppText(
                        'PERMISSIONS & TESTING',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                        ),
                      ),

                      const SizedBox(height: 10),

                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const AppText(
                                'Notification permission',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              AppText(
                                'Allow Nexora to show notifications '
                                'on this device.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 14),
                              OutlinedButton.icon(
                                onPressed: _isBusy ? null : _requestPermission,
                                icon: const Icon(
                                  Icons.notifications_outlined,
                                ),
                                label: const AppText(
                                  'Allow notifications',
                                ),
                              ),
                              const SizedBox(height: 8),
                              FilledButton.icon(
                                onPressed:
                                    _isBusy ? null : _sendTestNotification,
                                icon: const Icon(
                                  Icons.notifications_active_outlined,
                                ),
                                label: const AppText(
                                  'Send test notification',
                                ),
                              ),
                              if (_isBusy) ...[
                                const SizedBox(height: 16),
                                const Center(
                                  child: SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.notifications_off_outlined,
              size: 52,
            ),
            const SizedBox(height: 16),
            AppText(
              _loadError ?? 'Could not load notification settings.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _loadSettings,
              icon: const Icon(Icons.refresh_rounded),
              label: const AppText('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
