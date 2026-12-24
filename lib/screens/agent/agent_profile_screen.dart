import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/auth_controller.dart';
import '../../auth/auth_models.dart';
import '../../auth/auth_service.dart';
import '../../config/supabase_config.dart';
import '../../models/agent_services.dart';
import '../../router/navigation.dart';
import '../../state/agent_services_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';

class AgentProfileScreen extends ConsumerStatefulWidget {
  const AgentProfileScreen({super.key});

  @override
  ConsumerState<AgentProfileScreen> createState() => _AgentProfileScreenState();
}

class _AgentProfileScreenState extends ConsumerState<AgentProfileScreen> {
  bool _signingOut = false;

  Future<void> _signOut() async {
    if (_signingOut) return;
    final router = GoRouter.of(context);
    setState(() => _signingOut = true);
    try {
      await ref.read(authProvider.notifier).signOut();
    } catch (error) {
      if (mounted) {
        setState(() => _signingOut = false);
        showKsnToast(context, authFailureMessage(error));
      }
      return;
    }
    if (mounted) showKsnToast(context, 'Signed out.');
    router.go('/buyer/home');
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(authProvider).profile;
    final services = ref.watch(agentServicesProvider).valueOrNull;

    return KsnPage(
      title: 'Agent profile',
      subtitle: 'Agent workspace',
      onBack: () => ksnPop(context, fallback: '/agent/dashboard'),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          KsnButton(
            label: 'Account security',
            style: KsnButtonStyle.outlined,
            icon: Icons.shield_outlined,
            height: 44,
            onPressed: () => context.push('/profile/security'),
          ),
          const SizedBox(height: 8),
          KsnButton(
            label: _signingOut ? 'Signing out...' : 'Sign out',
            style: KsnButtonStyle.outlined,
            icon: Icons.logout,
            height: 44,
            onPressed: _signingOut ? null : _signOut,
          ),
        ],
      ),
      child: profile == null
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: KsnLoading(label: 'Loading profile…'),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                KsnCard(
                  color: KsnColors.surfaceLow,
                  padding: const EdgeInsets.all(18),
                  child: _profileHeader(profile, services),
                ),
                const SizedBox(height: 12),
                _verificationCard(services),
                const SizedBox(height: 12),
                _detailsCard(profile),
              ],
            ),
    );
  }

  Widget _profileHeader(KsnProfile profile, AgentServicesState? services) {
    final tone = ksnAvatarToneColors(profile.avatarTone);
    final verified = services?.verification.status == 'verified';
    final location = profile.location.trim();
    return Row(
      children: [
        KsnAvatar(
          initials: getInitials(profile.name),
          url: SupabaseConfig.avatarPublicUrl(profile.avatarPath),
          size: 72,
          bg: tone.bg,
          fg: tone.fg,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      profile.name,
                      style: KsnText.headlineSm,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (verified) ...[
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.verified,
                      size: 18,
                      color: KsnColors.primary,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(profile.email, style: KsnText.labelMd.variant),
              if (location.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(location, style: KsnText.labelMd.variant),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _verificationCard(AgentServicesState? services) {
    final status =
        services?.verification.status ?? 'action_required';
    final meta =
        kVerificationStatusMeta[status] ??
        kVerificationStatusMeta['action_required']!;
    final missing = services?.missingDocCount ?? kVerificationDocs.length;
    final note = status == 'verified'
        ? 'Documents on file'
        : status == 'in_review'
        ? 'Admin review in progress'
        : '$missing ${missing == 1 ? 'document' : 'documents'} left to attach';
    final icon = status == 'verified'
        ? Icons.badge_outlined
        : status == 'in_review'
        ? Icons.schedule_outlined
        : Icons.shield_outlined;
    return KsnCard(
      color: KsnColors.surfaceLow,
      padding: const EdgeInsets.all(14),
      onTap: () => context.push('/agent/verification'),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              color: KsnColors.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 20, color: KsnColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'VERIFICATION',
                  style: KsnText.labelSm.variant.weight(FontWeight.w700),
                ),
                Text(meta.label, style: KsnText.labelLg),
                Text(note, style: KsnText.labelSm.variant),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right,
            color: KsnColors.onSurfaceVariant,
          ),
        ],
      ),
    );
  }

  Widget _detailsCard(KsnProfile profile) {
    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: KsnText.labelSm.variant.weight(FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(value, style: KsnText.labelMd),
        ],
      ),
    );
    return KsnCard(
      color: KsnColors.surfaceLow,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ACCOUNT DETAILS',
            style: KsnText.labelMd.variant.weight(FontWeight.w700),
          ),
          row('Email', profile.email),
          row('Mobile', profile.phone.trim().isEmpty ? 'Not provided' : profile.phone),
          row(
            'Member since',
            formatMemberSince(profile.memberSince).trim().isEmpty
                ? '—'
                : formatMemberSince(profile.memberSince),
          ),
        ],
      ),
    );
  }
}
