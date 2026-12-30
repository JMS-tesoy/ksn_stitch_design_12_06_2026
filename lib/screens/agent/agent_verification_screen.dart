import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/auth_controller.dart';
import '../../auth/auth_models.dart';
import '../../config/supabase_config.dart';
import '../../data/schedule.dart';
import '../../data/verification_docs.dart';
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

String _docLabel(String docId) {
  for (final doc in [...kVerificationDocs, ...kOptionalVerificationDocs]) {
    if (doc.id == docId) return doc.label;
  }
  return 'Document';
}

class AgentVerificationScreen extends ConsumerStatefulWidget {
  const AgentVerificationScreen({super.key, this.pickDocument});

  /// Overrides the native file picker in widget tests.
  final Future<VerificationDocPick?> Function()? pickDocument;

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

  Future<void> _upload(String docId) async {
    if (_busy != null) return;
    final picker = widget.pickDocument ?? pickVerificationDocument;
    final VerificationDocPick? pick;
    try {
      pick = await picker();
    } catch (_) {
      if (mounted) {
        showKsnToast(context, 'We could not open your files. Please try again.');
      }
      return;
    }
    if (pick == null || !mounted || _busy != null) return;
    final problem = verificationDocPickError(pick);
    if (problem != null) {
      showKsnToast(context, problem);
      return;
    }
    final detected = detectVerificationDocMime(pick.bytes)!;
    setState(() => _busy = docId);
    try {
      await ref
          .read(agentServicesProvider.notifier)
          .uploadDocument(
            docId,
            bytes: pick.bytes,
            fileName: pick.name,
            mime: detected.mime,
            extension: detected.extension,
          );
      if (!mounted) return;
      showKsnToast(context, '${_docLabel(docId)} uploaded.');
    } catch (error) {
      if (mounted) showKsnToast(context, agentActionError(error));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _remove(String docId) async {
    if (_busy != null) return;
    setState(() => _busy = docId);
    try {
      await ref.read(agentServicesProvider.notifier).removeDocument(docId);
      if (!mounted) return;
      showKsnToast(context, '${_docLabel(docId)} removed.');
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
    final sellerType = profile?.sellerType ?? services.sellerType;
    final requiredDocs = verificationDocsForSellerType(sellerType);
    final missingDocCount = requiredDocs
        .where((doc) => !verification.hasFile(doc.id))
        .length;
    final meta =
        kVerificationStatusMeta[verification.status] ??
        kVerificationStatusMeta['action_required']!;
    final attachedCount = requiredDocs.length - missingDocCount;
    final canSubmit =
        verification.status == 'action_required' && missingDocCount == 0;
    final statusColors = _statusColors(verification.status);
    final locked = verification.status != 'action_required';
    final submitted = verification.submittedAt?.trim() ?? '';
    final reviewed = verification.reviewedAt?.trim() ?? '';
    final reviewNote = verification.reviewNote?.trim() ?? '';

    final docTag = verification.status == 'verified'
        ? 'Verified'
        : verification.status == 'in_review'
        ? 'Submitted'
        : 'Uploaded';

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
            'Upload each document, submit it to KSN, and follow the review from your account.',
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
              requiredDocCount: requiredDocs.length,
              missingDocCount: missingDocCount,
              canSubmit: canSubmit,
              locked: locked,
              submitted: submitted,
              reviewed: reviewed,
              reviewNote: reviewNote,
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
                        sellerType == kSellerTypeOwner
                            ? 'Upload a clear copy of your government ID and the TCT for the lot you own. Files are stored privately and reviewed only by KSN admins. $kVerificationDocHint'
                            : 'Upload clear copies of each document. Files are stored privately and reviewed only by KSN admins. $kVerificationDocHint',
                        style: KsnText.labelMd.variant,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$attachedCount of ${requiredDocs.length} uploaded',
                  style: KsnText.labelMd.variant,
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final doc in requiredDocs)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _docRow(
                  doc,
                  verification.fileFor(doc.id),
                  locked,
                  docTag,
                ),
              ),
            const SizedBox(height: 10),
            Text(
              'OPTIONAL DOCUMENT',
              style: KsnText.labelSm.variant.weight(FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (final doc in kOptionalVerificationDocs)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _docRow(
                  doc,
                  verification.fileFor(doc.id),
                  locked,
                  docTag,
                  optional: true,
                ),
              ),
            const SizedBox(height: 8),
            Text(
              'Documents are stored in private, account-scoped storage. Only you and KSN admins can view them, and uploads lock while a submission is under review or once verified.',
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
                    'Upload each document, then submit for review.',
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
    required int requiredDocCount,
    required int missingDocCount,
    required bool canSubmit,
    required bool locked,
    required String submitted,
    required String reviewed,
    required String reviewNote,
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
                      '$attachedCount/$requiredDocCount',
                      style: KsnText.headlineSm.tabular,
                    ),
                    Text(
                      'UPLOADED',
                      style: KsnText.labelSm.variant.weight(FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!verified &&
              verification.status == 'action_required' &&
              reviewNote.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: KsnColors.secondaryContainer,
                borderRadius: BorderRadius.circular(KsnRadius.md),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.rate_review_outlined,
                      size: 18,
                      color: KsnColors.onSecondaryContainer,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Changes requested by KSN review',
                          style: KsnText.labelMd.colored(
                            KsnColors.onSecondaryContainer,
                          ).weight(FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          reviewNote,
                          style: KsnText.labelMd.colored(
                            KsnColors.onSecondaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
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
                  widthFactor: requiredDocCount == 0
                      ? 0
                      : attachedCount / requiredDocCount,
                  child: Container(color: KsnColors.primary),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              missingDocCount == 0
                  ? 'All documents are uploaded. Ready to submit for review.'
                  : 'Upload $missingDocCount more ${missingDocCount == 1 ? 'document' : 'documents'} to submit for review.',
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
    VerificationDocSpec doc,
    AgentVerificationFile? file,
    bool locked,
    String tag, {
    bool optional = false,
  }) {
    final attached = file != null;
    final working = _busy == doc.id;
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
        if (file != null) ...[
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.upload_file_outlined,
                  size: 13,
                  color: KsnColors.primary,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      file.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: KsnText.labelSm
                          .colored(KsnColors.primary)
                          .weight(FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: KsnColors.primaryContainer,
                        borderRadius: BorderRadius.circular(KsnRadius.full),
                      ),
                      child: Text(
                        tag,
                        style: KsnText.labelSm
                            .colored(KsnColors.onPrimaryContainer)
                            .weight(FontWeight.w700),
                      ),
                    ),
                  ],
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
          final stackAction = !locked && constraints.maxWidth < 420;
          final uploadButton = KsnButton(
            label: working
                ? 'Uploading…'
                : (attached ? 'Replace' : (optional ? 'Attach' : 'Upload')),
            icon: working ? null : Icons.upload_outlined,
            style: attached
                ? KsnButtonStyle.outlined
                : KsnButtonStyle.primary,
            height: 36,
            expand: stackAction,
            onPressed: _busy == null ? () => _upload(doc.id) : null,
          );
          final removeButton = attached
              ? KsnButton(
                  label: 'Remove',
                  style: KsnButtonStyle.text,
                  height: 36,
                  expand: stackAction,
                  onPressed: _busy == null ? () => _remove(doc.id) : null,
                )
              : null;
          Widget? actions;
          if (!locked) {
            actions = stackAction
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      uploadButton,
                      if (removeButton != null) ...[
                        const SizedBox(height: 6),
                        removeButton,
                      ],
                    ],
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      uploadButton,
                      if (removeButton != null) ...[
                        const SizedBox(width: 4),
                        removeButton,
                      ],
                    ],
                  );
          }
          final summary = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              iconBox,
              const SizedBox(width: 12),
              Expanded(child: details),
              if (actions != null && !stackAction) ...[
                const SizedBox(width: 8),
                actions,
              ],
            ],
          );
          if (!stackAction) return summary;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [summary, const SizedBox(height: 10), actions!],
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
