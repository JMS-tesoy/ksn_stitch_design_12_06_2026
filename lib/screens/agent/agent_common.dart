import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/repositories/repo_errors.dart';
import '../../data/schedule.dart';
import '../../models/agent_services.dart';
import '../../models/listing.dart';
import '../../models/negotiation.dart';
import '../../state/agent_listings_providers.dart';
import '../../state/agent_services_providers.dart';
import '../../state/messages_providers.dart';
import '../../state/visits_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';

String agentListingStatusLabel(String status) => switch (status) {
  'active' => 'Live',
  'pending_review' => 'In review',
  'draft' => 'Draft',
  'paused' => 'Paused',
  'sold' => 'Sold',
  'reserved' => 'Reserved',
  _ => status,
};

class AgentListingStatusBadge extends StatelessWidget {
  const AgentListingStatusBadge({super.key, required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, dot) = switch (status) {
      'active' => (
        KsnColors.primaryContainer,
        KsnColors.onPrimaryContainer,
        KsnColors.primary,
      ),
      'pending_review' => (
        KsnColors.secondaryContainer,
        KsnColors.onSecondaryContainer,
        KsnColors.secondary,
      ),
      'draft' => (
        KsnColors.surfaceContainer,
        KsnColors.onSurfaceVariant,
        KsnColors.outline,
      ),
      'paused' => (
        KsnColors.secondaryContainer,
        KsnColors.onSecondaryContainer,
        KsnColors.secondary,
      ),
      'sold' => (KsnColors.primary, KsnColors.onPrimary, KsnColors.onPrimary),
      'reserved' => (
        KsnColors.secondaryContainer,
        KsnColors.onSecondaryContainer,
        KsnColors.secondary,
      ),
      _ => (
        KsnColors.surfaceContainer,
        KsnColors.onSurfaceVariant,
        KsnColors.outline,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(KsnRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            agentListingStatusLabel(status).toUpperCase(),
            style: KsnText.labelSm.colored(fg).weight(FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class LeadStatusBadge extends StatelessWidget {
  const LeadStatusBadge({super.key, required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, dot) = switch (status) {
      'new' || 'contacted' => (
        KsnColors.secondaryContainer,
        KsnColors.onSecondaryContainer,
        KsnColors.secondary,
      ),
      'qualified' => (
        KsnColors.primaryContainer,
        KsnColors.onPrimaryContainer,
        KsnColors.primary,
      ),
      _ => (
        KsnColors.surfaceContainer,
        KsnColors.onSurfaceVariant,
        KsnColors.outline,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(KsnRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            leadStatusLabel(status).toUpperCase(),
            style: KsnText.labelSm.colored(fg).weight(FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

int listingInquiryCount(List<InquiryThread> threads, String listingId) {
  var count = 0;
  for (final thread in threads) {
    if (thread.listingId == listingId) count += 1;
  }
  return count;
}

int listingVisitCount(List<Viewing> visits, String listingId, String agentId) {
  var count = 0;
  for (final viewing in visits) {
    if (viewing.listingId == listingId &&
        viewing.agentId == agentId &&
        !viewing.isCancelled) {
      count += 1;
    }
  }
  return count;
}

int boostDaysLeft(AgentBoost boost, {DateTime? now}) {
  final expires = parseDateKey(boost.expiresAt);
  if (expires == null) return 0;
  final today = startOfDay(now ?? DateTime.now());
  final difference = startOfDay(expires).difference(today).inDays;
  return difference < 0 ? 0 : difference;
}

String agentActionError(Object error) =>
    error is KsnActionException ? error.message : '$error';

const String kPaymentReferenceError =
    'Enter a payment reference between 4 and 64 characters.';

/// Bottom sheet that collects a manual payment reference (4–64 trimmed
/// characters) and runs [onSubmit] while busy. Returns true once the
/// reference was accepted by the backend.
Future<bool> showPaymentReferenceSheet(
  BuildContext context, {
  required String eyebrow,
  required String title,
  required String summary,
  required String instructions,
  required String confirmLabel,
  required Future<void> Function(String reference) onSubmit,
  String? initialReference,
}) async {
  final submitted = await showKsnSheet<bool>(
    context,
    (_) => _PaymentReferenceSheet(
      eyebrow: eyebrow,
      title: title,
      summary: summary,
      instructions: instructions,
      confirmLabel: confirmLabel,
      onSubmit: onSubmit,
      initialReference: initialReference,
    ),
  );
  return submitted ?? false;
}

class _PaymentReferenceSheet extends StatefulWidget {
  const _PaymentReferenceSheet({
    required this.eyebrow,
    required this.title,
    required this.summary,
    required this.instructions,
    required this.confirmLabel,
    required this.onSubmit,
    this.initialReference,
  });

  final String eyebrow, title, summary, instructions, confirmLabel;
  final Future<void> Function(String reference) onSubmit;
  final String? initialReference;

  @override
  State<_PaymentReferenceSheet> createState() => _PaymentReferenceSheetState();
}

class _PaymentReferenceSheetState extends State<_PaymentReferenceSheet> {
  late final TextEditingController _reference = TextEditingController(
    text: widget.initialReference ?? '',
  );
  String _error = '';
  bool _saving = false;

  @override
  void dispose() {
    _reference.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final reference = _reference.text.trim();
    if (reference.length < 4 || reference.length > 64) {
      setState(() => _error = kPaymentReferenceError);
      return;
    }
    setState(() {
      _saving = true;
      _error = '';
    });
    try {
      await widget.onSubmit(reference);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = agentActionError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const KsnSheetHandle(),
              Text(
                widget.eyebrow.toUpperCase(),
                style: KsnText.labelSm.variant.weight(FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(widget.title, style: KsnText.headlineSm),
              const SizedBox(height: 8),
              Text(widget.summary, style: KsnText.labelMd),
              const SizedBox(height: 6),
              Text(widget.instructions, style: KsnText.labelMd.variant),
              const SizedBox(height: 14),
              KsnTextField(
                label: 'Payment reference',
                hint: 'e.g. GCash ref 1234567890',
                controller: _reference,
                enabled: !_saving,
                errorText: _error.isEmpty ? null : _error,
                onChanged: (_) {
                  if (_error.isNotEmpty) setState(() => _error = '');
                },
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: KsnButton(
                      label: 'Cancel',
                      style: KsnButtonStyle.outlined,
                      height: 44,
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: KsnButton(
                      label: _saving ? 'Submitting...' : widget.confirmLabel,
                      height: 44,
                      onPressed: _saving ? null : _submit,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Confirmation dialog that runs its action while busy, then closes. Errors
/// are surfaced through a toast on the calling screen, like the web modal.
Future<void> showAgentActionDialog(
  BuildContext context, {
  required String eyebrow,
  required String title,
  required String body,
  required String cancelLabel,
  required String confirmLabel,
  required Future<void> Function() onConfirm,
  String busyLabel = 'Saving...',
  IconData? confirmIcon,
  Widget? notice,
}) async {
  final messengerContext = context;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => _AgentActionDialog(
      eyebrow: eyebrow,
      title: title,
      body: body,
      cancelLabel: cancelLabel,
      confirmLabel: confirmLabel,
      busyLabel: busyLabel,
      confirmIcon: confirmIcon,
      notice: notice,
      onConfirm: onConfirm,
      onConfirmError: (error) {
        if (messengerContext.mounted) {
          showKsnToast(messengerContext, agentActionError(error));
        }
      },
    ),
  );
}

class _AgentActionDialog extends StatefulWidget {
  const _AgentActionDialog({
    required this.eyebrow,
    required this.title,
    required this.body,
    required this.cancelLabel,
    required this.confirmLabel,
    required this.busyLabel,
    required this.confirmIcon,
    required this.notice,
    required this.onConfirm,
    required this.onConfirmError,
  });

  final String eyebrow, title, body, cancelLabel, confirmLabel, busyLabel;
  final IconData? confirmIcon;
  final Widget? notice;
  final Future<void> Function() onConfirm;
  final void Function(Object error) onConfirmError;

  @override
  State<_AgentActionDialog> createState() => _AgentActionDialogState();
}

class _AgentActionDialogState extends State<_AgentActionDialog> {
  bool _busy = false;

  Future<void> _run() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onConfirm();
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) Navigator.of(context).pop();
      widget.onConfirmError(error);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: KsnColors.surface,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(KsnRadius.xl),
    ),
    contentPadding: const EdgeInsets.all(24),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.eyebrow.toUpperCase(),
            style: KsnText.labelSm
                .colored(KsnColors.tertiary)
                .weight(FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Text(widget.title, style: KsnText.headlineSm),
          const SizedBox(height: 10),
          Text(widget.body, style: KsnText.bodyMd.variant),
          if (widget.notice != null) ...[
            const SizedBox(height: 12),
            widget.notice!,
          ],
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: KsnButton(
                  label: widget.cancelLabel,
                  style: KsnButtonStyle.outlined,
                  height: 44,
                  onPressed: _busy ? null : () => Navigator.of(context).pop(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: KsnButton(
                  label: _busy ? widget.busyLabel : widget.confirmLabel,
                  icon: widget.confirmIcon,
                  height: 44,
                  onPressed: _busy ? null : _run,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class AgentListingCard extends ConsumerStatefulWidget {
  const AgentListingCard({
    super.key,
    required this.listing,
    this.reservation,
    this.manageActions = false,
  });
  final Listing listing;
  final Reservation? reservation;
  final bool manageActions;

  @override
  ConsumerState<AgentListingCard> createState() => _AgentListingCardState();
}

class _AgentListingCardState extends ConsumerState<AgentListingCard> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String toast) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) showKsnToast(context, toast);
    } on KsnActionException catch (error) {
      if (mounted) showKsnToast(context, error.message);
    } catch (error) {
      if (mounted) showKsnToast(context, agentActionError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _togglePause() {
    final listing = widget.listing;
    final next = listing.status == 'active' ? 'paused' : 'active';
    _run(
      () =>
          ref.read(agentListingsProvider.notifier).setStatus(listing.id, next),
      next == 'paused'
          ? '${listing.title} paused — off the market for now.'
          : '${listing.title} is live again.',
    );
  }

  void _publishDraft() {
    final listing = widget.listing;
    _run(
      () => ref
          .read(agentListingsProvider.notifier)
          .setStatus(listing.id, 'pending_review'),
      '${listing.title} submitted for review.',
    );
  }

  void _confirmSold() {
    final listing = widget.listing;
    showAgentActionDialog(
      context,
      eyebrow: 'Close the sale',
      title: 'Mark ${listing.title} sold?',
      body:
          'The parcel moves to your sold history and is removed from the public catalog.',
      cancelLabel: 'Not yet',
      confirmLabel: 'Mark as sold',
      busyLabel: 'Saving...',
      confirmIcon: Icons.verified_outlined,
      onConfirm: () async {
        await ref
            .read(agentListingsProvider.notifier)
            .setStatus(listing.id, 'sold');
        if (mounted) {
          showKsnToast(
            context,
            '${listing.title} marked as sold. Congratulations!',
          );
        }
      },
    );
  }

  void _confirmDelete() {
    final listing = widget.listing;
    showAgentActionDialog(
      context,
      eyebrow: 'Remove draft',
      title: 'Delete this draft?',
      body:
          'This draft will be removed from your workspace. This cannot be undone.',
      cancelLabel: 'Keep draft',
      confirmLabel: 'Delete draft',
      busyLabel: 'Deleting...',
      confirmIcon: Icons.delete_outline,
      onConfirm: () async {
        await ref.read(agentListingsProvider.notifier).remove(listing.id);
        if (mounted) {
          showKsnToast(context, '${listing.title} removed from the workspace.');
        }
      },
    );
  }

  Widget _action({
    required String tooltip,
    required IconData icon,
    required VoidCallback? onTap,
    bool highlighted = false,
  }) => Padding(
    padding: const EdgeInsets.only(right: 6),
    child: Tooltip(
      message: tooltip,
      child: KsnIconButton(
        icon,
        onTap: _busy ? null : onTap,
        filled: true,
        size: 36,
        color: highlighted ? KsnColors.primary : KsnColors.onSurfaceVariant,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    final services =
        ref.watch(agentServicesProvider).valueOrNull ??
        AgentServicesState.initial();
    final threads =
        ref.watch(messagesProvider).valueOrNull ?? const <InquiryThread>[];
    final visits = ref.watch(visitsProvider).valueOrNull ?? const <Viewing>[];
    final boosted = services.isListingBoosted(listing.id);
    final inquiries = listingInquiryCount(threads, listing.id);
    final visitCount = listingVisitCount(visits, listing.id, listing.agentId);
    final activeReservation =
        widget.reservation?.isActive == true ? widget.reservation : null;
    final readiness = listingReadiness(listing);
    final showReadiness =
        widget.manageActions || activeReservation != null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: KsnCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                KsnImage(
                  listing.cover,
                  radius: KsnRadius.md,
                  width: 76,
                  height: 76,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          AgentListingStatusBadge(
                            status: activeReservation != null
                                ? 'reserved'
                                : listing.status,
                          ),
                          if (boosted)
                            const KsnPill(
                              'Boosted',
                              bg: KsnColors.primaryContainer,
                              fg: KsnColors.primary,
                              icon: Icons.rocket_launch_outlined,
                            ),
                          if (activeReservation != null)
                            const KsnPill(
                              'Reserved · ₱20k Hold',
                              bg: KsnColors.secondaryContainer,
                              fg: KsnColors.onSecondaryContainer,
                              wrapLabel: true,
                            ),
                          Text(
                            listing.id,
                            style: KsnText.labelSm.variant.weight(
                              FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        listing.title,
                        style: KsnText.titleMd,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${listing.locationLine} · ${listing.propertyType} · ${sqm(listing.areaSqm)}',
                        style: KsnText.labelMd.variant,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        listingPrice(listing),
                        style: KsnText.titleMd.tabular.colored(
                          KsnColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (activeReservation != null) ...[
              const SizedBox(height: 8),
              Text(
                'Buyer: ${activeReservation.contactName.trim().isEmpty ? 'Buyer' : activeReservation.contactName.trim()}',
                style: KsnText.labelMd.weight(FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(
                '7-day hold · expires ${formatShortDate(activeReservation.holdExpiresAt)}',
                style: KsnText.labelSm.variant,
              ),
            ],
            if (showReadiness) ...[
              const SizedBox(height: 8),
              KsnPill(
                activeReservation != null && readiness.percent == 100
                    ? '${readiness.label} · Closing Docs'
                    : readiness.label,
                bg: readiness.percent == 100
                    ? KsnColors.primaryContainer
                    : KsnColors.surfaceContainer,
                fg: readiness.percent == 100
                    ? KsnColors.onPrimaryContainer
                    : KsnColors.onSurfaceVariant,
                icon: readiness.percent == 100
                    ? Icons.verified_outlined
                    : Icons.description_outlined,
                wrapLabel: true,
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: const BoxDecoration(
                      border: Border(
                        top: BorderSide(color: KsnColors.outlineVariant),
                        bottom: BorderSide(color: KsnColors.outlineVariant),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _Metric(
                            value: '$inquiries',
                            label: 'Inquiries',
                          ),
                        ),
                        Expanded(
                          child: _Metric(value: '$visitCount', label: 'Visits'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              runSpacing: 6,
              children: [
                if (widget.manageActions) ...[
                  _action(
                    tooltip: 'Share & QR for ${listing.title}',
                    icon: Icons.qr_code_2,
                    onTap: () =>
                        context.push('/agent/flyer?lot=${listing.id}'),
                  ),
                  _action(
                    tooltip: 'Analytics for ${listing.title}',
                    icon: Icons.insights_outlined,
                    onTap: () =>
                        context.push('/agent/analytics?lot=${listing.id}'),
                  ),
                  if (activeReservation != null) ...[
                    _action(
                      tooltip: 'Message buyer for ${listing.title}',
                      icon: Icons.chat_bubble_outline,
                      onTap: () => context.push('/agent/inbox'),
                    ),
                    _action(
                      tooltip: 'Track closing for ${listing.title}',
                      icon: Icons.fact_check_outlined,
                      highlighted: true,
                      onTap: () => context.push(
                        '/agent/reservations/${Uri.encodeComponent(activeReservation.reference)}/handover',
                      ),
                    ),
                  ],
                  if (listing.status != 'sold' && readiness.percent < 100)
                    _action(
                      tooltip: 'Complete docs for ${listing.title}',
                      icon: Icons.upload_file_outlined,
                      onTap: () =>
                          context.push('/agent/post-listing?id=${listing.id}'),
                    ),
                ],
                if (listing.status == 'active')
                  _action(
                    tooltip: 'Preview ${listing.title}',
                    icon: Icons.arrow_outward,
                    onTap: () => context.push('/property/${listing.id}'),
                  ),
                if (listing.status == 'active')
                  _action(
                    tooltip: boosted
                        ? 'Manage boost for ${listing.title}'
                        : 'Boost ${listing.title}',
                    icon: Icons.rocket_launch_outlined,
                    highlighted: boosted,
                    onTap: () =>
                        context.push('/agent/boost-listing?lot=${listing.id}'),
                  ),
                if (listing.status != 'sold')
                  _action(
                    tooltip: 'Edit ${listing.title}',
                    icon: Icons.edit_outlined,
                    onTap: () =>
                        context.push('/agent/post-listing?id=${listing.id}'),
                  ),
                if (listing.status == 'active' || listing.status == 'paused')
                  _action(
                    tooltip: listing.status == 'active'
                        ? 'Pause ${listing.title}'
                        : 'Resume ${listing.title}',
                    icon: listing.status == 'active'
                        ? Icons.pause
                        : Icons.play_arrow,
                    onTap: _togglePause,
                  ),
                if (listing.status == 'draft')
                  _action(
                    tooltip: 'Submit ${listing.title} for review',
                    icon: Icons.publish_outlined,
                    onTap: _publishDraft,
                  ),
                if (listing.status == 'active' || listing.status == 'paused')
                  _action(
                    tooltip: 'Mark ${listing.title} as sold',
                    icon: Icons.verified_outlined,
                    onTap: _confirmSold,
                  ),
                if (listing.status == 'draft')
                  _action(
                    tooltip: 'Delete draft ${listing.title}',
                    icon: Icons.delete_outline,
                    onTap: _confirmDelete,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label});
  final String value, label;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(value, style: KsnText.titleMd.tabular),
      Text(
        label.toUpperCase(),
        style: KsnText.labelSm.variant.weight(FontWeight.w700),
      ),
    ],
  );
}

/// Bottom action row used inside agent sub-screens (cancel / primary).
class AgentDialogActions extends StatelessWidget {
  const AgentDialogActions({
    super.key,
    required this.cancelLabel,
    required this.confirmLabel,
    required this.onCancel,
    required this.onConfirm,
    this.busy = false,
    this.busyLabel = 'Saving...',
    this.confirmIcon,
  });

  final String cancelLabel, confirmLabel, busyLabel;
  final VoidCallback? onCancel, onConfirm;
  final bool busy;
  final IconData? confirmIcon;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: KsnButton(
          label: cancelLabel,
          style: KsnButtonStyle.outlined,
          height: 44,
          onPressed: busy ? null : onCancel,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: KsnButton(
          label: busy ? busyLabel : confirmLabel,
          icon: confirmIcon,
          height: 44,
          onPressed: busy ? null : onConfirm,
        ),
      ),
    ],
  );
}
