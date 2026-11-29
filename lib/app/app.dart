import 'package:student_academic_planner/app/app_text.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/admin/admin_teacher_approval_screen.dart';
import '../screens/auth/auth_screen.dart';
import '../screens/auth/email_verification_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/profile/user_type_selection_screen.dart';
import '../screens/profile/teacher_approval_status_screen.dart';
import '../services/appwrite_service.dart';
import '../services/firebase_runtime_config.dart';
import 'theme/app_theme.dart';

class StudentAcademicPlannerApp extends StatefulWidget {
  const StudentAcademicPlannerApp({super.key});

  @override
  State<StudentAcademicPlannerApp> createState() =>
      _StudentAcademicPlannerAppState();
}

class _StudentAcademicPlannerAppState extends State<StudentAcademicPlannerApp> {
  static const _darkModePreferenceKey = 'app_dark_mode';

  ThemeMode _themeMode = ThemeMode.light;
  Locale _locale = const Locale('en');
  bool _preferencesLoaded = false;
  bool _isSavingThemePreference = false;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final languageCode = preferences.getString('app_language');
      final locale = languageCode == 'ar' || languageCode == 'en'
          ? Locale(languageCode!)
          : _locale;
      final isDark = preferences.getBool(_darkModePreferenceKey) ?? false;
      if (!mounted) return;
      currentAppLocale = locale;
      setState(() {
        _locale = locale;
        _themeMode = isDark ? ThemeMode.dark : ThemeMode.light;
        _preferencesLoaded = true;
      });
    } catch (error, stackTrace) {
      debugPrint('[APP PREFERENCES] Could not load preferences: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) setState(() => _preferencesLoaded = true);
    }
  }

  Future<void> _setLocale(Locale locale) async {
    if (locale.languageCode != 'ar' && locale.languageCode != 'en') return;
    currentAppLocale = locale;
    setState(() => _locale = locale);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('app_language', locale.languageCode);
  }

  Future<void> _toggleTheme() async {
    if (_isSavingThemePreference) return;

    final enableDarkMode = _themeMode != ThemeMode.dark;
    setState(() => _isSavingThemePreference = true);

    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(_darkModePreferenceKey, enableDarkMode);
    } catch (error, stackTrace) {
      debugPrint('[APP PREFERENCES] Could not save theme: $error');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      if (mounted) {
        setState(() {
          _themeMode = enableDarkMode ? ThemeMode.dark : ThemeMode.light;
          _isSavingThemePreference = false;
        });
      }
    }
  }

  Widget _loadingScreen() {
    return const Scaffold(
      body: Center(
        child: CircularProgressIndicator(),
      ),
    );
  }

  Widget _errorScreen() {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  size: 56,
                ),
                const SizedBox(height: 16),
                const AppText(
                  'Unable to load your profile.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const AppText(
                  'Check your internet connection and try again.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: () {
                    setState(() {});
                  },
                  icon: const Icon(Icons.refresh_rounded),
                  label: const AppText('Try again'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Nexora',
      locale: _locale,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => Directionality(
        textDirection: _locale.languageCode == 'ar'
            ? TextDirection.rtl
            : TextDirection.ltr,
        child: child ?? const SizedBox.shrink(),
      ),
      debugShowCheckedModeBanner: false,
      scrollBehavior: const AppScrollBehavior(),
      themeMode: _themeMode,
      theme: AppTheme.build(Brightness.light),
      darkTheme: AppTheme.build(Brightness.dark),
      home: _preferencesLoaded
          ? StreamBuilder<User?>(
              stream: FirebaseAuth.instance.userChanges(),
              builder: (context, authSnapshot) {
                if (authSnapshot.connectionState == ConnectionState.waiting) {
                  return _loadingScreen();
                }

                if (authSnapshot.hasError) {
                  return const Scaffold(
                    body: Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: AppText(
                          'Unable to check your account. '
                          'Please restart the app.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  );
                }

                final user = authSnapshot.data;

                // No authenticated user.
                if (user == null) {
                  return AuthScreen(
                      locale: _locale, onLocaleChanged: _setLocale);
                }

                // Require email verification before accessing the planner.
                if (!user.emailVerified && !useFirebaseEmulators) {
                  return const EmailVerificationScreen();
                }

                final Widget workspace = _AdminClaimGate(
                  key: ValueKey(user.uid),
                  user: user,
                  adminBuilder: (_) => const AdminTeacherApprovalScreen(),
                  userBuilder: (context) =>
                      StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                    stream: FirebaseFirestore.instance
                        .collection('users')
                        .doc(user.uid)
                        .snapshots(),
                    builder: (context, profileSnapshot) {
                      if (profileSnapshot.connectionState ==
                          ConnectionState.waiting) {
                        return _loadingScreen();
                      }
                      if (profileSnapshot.hasError) {
                        debugPrint(
                          '[USER PROFILE] Load error: ${profileSnapshot.error}',
                        );
                        return _errorScreen();
                      }

                      final profile = profileSnapshot.data?.data();
                      final Object? userType = profile?['userType'];
                      const validUserTypes = {'student', 'teacher', 'personal'};

                      if (userType is! String ||
                          !validUserTypes.contains(userType)) {
                        return const UserTypeSelectionScreen();
                      }

                      if (userType == 'teacher' &&
                          profile?['teacherStatus'] != 'approved') {
                        return TeacherApprovalStatusScreen(
                          status:
                              profile?['teacherStatus'] as String? ?? 'pending',
                        );
                      }

                      return HomeScreen(
                        userType: userType,
                        isDark: _themeMode == ThemeMode.dark,
                        isThemeSaving: _isSavingThemePreference,
                        onToggleTheme: _toggleTheme,
                        locale: _locale,
                        onLocaleChanged: _setLocale,
                      );
                    },
                  ),
                );

                return useFirebaseEmulators
                    ? workspace
                    : _AppwriteSessionGate(
                        key: ValueKey('storage-${user.uid}'),
                        builder: (_) => workspace,
                      );
              },
            )
          : _loadingScreen(),
    );
  }
}

class _AdminClaimGate extends StatefulWidget {
  const _AdminClaimGate({
    super.key,
    required this.user,
    required this.adminBuilder,
    required this.userBuilder,
  });

  final User user;
  final WidgetBuilder adminBuilder;
  final WidgetBuilder userBuilder;

  @override
  State<_AdminClaimGate> createState() => _AdminClaimGateState();
}

class _AdminClaimGateState extends State<_AdminClaimGate> {
  late Future<bool> _adminFuture;

  @override
  void initState() {
    super.initState();
    _adminFuture = _checkAdminClaim();
  }

  Future<bool> _checkAdminClaim() async {
    try {
      final token = await widget.user.getIdTokenResult();
      return token.claims?['admin'] == true;
    } catch (error) {
      // A temporary claim-check failure must not block the normal workspace.
      debugPrint('[ADMIN CLAIM] Could not read token claims: $error');
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _adminFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return snapshot.data == true
            ? widget.adminBuilder(context)
            : widget.userBuilder(context);
      },
    );
  }
}

/// Ensures the verified Firebase user has a matching Appwrite session
/// before allowing access to the main application.
///
/// A failed connection can be retried. Continuing without file storage
/// is allowed only after the current Appwrite session was successfully
/// checked or cleared, so a stale session is not knowingly reused.
class _AppwriteSessionGate extends StatefulWidget {
  const _AppwriteSessionGate({
    super.key,
    required this.builder,
  });

  final WidgetBuilder builder;

  @override
  State<_AppwriteSessionGate> createState() => _AppwriteSessionGateState();
}

class _AppwriteSessionGateState extends State<_AppwriteSessionGate> {
  bool _isConnecting = true;
  bool _continuedWithoutStorage = false;
  bool _canContinueWithoutStorage = false;

  Object? _connectionError;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  Future<void> _connect() async {
    try {
      await AppwriteService.instance.connectFirebaseUser();

      if (!mounted) return;

      setState(() {
        _isConnecting = false;
        _connectionError = null;
        _canContinueWithoutStorage = false;
      });

      debugPrint('[APPWRITE GATE] Session is ready.');
    } catch (error, stackTrace) {
      debugPrint(
        '[APPWRITE GATE] Could not connect file storage: $error',
      );
      debugPrintStack(stackTrace: stackTrace);

      // If authentication failed, attempt to remove any existing
      // Appwrite session before offering access without file storage.
      bool sessionCleanupSucceeded = false;

      try {
        await AppwriteService.instance.disconnectCurrentUser();
        sessionCleanupSucceeded = true;
      } catch (cleanupError, cleanupStackTrace) {
        debugPrint(
          '[APPWRITE GATE] Could not clear the Appwrite session: '
          '$cleanupError',
        );
        debugPrintStack(stackTrace: cleanupStackTrace);
      }

      if (!mounted) return;

      setState(() {
        _isConnecting = false;
        _connectionError = error;
        _canContinueWithoutStorage = sessionCleanupSucceeded;
      });
    }
  }

  void _retryConnection() {
    setState(() {
      _isConnecting = true;
      _connectionError = null;
      _continuedWithoutStorage = false;
      _canContinueWithoutStorage = false;
    });

    _connect();
  }

  void _continueWithoutStorage() {
    if (!_canContinueWithoutStorage) return;

    setState(() {
      _continuedWithoutStorage = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isConnecting) {
      return const Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 20),
                  AppText(
                    'Preparing your secure file storage session...',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (_connectionError != null && !_continuedWithoutStorage) {
      final colors = Theme.of(context).colorScheme;

      return Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 420,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      Icons.cloud_off_rounded,
                      size: 64,
                      color: colors.error,
                    ),
                    const SizedBox(height: 20),
                    AppText(
                      'File storage is unavailable',
                      textAlign: TextAlign.center,
                      style:
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                    ),
                    const SizedBox(height: 12),
                    const AppText(
                      'Nexora could not prepare your secure '
                      'Appwrite session. Check your connection '
                      'and try again.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: _retryConnection,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const AppText('Try again'),
                    ),
                    if (_canContinueWithoutStorage) ...[
                      const SizedBox(height: 10),
                      OutlinedButton(
                        onPressed: _continueWithoutStorage,
                        child: const AppText(
                          'Continue without file storage',
                        ),
                      ),
                      const SizedBox(height: 8),
                      AppText(
                        'Your planning features remain available, '
                        'but course PDF operations may not work '
                        'until file storage reconnects.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return widget.builder(context);
  }
}

class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
        PointerDeviceKind.trackpad,
      };

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return AlwaysScrollableScrollPhysics(
      parent: super.getScrollPhysics(context),
    );
  }
}
