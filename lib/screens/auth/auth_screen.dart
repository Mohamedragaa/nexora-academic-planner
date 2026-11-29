import 'package:student_academic_planner/app/app_text.dart';
import 'package:student_academic_planner/widgets/common/nexora_brand_mark.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../services/firebase_runtime_config.dart';
import '../../services/appwrite_service.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen(
      {super.key, required this.locale, required this.onLocaleChanged});

  final Locale locale;
  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();

  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLogin = true;
  bool _isLoading = false;
  bool _obscurePassword = true;

  // Sign in or create an account.
  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
    });

    try {
      final auth = FirebaseAuth.instance;
      final email = _emailController.text.trim();
      final password = _passwordController.text;

      if (_isLogin) {
        // Step 1: Sign in using Firebase.
        final credential = await auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );

        debugPrint('[AUTH] Sign-in request completed.');

        final user = credential.user;

        if (user == null) {
          throw Exception('Firebase did not return a user.');
        }

        // Refresh the user's verification status.
        await user.reload();

        final currentUser = auth.currentUser;

        // Step 2: Connect verified users to Appwrite.
        if (useFirebaseEmulators) {
          if (mounted)
            _showMessage('تم تسجيل الدخول في بيئة الاختبار المحلية.');
        } else if (currentUser != null && currentUser.emailVerified) {
          debugPrint(
            '[APPWRITE] Starting Firebase token verification...',
          );

          try {
            await AppwriteService.instance.connectFirebaseUser();

            debugPrint(
              '[APPWRITE] Firebase user connected successfully.',
            );

            if (mounted) {
              _showMessage(
                'تم تسجيل الدخول بنجاح.',
              );
            }
          } catch (e, stackTrace) {
            debugPrint('[APPWRITE] Connection failed: $e');
            debugPrintStack(stackTrace: stackTrace);

            if (mounted) {
              _showMessage(
                'تم تسجيل الدخول، لكن خدمة تخزين الملفات لم تتصل بعد.',
              );
            }
          }
        } else {
          debugPrint(
            '[APPWRITE] Connection skipped: email is not verified.',
          );

          if (mounted) {
            _showMessage(
              'سجّل دخولك بنجاح. أكّد بريدك الإلكتروني لتفعيل تخزين الملفات.',
            );
          }
        }
      } else {
        // Register a new Firebase account.
        final credential = await auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );

        final user = credential.user;

        if (user == null) {
          throw FirebaseAuthException(
            code: 'account-creation-failed',
            message: 'Could not create your account.',
          );
        }

        await user.updateDisplayName(
          '${_firstNameController.text.trim()} ${_lastNameController.text.trim()}',
        );

        // Send the verification email.
        if (!useFirebaseEmulators) {
          await user.sendEmailVerification();
        }

        debugPrint(
          useFirebaseEmulators
              ? '[AUTH] Local test account created.'
              : '[AUTH] Verification email requested.',
        );

        if (mounted) {
          _showMessage(
            useFirebaseEmulators
                ? 'تم إنشاء حساب الاختبار المحلي.'
                : 'تم إنشاء الحساب. افتح بريدك الإلكتروني وأكّد الحساب.',
          );
        }
      }
    } on FirebaseAuthException catch (e) {
      debugPrint('[AUTH] Error code: ${e.code}');
      debugPrint('[AUTH] Error message: ${e.message}');

      if (!mounted) {
        return;
      }

      String message;

      switch (e.code) {
        case 'invalid-email':
          message = 'Please enter a valid email address.';
          break;

        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          message = 'Incorrect email or password.';
          break;

        case 'email-already-in-use':
          message = 'This email is already registered.';
          break;

        case 'weak-password':
          message = 'Password must be at least 6 characters.';
          break;

        case 'network-request-failed':
          message = 'Check your internet connection.';
          break;

        case 'too-many-requests':
          message = 'Too many attempts. Please try again later.';
          break;

        case 'account-creation-failed':
          message = 'Could not create your account.';
          break;

        default:
          message = e.message ?? 'Authentication failed.';
      }

      _showMessage(message);
    } catch (e, stackTrace) {
      debugPrint('[AUTH] Unexpected error: $e');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) {
        return;
      }

      _showMessage(
        'Something went wrong. Check the Android Studio output.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // Request a password-reset email from Firebase.
  Future<void> _resetPassword() async {
    final email = _emailController.text.trim();

    if (email.isEmpty) {
      _showMessage(
        'Enter your email in the Email field first.',
      );
      return;
    }

    if (!_isValidEmail(email)) {
      _showMessage(
        'Please enter a valid email address.',
      );
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
    });

    debugPrint('[PASSWORD RESET] Sending request to Firebase.');

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(
        email: email,
      );

      debugPrint(
        '[PASSWORD RESET] Firebase completed the request. '
        'Email delivery is not guaranteed by this result alone.',
      );

      if (!mounted) {
        return;
      }

      _showMessage(
        'Request processed. Check Inbox, Spam, Junk and All Mail.',
      );
    } on FirebaseAuthException catch (e, stackTrace) {
      debugPrint('[PASSWORD RESET] Error code: ${e.code}');
      debugPrint('[PASSWORD RESET] Error message: ${e.message}');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) {
        return;
      }

      switch (e.code) {
        case 'invalid-email':
          _showMessage('Please enter a valid email address.');
          break;

        case 'too-many-requests':
          _showMessage(
            'Too many reset attempts. Please wait before trying again.',
          );
          break;

        case 'network-request-failed':
          _showMessage(
            'Network error. Check your internet connection.',
          );
          break;

        case 'operation-not-allowed':
          _showMessage(
            'Email/Password authentication is disabled in Firebase.',
          );
          break;

        case 'invalid-continue-uri':
        case 'unauthorized-continue-uri':
        case 'missing-continue-uri':
          _showMessage(
            'Firebase rejected the reset link settings. '
            'Check Firebase Authentication settings.',
          );
          break;

        case 'user-not-found':
          _showMessage(
            'No matching account was found. Double-check the email.',
          );
          break;

        default:
          _showMessage(
            'Firebase error: ${e.code}. Check the Android Studio output.',
          );
      }
    } catch (e, stackTrace) {
      debugPrint('[PASSWORD RESET] Unexpected error: $e');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) {
        return;
      }

      _showMessage(
        'Unexpected error while requesting a reset. '
        'Check Android Studio output.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  bool _isValidEmail(String email) {
    return RegExp(
      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
    ).hasMatch(email);
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }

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
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton.icon(
            onPressed: () => widget.onLocaleChanged(
              Locale(widget.locale.languageCode == 'ar' ? 'en' : 'ar'),
            ),
            icon: const Icon(Icons.language_rounded),
            label: AppText(
                widget.locale.languageCode == 'ar' ? 'English' : 'العربية'),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 420,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: NexoraBrandMark(size: 76)),

                    const SizedBox(height: 20),

                    AppText(
                      'Nexora',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 8),

                    AppText(
                      _isLogin
                          ? (widget.locale.languageCode == 'ar'
                              ? 'مرحبًا بعودتك! سجّل الدخول للمتابعة.'
                              : 'Welcome back! Sign in to continue.')
                          : (widget.locale.languageCode == 'ar'
                              ? 'أنشئ حسابًا لتنظيم دراستك.'
                              : 'Create an account to organize your studies.'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),

                    const SizedBox(height: 32),

                    if (!_isLogin) ...[
                      TextFormField(
                        controller: _firstNameController,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.givenName],
                        decoration: InputDecoration(
                          labelText: widget.locale.languageCode == 'ar'
                              ? 'الاسم الأول'
                              : 'First name',
                          prefixIcon: const Icon(Icons.person_outline_rounded),
                        ),
                        validator: (value) => (value ?? '').trim().isEmpty
                            ? localizeUiText('Enter your first name.')
                            : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _lastNameController,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.familyName],
                        decoration: InputDecoration(
                          labelText: widget.locale.languageCode == 'ar'
                              ? 'الاسم الثاني'
                              : 'Last name',
                          prefixIcon: const Icon(Icons.person_outline_rounded),
                        ),
                        validator: (value) => (value ?? '').trim().isEmpty
                            ? localizeUiText('Enter your last name.')
                            : null,
                      ),
                      const SizedBox(height: 18),
                    ],

                    // Email field.
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [
                        AutofillHints.email,
                      ],
                      decoration: InputDecoration(
                        labelText: widget.locale.languageCode == 'ar'
                            ? 'البريد الإلكتروني'
                            : 'Email',
                        hintText: localizeUiText('you@example.com'),
                        prefixIcon: Icon(
                          Icons.email_outlined,
                        ),
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        final email = value?.trim() ?? '';

                        if (email.isEmpty) {
                          return widget.locale.languageCode == 'ar'
                              ? 'أدخل بريدك الإلكتروني.'
                              : 'Please enter your email.';
                        }

                        if (!_isValidEmail(email)) {
                          return widget.locale.languageCode == 'ar'
                              ? 'أدخل بريدًا إلكترونيًا صحيحًا.'
                              : 'Please enter a valid email.';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 18),

                    // Password field.
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.done,
                      autofillHints: [
                        _isLogin
                            ? AutofillHints.password
                            : AutofillHints.newPassword,
                      ],
                      onFieldSubmitted: (_) {
                        if (!_isLoading) {
                          _submit();
                        }
                      },
                      decoration: InputDecoration(
                        labelText: widget.locale.languageCode == 'ar'
                            ? 'كلمة المرور'
                            : 'Password',
                        prefixIcon: const Icon(
                          Icons.lock_outline,
                        ),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          tooltip: localizeUiText(
                            _obscurePassword
                                ? 'Show password'
                                : 'Hide password',
                          ),
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                      validator: (value) {
                        final password = value ?? '';

                        if (password.isEmpty) {
                          return widget.locale.languageCode == 'ar'
                              ? 'أدخل كلمة المرور.'
                              : 'Please enter your password.';
                        }

                        if (!_isLogin && password.length < 6) {
                          return widget.locale.languageCode == 'ar'
                              ? 'يجب ألا تقل كلمة المرور عن 6 أحرف.'
                              : 'Password must be at least 6 characters.';
                        }

                        return null;
                      },
                    ),

                    // Password reset.
                    if (_isLogin) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: TextButton(
                          onPressed: _isLoading ? null : _resetPassword,
                          child: AppText(
                            widget.locale.languageCode == 'ar'
                                ? 'نسيت كلمة المرور؟'
                                : 'Forgot Password?',
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 16),

                    // Sign in or create account.
                    SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed: _isLoading ? null : _submit,
                        child: _isLoading
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : AppText(
                                _isLogin
                                    ? (widget.locale.languageCode == 'ar'
                                        ? 'تسجيل الدخول'
                                        : 'Sign In')
                                    : (widget.locale.languageCode == 'ar'
                                        ? 'إنشاء حساب'
                                        : 'Create Account'),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Switch between login and registration.
                    TextButton(
                      onPressed: _isLoading
                          ? null
                          : () {
                              setState(() {
                                _isLogin = !_isLogin;
                              });

                              _formKey.currentState?.reset();
                              _firstNameController.clear();
                              _lastNameController.clear();
                              _emailController.clear();
                              _passwordController.clear();
                            },
                      child: AppText(
                        _isLogin
                            ? (widget.locale.languageCode == 'ar'
                                ? 'ليس لديك حساب؟ أنشئ حسابًا'
                                : "Don't have an account? Create one")
                            : (widget.locale.languageCode == 'ar'
                                ? 'لديك حساب بالفعل؟ سجّل الدخول'
                                : 'Already have an account? Sign in'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
