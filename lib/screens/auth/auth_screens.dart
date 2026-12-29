import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/auth_controller.dart';
import '../../auth/auth_models.dart';
import '../../auth/auth_policy.dart';
import '../../auth/auth_service.dart';
import '../../data/mock_data.dart';
import '../../models/models.dart';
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

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();

  bool _obscure = true;
  bool _busy = false;
  String? _error;
  String _intent = 'home';

  /// Sign up and Log in are two modes of one screen, so toggling them never
  /// touches the route stack: back still leaves auth, and typed input survives.
  late bool _login = widget.initialLogin;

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
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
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
      final target = _safePostAuthTarget(widget.redirect) ?? homeFor(auth.role);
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
                const SizedBox(height: 12),
                KsnPasswordRequirements(
                  password: _password.text,
                  email: _email.text,
                  name: _name.text,
                ),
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
                label: 'Continue with Google',
                style: KsnButtonStyle.outlined,
                onPressed: () => showKsnToast(
                  context,
                  'Social sign-in is not available yet. Use email and password.',
                ),
              ),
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

// ───────────────────────── Verify email ─────────────────────────

class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key, this.initialEmail = '', this.notice});
  final String initialEmail;
  final String? notice;

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  late final TextEditingController _email = TextEditingController(
    text: widget.initialEmail,
  );
  Timer? _timer;
  int _cooldown = 0;
  bool _busy = false;
  String? _error;
  String? _sentMessage;

  @override
  void initState() {
    super.initState();
    _startCooldownIfEmail();
  }

  void _startCooldownIfEmail() {
    if (_email.text.trim().isEmpty) return;
    _timer?.cancel();
    _cooldown = 30;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        _cooldown = _cooldown > 0 ? _cooldown - 1 : 0;
      });
      if (_cooldown == 0) timer.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    super.dispose();
  }

  Future<void> _resend() async {
    if (_busy || _cooldown > 0) return;
    final cleanEmail = normalizeEmail(_email.text);
    final problem = emailError(cleanEmail);
    if (problem != null) {
      setState(() {
        _error = problem;
        _sentMessage = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _sentMessage = null;
    });
    try {
      await ref.read(authProvider.notifier).resendConfirmation(cleanEmail);
      if (!mounted) return;
      setState(() {
        _sentMessage =
            'Verification email sent to $cleanEmail. Open the link to activate your account.';
      });
      _startCooldownIfEmail();
    } catch (error) {
      if (mounted) setState(() => _error = authFailureMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(authProvider).role;
    final email = _email.text.trim();
    final linkExpired = widget.notice == 'link-expired';
    return KsnPage(
      title: 'Verify email',
      onBack: () => ksnPop(context, fallback: kAuthRoute),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          _iconBadge(Icons.mark_email_unread_outlined),
          const SizedBox(height: 20),
          Text('Check your inbox', style: KsnText.headlineMd),
          const SizedBox(height: 8),
          if (linkExpired) ...[
            const KsnNotice(
              message:
                  'This link is invalid or has expired. Request a new one.',
              tone: KsnNoticeTone.error,
            ),
            const SizedBox(height: 12),
          ],
          if (_error != null) ...[
            KsnNotice(message: _error!, tone: KsnNoticeTone.error),
            const SizedBox(height: 12),
          ],
          if (_sentMessage != null) ...[
            KsnNotice(message: _sentMessage!, tone: KsnNoticeTone.success),
            const SizedBox(height: 12),
          ],
          if (email.isNotEmpty)
            Text.rich(
              TextSpan(
                style: KsnText.bodyMd.variant,
                children: [
                  const TextSpan(
                    text: 'Account created. We sent a confirmation link to ',
                  ),
                  TextSpan(
                    text: email,
                    style: KsnText.bodyMd.weight(FontWeight.w600),
                  ),
                  const TextSpan(
                    text:
                        '. Open it on this device to activate your account, then sign in.',
                  ),
                ],
              ),
            )
          else ...[
            Text(
              'Enter your email address to resend the confirmation link.',
              style: KsnText.bodyMd.variant,
            ),
            const SizedBox(height: 16),
            KsnTextField(
              controller: _email,
              label: 'Email',
              hint: 'you@email.com',
              icon: Icons.mail_outline,
              keyboardType: TextInputType.emailAddress,
              onChanged: (_) => setState(() {}),
            ),
          ],
          const SizedBox(height: 24),
          KsnCard(
            color: KsnColors.surfaceLow,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.link_outlined,
                  size: 20,
                  color: KsnColors.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Open the link from your email',
                        style: KsnText.titleMd.copyWith(fontSize: 15),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'The confirmation link brings you back into the app and activates your account automatically.',
                        style: KsnText.labelMd.variant,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          KsnButton(
            label: _busy
                ? 'Sending…'
                : _cooldown > 0
                ? 'Resend email (${_cooldown}s)'
                : 'Resend email',
            style: KsnButtonStyle.outlined,
            onPressed: (_busy || _cooldown > 0) ? null : _resend,
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: TextButton(
                  onPressed: () => context.push(
                    Uri(
                      path: '/auth/resend-email',
                      queryParameters: email.isEmpty ? null : {'email': email},
                    ).toString(),
                  ),
                  child: Text(
                    'Resend options',
                    style: KsnText.labelMd.colored(KsnColors.primary),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: TextButton(
                  onPressed: () => context.go(kAuthRoute),
                  child: Text(
                    'Use a different email',
                    textAlign: TextAlign.right,
                    style: KsnText.labelMd.colored(KsnColors.primary),
                  ),
                ),
              ),
            ],
          ),
          Center(
            child: TextButton(
              onPressed: () => context.go(homeFor(role)),
              child: Text('Verify later', style: KsnText.labelLg.variant),
            ),
          ),
        ],
      ),
    );
  }
}

class ResendEmailScreen extends ConsumerStatefulWidget {
  const ResendEmailScreen({super.key, this.initialEmail = ''});
  final String initialEmail;

  @override
  ConsumerState<ResendEmailScreen> createState() => _ResendEmailScreenState();
}

class _ResendEmailScreenState extends ConsumerState<ResendEmailScreen> {
  late final TextEditingController _email = TextEditingController(
    text: widget.initialEmail,
  );
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy) return;
    final cleanEmail = normalizeEmail(_email.text);
    final problem = emailError(cleanEmail);
    if (problem != null) {
      setState(() {
        _error = problem;
        _sent = false;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _sent = false;
    });
    try {
      await ref.read(authProvider.notifier).resendConfirmation(cleanEmail);
      if (mounted) setState(() => _sent = true);
    } catch (error) {
      if (mounted) setState(() => _error = authFailureMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cleanEmail = normalizeEmail(_email.text);
    return KsnOverlay(
      onDismiss: () => ksnPop(context, fallback: kAuthRoute),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _iconBadge(Icons.mark_email_read_outlined),
                KsnIconButton(
                  Icons.close,
                  onTap: () => ksnPop(context, fallback: kAuthRoute),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Resend confirmation', style: KsnText.headlineSm),
            const SizedBox(height: 8),
            Text(
              'Enter the email you signed up with and we will send a fresh confirmation link.',
              style: KsnText.bodyMd.variant,
            ),
            const SizedBox(height: 16),
            if (_error != null) ...[
              KsnNotice(message: _error!, tone: KsnNoticeTone.error),
              const SizedBox(height: 12),
            ],
            if (_sent) ...[
              KsnNotice(
                message:
                    'Verification email sent to $cleanEmail. Open the link to activate your account.',
                tone: KsnNoticeTone.success,
              ),
              const SizedBox(height: 12),
            ],
            KsnTextField(
              controller: _email,
              label: 'Email',
              hint: 'you@email.com',
              icon: Icons.mail_outline,
              keyboardType: TextInputType.emailAddress,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            KsnButton(
              label: _busy ? 'Sending…' : 'Send confirmation email',
              icon: Icons.refresh,
              onPressed: _busy ? null : _send,
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: TextButton(
                    onPressed: () => context.go(kAuthRoute),
                    child: Text(
                      'Use a different email',
                      style: KsnText.labelMd.colored(KsnColors.primary),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: TextButton(
                    onPressed: () => context.go(kLoginRoute),
                    child: Text(
                      'Back to Log In',
                      textAlign: TextAlign.right,
                      style: KsnText.labelMd.variant,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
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
    final role = auth.role;
    final roleLabel = profile.role == UserRole.agent
        ? (profile.isActiveAgent ? 'Verified Agent' : 'Agent account')
        : 'Verified Buyer';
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
                          'Your email is confirmed. You are all set to browse verified land listings across Negros.',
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
                label: 'Continue to Home',
                onPressed: () {
                  ref.read(authProvider.notifier).consumeLanding();
                  context.go(homeFor(role));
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

// ───────────────────────── Password reset ─────────────────────────

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key, this.notice});
  final String? notice;

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _email = TextEditingController();
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final cleanEmail = normalizeEmail(_email.text);
    final problem = emailError(cleanEmail);
    if (problem != null) {
      setState(() {
        _error = problem;
        _sent = false;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authProvider.notifier).requestPasswordReset(cleanEmail);
      if (!mounted) return;
      setState(() => _sent = true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = authFailureMessage(error);
          _sent = false;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final linkExpired = widget.notice == 'link-expired';
    final cleanEmail = normalizeEmail(_email.text);
    return KsnPage(
      title: 'Reset password',
      onBack: () => ksnPop(context, fallback: kLoginRoute),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          Text('Recover your KSN account', style: KsnText.headlineMd),
          const SizedBox(height: 8),
          Text(
            'Enter the email linked to your account and we will send a secure link to choose a new password.',
            style: KsnText.bodyMd.variant,
          ),
          const SizedBox(height: 20),
          if (linkExpired) ...[
            const KsnNotice(
              message:
                  'This link is invalid or has expired. Request a new one.',
              tone: KsnNoticeTone.error,
            ),
            const SizedBox(height: 12),
          ],
          if (_error != null) ...[
            KsnNotice(message: _error!, tone: KsnNoticeTone.error),
            const SizedBox(height: 12),
          ],
          if (_sent) ...[
            KsnNotice(
              message:
                  'If an account exists for $cleanEmail, we sent a password reset link. Open it on this device to choose a new password.',
              tone: KsnNoticeTone.success,
            ),
            const SizedBox(height: 16),
            KsnButton(
              label: 'Back to Log In',
              onPressed: () => context.go(kLoginRoute),
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: () => setState(() => _sent = false),
                child: Text(
                  'Send another link',
                  style: KsnText.labelLg.variant,
                ),
              ),
            ),
          ] else ...[
            KsnTextField(
              key: const ValueKey('reset-email'),
              controller: _email,
              label: 'Email',
              hint: 'you@email.com',
              icon: Icons.mail_outline,
              keyboardType: TextInputType.emailAddress,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 24),
            KsnButton(
              label: _busy ? 'Sending…' : 'Send reset link',
              onPressed: _busy ? null : _submit,
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: () => context.go(kLoginRoute),
                child: Text('Back to Log In', style: KsnText.labelLg.variant),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final auth = ref.read(authProvider);
    final profile = auth.profile;
    final problem = newPasswordError(
      _password.text,
      email: profile?.email ?? '',
      name: profile?.name ?? '',
    );
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    if (_password.text != _confirm.text) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authProvider.notifier)
          .updatePasswordAfterReset(_password.text);
      if (!mounted) return;
      context.go('/auth/password-updated');
    } catch (error) {
      if (mounted) setState(() => _error = authFailureMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    try {
      await ref.read(authProvider.notifier).cancelPasswordReset();
    } catch (_) {}
    if (mounted) context.go(kLoginRoute);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    if (!auth.isRecovery) {
      return KsnPage(
        title: 'Reset password',
        onBack: () => ksnPop(context, fallback: kLoginRoute),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 24),
            _iconBadge(Icons.link_off),
            const SizedBox(height: 20),
            Text('Reset link expired', style: KsnText.headlineMd),
            const SizedBox(height: 8),
            Text(
              'This password reset link is invalid or has expired. Request a new link to continue.',
              style: KsnText.bodyMd.variant,
            ),
            const SizedBox(height: 24),
            KsnButton(
              label: 'Request a new link',
              onPressed: () => context.go('/auth/forgot-password'),
            ),
            const SizedBox(height: 8),
            KsnButton(
              label: 'Back to sign in',
              style: KsnButtonStyle.outlined,
              onPressed: () => context.go(kLoginRoute),
            ),
          ],
        ),
      );
    }
    final profile = auth.profile;
    return KsnPage(
      title: 'Choose a new password',
      onBack: _cancel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          Text('Set a new password', style: KsnText.headlineMd),
          const SizedBox(height: 8),
          Text(
            'Your reset session is active. Choose a new password for ${profile?.email ?? 'your account'} and then sign in again.',
            style: KsnText.bodyMd.variant,
          ),
          const SizedBox(height: 20),
          if (_error != null) ...[
            KsnNotice(message: _error!, tone: KsnNoticeTone.error),
            const SizedBox(height: 12),
          ],
          KsnTextField(
            key: const ValueKey('new-password'),
            controller: _password,
            label: 'New password',
            hint: '••••••••',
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
          const SizedBox(height: 12),
          KsnPasswordRequirements(
            password: _password.text,
            email: profile?.email ?? '',
            name: profile?.name ?? '',
          ),
          const SizedBox(height: 16),
          KsnTextField(
            key: const ValueKey('confirm-password'),
            controller: _confirm,
            label: 'Confirm new password',
            hint: '••••••••',
            icon: Icons.lock_outline,
            obscure: _obscure,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 24),
          KsnButton(
            label: _busy ? 'Updating…' : 'Update password',
            onPressed: _busy ? null : _submit,
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: _busy ? null : _cancel,
              child: Text('Cancel and sign in', style: KsnText.labelLg.variant),
            ),
          ),
        ],
      ),
    );
  }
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
