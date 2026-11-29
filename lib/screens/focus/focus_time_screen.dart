import 'package:student_academic_planner/app/app_text.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum _FocusMode {
  focus,
  shortBreak,
  longBreak,
}

class FocusTimeScreen extends StatefulWidget {
  const FocusTimeScreen({super.key});

  @override
  State<FocusTimeScreen> createState() => _FocusTimeScreenState();
}

class _FocusTimeScreenState extends State<FocusTimeScreen> {
  static const int _defaultFocusMinutes = 25;
  static const int _defaultBreakMinutes = 5;

  static const String _focusMinutesKey = 'studyflow.focus_time.focus_minutes';

  static const String _breakMinutesKey = 'studyflow.focus_time.break_minutes';

  static const String _completedSessionsKey =
      'studyflow.focus_time.completed_sessions';

  _FocusMode _mode = _FocusMode.focus;

  int _focusMinutes = _defaultFocusMinutes;
  int _breakMinutes = _defaultBreakMinutes;

  int _remainingSeconds = _defaultFocusMinutes * 60;
  int _completedFocusSessions = 0;

  Timer? _timer;
  DateTime? _endAt;

  bool _isRunning = false;
  bool _completionDialogOpen = false;
  bool _settingsDialogOpen = false;
  bool _preferencesLoaded = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadPreferences());
  }

// Load saved durations and completed-session count.
  Future<void> _loadPreferences() async {
    try {
      final preferences = await SharedPreferences.getInstance();

      final savedFocusMinutes = preferences.getInt(_focusMinutesKey);

      final savedBreakMinutes = preferences.getInt(_breakMinutesKey);

      final savedCompletedSessions = preferences.getInt(_completedSessionsKey);

      if (!mounted) return;

      setState(() {
        if (savedFocusMinutes != null &&
            savedFocusMinutes >= 1 &&
            savedFocusMinutes <= 180) {
          _focusMinutes = savedFocusMinutes;
        }

        if (savedBreakMinutes != null &&
            savedBreakMinutes >= 1 &&
            savedBreakMinutes <= 60) {
          _breakMinutes = savedBreakMinutes;
        }

        if (savedCompletedSessions != null && savedCompletedSessions >= 0) {
          _completedFocusSessions = savedCompletedSessions;
        }

        _remainingSeconds = _durationInSeconds(_mode);
        _preferencesLoaded = true;
      });
    } catch (error, stackTrace) {
      debugPrint('Focus Time preferences could not be loaded: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      setState(() {
        _preferencesLoaded = true;
      });
    }
  }

  int _durationInSeconds(_FocusMode mode) {
    switch (mode) {
      case _FocusMode.focus:
        return _focusMinutes * 60;

      case _FocusMode.shortBreak:
        return _breakMinutes * 60;

      case _FocusMode.longBreak:
        return _breakMinutes * 3 * 60;
    }
  }

  String get _modeTitle {
    switch (_mode) {
      case _FocusMode.focus:
        return 'Focus Time';

      case _FocusMode.shortBreak:
        return 'Short Break';

      case _FocusMode.longBreak:
        return 'Long Break';
    }
  }

  String get _modeDescription {
    switch (_mode) {
      case _FocusMode.focus:
        return 'Stay focused on one task. You can do it!';

      case _FocusMode.shortBreak:
        return 'Take a short break and recharge.';

      case _FocusMode.longBreak:
        return 'Relax for a little longer before your next session.';
    }
  }

  IconData get _modeIcon {
    switch (_mode) {
      case _FocusMode.focus:
        return Icons.center_focus_strong_rounded;

      case _FocusMode.shortBreak:
        return Icons.coffee_rounded;

      case _FocusMode.longBreak:
        return Icons.self_improvement_rounded;
    }
  }

  Color _modeColor(BuildContext context) {
    switch (_mode) {
      case _FocusMode.focus:
        return Theme.of(context).colorScheme.primary;

      case _FocusMode.shortBreak:
        return Colors.teal;

      case _FocusMode.longBreak:
        return Colors.deepPurple;
    }
  }

  String get _formattedTime {
    final minutes = _remainingSeconds ~/ 60;
    final seconds = _remainingSeconds % 60;

    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  double get _progress {
    final totalSeconds = _durationInSeconds(_mode);

    if (totalSeconds <= 0) {
      return 0;
    }

    return (1 - _remainingSeconds / totalSeconds).clamp(0.0, 1.0).toDouble();
  }

  _FocusMode _getNextMode(_FocusMode finishedMode) {
    if (finishedMode != _FocusMode.focus) {
      return _FocusMode.focus;
    }

    return _completedFocusSessions > 0 && _completedFocusSessions % 4 == 0
        ? _FocusMode.longBreak
        : _FocusMode.shortBreak;
  }

  void _startTimer() {
    if (!mounted || !_preferencesLoaded || _isRunning) {
      return;
    }

    if (_remainingSeconds <= 0) {
      _remainingSeconds = _durationInSeconds(_mode);
    }

    _endAt = DateTime.now().add(
      Duration(seconds: _remainingSeconds),
    );

    _timer?.cancel();

    setState(() {
      _isRunning = true;
    });

    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _updateTimer(),
    );
  }

  void _updateTimer() {
    if (!mounted || !_isRunning || _endAt == null) {
      _timer?.cancel();
      _timer = null;
      return;
    }

    final secondsLeft = _endAt!.difference(DateTime.now()).inSeconds;

    if (secondsLeft <= 0) {
      _finishSession();
      return;
    }

    if (secondsLeft != _remainingSeconds) {
      setState(() {
        _remainingSeconds = secondsLeft;
      });
    }
  }

  void _pauseTimer() {
    if (!mounted || !_isRunning) {
      return;
    }

    if (_endAt != null) {
      final secondsLeft = _endAt!.difference(DateTime.now()).inSeconds;

      _remainingSeconds = secondsLeft > 0 ? secondsLeft : 0;
    }

    _timer?.cancel();
    _timer = null;
    _endAt = null;

    setState(() {
      _isRunning = false;
    });
  }

  void _resetTimer() {
    if (!mounted || !_preferencesLoaded) {
      return;
    }

    _timer?.cancel();
    _timer = null;
    _endAt = null;

    setState(() {
      _isRunning = false;
      _remainingSeconds = _durationInSeconds(_mode);
    });
  }

  void _changeMode(_FocusMode newMode) {
    if (!mounted || !_preferencesLoaded) {
      return;
    }

    _timer?.cancel();
    _timer = null;
    _endAt = null;

    setState(() {
      _mode = newMode;
      _isRunning = false;
      _remainingSeconds = _durationInSeconds(newMode);
    });
  }

  void _finishSession() {
    if (!mounted || !_isRunning || _completionDialogOpen) {
      return;
    }

    final finishedMode = _mode;

    _timer?.cancel();
    _timer = null;
    _endAt = null;

    setState(() {
      _isRunning = false;
      _remainingSeconds = 0;

      if (finishedMode == _FocusMode.focus) {
        _completedFocusSessions++;
      }
    });

// Save the completed count without blocking the timer UI.
    if (finishedMode == _FocusMode.focus) {
      unawaited(
        _saveCompletedSessions(_completedFocusSessions),
      );
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_completionDialogOpen) {
        _showCompletionDialog(finishedMode);
      }
    });
  }

  Future<void> _saveCompletedSessions(int count) async {
    try {
      final preferences = await SharedPreferences.getInstance();

      await preferences.setInt(_completedSessionsKey, count);
    } catch (error, stackTrace) {
      debugPrint('Focus session count could not be saved: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> _showCompletionDialog(
    _FocusMode finishedMode,
  ) async {
    if (!mounted || _completionDialogOpen) {
      return;
    }

    _completionDialogOpen = true;

    final isFocusCompleted = finishedMode == _FocusMode.focus;
    final nextMode = _getNextMode(finishedMode);

    final title =
        isFocusCompleted ? 'Focus session completed!' : 'Break completed!';

    final message = isFocusCompleted
        ? 'Great job! You completed a focus session. '
            'Take a break before your next one.'
        : 'Hope you feel refreshed. Ready to focus again?';

    final actionText = isFocusCompleted
        ? nextMode == _FocusMode.longBreak
            ? 'Start Long Break'
            : 'Start Short Break'
        : 'Start Focus Session';

    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return AlertDialog(
            icon: Icon(
              isFocusCompleted ? Icons.celebration_rounded : Icons.spa_rounded,
              size: 42,
              color: _modeColor(context),
            ),
            title: AppText(title),
            content: AppText(
              message,
              textAlign: TextAlign.center,
            ),
            actionsAlignment: MainAxisAlignment.center,
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                },
                child: const AppText('Close'),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();

                  _changeMode(nextMode);
                  _startTimer();
                },
                child: AppText(actionText),
              ),
            ],
          );
        },
      );
    } finally {
      _completionDialogOpen = false;
    }
  }

  Future<void> _showDurationSettings() async {
    if (!mounted || !_preferencesLoaded || _settingsDialogOpen) {
      return;
    }

    _settingsDialogOpen = true;

    try {
      final result = await showDialog<Map<String, int>>(
        context: context,
        useRootNavigator: true,
        barrierDismissible: false,
        builder: (_) {
          return _TimerSettingsDialog(
            initialFocusMinutes: _focusMinutes,
            initialBreakMinutes: _breakMinutes,
          );
        },
      );

      if (!mounted || result == null) {
        return;
      }

      final newFocusMinutes = result['focus'];
      final newBreakMinutes = result['break'];

      if (newFocusMinutes == null || newBreakMinutes == null) {
        return;
      }

      _timer?.cancel();
      _timer = null;
      _endAt = null;

// Update the displayed timer immediately.
      setState(() {
        _focusMinutes = newFocusMinutes;
        _breakMinutes = newBreakMinutes;
        _isRunning = false;
        _remainingSeconds = _durationInSeconds(_mode);
      });

      try {
        final preferences = await SharedPreferences.getInstance();

        final focusSaved = await preferences.setInt(
          _focusMinutesKey,
          newFocusMinutes,
        );

        final breakSaved = await preferences.setInt(
          _breakMinutesKey,
          newBreakMinutes,
        );

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: AppText(
              focusSaved && breakSaved
                  ? 'Timer settings saved successfully.'
                  : 'Timer updated, but saving preferences failed.',
            ),
          ),
        );
      } catch (error, stackTrace) {
        debugPrint('Timer settings could not be saved: $error');
        debugPrintStack(stackTrace: stackTrace);

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: AppText(
              'Timer updated, but saving preferences failed.',
            ),
          ),
        );
      }
    } finally {
      _settingsDialogOpen = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timer = null;
    _endAt = null;

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final accentColor = _modeColor(context);

    return Scaffold(
      appBar: AppBar(
        title: const AppText('Focus Time'),
        actions: [
          IconButton(
            tooltip: localizeUiText('Timer settings'),
            onPressed: _preferencesLoaded ? _showDurationSettings : null,
            icon: const Icon(Icons.settings_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: !_preferencesLoaded
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildModeSelector(),
                        const SizedBox(height: 28),
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(28),
                          ),
                          child: Column(
                            children: [
                              Container(
                                width: 64,
                                height: 64,
                                decoration: BoxDecoration(
                                  color: accentColor.withValues(alpha: 0.12),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  _modeIcon,
                                  size: 32,
                                  color: accentColor,
                                ),
                              ),
                              const SizedBox(height: 16),
                              AppText(
                                _modeTitle,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 8),
                              AppText(
                                _modeDescription,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 28),
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final ringSize = constraints.maxWidth
                                      .clamp(140.0, 240.0)
                                      .toDouble();
                                  return SizedBox.square(
                                    dimension: ringSize,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        SizedBox.expand(
                                          child: CircularProgressIndicator(
                                            value: _progress,
                                            strokeWidth: 10,
                                            strokeCap: StrokeCap.round,
                                            backgroundColor: colorScheme
                                                .surfaceContainerHighest,
                                            color: accentColor,
                                          ),
                                        ),
                                        Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: AppText(
                                                _formattedTime,
                                                style: theme
                                                    .textTheme.displayMedium
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.bold,
                                                  fontFeatures: const [
                                                    FontFeature
                                                        .tabularFigures(),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            AppText(
                                              _isRunning
                                                  ? 'Session in progress'
                                                  : _remainingSeconds == 0
                                                      ? 'Session finished'
                                                      : 'Ready when you are',
                                              textAlign: TextAlign.center,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                color: colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(height: 28),
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final textScale = MediaQuery.textScalerOf(
                                        context,
                                      ).scale(14) /
                                      14;
                                  final startButton = FilledButton.icon(
                                    onPressed:
                                        _isRunning ? _pauseTimer : _startTimer,
                                    icon: Icon(
                                      _isRunning
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                    ),
                                    label: AppText(
                                      _isRunning ? 'Pause' : 'Start',
                                    ),
                                    style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 16,
                                      ),
                                    ),
                                  );
                                  final resetButton = OutlinedButton.icon(
                                    onPressed: _resetTimer,
                                    icon: const Icon(Icons.refresh_rounded),
                                    label: const AppText('Reset'),
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 16,
                                      ),
                                    ),
                                  );

                                  if (constraints.maxWidth < 260 * textScale) {
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        startButton,
                                        const SizedBox(height: 10),
                                        resetButton,
                                      ],
                                    );
                                  }

                                  return Row(
                                    children: [
                                      Expanded(child: startButton),
                                      const SizedBox(width: 12),
                                      Expanded(child: resetButton),
                                    ],
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Row(
                              children: [
                                Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    color: colorScheme.primaryContainer,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Icon(
                                    Icons.task_alt_rounded,
                                    color: colorScheme.onPrimaryContainer,
                                    size: 28,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      AppText(
                                        'Completed focus sessions',
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      AppText(
                                        'Every completed session counts.',
                                        style:
                                            theme.textTheme.bodySmall?.copyWith(
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                AppText(
                                  '$_completedFocusSessions',
                                  style:
                                      theme.textTheme.headlineMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: colorScheme.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        AppText(
                          'Pomodoro tip: Focus on one task at a time, '
                          'then use your break to recharge.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildModeSelector() {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        ChoiceChip(
          avatar: const Icon(
            Icons.center_focus_strong_rounded,
            size: 18,
          ),
          label: const AppText('Focus'),
          selected: _mode == _FocusMode.focus,
          onSelected: (_) => _changeMode(_FocusMode.focus),
        ),
        ChoiceChip(
          avatar: const Icon(
            Icons.coffee_rounded,
            size: 18,
          ),
          label: const AppText('Short Break'),
          selected: _mode == _FocusMode.shortBreak,
          onSelected: (_) => _changeMode(_FocusMode.shortBreak),
        ),
        ChoiceChip(
          avatar: const Icon(
            Icons.self_improvement_rounded,
            size: 18,
          ),
          label: const AppText('Long Break'),
          selected: _mode == _FocusMode.longBreak,
          onSelected: (_) => _changeMode(_FocusMode.longBreak),
        ),
      ],
    );
  }
}

/// This dialog owns its own controllers and disposes them with its State.
class _TimerSettingsDialog extends StatefulWidget {
  const _TimerSettingsDialog({
    required this.initialFocusMinutes,
    required this.initialBreakMinutes,
  });

  final int initialFocusMinutes;
  final int initialBreakMinutes;

  @override
  State<_TimerSettingsDialog> createState() => _TimerSettingsDialogState();
}

class _TimerSettingsDialogState extends State<_TimerSettingsDialog> {
  late final TextEditingController _focusController;
  late final TextEditingController _breakController;

  String? _errorMessage;

  @override
  void initState() {
    super.initState();

    _focusController = TextEditingController(
      text: widget.initialFocusMinutes.toString(),
    );

    _breakController = TextEditingController(
      text: widget.initialBreakMinutes.toString(),
    );
  }

  void _save() {
    final focusValue = int.tryParse(
      _focusController.text.trim(),
    );

    final breakValue = int.tryParse(
      _breakController.text.trim(),
    );

    if (focusValue == null ||
        breakValue == null ||
        focusValue < 1 ||
        focusValue > 180 ||
        breakValue < 1 ||
        breakValue > 60) {
      setState(() {
        _errorMessage =
            'Enter a focus duration (1–180) and break duration (1–60).';
      });

      return;
    }

    Navigator.of(context).pop<Map<String, int>>({
      'focus': focusValue,
      'break': breakValue,
    });
  }

  @override
  void dispose() {
    _focusController.dispose();
    _breakController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const AppText('Timer Settings'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _focusController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: localizeUiText('Focus duration'),
              suffixText: 'minutes',
              helperText: localizeUiText('Choose between 1 and 180 minutes.'),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _breakController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: localizeUiText('Break duration'),
              suffixText: 'minutes',
              helperText: localizeUiText('Choose between 1 and 60 minutes.'),
            ),
          ),
          const SizedBox(height: 8),
          const AppText(
            'A long break lasts three times as long as a short break.',
            style: TextStyle(fontSize: 12),
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            AppText(
              _errorMessage!,
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const AppText('Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          child: const AppText('Save'),
        ),
      ],
    );
  }
}
