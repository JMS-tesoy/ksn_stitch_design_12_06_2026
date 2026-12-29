import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/auth_controller.dart';
import '../../auth/auth_models.dart';
import '../../config/supabase_config.dart';
import '../../data/schedule.dart';
import '../../models/agent_services.dart';
import '../../router/navigation.dart';
import '../../state/agent_services_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';
import 'agent_common.dart';

({Color bg, Color fg}) _statusColors(String status) => switch (status) {
  'verified' => (bg: KsnColors.primary, fg: KsnColors.onPrimary),
  'in_review' => (
    bg: KsnColors.primaryContainer,
    fg: KsnColors.onPrimaryContainer,
  ),
  _ => (bg: KsnColors.secondaryContainer, fg: KsnColors.onSecondaryContainer),
};

class AgentVerificationScreen extends ConsumerStatefulWidget {
  const AgentVerificationScreen({super.key});

  @override
  ConsumerState<AgentVerificationScreen> createState() =>
      _AgentVerificationScreenState();
}

class _AgentVerificationScreenState
    extends ConsumerState<AgentVerificationScreen> {
  String? _busy;

  Future<void> _submit() async {
    if (_busy != null) return;
    setState(() => _busy = 'submit');
    try {
      await ref.read(agentServicesProvider.notifier).submitVerification();
      if (!mounted) return;
      showKsnToast(
        context,
        'Submitted for KSN review. Your status is saved to your account.',
      );
    } catch (error) {
      if (mounted) showKsnToast(context, agentActionError(error));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _toggle(String docId) async {
    if (_busy != null) return;
    setState(() => _busy = docId);
    try {
      await ref.read(agentServicesProvider.notifier).toggleDocument(docId);
    } catch (error) {
      if (mounted) showKsnToast(context, agentActionError(error));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(authProvider).profile;
    final servicesAsync = ref.watch(agentServicesProvider);
    final services =
        servicesAsync.valueOrNull ?? AgentServicesState.initial();
    final verification = services.verification;
    final meta =
        kVerificationStatusMeta[verification.status] ??
        kVerificationStatusMeta['action_required']!;
    final attachedCount = kVerificationDocs.length - services.missingDocCount;
    final canSubmit =
        verification.status == 'action_required' &&
        services.missingDocCount == 0;
    final statusColors = _statusColors(verification.status);
    final locked = verification.status != 'action_required';
    final submitted = verification.submittedAt?.trim() ?? '';
    final reviewed = verification.reviewedAt?.trim() ?? '';

    final docTag = verification.status == 'verified'
        ? 'Verified'
        : verification.status == 'in_review'
        ? 'Submitted'
        : 'Marked as attached';

    return KsnPage(
      title: 'Verification',
      subtitle: 'Agent workspace',
      onBack: () => ksnPop(context, fallback: '/agent/dashboard'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'AGENT WORKSPACE · VERIFICATION',
            style: KsnText.labelSm.variant.weight(FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Trust, '),
                const TextSpan(
                  text: 'on record.',
                  style: TextStyle(
                    fontStyle: FontStyle.italic,
                    color: KsnColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            style: KsnText.headlineLg,
          ),
          const SizedBox(height: 8),
          Text(
            'Mark each document as attached, submit it to KSN, and follow the review from your account.',
            style: KsnText.bodyMd.variant,
          ),
          const SizedBox(height: 12),
          KsnPill(meta.label, bg: statusColors.bg, fg: statusColors.fg, icon: Icons.verified_user_outlined),
          const SizedBox(height: 18),
          if (servicesAsync.isLoading && servicesAsync.valueOrNull == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: KsnLoading(label: 'Loading verification…'),
            )
          else ...[
            _statusCard(
              verification: verification,
              meta: meta,
              attachedCount: attachedCount,
              missingDocCount: services.missingDocCount,
              canSubmit: canSubmit,
              locked: locked,
              submitted: submitted,
              reviewed: reviewed,
            ),
            const SizedBox(height: 22),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Required documents', style: KsnText.headlineSm),
                      const SizedBox(height: 2),
                      Text(
                        'Mark each document you have ready. Files are not uploaded yet; KSN admins review your checklist before verification is granted.',
                        style: KsnText.labelMd.variant,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$attachedCount of ${kVerificationDocs.length} attached',
                  style: KsnText.labelMd.variant,
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final doc in kVerificationDocs)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _docRow(doc, verification.attached(doc.id), locked, docTag),
              ),
            const SizedBox(height: 8),
            Text(
              'Verification is review-based — "attached" records that you have the document ready on your account. No file is uploaded yet; KSN admins review your flagged documents before verification is granted.',
              style: KsnText.labelSm.variant,
            ),
            if (profile != null) ...[
              const SizedBox(height: 20),
              _profileCard(profile),
            ],
            const SizedBox(height: 12),
            KsnCard(
              color: KsnColors.surfaceLow,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'HOW IT FITS TOGETHER',
                    style: KsnText.labelMd.variant.weight(FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  for (final item in const [
                    'Mark each document as attached, then submit for review.',
                    'A KSN admin approves your submission or asks for changes.',
                    'Your status is saved to your account and shown on the workspace strip.',
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.check,
                              size: 14,
                              color: KsnColors.primary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(item, style: KsnText.labelMd.variant),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statusCard({
    required AgentVerification verification,
    required ({String label, String note}) meta,
    required int attachedCount,
    required int missingDocCount,
    required bool canSubmit,
    required bool locked,
    required String submitted,
    required String reviewed,
  }) {
    final verified = verification.status == 'verified';
    final icon = verified
        ? Icons.badge_outlined
        : verification.status == 'in_review'
        ? Icons.schedule_outlined
        : Icons.shield_outlined;
    final title = verified
        ? 'Verification complete'
        : verification.status == 'in_review'
        ? 'Submitted for review'
        : 'Finish your verification';
    return KsnCard(
      color: verified
          ? KsnColors.primaryContainer.withValues(alpha: .6)
          : KsnColors.surfaceLow,
      borderColor: verified
          ? KsnColors.primary.withValues(alpha: .3)
          : KsnColors.outlineVariant,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: verified ? KsnColors.primary : KsnColors.surfaceContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 22,
                  color: verified ? KsnColors.onPrimary : KsnColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: KsnText.headlineSm),
                    const SizedBox(height: 4),
                    Text(meta.note, style: KsnText.bodyMd.variant),
                    if (submitted.isNotEmpty || reviewed.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 14,
                        runSpacing: 4,
                        children: [
                          if (submitted.isNotEmpty)
                            Text(
                              'Submitted ${formatShortDate(submitted)}',
                              style: KsnText.labelMd.variant,
                            ),
                          if (reviewed.isNotEmpty)
                            Text(
                              'Reviewed ${formatShortDate(reviewed)}',
                              style: KsnText.labelMd.variant,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: KsnColors.surface,
                  borderRadius: BorderRadius.circular(KsnRadius.md),
                  border: Border.all(color: KsnColors.outlineVariant),
                ),
                child: Column(
                  children: [
                    Text(
                      '$attachedCount/${kVerificationDocs.length}',
                      style: KsnText.headlineSm.tabular,
                    ),
                    Text(
                      'ATTACHED',
                      style: KsnText.labelSm.variant.weight(FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (verification.status == 'action_required') ...[
            const SizedBox(height: 14),
            const KsnDivider(),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(KsnRadius.full),
              child: Container(
                height: 6,
                color: KsnColors.surfaceContainer,
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: kVerificationDocs.isEmpty
                      ? 0
                      : attachedCount / kVerificationDocs.length,
                  child: Container(color: KsnColors.primary),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              missingDocCount == 0
                  ? 'All documents are marked as attached. Ready to submit for review.'
                  : 'Attach $missingDocCount more ${missingDocCount == 1 ? 'document' : 'documents'} to submit for review.',
              style: KsnText.labelMd.variant,
            ),
            const SizedBox(height: 10),
            KsnButton(
              label: _busy == 'submit' ? 'Submitting...' : 'Submit for review',
              trailingIcon: Icons.arrow_forward,
              height: 44,
              onPressed: canSubmit && _busy == null ? _submit : null,
            ),
          ],
          if (verification.status == 'in_review') ...[
            const SizedBox(height: 14),
            const KsnNotice(
              message:
                  'Submitted and waiting for a KSN admin to review your documents. Your status will update here once the review is complete.',
              icon: Icons.schedule_outlined,
            ),
          ],
          if (verified) ...[
            const SizedBox(height: 14),
            Text(
              'Your documents were reviewed and approved. Your verified status is saved to your account.',
              style: KsnText.bodyMd.variant,
            ),
            const SizedBox(height: 10),
            KsnButton(
              label: 'Back to workspace',
              trailingIcon: Icons.arrow_forward,
              style: KsnButtonStyle.outlined,
              height: 44,
              onPressed: () => context.go('/agent/dashboard'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _docRow(
    ({String id, String label, String description}) doc,
    bool attached,
    bool locked,
    String tag,
  ) {
    final iconBox = Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: attached
            ? KsnColors.primaryContainer
            : KsnColors.surfaceContainer,
        borderRadius: BorderRadius.circular(KsnRadius.md),
      ),
      child: Icon(
        attached ? Icons.check : Icons.description_outlined,
        size: 18,
        color: attached ? KsnColors.primary : KsnColors.onSurfaceVariant,
      ),
    );
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(doc.label, style: KsnText.labelLg.weight(FontWeight.w700)),
        const SizedBox(height: 2),
        Text(doc.description, style: KsnText.labelMd.variant),
        if (attached) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.attach_file,
                size: 13,
                color: KsnColors.primary,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  tag,
                  style: KsnText.labelSm
                      .colored(KsnColors.primary)
                      .weight(FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ],
    );
    return KsnCard(
      color: KsnColors.surfaceLow,
      padding: const EdgeInsets.all(14),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stackAction = !locked && constraints.maxWidth < 340;
          Widget? action;
          if (!locked) {
            action = KsnButton(
              label: attached ? 'Remove' : 'Mark attached',
              style: attached
                  ? KsnButtonStyle.text
                  : KsnButtonStyle.outlined,
              height: 36,
              expand: stackAction,
              onPressed: _busy == null ? () => _toggle(doc.id) : null,
            );
          }
          final summary = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              iconBox,
              const SizedBox(width: 12),
              Expanded(child: details),
              if (action != null && !stackAction) ...[
                const SizedBox(width: 8),
                action,
              ],
            ],
          );
          if (!stackAction) return summary;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [summary, const SizedBox(height: 10), action!],
          );
        },
      ),
    );
  }

  Widget _profileCard(KsnProfile profile) {
    final tone = ksnAvatarToneColors(profile.avatarTone);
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
          Row(
            children: [
              KsnAvatar(
                initials: getInitials(profile.name),
                url: SupabaseConfig.avatarPublicUrl(profile.avatarPath),
                size: 48,
                bg: tone.bg,
                fg: tone.fg,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.name,
                      style: KsnText.titleMd,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text('Agent profile', style: KsnText.labelMd.variant),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const KsnDivider(),
          row('Email', profile.email),
          row('Mobile', profile.phone.trim().isEmpty ? 'Not provided' : profile.phone),
          row('Member since', formatMemberSince(profile.memberSince)),
        ],
      ),
    );
  }
}
