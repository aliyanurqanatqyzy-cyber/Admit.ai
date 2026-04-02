import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app_logo.dart';
import 'app_state.dart';
import 'design_system.dart';
import 'firebase_bootstrap.dart';
import 'models.dart';
import 'profile_access_policy.dart';
import 'profile_repository.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  static const _redirectService = _AuthRedirectService();

  Stream<_AuthRouteDecision>? _decisionStream;
  String _streamKey = '';
  String? _scheduledRouteName;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = AppStateProvider.of(context);
    final nextKey = [
      appState.profile.remoteDocumentId,
      appState.profile.accountEmail,
      appState.profile.hasCompletedRegistration.toString(),
      appState.profile.onboardingCompleted.toString(),
    ].join('|');
    if (_decisionStream == null || _streamKey != nextKey) {
      _streamKey = nextKey;
      _decisionStream = _redirectService.watch(appState);
    }
  }

  void _scheduleRedirect(String routeName) {
    if (_scheduledRouteName == routeName) {
      return;
    }
    _scheduledRouteName = routeName;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      Navigator.of(context).pushReplacementNamed(routeName);
    });
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateProvider.of(context);

    return StreamBuilder<_AuthRouteDecision>(
      stream: _decisionStream,
      initialData: const _AuthRouteDecision.loading(
        title: 'Checking your secure session',
        subtitle:
            'Verifying Firebase Authentication and preparing your dashboard...',
      ),
      builder: (context, snapshot) {
        final decision = snapshot.hasError
            ? _redirectService.localDecision(appState)
            : (snapshot.data ??
                  const _AuthRouteDecision.loading(
                    title: 'Checking your secure session',
                    subtitle:
                        'Verifying Firebase Authentication and preparing your dashboard...',
                  ));

        if (decision.routeName != null) {
          _scheduleRedirect(decision.routeName!);
        }

        return Scaffold(
          backgroundColor: AppColors.bg,
          body: Stack(
            fit: StackFit.expand,
            children: [
              const _SplashBackdrop(),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
                  child: Column(
                    children: [
                      const Spacer(),
                      const _BrandLockup(),
                      const SizedBox(height: 18),
                      Text(
                        'Your AI study abroad assistant',
                        textAlign: TextAlign.center,
                        style: AppText.body.copyWith(fontSize: 16),
                      ),
                      const SizedBox(height: 28),
                      GlassCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 16,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 2),
                              child: SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.4,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    AppColors.primary,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    decision.title,
                                    style: AppText.title.copyWith(fontSize: 17),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    decision.subtitle,
                                    style: AppText.body.copyWith(
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 10,
                        runSpacing: 10,
                        children: const [
                          _SplashTag(label: 'University Search'),
                          _SplashTag(label: 'Deadline Tracking'),
                          _SplashTag(label: 'AI Guidance'),
                        ],
                      ),
                      const Spacer(),
                      Text(
                        'Built for students from Kazakhstan applying abroad.',
                        textAlign: TextAlign.center,
                        style: AppText.label.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

enum _AuthFormMode { signIn, signUp }

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  _AuthFormMode _mode = _AuthFormMode.signUp;
  bool _isSubmitting = false;
  bool _hidePassword = true;
  bool _hideConfirmPassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<FirebaseAuth?> _authClient() async {
    final app = await ensureFirebaseApp();
    if (app == null) {
      return null;
    }

    final auth = FirebaseAuth.instanceFor(app: app);
    if (kIsWeb) {
      try {
        await auth.setPersistence(Persistence.LOCAL);
      } catch (_) {}
    }
    return auth;
  }

  void _showMessage(String message, {bool error = false}) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? AppColors.error : const Color(0xFF202845),
      ),
    );
  }

  String? _validate() {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;

    if (email.isEmpty || !email.contains('@')) {
      return 'Enter a valid email address.';
    }
    if (password.length < 6) {
      return 'Password must be at least 6 characters.';
    }
    if (_mode == _AuthFormMode.signUp && password != confirmPassword) {
      return 'Passwords do not match.';
    }
    return null;
  }

  Future<void> _submitAuth() async {
    if (_isSubmitting) {
      return;
    }

    final validationError = _validate();
    if (validationError != null) {
      _showMessage(validationError, error: true);
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final auth = await _authClient();
      if (auth == null) {
        _showMessage(
          'Firebase Auth is not configured yet. Run flutterfire configure to enable real sign in and sign up.',
          error: true,
        );
        return;
      }

      final email = _emailController.text.trim();
      final password = _passwordController.text;
      UserCredential credential;

      if (_mode == _AuthFormMode.signUp) {
        credential = await auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        credential = await auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      }

      if (!mounted) {
        return;
      }

      final state = AppStateProvider.of(context);
      state.completeRegistration(
        authProvider: AuthProviderType.none,
        accountEmail: credential.user?.email ?? email,
      );
      Navigator.pushReplacementNamed(context, '/');
    } on FirebaseAuthException catch (error) {
      final message = switch (error.code) {
        'email-already-in-use' =>
          'This email is already registered. Try logging in instead.',
        'invalid-email' => 'That email address is not valid.',
        'weak-password' =>
          'Choose a stronger password with at least 6 characters.',
        'user-not-found' => 'No account was found for that email.',
        'wrong-password' => 'The password is incorrect.',
        'invalid-credential' =>
          'These credentials are not valid. Please try again.',
        _ => error.message ?? 'Authentication failed. Please try again.',
      };
      _showMessage(message, error: true);
    } catch (_) {
      _showMessage(
        'Something went wrong while contacting Firebase Auth.',
        error: true,
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _continueWithGoogle() async {
    if (_isSubmitting) {
      return;
    }

    final state = AppStateProvider.of(context);
    final auth = await _authClient();
    if (auth == null) {
      state.completeRegistration(
        authProvider: AuthProviderType.google,
        accountEmail: _emailController.text.trim(),
      );
      if (!mounted) {
        return;
      }
      _showMessage(
        'Google sign-in is prepared locally. Add the provider setup to make it live.',
      );
      Navigator.pushReplacementNamed(context, '/');
      return;
    }

    _showMessage(
      'Google sign-in UI is ready, but the Google provider still needs to be connected in Firebase.',
      error: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFB6E7FF),
      body: Stack(
        children: [
          const _PastelAuthBackdrop(),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: _AuthFormCard(
                    mode: _mode,
                    emailController: _emailController,
                    passwordController: _passwordController,
                    confirmPasswordController: _confirmPasswordController,
                    isSubmitting: _isSubmitting,
                    hidePassword: _hidePassword,
                    hideConfirmPassword: _hideConfirmPassword,
                    onTogglePassword: () =>
                        setState(() => _hidePassword = !_hidePassword),
                    onToggleConfirmPassword: () => setState(
                      () => _hideConfirmPassword = !_hideConfirmPassword,
                    ),
                    onSubmit: _submitAuth,
                    onToggleMode: () => setState(() {
                      _mode = _mode == _AuthFormMode.signUp
                          ? _AuthFormMode.signIn
                          : _AuthFormMode.signUp;
                    }),
                    onContinueWithGoogle: _continueWithGoogle,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PastelAuthBackdrop extends StatelessWidget {
  const _PastelAuthBackdrop();

  @override
  Widget build(BuildContext context) {
    return Container(color: const Color(0xFFB6E7FF));
  }
}

class _AuthFormCard extends StatelessWidget {
  const _AuthFormCard({
    required this.mode,
    required this.emailController,
    required this.passwordController,
    required this.confirmPasswordController,
    required this.isSubmitting,
    required this.hidePassword,
    required this.hideConfirmPassword,
    required this.onTogglePassword,
    required this.onToggleConfirmPassword,
    required this.onSubmit,
    required this.onToggleMode,
    required this.onContinueWithGoogle,
  });

  final _AuthFormMode mode;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final TextEditingController confirmPasswordController;
  final bool isSubmitting;
  final bool hidePassword;
  final bool hideConfirmPassword;
  final VoidCallback onTogglePassword;
  final VoidCallback onToggleConfirmPassword;
  final VoidCallback onSubmit;
  final VoidCallback onToggleMode;
  final VoidCallback onContinueWithGoogle;

  @override
  Widget build(BuildContext context) {
    final isSignUp = mode == _AuthFormMode.signUp;

    return _AuthPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Align(
            alignment: Alignment.topRight,
            child: SizedBox(
              width: 170,
              height: 84,
              child: Stack(
                children: const [
                  Positioned(
                    top: 0,
                    right: 18,
                    child: _LeafDoodle(
                      width: 92,
                      rotation: -0.45,
                      color: Color(0xFF1A1A1A),
                    ),
                  ),
                  Positioned(top: 8, left: 14, child: _BubbleDot(size: 18)),
                  Positioned(right: 0, bottom: 10, child: _BubbleDot(size: 14)),
                ],
              ),
            ),
          ),
          Text(
            isSignUp ? 'Sign up' : 'Log in',
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0E1322),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isSignUp
                ? 'Create an account, it’s free'
                : 'Sign in securely to continue your journey',
            style: const TextStyle(
              fontSize: 16,
              color: Color(0xFF7E879E),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 28),
          _AuthUnderlineField(
            controller: emailController,
            label: 'Email',
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 18),
          _AuthUnderlineField(
            controller: passwordController,
            label: 'Password',
            obscureText: hidePassword,
            trailing: IconButton(
              onPressed: onTogglePassword,
              icon: Icon(
                hidePassword
                    ? Icons.visibility_off_rounded
                    : Icons.visibility_rounded,
                color: const Color(0xFF8F98AD),
                size: 20,
              ),
            ),
          ),
          if (isSignUp) ...[
            const SizedBox(height: 18),
            _AuthUnderlineField(
              controller: confirmPasswordController,
              label: 'Confirm Password',
              obscureText: hideConfirmPassword,
              trailing: IconButton(
                onPressed: onToggleConfirmPassword,
                icon: Icon(
                  hideConfirmPassword
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  color: const Color(0xFF8F98AD),
                  size: 20,
                ),
              ),
            ),
          ],
          const SizedBox(height: 32),
          _PrimaryAuthButton(
            label: isSubmitting
                ? (isSignUp ? 'Creating account...' : 'Logging in...')
                : (isSignUp ? 'Sign Up' : 'Log In'),
            onTap: isSubmitting ? null : onSubmit,
          ),
          const SizedBox(height: 14),
          _GhostAuthButton(
            label: 'Continue with Google',
            icon: Icons.login_rounded,
            onTap: isSubmitting ? null : onContinueWithGoogle,
          ),
          const SizedBox(height: 22),
          Center(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                Text(
                  isSignUp ? 'Already have an account?' : 'Need an account?',
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF7E879E),
                  ),
                ),
                InkWell(
                  onTap: onToggleMode,
                  child: Text(
                    isSignUp ? 'Log In' : 'Sign Up',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0E1322),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthPanel extends StatelessWidget {
  const _AuthPanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 620),
      padding: const EdgeInsets.fromLTRB(32, 32, 32, 30),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 28,
            offset: Offset(0, 18),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _PrimaryAuthButton extends StatelessWidget {
  const _PrimaryAuthButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          backgroundColor: const Color(0xFFF3F4F8),
          foregroundColor: const Color(0xFF0E1322),
          padding: const EdgeInsets.symmetric(vertical: 17),
          side: const BorderSide(color: Color(0xFF232734), width: 1.1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _GhostAuthButton extends StatelessWidget {
  const _GhostAuthButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF0E1322),
          backgroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 15),
          side: const BorderSide(color: Color(0xFFCDD4E4)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        icon: Icon(icon, size: 18),
        label: Text(
          label,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _AuthUnderlineField extends StatelessWidget {
  const _AuthUnderlineField({
    required this.controller,
    required this.label,
    this.obscureText = false,
    this.keyboardType,
    this.trailing,
  });

  final TextEditingController controller;
  final String label;
  final bool obscureText;
  final TextInputType? keyboardType;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      style: const TextStyle(
        color: Color(0xFF0E1322),
        fontSize: 15,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Color(0xFFB0B6C5), fontSize: 14),
        floatingLabelStyle: const TextStyle(
          color: Color(0xFF7E879E),
          fontSize: 14,
        ),
        suffixIcon: trailing,
        contentPadding: const EdgeInsets.fromLTRB(0, 8, 0, 14),
        enabledBorder: const UnderlineInputBorder(
          borderSide: BorderSide(color: Color(0xFFD4D8E2)),
        ),
        focusedBorder: const UnderlineInputBorder(
          borderSide: BorderSide(color: Color(0xFF79D5FF), width: 2),
        ),
        border: const UnderlineInputBorder(),
        fillColor: Colors.transparent,
        filled: true,
      ),
    );
  }
}

class _BubbleDot extends StatelessWidget {
  const _BubbleDot({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFFB6E7FF),
        border: Border.all(color: const Color(0xFF232734), width: 1),
      ),
    );
  }
}

class _LeafDoodle extends StatelessWidget {
  const _LeafDoodle({
    required this.width,
    required this.rotation,
    required this.color,
  });

  final double width;
  final double rotation;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: rotation,
      child: SizedBox(
        width: width,
        height: 44,
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 20,
              child: Container(height: 3, color: color),
            ),
            ...List.generate(5, (index) {
              final offset = index * 18.0;
              return Positioned(
                left: offset,
                top: index.isEven ? 0 : 18,
                child: Transform.rotate(
                  angle: index.isEven ? -0.65 : 0.65,
                  child: Container(
                    width: 20,
                    height: 10,
                    decoration: BoxDecoration(
                      color: index.isEven ? const Color(0xFFB6E7FF) : color,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _AuthRedirectService {
  const _AuthRedirectService();

  Stream<_AuthRouteDecision> watch(AppState appState) async* {
    yield const _AuthRouteDecision.loading(
      title: 'Checking your secure session',
      subtitle:
          'Listening for Firebase Authentication changes and loading your workspace...',
    );

    final sessionContext = await _sessionContext();
    if (sessionContext == null) {
      yield localDecision(appState);
      return;
    }

    if (kIsWeb) {
      try {
        await sessionContext.auth.setPersistence(Persistence.LOCAL);
      } catch (_) {}
    }

    yield* sessionContext.auth.authStateChanges().asyncExpand((user) async* {
      if (user == null) {
        yield const _AuthRouteDecision.route(
          routeName: '/auth',
          title: 'Sign in required',
          subtitle:
              'No Firebase session was found, so we are taking you to the sign-in page.',
        );
        return;
      }

      final providerIsGoogle = user.providerData.any(
        (provider) => provider.providerId == 'google.com',
      );
      appState.completeRegistration(
        authProvider: providerIsGoogle
            ? AuthProviderType.google
            : appState.profile.authProvider,
        accountEmail: user.email ?? appState.profile.accountEmail,
      );
      await appState.hydrateCloudProfile();

      yield const _AuthRouteDecision.loading(
        title: 'Checking your study profile',
        subtitle:
            'Reading your Firestore onboarding data and required fields...',
      );

      final profileReference = sessionContext.firestore
          .collection(UserProfileRepository.collectionName)
          .doc(user.uid);

      yield* profileReference.snapshots().map((snapshot) {
        final data = snapshot.data();
        if (!snapshot.exists || data == null) {
          return const _AuthRouteDecision.route(
            routeName: '/onboarding',
            title: 'Finish your profile first',
            subtitle:
                'We could not find a saved study-abroad profile yet, so onboarding is required before the dashboard.',
          );
        }

        final record = StudyProfileRecord.fromFirestore(snapshot.id, data);
        final missingFields = ProfileAccessPolicy.missingRequiredFields(
          profile: record.profile,
          testProgress: record.testProgress,
          firestoreDocument: data,
        );

        if (missingFields.isNotEmpty) {
          return _AuthRouteDecision.route(
            routeName: '/onboarding',
            title: 'Finish your profile first',
            subtitle: _missingFieldsSubtitle(missingFields),
          );
        }

        return const _AuthRouteDecision.route(
          routeName: '/home',
          title: 'Opening your dashboard',
          subtitle:
              'Your Firebase profile is complete, so AdmitPath is loading your homepage.',
        );
      });
    });
  }

  _AuthRouteDecision localDecision(AppState appState) {
    if (!appState.hasCompletedRegistration) {
      return const _AuthRouteDecision.route(
        routeName: '/auth',
        title: 'Sign in required',
        subtitle:
            'Firebase is unavailable right now, so AdmitPath is using the local sign-in fallback.',
      );
    }

    final canAccessDashboard = ProfileAccessPolicy.canAccessDashboard(
      profile: appState.profile,
      testProgress: appState.testProgress,
    );
    if (!canAccessDashboard) {
      return const _AuthRouteDecision.route(
        routeName: '/onboarding',
        title: 'Finish your profile first',
        subtitle:
            'We are missing required onboarding details, so let’s complete your study-abroad profile before the dashboard.',
      );
    }

    return const _AuthRouteDecision.route(
      routeName: '/home',
      title: 'Opening your dashboard',
      subtitle:
          'Your local AdmitPath profile is ready, so we are taking you to the homepage.',
    );
  }

  Future<_FirebaseSessionContext?> _sessionContext() async {
    try {
      final app = await ensureFirebaseApp();
      if (app == null) {
        return null;
      }
      return _FirebaseSessionContext(
        auth: FirebaseAuth.instanceFor(app: app),
        firestore: FirebaseFirestore.instanceFor(app: app),
      );
    } catch (_) {
      return null;
    }
  }

  String _missingFieldsSubtitle(List<String> missingFields) {
    final labels = missingFields.map(_humanizeMissingField).take(3).join(', ');
    return labels.isEmpty
        ? 'Required onboarding details are still missing, so onboarding is required before homepage access.'
        : 'Please complete $labels before opening the homepage.';
  }

  String _humanizeMissingField(String fieldKey) {
    switch (fieldKey) {
      case 'fullName':
        return 'your full name';
      case 'targetCountry':
        return 'target country';
      case 'degreeLevel':
        return 'degree level';
      case 'intendedMajor':
        return 'intended major';
      case 'budget':
        return 'budget';
      case 'englishLevelOrTestStatus':
        return 'English level or test details';
      case 'applicationStage':
        return 'application stage';
    }
    return fieldKey;
  }
}

class _FirebaseSessionContext {
  const _FirebaseSessionContext({required this.auth, required this.firestore});

  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
}

class _AuthRouteDecision {
  const _AuthRouteDecision.loading({
    required this.title,
    required this.subtitle,
  }) : routeName = null;

  const _AuthRouteDecision.route({
    required this.routeName,
    required this.title,
    required this.subtitle,
  });

  final String? routeName;
  final String title;
  final String subtitle;
}

class _BrandLockup extends StatelessWidget {
  const _BrandLockup();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 112,
          height: 112,
          decoration: BoxDecoration(
            color: const Color(0xFF0F315D),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F315D).withValues(alpha: 0.35),
                blurRadius: 32,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: const AdmitPathLogo(size: 86),
        ),
        const SizedBox(height: 18),
        const Text('AdmitPath', style: AppText.headline),
      ],
    );
  }
}

class _SplashBackdrop extends StatelessWidget {
  const _SplashBackdrop();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          top: -80,
          left: -40,
          child: Container(
            width: 220,
            height: 220,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary.withValues(alpha: 0.15),
            ),
          ),
        ),
        Positioned(
          right: -30,
          top: 120,
          child: Container(
            width: 180,
            height: 180,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.accent.withValues(alpha: 0.1),
            ),
          ),
        ),
        Positioned(
          left: 24,
          right: 24,
          bottom: -60,
          child: Container(
            height: 180,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(32),
              gradient: LinearGradient(
                colors: [
                  AppColors.primary.withValues(alpha: 0.08),
                  AppColors.accent.withValues(alpha: 0.05),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SplashTag extends StatelessWidget {
  const _SplashTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        label,
        style: AppText.label.copyWith(color: AppColors.textPrimary),
      ),
    );
  }
}
