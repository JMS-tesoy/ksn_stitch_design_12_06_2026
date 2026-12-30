import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/auth_controller.dart';
import '../../auth/auth_policy.dart';
import '../../auth/auth_service.dart';
import '../../router/navigation.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_overlay.dart';
import '../../widgets/ksn_widgets.dart';
import '../../widgets/password_strength.dart';

const int _resendCooldownSeconds = 59;

String _clockLabel(int seconds) => '00:${seconds.toString().padLeft(2, '0')}';

String _verifyRoute(String email) {
  final clean = normalizeEmail(email);
  if (clean.isEmpty) return '/auth/verify-email';
  return Uri(
    path: '/auth/verify-email',
    queryParameters: {'email': clean},
  ).toString();
}

mixin _ResendCooldown<T extends StatefulWidget> on State<T> {
  Timer? _cooldownTimer;
  int _cooldown = 0;
  int get cooldown => _cooldown;
  bool get coolingDown => _cooldown > 0;

  void startCooldown() {
    _cooldownTimer?.cancel();
    _cooldown = _resendCooldownSeconds;
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _cooldown = _cooldown > 0 ? _cooldown - 1 : 0;
      });
      if (_cooldown == 0) timer.cancel();
    });
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    super.dispose();
  }
}

Widget _recoveryIconBadge(IconData icon) => Container(
  width: 48,
  height: 48,
  decoration: const BoxDecoration(
    color: KsnColors.primaryContainer,
    shape: BoxShape.circle,
  ),
  child: Icon(icon, size: 24, color: KsnColors.onPrimaryContainer),
);

Widget _countdownBar({
  required String label,
  required String clock,
  Key? clockKey,
}) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
  decoration: BoxDecoration(
    color: KsnColors.surfaceLow,
    borderRadius: BorderRadius.circular(KsnRadius.lg),
    border: Border.all(color: KsnColors.outlineVariant),
  ),
  child: Row(
    children: [
      const Icon(Icons.timer_outlined, size: 20, color: KsnColors.primary),
      const SizedBox(width: 8),
      Expanded(child: Text(label, style: KsnText.bodyMd.variant)),
      Text(
        clock,
        key: clockKey,
        style: KsnText.titleMd.colored(KsnColors.primary).tabular,
      ),
    ],
  ),
);

// ───────────────────────── Verify email (A7) ─────────────────────────

class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key, this.initialEmail = '', this.notice});
  final String initialEmail;
  final String? notice;

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen>
    with _ResendCooldown {
  late final TextEditingController _email = TextEditingController(
    text: widget.initialEmail,
  );
  bool _busy = false;
  String? _error;
  String? _sentMessage;

  @override
  void initState() {
    super.initState();
    if (normalizeEmail(_email.text).isNotEmpty) startCooldown();
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  bool _validateEmail() {
    final cleanEmail = normalizeEmail(_email.text);
    final problem = emailError(cleanEmail);
    if (problem != null) {
      setState(() {
        _error = problem;
        _sentMessage = null;
      });
      return false;
    }
    return true;
  }

  Future<void> _resend() async {
    if (_busy || coolingDown) return;
    if (!_validateEmail()) return;
    final cleanEmail = normalizeEmail(_email.text);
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
      startCooldown();
    } catch (error) {
      if (mounted) setState(() => _error = authFailureMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openResendOptions() {
    if (!_validateEmail()) return;
    final cleanEmail = normalizeEmail(_email.text);
    context.push(
      Uri(
        path: '/auth/resend-email',
        queryParameters: {'email': cleanEmail},
      ).toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(authProvider).role;
    final email = normalizeEmail(_email.text);
    final linkExpired = widget.notice == 'link-expired';
    return KsnPage(
      title: 'Verify email',
      onBack: () => ksnPop(context, fallback: kAuthRoute),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          _recoveryIconBadge(Icons.mark_email_unread_outlined),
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
                  const TextSpan(text: 'We sent a confirmation link to '),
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
              key: const ValueKey('verify-email'),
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
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.mail_outline,
                      size: 20,
                      color: KsnColors.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Or tap the link in your email',
                            style: KsnText.titleMd,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Opening the confirmation link from your inbox verifies your account automatically.',
                            style: KsnText.bodyMd.variant,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: KsnButton(
                        key: const ValueKey('verify-resend-options'),
                        label: 'Resend options',
                        style: KsnButtonStyle.outlined,
                        height: 44,
                        onPressed: _busy ? null : _openResendOptions,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: KsnButton(
                        key: const ValueKey('verify-resend-email'),
                        label: _busy
                            ? 'Sending…'
                            : coolingDown
                            ? 'Resend (${cooldown}s)'
                            : 'Resend email',
                        style: KsnButtonStyle.outlined,
                        height: 44,
                        onPressed: (_busy || coolingDown) ? null : _resend,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: TextButton(
                  onPressed: () => context.go(kAuthRoute),
                  child: Text(
                    'Use a different email',
                    style: KsnText.labelMd.variant,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: TextButton(
                  onPressed: () => context.go(homeFor(role)),
                  child: Text(
                    'Verify later',
                    textAlign: TextAlign.right,
                    style: KsnText.labelMd.colored(KsnColors.primary),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Resend email (A10) ─────────────────────────

class ResendEmailScreen extends ConsumerStatefulWidget {
  const ResendEmailScreen({super.key, this.initialEmail = ''});
  final String initialEmail;

  @override
  ConsumerState<ResendEmailScreen> createState() => _ResendEmailScreenState();
}

class _ResendEmailScreenState extends ConsumerState<ResendEmailScreen>
    with _ResendCooldown {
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

  String _destinationFor(String email) => _verifyRoute(email);

  void _close() => ksnPop(context, fallback: _destinationFor(_email.text));

  Future<void> _send() async {
    if (_busy || (_sent && coolingDown)) return;
    final cleanEmail = normalizeEmail(_email.text);
    final problem = emailError(cleanEmail);
    if (problem != null) {
      setState(() {
        _error = problem;
        if (!_sent) _sent = false;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authProvider.notifier).resendConfirmation(cleanEmail);
      if (!mounted) return;
      setState(() => _sent = true);
      startCooldown();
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
      onDismiss: _close,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: _sent ? _buildSent(cleanEmail) : _buildForm(cleanEmail),
      ),
    );
  }

  Widget _buildSent(String cleanEmail) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _recoveryIconBadge(Icons.mark_email_read_outlined),
          KsnIconButton(
            Icons.close,
            key: const ValueKey('resend-close'),
            onTap: _close,
          ),
        ],
      ),
      const SizedBox(height: 16),
      Text('Verification email sent', style: KsnText.headlineSm),
      const SizedBox(height: 8),
      Text.rich(
        TextSpan(
          style: KsnText.bodyMd.variant,
          children: [
            const TextSpan(text: 'We sent a fresh confirmation link to '),
            TextSpan(
              text: cleanEmail,
              style: KsnText.bodyMd.weight(FontWeight.w600),
            ),
            const TextSpan(text: '.'),
          ],
        ),
      ),
      if (_error != null) ...[
        const SizedBox(height: 12),
        KsnNotice(message: _error!, tone: KsnNoticeTone.error),
      ],
      const SizedBox(height: 20),
      _countdownBar(
        label: coolingDown ? 'Next resend available in' : 'Ready to resend',
        clock: _clockLabel(cooldown),
        clockKey: const ValueKey('resend-countdown-clock'),
      ),
      const SizedBox(height: 20),
      KsnButton(
        key: const ValueKey('resend-back-to-verify'),
        label: 'Back to verify email',
        onPressed: _close,
      ),
      const SizedBox(height: 8),
      KsnButton(
        key: const ValueKey('resend-again'),
        label: _busy
            ? 'Sending…'
            : coolingDown
            ? 'Resend again (${cooldown}s)'
            : 'Resend verification email',
        style: KsnButtonStyle.outlined,
        icon: Icons.refresh,
        onPressed: (_busy || coolingDown) ? null : _send,
      ),
      const SizedBox(height: 16),
      const KsnDivider(),
      const SizedBox(height: 8),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: TextButton(
              onPressed: () => context.go(kAuthRoute),
              child: Text(
                'Use a different email',
                style: KsnText.labelMd.variant,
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
                style: KsnText.labelMd.colored(KsnColors.primary),
              ),
            ),
          ),
        ],
      ),
    ],
  );

  Widget _buildForm(String cleanEmail) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _recoveryIconBadge(Icons.mark_email_read_outlined),
          KsnIconButton(
            Icons.close,
            key: const ValueKey('resend-close'),
            onTap: _close,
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
      KsnTextField(
        key: const ValueKey('resend-email'),
        controller: _email,
        label: 'Email',
        hint: 'you@email.com',
        icon: Icons.mail_outline,
        keyboardType: TextInputType.emailAddress,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 16),
      KsnButton(
        key: const ValueKey('resend-send'),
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
                style: KsnText.labelMd.variant,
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
                style: KsnText.labelMd.colored(KsnColors.primary),
              ),
            ),
          ),
        ],
      ),
    ],
  );
}

// ───────────────────────── Reset password request (A11) ───────────────────

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key, this.notice});
  final String? notice;

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen>
    with _ResendCooldown {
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
    if (_busy || (_sent && coolingDown)) return;
    final cleanEmail = normalizeEmail(_email.text);
    final problem = emailError(cleanEmail);
    if (problem != null) {
      setState(() {
        _error = problem;
        if (!_sent) _sent = false;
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
      startCooldown();
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = authFailureMessage(error);
          if (!_sent) _sent = false;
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
          Text('Recover your KSN account', style: KsnText.titleMd),
          const SizedBox(height: 4),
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
            const SizedBox(height: 12),
            _countdownBar(
              label: coolingDown
                  ? 'Next reset link available in'
                  : 'Ready to resend',
              clock: _clockLabel(cooldown),
              clockKey: const ValueKey('reset-sent-countdown-clock'),
            ),
            const SizedBox(height: 16),
            KsnButton(
              label: 'Back to Log In',
              onPressed: () => context.go(kLoginRoute),
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                key: const ValueKey('reset-send-another'),
                onPressed: (_busy || coolingDown) ? null : _submit,
                child: Text(
                  _busy
                      ? 'Sending…'
                      : coolingDown
                      ? 'Send another link (${cooldown}s)'
                      : 'Send another link',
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
              key: const ValueKey('reset-send'),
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

// ───────────────────────── Verify & set password (A12) ───────────────────

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen>
    with _ResendCooldown {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  bool _resending = false;
  String? _error;
  String? _resendNotice;

  @override
  void initState() {
    super.initState();
    if (ref.read(authProvider).isRecovery) startCooldown();
  }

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
      _resendNotice = null;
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

  Future<void> _changeEmail() async {
    if (_busy || _resending) return;
    try {
      await ref.read(authProvider.notifier).cancelPasswordReset();
    } catch (_) {}
    if (mounted) context.go('/auth/forgot-password');
  }

  Future<void> _resendLink() async {
    if (_resending || coolingDown) return;
    final email = normalizeEmail(ref.read(authProvider).profile?.email ?? '');
    if (emailError(email) != null) {
      setState(() {
        _error = 'Sign in again to request a new reset link.';
        _resendNotice = null;
      });
      return;
    }
    setState(() {
      _resending = true;
      _error = null;
      _resendNotice = null;
    });
    try {
      await ref.read(authProvider.notifier).requestPasswordReset(email);
      if (!mounted) return;
      setState(() {
        _resendNotice =
            'Password reset link sent to $email. Open the newest link on this device.';
      });
      startCooldown();
    } catch (error) {
      if (mounted) setState(() => _error = authFailureMessage(error));
    } finally {
      if (mounted) setState(() => _resending = false);
    }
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
            _recoveryIconBadge(Icons.link_off),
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
    final email = profile?.email ?? '';
    return KsnPage(
      title: 'Verify & set password',
      trailing: Text('Step 2 of 2', style: KsnText.labelMd.variant),
      onBack: _cancel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          KsnCard(
            color: KsnColors.surfaceLow,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                _recoveryIconBadge(Icons.mark_email_read_outlined),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Recovery link verified', style: KsnText.labelMd),
                      const SizedBox(height: 2),
                      Text(
                        email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KsnText.bodyMd.variant,
                      ),
                    ],
                  ),
                ),
                TextButton(
                  key: const ValueKey('reset-change-email'),
                  onPressed: (_busy || _resending) ? null : _changeEmail,
                  child: Text(
                    'Change',
                    style: KsnText.labelMd.colored(KsnColors.primary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _countdownBar(
            label: coolingDown ? 'Next resend available in' : 'Ready to resend',
            clock: _clockLabel(cooldown),
            clockKey: const ValueKey('reset-countdown-clock'),
          ),
          const SizedBox(height: 20),
          Text('Set a new password', style: KsnText.headlineMd),
          const SizedBox(height: 8),
          Text(
            'Your reset link is verified. Choose a new password for ${email.isEmpty ? 'your account' : email} and then sign in again.',
            style: KsnText.bodyMd.variant,
          ),
          const SizedBox(height: 20),
          if (_error != null) ...[
            KsnNotice(message: _error!, tone: KsnNoticeTone.error),
            const SizedBox(height: 12),
          ],
          if (_resendNotice != null) ...[
            KsnNotice(message: _resendNotice!, tone: KsnNoticeTone.success),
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
            email: email,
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
          KsnButton(
            key: const ValueKey('reset-resend-link'),
            label: _resending
                ? 'Sending…'
                : coolingDown
                ? 'Resend link (${cooldown}s)'
                : 'Resend reset link',
            style: KsnButtonStyle.outlined,
            icon: Icons.refresh,
            onPressed: (_resending || coolingDown) ? null : _resendLink,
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
