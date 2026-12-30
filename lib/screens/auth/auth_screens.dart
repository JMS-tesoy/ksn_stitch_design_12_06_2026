import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/auth_controller.dart';
import '../../auth/auth_landing.dart';
import '../../auth/auth_models.dart';
import '../../auth/auth_policy.dart';
import '../../auth/auth_service.dart';
import '../../data/mock_data.dart';
import '../../router/navigation.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_overlay.dart';
import '../../widgets/ksn_widgets.dart';
import '../../widgets/password_strength.dart';

String? _safePostAuthTarget(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  final uri = Uri.tryParse(raw);
  if (uri == null || uri.hasScheme || uri.hasAuthority) return null;
  if (!uri.path.startsWith('/')) return null;
  if (uri.path == '/splash' || uri.path.startsWith('/auth')) return null;
  return uri.toString();
}

// ───────────────────────── Splash ─────────────────────────

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});
  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  Timer? _timer;

  void _leaveSplash() {
    final auth = ref.read(authProvider);
    context.go(auth.isSignedIn ? homeFor(auth.role) : '/onboarding/browse');
  }

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 3), () {
      if (mounted) _leaveSplash();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    // Brand-green ground: the platform's default dark status-bar icons
    // disappear on it, so pin them light for this screen only.
    value: SystemUiOverlayStyle.light,
    child: Scaffold(
      backgroundColor: KsnColors.primary,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
          // Scaffold gives the body loose width constraints, so the Column would
          // shrink-wrap to its widest child and hug the left edge. Stretch makes it
          // full width so the inner columns can center their children.
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const SizedBox(height: 24),
              Column(
                children: [
                  Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(
                      color: KsnColors.primary,
                      borderRadius: BorderRadius.circular(KsnRadius.xl),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: .2),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: .2),
                          blurRadius: 15,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Transform.scale(
                      scale: 1.42,
                      child: Image.asset(Assets.logo, fit: BoxFit.cover),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Kogihan Sa Negros',
                    style: KsnText.displayMobile.onPrimary,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Find your land in Negros.',
                    style: KsnText.bodyLg.colored(
                      Colors.white.withValues(alpha: .9),
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
              Column(
                children: [
                  GestureDetector(
                    onTap: _leaveSplash,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .15),
                        borderRadius: BorderRadius.circular(KsnRadius.full),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: .25),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Get started', style: KsnText.labelLg.onPrimary),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.arrow_forward,
                            size: 20,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 20,
                        color: KsnColors.secondaryContainer,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Negros Island, Philippines',
                        style: KsnText.labelMd.colored(
                          Colors.white.withValues(alpha: .8),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

// ───────────────────────── Onboarding ─────────────────────────

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key, required this.mapStep});
  final bool mapStep;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: KsnColors.primary,
                        borderRadius: BorderRadius.circular(KsnRadius.sm),
                      ),
                      child: const Icon(
                        Icons.landscape_outlined,
                        size: 20,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'KSN',
                      style: KsnText.labelLg.colored(KsnColors.primary),
                    ),
                  ],
                ),
                TextButton(
                  // Push, not go: backing out of auth should land on onboarding
                  // again rather than closing the app.
                  onPressed: () => context.push('/auth'),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(KsnRadius.md),
                    ),
                  ),
                  child: Text('Skip', style: KsnText.labelLg.variant),
                ),
              ],
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: KsnColors.surfaceLow,
                      borderRadius: BorderRadius.circular(KsnRadius.lg),
                      border: Border.all(color: KsnColors.outlineVariant),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: AspectRatio(
                      aspectRatio: 4 / 3,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            mapStep ? Assets.mapIllustration : Assets.aerial,
                            fit: BoxFit.cover,
                          ),
                          Positioned(
                            left: 12,
                            bottom: 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: .95),
                                borderRadius: BorderRadius.circular(
                                  KsnRadius.full,
                                ),
                                border: Border.all(
                                  color: KsnColors.outlineVariant,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    mapStep
                                        ? Icons.map_outlined
                                        : Icons.verified,
                                    size: 14,
                                    color: KsnColors.primary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    mapStep
                                        ? 'Interactive lot boundaries'
                                        : 'Negros Occidental & Oriental',
                                    style: KsnText.labelSm,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          mapStep
                              ? 'See lots on the map'
                              : 'Browse land across Negros',
                          style: KsnText.displayMobile,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          mapStep
                              ? 'Compare exact locations, road access, and nearby towns across Negros before you schedule a site visit.'
                              : 'Discover verified farm lots, residential parcels, and coastal properties from Bacolod to Dumaguete.',
                          style: KsnText.bodyLg.variant,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _dot(!mapStep),
                const SizedBox(width: 8),
                _dot(mapStep),
              ],
            ),
            const SizedBox(height: 20),
            KsnButton(
              label: mapStep ? 'Get started' : 'Next',
              trailingIcon: Icons.arrow_forward,
              onPressed: () =>
                  context.push(mapStep ? '/auth' : '/onboarding/map'),
            ),
            const SizedBox(height: 10),
            KsnButton(
              label: 'Browse as Guest',
              style: KsnButtonStyle.outlined,
              onPressed: () => context.go('/buyer/home'),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _dot(bool active) => AnimatedContainer(
    duration: KsnMotion.surface,
    width: active ? 24 : 8,
    height: 8,
    decoration: BoxDecoration(
      color: active ? KsnColors.primary : KsnColors.outlineVariant,
      borderRadius: BorderRadius.circular(KsnRadius.full),
    ),
  );
}

// ───────────────────────── Sign up / Log in ─────────────────────────

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({
    super.key,
    this.initialLogin = false,
    this.redirect,
    this.notice,
  });
  final bool initialLogin;
  final String? redirect;
  final String? notice;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen>
    with WidgetsBindingObserver {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();

  bool _obscure = true;
  bool _busy = false;
  String? _error;
  String _intent = 'home';
  String _accountType = kAccountTypeBuyer;

  bool _googleDialogOpen = false;
  bool _googleAwaiting = false;
  bool _googleLeftApp = false;
  Timer? _googleResumeTimer;
  ValueNotifier<_GooglePickerState>? _googlePicker;

  /// Sign up and Log in are two modes of one screen, so toggling them never
  /// touches the route stack: back still leaves auth, and typed input survives.
  late bool _login = widget.initialLogin;

  @override
  void initState() {
    super.initState();
    _passwordFocus.addListener(_handlePasswordFocus);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_googleAwaiting) return;
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        _googleLeftApp = true;
      case AppLifecycleState.resumed:
        if (!_googleLeftApp) return;
        _googleLeftApp = false;
        _googleResumeTimer?.cancel();
        _googleResumeTimer = Timer(const Duration(milliseconds: 1500), () {
          if (!mounted ||
              !_googleAwaiting ||
              !_googleDialogOpen ||
              ref.read(authProvider).isSignedIn) {
            return;
          }
          _googleAwaiting = false;
          ref.read(authProvider.notifier).cancelGoogleSignIn();
          _googlePicker?.value = const _GooglePickerState.error(
            googleSignInCancelledMessage,
          );
        });
    }
  }

  void _handlePasswordFocus() => setState(() {});

  @override
  void didUpdateWidget(covariant AuthScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // go_router reuses this page when only the ?mode= query changes, so the
    // requested mode has to be re-applied here or "Back to Log In" stays on
    // Sign up.
    if (widget.initialLogin != oldWidget.initialLogin) {
      _login = widget.initialLogin;
      _error = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _googleResumeTimer?.cancel();
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    _passwordFocus
      ..removeListener(_handlePasswordFocus)
      ..dispose();
    super.dispose();
  }

  Future<void> _continueWithGoogle() async {
    if (_busy || _googleDialogOpen) return;
    setState(() => _error = null);
    final picker = ValueNotifier(const _GooglePickerState.opening());
    _googlePicker = picker;
    _googleDialogOpen = true;
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => _GoogleAccountPickerDialog(
          state: picker,
          fromLogin: _login,
          onClose: () => _cancelGooglePicker(dialogContext),
          onRetry: () => _launchGoogle(picker),
        ),
      ).whenComplete(() {
        _googleDialogOpen = false;
        _googleAwaiting = false;
        _googleResumeTimer?.cancel();
        if (identical(_googlePicker, picker)) _googlePicker = null;
      }),
    );
    await _launchGoogle(picker);
  }

  Future<void> _launchGoogle(ValueNotifier<_GooglePickerState> picker) async {
    if (!_googleDialogOpen) return;
    _googleResumeTimer?.cancel();
    _googleLeftApp = false;
    _googleAwaiting = true;
    picker.value = const _GooglePickerState.opening();
    try {
      final launched = await ref
          .read(authProvider.notifier)
          .signInWithGoogle(signUp: !_login, accountType: _accountType);
      if (!_googleDialogOpen) return;
      if (!launched) {
        _googleAwaiting = false;
        picker.value = const _GooglePickerState.error(
          'We could not open Google sign-in. Check that a browser is available and try again.',
        );
        return;
      }
      picker.value = const _GooglePickerState.waiting();
    } catch (error) {
      if (!_googleDialogOpen) return;
      _googleAwaiting = false;
      picker.value = _GooglePickerState.error(authFailureMessage(error));
    }
  }

  void _cancelGooglePicker(BuildContext dialogContext) {
    _googleAwaiting = false;
    _googleResumeTimer?.cancel();
    ref.read(authProvider.notifier).cancelGoogleSignIn();
    Navigator.of(dialogContext).pop();
  }

  void _closeGoogleDialog() {
    if (!_googleDialogOpen) return;
    _googleDialogOpen = false;
    final navigator = Navigator.of(context, rootNavigator: true);
    if (navigator.canPop()) navigator.pop();
  }

  void _onAuthStateChanged(AuthState? previous, AuthState next) {
    final failure = next.oauthFailure;
    if (failure != null) {
      _googleAwaiting = false;
      _googleResumeTimer?.cancel();
      ref.read(authProvider.notifier).cancelGoogleSignIn();
      if (_googleDialogOpen) {
        _googlePicker?.value = _GooglePickerState.error(failure.message);
      } else if (!next.isSignedIn && mounted) {
        setState(() => _error = failure.message);
      }
      scheduleMicrotask(() {
        if (mounted) ref.read(authProvider.notifier).clearOAuthFailure();
      });
      return;
    }
    if (!next.isSignedIn || !_googleDialogOpen) return;
    _googleAwaiting = false;
    _googleResumeTimer?.cancel();
    _closeGoogleDialog();
    final redirect = _safePostAuthTarget(widget.redirect);
    final needsSetup = next.pendingProfileSetup;
    final target = needsSetup
        ? (redirect == null
              ? kCompleteProfileRoute
              : Uri(
                  path: kCompleteProfileRoute,
                  queryParameters: {'redirect': redirect},
                ).toString())
        : (redirect ?? homeFor(next.role));
    final name = next.profile?.name.trim() ?? '';
    final first = name.isEmpty ? '' : name.split(RegExp(r'\s+')).first;
    showKsnToast(
      context,
      needsSetup
          ? (first.isEmpty ? 'Welcome to KSN.' : 'Welcome to KSN, $first.')
          : (first.isEmpty ? 'Welcome back.' : 'Welcome back, $first.'),
    );
    context.go(target);
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() => _error = null);
    final cleanEmail = normalizeEmail(_email.text);
    final emailProblem = emailError(cleanEmail);
    if (emailProblem != null) {
      setState(() => _error = emailProblem);
      return;
    }
    if (_login) {
      if (_password.text.isEmpty) {
        setState(() => _error = 'Enter your password.');
        return;
      }
      setState(() => _busy = true);
      try {
        await ref
            .read(authProvider.notifier)
            .signIn(email: cleanEmail, password: _password.text);
        if (!mounted) return;
        final auth = ref.read(authProvider);
        final name = auth.profile?.name.trim() ?? '';
        final first = name.isEmpty ? '' : name.split(RegExp(r'\s+')).first;
        showKsnToast(
          context,
          first.isEmpty ? 'Welcome back.' : 'Welcome back, $first.',
        );
        final target =
            _safePostAuthTarget(widget.redirect) ?? homeFor(auth.role);
        context.go(target);
      } catch (error) {
        if (mounted) {
          setState(() => _error = authFailureMessage(error));
        }
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }

    final cleanName = _name.text.trim();
    if (cleanName.isEmpty) {
      setState(() => _error = 'Enter your full name.');
      return;
    }
    final phoneProblem = phoneError(_phone.text);
    if (phoneProblem != null) {
      setState(() => _error = phoneProblem);
      return;
    }
    final passwordProblem = newPasswordError(
      _password.text,
      email: cleanEmail,
      name: cleanName,
    );
    if (passwordProblem != null) {
      setState(() => _error = passwordProblem);
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await ref
          .read(authProvider.notifier)
          .signUp(
            email: cleanEmail,
            password: _password.text,
            name: cleanName,
            phone: normalizePhone(_phone.text) ?? '',
            intent: _intent,
            accountType: _accountType,
          );
      if (!mounted) return;
      if (result.confirmationRequired) {
        context.go(
          Uri(
            path: '/auth/verify-email',
            queryParameters: {'email': cleanEmail},
          ).toString(),
        );
        return;
      }
      final auth = ref.read(authProvider);
      final firstName = (auth.profile?.name.trim().isNotEmpty ?? false)
          ? auth.profile!.name.trim().split(RegExp(r'\s+')).first
          : '';
      showKsnToast(
        context,
        firstName.isEmpty
            ? 'Your account is ready.'
            : 'Welcome to KSN, $firstName. Your account is ready.',
      );
      final redirect = _safePostAuthTarget(widget.redirect);
      final target = redirect == null
          ? kCompleteProfileRoute
          : Uri(
              path: kCompleteProfileRoute,
              queryParameters: {'redirect': redirect},
            ).toString();
      context.go(target);
    } catch (error) {
      if (mounted) {
        setState(() => _error = authFailureMessage(error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthState>(authProvider, _onAuthStateChanged);
    final login = _login;
    final linkExpired = widget.notice == 'link-expired';
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: KsnColors.primary,
                      borderRadius: BorderRadius.circular(KsnRadius.sm),
                    ),
                    child: const Icon(
                      Icons.landscape_outlined,
                      size: 20,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Kogihan Sa Negros',
                    style: KsnText.labelLg.colored(KsnColors.primary),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: KsnColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(KsnRadius.md),
                ),
                child: Row(
                  children: [
                    _seg('Sign up', !login, () {
                      setState(() {
                        _login = false;
                        _error = null;
                      });
                    }),
                    _seg('Log in', login, () {
                      setState(() {
                        _login = true;
                        _error = null;
                      });
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              if (linkExpired) ...[
                const KsnNotice(
                  message:
                      'This link is invalid or has expired. Request a new one.',
                  tone: KsnNoticeTone.error,
                ),
                const SizedBox(height: 16),
              ],
              Text(
                login ? 'Welcome back' : 'Create your account',
                style: KsnText.headlineMd,
              ),
              const SizedBox(height: 4),
              Text(
                login
                    ? 'Log in to view saved lots and inquiries.'
                    : 'Join buyers and landowners across Negros Island.',
                style: KsnText.bodyMd.variant,
              ),
              const SizedBox(height: 24),
              if (_error != null) ...[
                KsnNotice(message: _error!, tone: KsnNoticeTone.error),
                const SizedBox(height: 16),
              ],
              if (!login) ...[
                Text('I am joining as', style: KsnText.labelLg),
                const SizedBox(height: 8),
                for (final option in kAccountTypeOptions) ...[
                  _SignupRoleCard(
                    key: ValueKey('signup-account-${option.value}'),
                    option: option,
                    selected: _accountType == option.value,
                    onTap: () => setState(() => _accountType = option.value),
                  ),
                  if (option != kAccountTypeOptions.last)
                    const SizedBox(height: 8),
                ],
                const SizedBox(height: 20),
                KsnTextField(
                  key: const ValueKey('signup-name'),
                  controller: _name,
                  label: 'Full name',
                  hint: 'Maria Santos',
                  icon: Icons.person_outline,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 16),
              ],
              KsnTextField(
                key: const ValueKey('email'),
                controller: _email,
                label: 'Email',
                hint: 'you@email.com',
                icon: Icons.mail_outline,
                keyboardType: TextInputType.emailAddress,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 16),
              if (!login) ...[
                KsnTextField(
                  key: const ValueKey('phone'),
                  controller: _phone,
                  label: 'Mobile number',
                  hint: phoneHint,
                  icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 16),
              ],
              KsnTextField(
                key: const ValueKey('password'),
                controller: _password,
                focusNode: _passwordFocus,
                label: 'Password',
                hint: login
                    ? '••••••••'
                    : '10+ characters with upper, lower, number, and symbol',
                icon: Icons.lock_outline,
                obscure: _obscure,
                onChanged: (_) => setState(() {}),
                suffix: IconButton(
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 20,
                    color: KsnColors.onSurfaceVariant,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              if (!login) ...[
                if (_passwordFocus.hasFocus && _password.text.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  KsnPasswordRequirements(
                    password: _password.text,
                    email: _email.text,
                    name: _name.text,
                  ),
                ],
                const SizedBox(height: 16),
                Text('I am here to', style: KsnText.labelMd.variant),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final option in kIntentOptions)
                      KsnChip(
                        option.label,
                        selected: _intent == option.value,
                        onTap: () => setState(() => _intent = option.value),
                      ),
                  ],
                ),
              ],
              if (login)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => context.push('/auth/forgot-password'),
                    child: Text(
                      'Forgot password?',
                      style: KsnText.labelMd.colored(KsnColors.primary),
                    ),
                  ),
                )
              else
                const SizedBox(height: 20),
              const SizedBox(height: 4),
              KsnButton(
                label: _busy
                    ? (login ? 'Logging in…' : 'Creating account…')
                    : (login ? 'Log in' : 'Create account'),
                onPressed: _busy ? null : _submit,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Expanded(child: KsnDivider()),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text('or', style: KsnText.labelMd.variant),
                  ),
                  const Expanded(child: KsnDivider()),
                ],
              ),
              const SizedBox(height: 16),
              KsnButton(
                key: const ValueKey('continue-with-google'),
                label: 'Continue with Google',
                style: KsnButtonStyle.outlined,
                onPressed: _busy ? null : _continueWithGoogle,
              ),
              if (!login) ...[
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    key: const ValueKey('browse-as-guest'),
                    onPressed: () => context.go(kBuyerHome),
                    child: Text(
                      'Browse lots as Guest',
                      style: KsnText.labelLg.colored(KsnColors.primary),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _seg(String label, bool active, VoidCallback onTap) => Expanded(
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: KsnMotion.surface,
        curve: KsnMotion.surfaceCurve,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: active ? KsnColors.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(KsnRadius.sm + 2),
          border: active ? Border.all(color: KsnColors.outlineVariant) : null,
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: KsnText.labelLg.colored(
            active ? KsnColors.primary : KsnColors.onSurfaceVariant,
          ),
        ),
      ),
    ),
  );
}

enum _GooglePickerPhase { opening, waiting, error }

class _GooglePickerState {
  const _GooglePickerState.opening()
    : phase = _GooglePickerPhase.opening,
      message = null;
  const _GooglePickerState.waiting()
    : phase = _GooglePickerPhase.waiting,
      message = null;
  const _GooglePickerState.error(this.message)
    : phase = _GooglePickerPhase.error;

  final _GooglePickerPhase phase;
  final String? message;
}

class _GoogleAccountPickerDialog extends StatelessWidget {
  const _GoogleAccountPickerDialog({
    required this.state,
    required this.fromLogin,
    required this.onClose,
    required this.onRetry,
  });

  final ValueNotifier<_GooglePickerState> state;
  final bool fromLogin;
  final VoidCallback onClose;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 384),
        child: Container(
          key: const ValueKey('google-account-picker'),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: KsnColors.surface,
            borderRadius: BorderRadius.circular(KsnRadius.xl),
            border: Border.all(color: KsnColors.outlineVariant),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: .15),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ValueListenableBuilder<_GooglePickerState>(
            valueListenable: state,
            builder: (context, value, _) {
              final failed = value.phase == _GooglePickerPhase.error;
              final waiting = value.phase == _GooglePickerPhase.waiting;
              final opening = value.phase == _GooglePickerPhase.opening;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: KsnColors.surfaceLow,
                          shape: BoxShape.circle,
                          border: Border.all(color: KsnColors.outlineVariant),
                        ),
                        alignment: Alignment.center,
                        child: const _GoogleMark(size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Choose an account',
                              style: KsnText.headlineSm,
                            ),
                            Text(
                              'to continue to Kogihan Sa Negros',
                              style: KsnText.bodyMd.variant,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 36,
                        height: 36,
                        child: IconButton(
                          key: const ValueKey('google-picker-close'),
                          padding: EdgeInsets.zero,
                          tooltip: 'Close Google account picker',
                          onPressed: onClose,
                          style: IconButton.styleFrom(
                            backgroundColor: KsnColors.surfaceLow,
                          ),
                          icon: const Icon(
                            Icons.close,
                            size: 18,
                            color: KsnColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: KsnColors.surface,
                      borderRadius: BorderRadius.circular(KsnRadius.lg),
                      border: Border.all(color: KsnColors.outlineVariant),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: const BoxDecoration(
                            color: KsnColors.primaryContainer,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            failed ? Icons.link_off : Icons.person_outline,
                            size: 20,
                            color: KsnColors.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Google account chooser',
                                style: KsnText.titleMd,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                failed
                                    ? 'Google sign-in did not finish.'
                                    : fromLogin
                                    ? 'Pick an account or use another account in the Google window.'
                                    : 'Pick an account or add one in the Google window.',
                                style: KsnText.bodyMd.variant,
                              ),
                            ],
                          ),
                        ),
                        if (!failed) ...[
                          const SizedBox(width: 12),
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              key: const ValueKey('google-picker-spinner'),
                              strokeWidth: 2,
                              color: KsnColors.primary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (opening)
                    Text(
                      'Opening Google…',
                      key: const ValueKey('google-picker-status'),
                      style: KsnText.bodyMd,
                    )
                  else if (waiting) ...[
                    Text(
                      'Waiting for Google sign-in…',
                      key: const ValueKey('google-picker-status'),
                      style: KsnText.titleMd,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Finish choosing an account in your browser. You'll return here automatically.",
                      style: KsnText.bodyMd.variant,
                    ),
                  ] else
                    KsnNotice(
                      key: const ValueKey('google-picker-error'),
                      message: value.message ?? googleSignInFailedMessage,
                      tone: KsnNoticeTone.error,
                    ),
                  const SizedBox(height: 16),
                  Text(
                    'To continue, Google will share your name, email address, and profile picture with Kogihan Sa Negros.',
                    style: KsnText.labelSm.variant,
                  ),
                  const SizedBox(height: 16),
                  if (failed) ...[
                    KsnButton(
                      key: const ValueKey('google-picker-retry'),
                      label: 'Try again',
                      height: 48,
                      onPressed: onRetry,
                    ),
                    const SizedBox(height: 8),
                    KsnButton(
                      key: const ValueKey('google-picker-cancel'),
                      label: 'Cancel',
                      style: KsnButtonStyle.outlined,
                      height: 48,
                      onPressed: onClose,
                    ),
                  ] else if (waiting) ...[
                    KsnButton(
                      key: const ValueKey('google-picker-retry'),
                      label: 'Open Google again',
                      style: KsnButtonStyle.outlined,
                      height: 48,
                      onPressed: onRetry,
                    ),
                    const SizedBox(height: 4),
                    KsnButton(
                      key: const ValueKey('google-picker-cancel'),
                      label: 'Cancel',
                      style: KsnButtonStyle.text,
                      height: 44,
                      onPressed: onClose,
                    ),
                  ] else
                    KsnButton(
                      key: const ValueKey('google-picker-cancel'),
                      label: 'Cancel',
                      style: KsnButtonStyle.outlined,
                      height: 48,
                      onPressed: onClose,
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _GoogleMark extends StatelessWidget {
  const _GoogleMark({this.size = 20});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Google',
    child: CustomPaint(
      size: Size.square(size),
      painter: const _GoogleMarkPainter(),
    ),
  );
}

class _GoogleMarkPainter extends CustomPainter {
  const _GoogleMarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final stroke = w * .22;
    final radius = (w - stroke) / 2;
    final rect = Rect.fromCircle(center: Offset(w / 2, w / 2), radius: radius);
    Paint pen(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    double rad(double degrees) => degrees * 3.141592653589793 / 180;
    canvas.drawArc(
      rect,
      rad(180),
      rad(135),
      false,
      pen(const Color(0xFFEA4335)),
    );
    canvas.drawArc(rect, rad(90), rad(90), false, pen(const Color(0xFFFBBC05)));
    canvas.drawArc(rect, rad(0), rad(90), false, pen(const Color(0xFF34A853)));
    canvas.drawArc(
      rect,
      rad(-45),
      rad(45),
      false,
      pen(const Color(0xFF4285F4)),
    );
    final bar = Paint()..color = const Color(0xFF4285F4);
    canvas.drawRect(
      Rect.fromLTWH(w * .5, w * .5 - stroke / 2, w * .42, stroke),
      bar,
    );
  }

  @override
  bool shouldRepaint(covariant _GoogleMarkPainter oldDelegate) => false;
}

Widget _iconBadge(IconData icon) => Container(
  width: 64,
  height: 64,
  decoration: const BoxDecoration(
    color: KsnColors.primaryContainer,
    shape: BoxShape.circle,
  ),
  child: Icon(icon, size: 32, color: KsnColors.onPrimaryContainer),
);

class _SignupRoleCard extends StatelessWidget {
  const _SignupRoleCard({
    super.key,
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final AccountTypeOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: KsnMotion.state,
      padding: const EdgeInsets.all(KsnSpace.md),
      decoration: BoxDecoration(
        color: selected
            ? KsnColors.primaryContainer.withValues(alpha: .3)
            : KsnColors.surface,
        borderRadius: BorderRadius.circular(KsnRadius.lg),
        border: Border.all(
          color: selected ? KsnColors.primary : KsnColors.outlineVariant,
          width: 2,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: selected
                  ? KsnColors.primary
                  : KsnColors.secondaryContainer,
              borderRadius: BorderRadius.circular(KsnRadius.sm),
            ),
            child: Icon(
              option.value == kAccountTypeBuyer
                  ? Icons.search
                  : Icons.real_estate_agent_outlined,
              size: 20,
              color: selected
                  ? KsnColors.onPrimary
                  : KsnColors.onSecondaryContainer,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(option.signupTitle, style: KsnText.labelLg)),
        ],
      ),
    ),
  );
}

class CompleteProfileScreen extends ConsumerStatefulWidget {
  const CompleteProfileScreen({super.key, this.redirect});
  final String? redirect;

  @override
  ConsumerState<CompleteProfileScreen> createState() =>
      _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends ConsumerState<CompleteProfileScreen> {
  final _phone = TextEditingController();
  String _accountType = kAccountTypeBuyer;
  String _sellerType = kSellerTypeBroker;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final auth = ref.read(authProvider);
    final profile = auth.profile;
    _accountType =
        auth.pendingProfileSetup &&
            kAccountTypeValues.contains(auth.pendingProfileAccountType)
        ? auth.pendingProfileAccountType
        : profile?.accountType ?? kAccountTypeBuyer;
    final savedSeller = profile?.sellerType ?? '';
    _sellerType = kSellerTypeValues.contains(savedSeller)
        ? savedSeller
        : kSellerTypeBroker;
    _phone.text = profile?.phone ?? '';
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  String _destinationFor(KsnProfile profile) =>
      _safePostAuthTarget(widget.redirect) ?? profileSetupDestination(profile);

  void _back(KsnProfile profile) {
    ref.read(authProvider.notifier).dismissProfileSetup();
    ksnPop(context, fallback: _destinationFor(profile));
  }

  void _skip(KsnProfile profile) {
    if (_busy) return;
    ref.read(authProvider.notifier).dismissProfileSetup();
    context.go(_destinationFor(profile));
  }

  Future<void> _finish() async {
    if (_busy) return;
    setState(() => _error = null);
    var normalizedPhone = '';
    if (_phone.text.trim().isNotEmpty) {
      final phoneProblem = phoneError(_phone.text);
      if (phoneProblem != null) {
        setState(() => _error = phoneProblem);
        return;
      }
      normalizedPhone = normalizePhone(_phone.text) ?? '';
    }
    final sellerType = _accountType == kAccountTypeAgent ? _sellerType : '';
    setState(() => _busy = true);
    try {
      await ref
          .read(authProvider.notifier)
          .completeProfile(
            accountType: _accountType,
            sellerType: sellerType,
            phone: normalizedPhone,
          );
      if (!mounted) return;
      final profile = ref.read(authProvider).profile;
      if (profile == null) return;
      context.go(_destinationFor(profile));
    } catch (error) {
      if (mounted) {
        setState(() => _error = authFailureMessage(error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final profile = auth.profile;
    if (!auth.isSignedIn || profile == null) {
      return KsnPage(
        title: 'Complete your profile',
        onBack: () => context.go('/onboarding/browse'),
        child: Column(
          children: [
            const SizedBox(height: 32),
            _iconBadge(Icons.person_outline),
            const SizedBox(height: 20),
            Text('Sign in to continue', style: KsnText.headlineMd),
            const SizedBox(height: 8),
            Text(
              'Sign in to finish setting up your account.',
              textAlign: TextAlign.center,
              style: KsnText.bodyMd.variant,
            ),
            const SizedBox(height: 24),
            KsnButton(
              label: 'Go to Log In',
              onPressed: () => context.go(kLoginRoute),
            ),
          ],
        ),
      );
    }
    final isAgent = _accountType == kAccountTypeAgent;
    final phoneHelper = isAgent
        ? 'Used for buyer inquiries and site-visit coordination across Negros.'
        : 'Used for site-visit confirmations and direct agent updates in Negros.';
    return Scaffold(
      backgroundColor: KsnColors.surface,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        KsnIconButton(
                          Icons.arrow_back,
                          filled: true,
                          onTap: () => _back(profile),
                        ),
                        const Spacer(),
                        TextButton(
                          key: const ValueKey('complete-profile-skip'),
                          onPressed: _busy ? null : () => _skip(profile),
                          child: Text(
                            'Skip for now',
                            style: KsnText.labelMd.colored(KsnColors.primary),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text('Complete your profile', style: KsnText.headlineMd),
                    const SizedBox(height: 4),
                    Text(
                      isAgent
                          ? 'Confirm your seller type and add a mobile number so buyers can reach you for site visits.'
                          : 'Confirm your role and add a mobile number so agents can coordinate site visits.',
                      style: KsnText.bodyMd.variant,
                    ),
                    const SizedBox(height: 20),
                    KsnCard(
                      color: KsnColors.surfaceLow,
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          KsnAvatar(
                            initials: getInitials(profile.name),
                            size: 44,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        profile.name.trim().isEmpty
                                            ? 'KSN member'
                                            : profile.name.trim(),
                                        style: KsnText.titleMd,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(
                                      Icons.verified,
                                      size: 18,
                                      color: KsnColors.primary,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  profile.email,
                                  style: KsnText.bodyMd.variant,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'How will you use Kogihan Sa Negros?',
                      style: KsnText.labelMd,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        for (final option in kAccountTypeOptions) ...[
                          if (option != kAccountTypeOptions.first)
                            const SizedBox(width: 12),
                          Expanded(
                            child: _ProfileRoleCard(
                              key: ValueKey('profile-account-${option.value}'),
                              option: option,
                              selected: _accountType == option.value,
                              onTap: () =>
                                  setState(() => _accountType = option.value),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (isAgent) ...[
                      const SizedBox(height: 16),
                      Text(
                        'What type of seller are you?',
                        style: KsnText.labelMd,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          for (final option in kSellerTypeOptions) ...[
                            if (option != kSellerTypeOptions.first)
                              const SizedBox(width: 8),
                            Expanded(
                              child: _SellerTypeButton(
                                key: ValueKey('seller-type-${option.value}'),
                                label: option.label,
                                selected: _sellerType == option.value,
                                onTap: () =>
                                    setState(() => _sellerType = option.value),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'You can upload your PRC license or TCT later from Agent profile.',
                        style: KsnText.labelSm.variant,
                      ),
                    ],
                    const SizedBox(height: 20),
                    KsnTextField(
                      key: const ValueKey('complete-profile-phone'),
                      controller: _phone,
                      label: 'Mobile number',
                      hint: phoneHint,
                      icon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 6),
                    Text(phoneHelper, style: KsnText.labelSm.variant),
                  ],
                ),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: KsnNotice(message: _error!, tone: KsnNoticeTone.error),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: KsnButton(
                label: _busy ? 'Saving profile…' : 'Finish & Continue',
                onPressed: _busy ? null : _finish,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileRoleCard extends StatelessWidget {
  const _ProfileRoleCard({
    super.key,
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final AccountTypeOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: KsnMotion.state,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: selected
            ? KsnColors.primaryContainer.withValues(alpha: .3)
            : KsnColors.surface,
        borderRadius: BorderRadius.circular(KsnRadius.lg),
        border: Border.all(
          color: selected ? KsnColors.primary : KsnColors.outlineVariant,
          width: 2,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: selected
                  ? KsnColors.primary
                  : KsnColors.secondaryContainer,
              borderRadius: BorderRadius.circular(KsnRadius.sm),
            ),
            child: Icon(
              option.value == kAccountTypeBuyer
                  ? Icons.search
                  : Icons.sell_outlined,
              size: 20,
              color: selected
                  ? KsnColors.onPrimary
                  : KsnColors.onSecondaryContainer,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  option.label,
                  style: KsnText.labelLg,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  option.description,
                  style: KsnText.labelSm.variant,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _SellerTypeButton extends StatelessWidget {
  const _SellerTypeButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: KsnMotion.state,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? KsnColors.primary : KsnColors.surface,
        borderRadius: BorderRadius.circular(KsnRadius.md),
        border: Border.all(
          color: selected ? KsnColors.primary : KsnColors.outlineVariant,
        ),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: KsnText.labelSm.colored(
          selected ? KsnColors.onPrimary : KsnColors.onSurface,
        ),
      ),
    ),
  );
}

class AccountVerifiedScreen extends ConsumerWidget {
  const AccountVerifiedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final profile = auth.profile;
    if (!auth.isSignedIn || profile == null) {
      return KsnPage(
        title: 'Account verified',
        onBack: () => context.go('/onboarding/browse'),
        child: Column(
          children: [
            const SizedBox(height: 32),
            _iconBadge(Icons.info_outline),
            const SizedBox(height: 20),
            Text('Sign in to continue', style: KsnText.headlineMd),
            const SizedBox(height: 8),
            Text(
              'This confirmation link is no longer active. Sign in to access your account.',
              textAlign: TextAlign.center,
              style: KsnText.bodyMd.variant,
            ),
            const SizedBox(height: 24),
            KsnButton(
              label: 'Go to Log In',
              onPressed: () => context.go(kLoginRoute),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => context.go('/onboarding/browse'),
              child: Text('Back to onboarding', style: KsnText.labelLg.variant),
            ),
          ],
        ),
      );
    }
    final roleLabel = profile.isActiveAgent
        ? 'Verified Agent'
        : profile.isAgentAccount
        ? 'Agent / Owner'
        : 'Verified Buyer';
    final verifiedSubtitle = profile.isActiveAgent
        ? 'Your email is confirmed. You can now access your dashboard and manage listings across Negros.'
        : profile.isAgentAccount
        ? 'Your email is confirmed. Next, confirm your seller type and finish your agent application.'
        : 'Your email is confirmed. You are all set to browse verified land listings across Negros.';
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: KsnColors.primary,
                      borderRadius: BorderRadius.circular(KsnRadius.sm),
                    ),
                    child: const Icon(
                      Icons.landscape_outlined,
                      size: 20,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Kogihan Sa Negros',
                    style: KsnText.labelLg.colored(KsnColors.primary),
                  ),
                ],
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _iconBadge(Icons.verified_user_outlined),
                        const SizedBox(height: 20),
                        Text('Account verified', style: KsnText.headlineMd),
                        const SizedBox(height: 8),
                        Text(
                          verifiedSubtitle,
                          textAlign: TextAlign.center,
                          style: KsnText.bodyMd.variant,
                        ),
                        const SizedBox(height: 24),
                        KsnCard(
                          color: KsnColors.surfaceLow,
                          child: Column(
                            children: [
                              _kv('Email', profile.email),
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 10),
                                child: KsnDivider(),
                              ),
                              _kv('Account role', roleLabel),
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 10),
                                child: KsnDivider(),
                              ),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Status',
                                    style: KsnText.labelMd.variant,
                                  ),
                                  Row(
                                    children: [
                                      Icon(
                                        profile.emailConfirmed
                                            ? Icons.check_circle
                                            : Icons.hourglass_top,
                                        size: 18,
                                        color: KsnColors.primary,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        profile.emailConfirmed
                                            ? 'Confirmed'
                                            : 'Pending',
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              KsnButton(
                label: 'Continue to profile setup',
                onPressed: () {
                  ref.read(authProvider.notifier).consumeLanding();
                  context.go(kCompleteProfileRoute);
                },
              ),
              TextButton(
                onPressed: () async {
                  try {
                    await ref.read(authProvider.notifier).signOut();
                  } catch (_) {}
                  if (context.mounted) context.go(kLoginRoute);
                },
                child: Text(
                  'Use a different account',
                  style: KsnText.labelLg.variant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kv(String k, String v) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(k, style: KsnText.labelMd.variant),
      const SizedBox(width: 12),
      Flexible(
        child: Text(v, style: KsnText.labelLg, overflow: TextOverflow.ellipsis),
      ),
    ],
  );
}

class PasswordUpdatedScreen extends StatelessWidget {
  const PasswordUpdatedScreen({super.key});

  @override
  Widget build(BuildContext context) => KsnOverlay(
    onDismiss: () => context.go(kLoginRoute),
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _iconBadge(Icons.check_circle_outline),
          const SizedBox(height: 16),
          Text('Password updated', style: KsnText.headlineSm),
          const SizedBox(height: 8),
          Text(
            'Your KSN password has been reset. You can now sign in with your new password.',
            textAlign: TextAlign.center,
            style: KsnText.bodyMd.variant,
          ),
          const SizedBox(height: 24),
          KsnButton(
            label: 'Continue to Log In',
            onPressed: () => context.go(kLoginRoute),
          ),
        ],
      ),
    ),
  );
}
