import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/auth_controller.dart';
import '../../auth/auth_errors.dart';
import '../../auth/auth_policy.dart';
import '../../auth/auth_service.dart';
import '../../router/navigation.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';
import '../../widgets/password_strength.dart';

class AccountSecurityScreen extends ConsumerStatefulWidget {
  const AccountSecurityScreen({super.key});

  @override
  ConsumerState<AccountSecurityScreen> createState() =>
      _AccountSecurityScreenState();
}

class _AccountSecurityScreenState extends ConsumerState<AccountSecurityScreen> {
  final _current = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  bool _deleting = false;
  String? _error;
  String? _success;

  @override
  void dispose() {
    _current.dispose();
    _newPassword.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _changePassword(String email, String name) async {
    if (_busy) return;
    setState(() {
      _error = null;
      _success = null;
    });
    if (isProtectedDemoEmail(email)) {
      setState(() => _error = 'Demo account passwords are fixed.');
      return;
    }
    if (_current.text.isEmpty) {
      setState(() => _error = 'Enter your current password.');
      return;
    }
    final problem = newPasswordError(
      _newPassword.text,
      email: email,
      name: name,
    );
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    if (_newPassword.text != _confirm.text) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }
    if (_newPassword.text == _current.text) {
      setState(
        () => _error = 'Choose a password different from your current one.',
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(authProvider.notifier)
          .changePassword(
            email: email,
            currentPassword: _current.text,
            newPassword: _newPassword.text,
          );
      if (!mounted) return;
      _current.clear();
      _newPassword.clear();
      _confirm.clear();
      setState(() {
        _success =
            'Password updated. Your other sessions have been signed out.';
      });
    } catch (error) {
      if (mounted) setState(() => _error = authFailureMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    final router = GoRouter.of(context);
    try {
      await ref.read(authProvider.notifier).signOut();
    } catch (error) {
      if (mounted) showKsnToast(context, authFailureMessage(error));
      return;
    }
    if (mounted) showKsnToast(context, 'Signed out.');
    router.go('/buyer/home');
  }

  Future<void> _confirmDelete() async {
    if (_deleting) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KsnColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KsnRadius.lg),
        ),
        title: Text('Delete your account?', style: KsnText.headlineSm),
        content: Text(
          'This permanently removes your profile, saved lots, inquiries and preferences. This cannot be undone.',
          style: KsnText.bodyMd.variant,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancel', style: KsnText.labelLg.variant),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Delete account',
              style: KsnText.labelLg.colored(KsnColors.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final router = GoRouter.of(context);
    setState(() {
      _deleting = true;
      _error = null;
      _success = null;
    });
    try {
      await ref.read(authProvider.notifier).deleteAccount();
      if (mounted) showKsnToast(context, 'Your account has been deleted.');
      router.go('/buyer/home');
    } catch (error) {
      if (mounted) setState(() => _error = authFailureMessage(error));
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final profile = auth.profile;
    if (!auth.isSignedIn || profile == null) {
      return KsnPage(
        title: 'Account security',
        onBack: () => ksnPop(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),
            const KsnNotice(
              message: 'Please sign in to manage your account security.',
              tone: KsnNoticeTone.error,
            ),
            const SizedBox(height: 16),
            KsnButton(
              label: 'Go to Log In',
              onPressed: () => context.go(kLoginRoute),
            ),
          ],
        ),
      );
    }
    final demo = isProtectedDemoEmail(profile.email);
    final fieldsEnabled = !demo && !_busy;
    return KsnPage(
      title: 'Account security',
      onBack: () => ksnPop(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KsnCard(
            color: KsnColors.surfaceLow,
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: KsnColors.primaryContainer,
                    borderRadius: BorderRadius.circular(KsnRadius.md),
                  ),
                  child: const Icon(
                    Icons.shield_outlined,
                    size: 20,
                    color: KsnColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile.email,
                        style: KsnText.titleMd.copyWith(fontSize: 15),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        profile.emailConfirmed
                            ? 'Email confirmed · Password sign-in'
                            : 'Email not confirmed yet · Password sign-in',
                        style: KsnText.labelMd.variant,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          if (_error != null) ...[
            KsnNotice(message: _error!, tone: KsnNoticeTone.error),
            const SizedBox(height: 12),
          ],
          if (_success != null) ...[
            KsnNotice(message: _success!, tone: KsnNoticeTone.success),
            const SizedBox(height: 12),
          ],
          Text('Change password', style: KsnText.headlineSm),
          const SizedBox(height: 8),
          if (demo) ...[
            const KsnNotice(
              message:
                  'Demo account passwords are fixed so the shared demo login keeps working. Create your own account to test password changes.',
              tone: KsnNoticeTone.info,
            ),
            const SizedBox(height: 12),
          ],
          KsnTextField(
            key: const ValueKey('current-password'),
            controller: _current,
            label: 'Current password',
            hint: '••••••••',
            icon: Icons.lock_outline,
            obscure: true,
            enabled: fieldsEnabled,
          ),
          const SizedBox(height: 12),
          KsnTextField(
            key: const ValueKey('security-new-password'),
            controller: _newPassword,
            label: 'New password',
            hint: '10+ characters with upper, lower, number, and symbol',
            icon: Icons.lock_outline,
            obscure: _obscure,
            enabled: fieldsEnabled,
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
          if (!demo) ...[
            const SizedBox(height: 12),
            KsnPasswordRequirements(
              password: _newPassword.text,
              email: profile.email,
              name: profile.name,
            ),
          ],
          const SizedBox(height: 12),
          KsnTextField(
            key: const ValueKey('security-confirm-password'),
            controller: _confirm,
            label: 'Confirm new password',
            hint: '••••••••',
            icon: Icons.lock_outline,
            obscure: true,
            enabled: fieldsEnabled,
          ),
          const SizedBox(height: 16),
          KsnButton(
            label: _busy ? 'Updating…' : 'Update password',
            onPressed: demo || _busy
                ? null
                : () => _changePassword(profile.email, profile.name),
          ),
          const SizedBox(height: 24),
          Text('Session', style: KsnText.headlineSm),
          const SizedBox(height: 8),
          KsnButton(
            label: 'Sign out on this device',
            style: KsnButtonStyle.outlined,
            icon: Icons.logout,
            onPressed: _signOut,
          ),
          const SizedBox(height: 28),
          Text('Delete account', style: KsnText.headlineSm),
          const SizedBox(height: 8),
          Text(
            'Deleting your account removes your profile, saved lots, inquiries, and preferences. This cannot be undone.',
            style: KsnText.bodyMd.variant,
          ),
          const SizedBox(height: 12),
          if (demo) ...[
            const KsnNotice(
              message:
                  'Demo accounts cannot be deleted so the prototype stays available for everyone.',
              tone: KsnNoticeTone.info,
            ),
            const SizedBox(height: 12),
          ],
          KsnButton(
            label: _deleting ? 'Deleting…' : 'Delete account',
            style: KsnButtonStyle.outlined,
            icon: Icons.delete_outline,
            onPressed: (demo || _deleting) ? null : _confirmDelete,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
