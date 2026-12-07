import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/mock_data.dart';
import '../../models/models.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_overlay.dart';
import '../../widgets/ksn_widgets.dart';

String homeFor(UserRole r) => r == UserRole.agent ? '/agent/dashboard' : '/buyer/home';

// ───────────────────────── Splash ─────────────────────────

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  Timer? _timer;
  late final AnimationController _entrance;
  late final Animation<double> _logoOpacity;
  late final Animation<double> _logoScale;
  late final Animation<double> _textOpacity;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _logoOpacity = _entrance.drive(
      CurveTween(curve: const Interval(0, 2 / 3, curve: Curves.easeOut)),
    );
    _logoScale = Tween<double>(begin: .94, end: 1).animate(_logoOpacity);
    _textOpacity = _entrance.drive(
      CurveTween(curve: const Interval(2 / 9, 1, curve: Curves.easeOut)),
    );
    _entrance.forward();
    _timer = Timer(const Duration(seconds: 5), () {
      if (mounted) context.go('/onboarding/browse');
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _entrance.value = 1;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: KsnColors.primary,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 64).clamp(
                    0.0,
                    double.infinity,
                  ),
                ),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                      Expanded(
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FadeTransition(
                                opacity: _logoOpacity,
                                child: ScaleTransition(
                                  scale: _logoScale,
                                  child: Container(
                                    width: 112,
                                    height: 112,
                                    decoration: BoxDecoration(
                                      color: KsnColors.primary,
                                      borderRadius: BorderRadius.circular(
                                        KsnRadius.xl,
                                      ),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: .2,
                                        ),
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: .2,
                                          ),
                                          blurRadius: 15,
                                          offset: const Offset(0, 10),
                                        ),
                                      ],
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: Padding(
                                      padding: const EdgeInsets.all(5),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(
                                          KsnRadius.xl - 5,
                                        ),
                                        child: Transform.scale(
                                          scale: 1.42,
                                          child: Image.asset(
                                            Assets.logo,
                                            fit: BoxFit.cover,
                                            excludeFromSemantics: true,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 20),
                              FadeTransition(
                                opacity: _textOpacity,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Kogihan Sa Negros',
                                      style: KsnText.displayMobile.onPrimary,
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Find your place in Negros.',
                                      style: KsnText.bodyLg.colored(
                                        Colors.white.withValues(alpha: .9),
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Column(children: [
                        TextButton(
                          onPressed: () => context.go('/onboarding/browse'),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: Colors.white.withValues(alpha: .15),
                            minimumSize: const Size(48, 48),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(KsnRadius.full),
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: .25),
                              ),
                            ),
                          ),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Flexible(
                              child: Text(
                                'Get started',
                                style: KsnText.labelLg.onPrimary,
                                textAlign: TextAlign.center,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(Icons.arrow_forward, size: 20),
                          ]),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.location_on_outlined,
                              size: 20,
                              color: KsnColors.secondaryContainer,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Negros Island, Philippines',
                                style: KsnText.labelMd.colored(
                                  Colors.white.withValues(alpha: .8),
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                        ),
                      ]),
                    ],
                  ),
                ),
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
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Row(children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(color: KsnColors.primary, borderRadius: BorderRadius.circular(KsnRadius.sm)),
                    child: const Icon(Icons.landscape_outlined, size: 20, color: Colors.white),
                  ),
                  const SizedBox(width: 8),
                  Text('KSN', style: KsnText.labelLg.colored(KsnColors.primary)),
                ]),
                TextButton(
                  onPressed: () => context.go('/auth'),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(KsnRadius.md)),
                  ),
                  child: Text('Skip', style: KsnText.labelLg.variant),
                ),
              ]),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Container(
                    decoration: BoxDecoration(
                      color: KsnColors.surfaceLow,
                      borderRadius: BorderRadius.circular(KsnRadius.lg),
                      border: Border.all(color: KsnColors.outlineVariant),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: AspectRatio(
                      aspectRatio: 4 / 3,
                      child: Stack(fit: StackFit.expand, children: [
                        Image.asset(mapStep ? Assets.mapIllustration : Assets.aerial, fit: BoxFit.cover),
                        Positioned(
                          left: 12,
                          bottom: 12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: .95),
                              borderRadius: BorderRadius.circular(KsnRadius.full),
                              border: Border.all(color: KsnColors.outlineVariant),
                            ),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(mapStep ? Icons.map_outlined : Icons.verified, size: 14, color: KsnColors.primary),
                              const SizedBox(width: 4),
                              Text(mapStep ? 'Interactive lot boundaries' : 'Negros Occidental & Oriental',
                                  style: KsnText.labelSm),
                            ]),
                          ),
                        ),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(mapStep ? 'See lots on the map' : 'Browse land across Negros',
                          style: KsnText.displayMobile),
                      const SizedBox(height: 12),
                      Text(
                        mapStep
                            ? 'Compare exact locations, road access, and nearby towns across Negros before you schedule a site visit.'
                            : 'Discover verified farm lots, residential parcels, and coastal properties from Bacolod to Dumaguete.',
                        style: KsnText.bodyLg.variant,
                      ),
                    ]),
                  ),
                ]),
              ),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                _dot(!mapStep),
                const SizedBox(width: 8),
                _dot(mapStep),
              ]),
              const SizedBox(height: 20),
              KsnButton(
                label: mapStep ? 'Get started' : 'Next',
                trailingIcon: Icons.arrow_forward,
                onPressed: () => context.go(mapStep ? '/auth' : '/onboarding/map'),
              ),
            ]),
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
  const AuthScreen({super.key, required this.login});
  final bool login;
  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(roleProvider);
    final login = widget.login;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(color: KsnColors.primary, borderRadius: BorderRadius.circular(KsnRadius.sm)),
                child: const Icon(Icons.landscape_outlined, size: 20, color: Colors.white),
              ),
              const SizedBox(width: 8),
              Text('Kogihan Sa Negros', style: KsnText.labelLg.colored(KsnColors.primary)),
            ]),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: KsnColors.surfaceContainer, borderRadius: BorderRadius.circular(KsnRadius.md)),
              child: Row(children: [
                _seg('Sign up', !login, () => context.go('/auth')),
                _seg('Log in', login, () => context.go('/auth/login')),
              ]),
            ),
            const SizedBox(height: 24),
            Text(login ? 'Welcome back' : 'Create your account', style: KsnText.headlineMd),
            const SizedBox(height: 4),
            Text(
              login ? 'Log in to view saved lots and inquiries.' : 'Join buyers and landowners across Negros Island.',
              style: KsnText.bodyMd.variant,
            ),
            const SizedBox(height: 24),
            Text(login ? 'Log in as' : 'I am joining as', style: KsnText.labelMd.variant),
            const SizedBox(height: 8),
            _RoleCard(
              icon: Icons.search,
              label: "I'm looking for land/ Property For Sale",
              selected: role == UserRole.buyer,
              onTap: () => ref.read(roleProvider.notifier).set(UserRole.buyer),
            ),
            const SizedBox(height: 6),
            _RoleCard(
              icon: Icons.real_estate_agent_outlined,
              label: "I'm an agent / owner",
              selected: role == UserRole.agent,
              onTap: () => ref.read(roleProvider.notifier).set(UserRole.agent),
            ),
            const SizedBox(height: 20),
            const KsnTextField(
              label: 'Email',
              hint: 'maria@negrosland.ph',
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 16),
            if (!login) ...[
              const KsnTextField(
                label: 'Phone',
                hint: '+63 917 555 0148',
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 16),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Password', style: KsnText.labelMd.variant),
                if (login)
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: Size.zero,
                      padding: EdgeInsets.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => context.push('/auth/forgot-password'),
                    child: Text(
                      'Forgot password?',
                      style: KsnText.labelMd.colored(KsnColors.primary),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            KsnTextField(
              hint: '••••••••',
              icon: Icons.lock_outline,
              obscure: _obscure,
              suffix: IconButton(
                icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    size: 20, color: KsnColors.onSurfaceVariant),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            const SizedBox(height: 4),
            KsnButton(
              label: login ? 'Log in' : 'Create account',
              onPressed: () => login ? context.go(homeFor(role)) : context.push('/auth/verify-email'),
            ),
            const SizedBox(height: 16),
            Row(children: [
              const Expanded(child: KsnDivider()),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('or', style: KsnText.labelMd.variant)),
              const Expanded(child: KsnDivider()),
            ]),
            const SizedBox(height: 16),
            KsnButton(
              label: 'Continue with Google',
              style: KsnButtonStyle.outlined,
              icon: Icons.g_mobiledata,
              onPressed: () => context.push('/auth/google-picker'),
            ),
          ]),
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
            child: Text(label,
                textAlign: TextAlign.center,
                style: KsnText.labelLg.colored(active ? KsnColors.primary : KsnColors.onSurfaceVariant)),
          ),
        ),
      );
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({required this.icon, required this.label, required this.selected, required this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: KsnMotion.state,
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: selected
                ? KsnColors.primaryContainer.withValues(alpha: .35)
                : KsnColors.surface,
            borderRadius: BorderRadius.circular(KsnRadius.md),
            border: Border.all(
              color: selected ? KsnColors.primary : KsnColors.outlineVariant,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected
                      ? KsnColors.primary
                      : KsnColors.secondaryContainer,
                  borderRadius: BorderRadius.circular(KsnRadius.sm),
                ),
                child: Icon(
                  icon,
                  size: 16,
                  color: selected
                      ? KsnColors.onPrimary
                      : KsnColors.onSecondaryContainer,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: KsnText.labelMd.colored(
                    selected ? KsnColors.primary : KsnColors.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

// ───────────────────────── Google account picker ─────────────────────────

class GooglePickerScreen extends ConsumerWidget {
  const GooglePickerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void pick(UserRole r) {
      ref.read(roleProvider.notifier).set(r);
      context.go(homeFor(r));
    }

    return KsnOverlay(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: KsnColors.outlineVariant)),
              child: Text('G', style: KsnText.labelLg.colored(const Color(0xFF4285F4))),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Choose an account', style: KsnText.headlineSm),
                Text('to continue to Kogihan Sa Negros', style: KsnText.bodyMd.variant),
              ]),
            ),
            KsnIconButton(Icons.close, onTap: () => context.pop()),
          ]),
          const SizedBox(height: 16),
          _account('JD', 'Juan Dela Cruz', 'juan.delacruz@gmail.com', () => pick(UserRole.buyer)),
          const KsnDivider(),
          _account('CM', 'Clarisse Mendoza', 'clarisse.mendoza@gmail.com', () => pick(UserRole.agent)),
          const KsnDivider(),
          InkWell(
            onTap: () => showKsnToast(context, 'Enter a Google email to continue'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(children: [
                const SizedBox(width: 40, child: Icon(Icons.person_add_alt, size: 22, color: KsnColors.onSurfaceVariant)),
                const SizedBox(width: 12),
                Text('Use another account', style: KsnText.titleMd.copyWith(fontSize: 15)),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Text('To continue, Google will share your name, email address, and profile picture with Kogihan Sa Negros.',
              style: KsnText.labelSm.variant),
        ]),
      ),
    );
  }

  Widget _account(String initials, String name, String email, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(children: [
            KsnAvatar(initials: initials, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: KsnText.titleMd.copyWith(fontSize: 15)),
                Text(email, style: KsnText.labelMd.variant),
              ]),
            ),
            const Icon(Icons.chevron_right, color: KsnColors.onSurfaceVariant),
          ]),
        ),
      );
}

// ───────────────────────── Verify email ─────────────────────────

class VerifyEmailScreen extends ConsumerWidget {
  const VerifyEmailScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(roleProvider);
    return KsnPage(
      title: 'Verify email',
      onBack: () => context.go('/auth'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SizedBox(height: 16),
        _iconBadge(Icons.mark_email_unread_outlined),
        const SizedBox(height: 20),
        Text('Check your inbox', style: KsnText.headlineMd),
        const SizedBox(height: 8),
        Text.rich(TextSpan(style: KsnText.bodyMd.variant, children: [
          const TextSpan(text: 'We sent a 6-digit code and confirmation link to '),
          TextSpan(text: 'maria@negrosland.ph', style: KsnText.bodyMd.weight(FontWeight.w600)),
          const TextSpan(text: '.'),
        ])),
        const SizedBox(height: 24),
        Text('Enter 6-digit code', style: KsnText.labelMd.variant),
        const SizedBox(height: 8),
        const KsnOtpField(),
        const SizedBox(height: 20),
        KsnButton(label: 'Verify & continue', onPressed: () => context.go('/auth/account-verified')),
        const SizedBox(height: 20),
        KsnCard(
          color: KsnColors.surfaceLow,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.mail_outline, size: 20, color: KsnColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Or tap the link in your email', style: KsnText.titleMd.copyWith(fontSize: 15)),
                const SizedBox(height: 2),
                Text('Opening the confirmation link from your inbox verifies your account automatically.',
                    style: KsnText.labelMd.variant),
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: () => context.go('/auth/account-verified'),
                  child: Text('Simulate link tap', style: KsnText.labelMd.colored(KsnColors.primary)),
                ),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          TextButton(
            onPressed: () => context.push('/auth/resend-email'),
            child: Text('Resend email', style: KsnText.labelMd.colored(KsnColors.primary)),
          ),
          TextButton(
            onPressed: () => context.go('/auth'),
            child: Text('Use a different email', style: KsnText.labelMd.colored(KsnColors.primary)),
          ),
        ]),
        Center(
          child: TextButton(
            onPressed: () => context.go(homeFor(role)),
            child: Text('Verify later', style: KsnText.labelLg.variant),
          ),
        ),
      ]),
    );
  }
}

Widget _iconBadge(IconData icon) => Container(
      width: 64,
      height: 64,
      decoration: const BoxDecoration(color: KsnColors.primaryContainer, shape: BoxShape.circle),
      child: Icon(icon, size: 32, color: KsnColors.onPrimaryContainer),
    );

/// Countdown label such as "Resend again (59s)".
class _Countdown extends StatefulWidget {
  const _Countdown({required this.builder});
  final Widget Function(int seconds) builder;
  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> {
  int _s = 59;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_s > 0 && mounted) setState(() => _s--);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_s);
}

String _mmss(int s) => '00:${s.toString().padLeft(2, '0')}';

class ResendEmailScreen extends StatelessWidget {
  const ResendEmailScreen({super.key});

  @override
  Widget build(BuildContext context) => KsnOverlay(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: _Countdown(
            builder: (s) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                _iconBadge(Icons.mark_email_read_outlined),
                KsnIconButton(Icons.close, onTap: () => context.pop()),
              ]),
              const SizedBox(height: 16),
              Text('Verification email sent', style: KsnText.headlineSm),
              const SizedBox(height: 8),
              Text.rich(TextSpan(style: KsnText.bodyMd.variant, children: [
                const TextSpan(text: 'We sent a fresh 6-digit code and confirmation link to '),
                TextSpan(text: 'maria@negrosland.ph', style: KsnText.bodyMd.weight(FontWeight.w600)),
                const TextSpan(text: '.'),
              ])),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(color: KsnColors.surfaceLow, borderRadius: BorderRadius.circular(KsnRadius.md)),
                child: Row(children: [
                  const Icon(Icons.timer_outlined, size: 18, color: KsnColors.onSurfaceVariant),
                  const SizedBox(width: 8),
                  Text('Next resend available in', style: KsnText.labelMd.variant),
                  const Spacer(),
                  Text(_mmss(s), style: KsnText.labelLg.tabular.colored(KsnColors.primary)),
                ]),
              ),
              const SizedBox(height: 16),
              KsnButton(label: 'Enter 6-digit code', onPressed: () => context.pop()),
              const SizedBox(height: 8),
              KsnButton(
                label: s > 0 ? 'Resend again (${s}s)' : 'Resend again',
                icon: Icons.refresh,
                style: KsnButtonStyle.outlined,
                onPressed: s > 0 ? null : () => showKsnToast(context, 'Verification email sent'),
              ),
              const SizedBox(height: 4),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                TextButton(
                  onPressed: () => context.go('/auth'),
                  child: Text('Use a different email', style: KsnText.labelMd.colored(KsnColors.primary)),
                ),
                TextButton(
                  onPressed: () => context.go('/auth/login'),
                  child: Text('Back to Log In', style: KsnText.labelMd.variant),
                ),
              ]),
            ]),
          ),
        ),
      );
}

class AccountVerifiedScreen extends ConsumerWidget {
  const AccountVerifiedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(roleProvider);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            Row(children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(color: KsnColors.primary, borderRadius: BorderRadius.circular(KsnRadius.sm)),
                child: const Icon(Icons.landscape_outlined, size: 20, color: Colors.white),
              ),
              const SizedBox(width: 8),
              Text('Kogihan Sa Negros', style: KsnText.labelLg.colored(KsnColors.primary)),
            ]),
            Expanded(
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  _iconBadge(Icons.verified_user_outlined),
                  const SizedBox(height: 20),
                  Text('Account verified', style: KsnText.headlineMd),
                  const SizedBox(height: 8),
                  Text('Your email is confirmed. You are all set to browse verified land listings across Negros.',
                      textAlign: TextAlign.center, style: KsnText.bodyMd.variant),
                  const SizedBox(height: 24),
                  KsnCard(
                    color: KsnColors.surfaceLow,
                    child: Column(children: [
                      _kv('Email', 'maria@negrosland.ph'),
                      const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: KsnDivider()),
                      _kv('Account role', role == UserRole.agent ? 'Verified Agent' : 'Verified Buyer'),
                      const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: KsnDivider()),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Text('Status', style: KsnText.labelMd.variant),
                        const Row(children: [
                          Icon(Icons.check_circle, size: 18, color: KsnColors.primary),
                          SizedBox(width: 4),
                          Text('Confirmed'),
                        ]),
                      ]),
                    ]),
                  ),
                ]),
              ),
            ),
            KsnButton(label: 'Continue to Home', onPressed: () => context.go(homeFor(role))),
            TextButton(
              onPressed: () => context.go('/auth/login'),
              child: Text('Back to Log In', style: KsnText.labelLg.variant),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _kv(String k, String v) => Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(k, style: KsnText.labelMd.variant),
        Flexible(child: Text(v, style: KsnText.labelLg, overflow: TextOverflow.ellipsis)),
      ]);
}

// ───────────────────────── Password reset ─────────────────────────

class ForgotPasswordScreen extends StatelessWidget {
  const ForgotPasswordScreen({super.key});

  @override
  Widget build(BuildContext context) => KsnPage(
        title: 'Reset password',
        onBack: () => context.go('/auth/login'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 16),
          Text('Recover your KSN account', style: KsnText.headlineMd),
          const SizedBox(height: 8),
          Text('Enter your registered email or Philippine mobile number to receive a 6-digit verification code.',
              style: KsnText.bodyMd.variant),
          const SizedBox(height: 24),
          const KsnTextField(label: 'Email or mobile number', hint: 'maria@negrosland.ph', icon: Icons.mail_outline),
          const SizedBox(height: 24),
          KsnButton(label: 'Send 6-digit OTP', onPressed: () => context.push('/auth/reset-otp')),
        ]),
      );
}

class ResetOtpScreen extends StatefulWidget {
  const ResetOtpScreen({super.key});
  @override
  State<ResetOtpScreen> createState() => _ResetOtpScreenState();
}

class _ResetOtpScreenState extends State<ResetOtpScreen> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) => KsnPage(
        title: 'Verify & set password',
        subtitle: 'Step 2 of 2',
        child: _Countdown(
          builder: (s) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 16),
            KsnCard(
              color: KsnColors.surfaceLow,
              child: Row(children: [
                const Icon(Icons.mark_email_read_outlined, size: 20, color: KsnColors.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('6-digit code sent to', style: KsnText.labelSm.variant),
                    Text('maria@negrosland.ph', style: KsnText.labelLg),
                  ]),
                ),
                GestureDetector(
                  onTap: () => context.pop(),
                  child: Text('Change', style: KsnText.labelMd.colored(KsnColors.primary)),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            Row(children: [
              const Icon(Icons.timer_outlined, size: 18, color: KsnColors.onSurfaceVariant),
              const SizedBox(width: 6),
              Text('Resend available in ', style: KsnText.labelMd.variant),
              Text(_mmss(s), style: KsnText.labelMd.tabular.colored(KsnColors.primary)),
            ]),
            const SizedBox(height: 20),
            Text('6-digit OTP code', style: KsnText.labelMd.variant),
            const SizedBox(height: 8),
            const KsnOtpField(),
            const SizedBox(height: 16),
            KsnTextField(
              label: 'New password',
              hint: '••••••••',
              icon: Icons.lock_outline,
              obscure: _obscure,
              suffix: IconButton(
                icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            const SizedBox(height: 16),
            const KsnTextField(label: 'Confirm new password', hint: '••••••••', icon: Icons.lock_outline, obscure: true),
            const SizedBox(height: 24),
            KsnButton(label: 'Update password', onPressed: () => context.go('/auth/password-updated')),
            const SizedBox(height: 8),
            Center(
              child: TextButton.icon(
                onPressed: s > 0 ? null : () => showKsnToast(context, 'New code sent'),
                icon: const Icon(Icons.refresh, size: 18),
                label: Text(s > 0 ? 'Resend code (${s}s)' : 'Resend code', style: KsnText.labelMd),
              ),
            ),
          ]),
        ),
      );
}

class PasswordUpdatedScreen extends StatelessWidget {
  const PasswordUpdatedScreen({super.key});

  @override
  Widget build(BuildContext context) => KsnOverlay(
        onDismiss: () => context.go('/auth/login'),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _iconBadge(Icons.check_circle_outline),
            const SizedBox(height: 16),
            Text('Password updated', style: KsnText.headlineSm),
            const SizedBox(height: 8),
            Text('Your KSN password has been reset. You can now sign in with your new password.',
                textAlign: TextAlign.center, style: KsnText.bodyMd.variant),
            const SizedBox(height: 24),
            KsnButton(label: 'Continue to Log In', onPressed: () => context.go('/auth/login')),
          ]),
        ),
      );
}
