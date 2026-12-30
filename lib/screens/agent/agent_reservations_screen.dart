import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/repositories/repo_errors.dart';
import '../../models/listing.dart';
import '../../models/negotiation.dart';
import '../../router/navigation.dart';
import '../../state/agent_listings_providers.dart';
import '../../state/listings_providers.dart';
import '../../state/reservations_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';
import '../buyer/negotiation_common.dart';
import '../buyer/reservation_screens.dart' show ReservationStatusBadge;
import 'agent_common.dart';

const List<({String value, String label})> _statusFilters = [
  (value: 'all', label: 'All'),
  (value: 'reserved', label: 'Reserved'),
  (value: 'due-diligence', label: 'Due diligence'),
  (value: 'payments', label: 'Payments'),
  (value: 'completed', label: 'Completed'),
  (value: 'cancelled', label: 'Cancelled'),
  (value: 'hold', label: '7-Day Hold'),
  (value: 'closing', label: 'In Closing'),
];

bool _matchesFilter(Reservation reservation, String filter) =>
    switch (filter) {
      'all' => true,
      'hold' => reservation.status == 'reserved',
      'closing' => reservation.status == 'payments',
      _ => reservation.status == filter,
    };

String _pesoDecimal(int amount) {
  final digits = amount.abs().toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  return '${amount < 0 ? '-' : ''}₱$digits.00';
}

const Map<String, int> _stageOrder = {
  'reserved': 0,
  'due-diligence': 1,
  'payments': 2,
  'completed': 3,
  'cancelled': 4,
};

const List<String> _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _dateLabel(DateTime? when) {
  if (when == null) return '—';
  return '${_months[when.month - 1]} ${when.day}, ${when.year}';
}

List<Reservation> _sortedReservations(
  List<Reservation> reservations,
  String filter,
) {
  final filtered = [
    for (final reservation in reservations)
      if (_matchesFilter(reservation, filter)) reservation,
  ];
  filtered.sort((a, b) {
    final order =
        (_stageOrder[a.status] ?? 9) - (_stageOrder[b.status] ?? 9);
    if (order != 0) return order;
    return b.reservedAt.compareTo(a.reservedAt);
  });
  return filtered;
}

class AgentReservationsScreen extends ConsumerStatefulWidget {
  const AgentReservationsScreen({super.key});

  @override
  ConsumerState<AgentReservationsScreen> createState() =>
      _AgentReservationsScreenState();
}

class _AgentReservationsScreenState
    extends ConsumerState<AgentReservationsScreen> {
  String _filter = 'all';

  Listing? _findListing(
    List<Listing> agentListings,
    List<Listing> catalog,
    String id,
  ) {
    if (id.isEmpty) return null;
    for (final listing in agentListings) {
      if (listing.id == id) return listing;
    }
    return findNegotiationListing(catalog, id);
  }

  void _copy(String value, String label) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    Clipboard.setData(ClipboardData(text: trimmed));
    showKsnToast(context, '$label copied: $trimmed');
  }

  String? _nextStageLabel(Reservation reservation) {
    if (reservation.isClosed) return null;
    final index = reservationStageIndex(reservation.status);
    if (index < 0 || index >= kReservationStages.length - 1) return null;
    return kReservationStages[index + 1].label;
  }

  Future<void> _advance(Reservation reservation, Listing? listing) async {
    final nextLabel = _nextStageLabel(reservation);
    if (nextLabel == null) return;
    final title = listing?.title ?? 'Listing ${reservation.listingId}';
    await showAgentActionDialog(
      context,
      eyebrow: 'Advance reservation',
      title: 'Advance to $nextLabel?',
      body:
          '${reservation.contactName.trim().isEmpty ? 'The buyer' : reservation.contactName.trim()}’s reservation for $title moves to $nextLabel. The buyer sees the new stage in KSN and is notified.',
      cancelLabel: 'Not yet',
      confirmLabel: 'Yes, advance',
      busyLabel: 'Updating...',
      confirmIcon: Icons.arrow_forward,
      onConfirm: () async {
        await ref
            .read(agentReservationsProvider.notifier)
            .advance(reservation.reference);
        if (mounted) {
          showKsnToast(
            context,
            'Reservation ${reservation.reference} moved to $nextLabel. The buyer has been notified in KSN.',
          );
        }
      },
    );
  }

  Future<void> _cancel(Reservation reservation, Listing? listing) async {
    if (reservation.isClosed) return;
    final title = listing?.title ?? 'Listing ${reservation.listingId}';
    final buyer = reservation.contactName.trim().isEmpty
        ? 'the buyer'
        : reservation.contactName.trim();
    await showAgentActionDialog(
      context,
      eyebrow: 'Cancel reservation',
      title: 'Cancel ${reservation.reference}?',
      body:
          '$buyer’s reservation for $title will be released and the parcel returns to the public listings. The buyer will be notified in KSN. This cannot be undone.',
      cancelLabel: 'Keep reservation',
      confirmLabel: 'Yes, cancel',
      busyLabel: 'Cancelling...',
      confirmIcon: Icons.cancel_outlined,
      onConfirm: () async {
        await ref
            .read(agentReservationsProvider.notifier)
            .cancel(reservation.reference);
        if (mounted) {
          showKsnToast(
            context,
            'Reservation ${reservation.reference} cancelled. The parcel is back on the public listings.',
          );
        }
      },
    );
  }

  void _shareProgress(Reservation reservation) {
    final progress = reservation.isCompleted ? '5/5 milestones · 100%' : '3/5 · 60%';
    _copy(
      '${reservation.reference} · BIR & ROD Title Transfer · $progress',
      'Progress for ${reservation.reference}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final reservationsAsync = ref.watch(agentReservationsProvider);
    final all = reservationsAsync.valueOrNull ?? const <Reservation>[];
    final counts = <String, int>{
      'all': all.length,
      'reserved': all.where((item) => item.status == 'reserved').length,
      'due-diligence': all
          .where((item) => item.status == 'due-diligence')
          .length,
      'payments': all.where((item) => item.status == 'payments').length,
      'completed': all.where((item) => item.status == 'completed').length,
      'cancelled': all.where((item) => item.status == 'cancelled').length,
      'hold': all.where((item) => item.status == 'reserved').length,
      'closing': all.where((item) => item.status == 'payments').length,
    };
    final activeCount = all
        .where((item) => item.isActive)
        .length;
    final escrowTotal = all
        .where((item) => item.isActive)
        .fold<int>(0, (sum, item) => sum + item.fee);
    final visible = _sortedReservations(all, _filter);
    final filterLabel = _statusFilters
        .firstWhere(
          (option) => option.value == _filter,
          orElse: () => _statusFilters.first,
        )
        .label;
    final agentListings =
        ref.watch(agentListingsProvider).valueOrNull ?? const <Listing>[];
    final catalog =
        ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];

    return KsnPage(
      title: 'Reservations & closing',
      subtitle: 'Agent workspace',
      onBack: () => ksnPop(context, fallback: '/agent/dashboard'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'AGENT WORKSPACE · RESERVATIONS',
            style: KsnText.labelSm.variant.weight(FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              children: const [
                TextSpan(text: 'Reservations, '),
                TextSpan(
                  text: 'on track.',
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
            'Track holds on your listings and move each sale through due diligence, payments, and turnover. Buyers see every stage change in KSN.',
            style: KsnText.bodyMd.variant,
          ),
          const SizedBox(height: 12),
          KsnPill(
            '$activeCount active ${activeCount == 1 ? 'hold' : 'holds'}',
            icon: Icons.verified_user_outlined,
            wrapLabel: true,
          ),
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final option in _statusFilters)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: KsnChip(
                      '${option.label} (${counts[option.value] ?? 0})',
                      compact: true,
                      selected: _filter == option.value,
                      onTap: () => setState(() => _filter = option.value),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (activeCount > 0) ...[
            KsnCard(
              key: const ValueKey('agent-escrow-banner'),
              color: KsnColors.secondaryContainer.withValues(alpha: .5),
              borderColor: KsnColors.warmSand,
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: KsnColors.surface,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.account_balance_outlined,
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
                          'Held in KSN Escrow',
                          style: KsnText.labelSm.variant.weight(
                            FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _pesoDecimal(escrowTotal),
                          style: KsnText.titleMd.tabular,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$activeCount active reservation '
                          '${activeCount == 1 ? 'fee' : 'fees'} protected until closing',
                          style: KsnText.labelSm.variant,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    key: const ValueKey('agent-escrow-payout-settings'),
                    onPressed: () => context.push('/agent/billing'),
                    child: Text(
                      'Payout settings',
                      style: KsnText.labelMd.colored(KsnColors.primary),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Reservations', style: KsnText.headlineSm),
                    const SizedBox(height: 2),
                    Text(
                      '${visible.length} ${visible.length == 1 ? 'reservation' : 'reservations'} · $filterLabel',
                      style: KsnText.labelMd.variant,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (reservationsAsync.isLoading && all.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: KsnLoading(label: 'Loading reservations…'),
            )
          else if (reservationsAsync.hasError && all.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: KsnErrorView(
                message: repositoryErrorMessage(
                  reservationsAsync.error,
                  'Unable to load reservations. Check your connection and try again.',
                ),
                onRetry: () =>
                    ref.read(agentReservationsProvider.notifier).refresh(),
              ),
            )
          else if (visible.isEmpty)
            _emptyState(filtered: _filter != 'all')
          else
            ...visible.map((reservation) {
              final listing = _findListing(
                agentListings,
                catalog,
                reservation.listingId,
              );
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ReservationCard(
                  reservation: reservation,
                  listing: listing,
                  nextStageLabel: _nextStageLabel(reservation),
                  holdLabel: _dateLabel(reservation.holdUntil),
                  onAdvance: _nextStageLabel(reservation) == null
                      ? null
                      : () => _advance(reservation, listing),
                  onCancel: reservation.isClosed
                      ? null
                      : () => _cancel(reservation, listing),
                  onOpenListing: () =>
                      context.push('/property/${reservation.listingId}'),
                  onCopyEmail: () => _copy(
                    reservation.contactEmail,
                    'Email for ${reservation.contactName}',
                  ),
                  onCopyPhone: () => _copy(
                    reservation.contactPhone,
                    'Phone for ${reservation.contactName}',
                  ),
                  onOpenHandover: () => context.push(
                    '/agent/reservations/'
                    '${Uri.encodeComponent(reservation.reference)}/handover',
                  ),
                  onMessageBuyer: () => context.push('/agent/inbox'),
                  onShareProgress: () => _shareProgress(reservation),
                ),
              );
            }),
          const SizedBox(height: 8),
          KsnNotice(
            message:
                'Only reservations for your listings appear here. Advancing a stage or cancelling a reservation is saved and sends a KSN notification to the buyer.',
            icon: Icons.notifications_active_outlined,
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _emptyState({required bool filtered}) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 24),
    child: Center(
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: KsnColors.surfaceContainer,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.verified_user_outlined,
              color: KsnColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'No reservations here.',
            textAlign: TextAlign.center,
            style: KsnText.titleMd,
          ),
          const SizedBox(height: 6),
          Text(
            filtered
                ? 'No reservations match this status. Show all reservations to see the rest.'
                : 'Reservations on your listings will appear here.',
            textAlign: TextAlign.center,
            style: KsnText.bodyMd.variant,
          ),
          if (filtered) ...[
            const SizedBox(height: 16),
            KsnButton(
              label: 'Show all reservations',
              style: KsnButtonStyle.outlined,
              height: 44,
              expand: false,
              onPressed: () => setState(() => _filter = 'all'),
            ),
          ],
        ],
      ),
    ),
  );
}

class _ReservationCard extends StatelessWidget {
  const _ReservationCard({
    required this.reservation,
    required this.listing,
    required this.nextStageLabel,
    required this.holdLabel,
    required this.onAdvance,
    required this.onCancel,
    required this.onOpenListing,
    required this.onCopyEmail,
    required this.onCopyPhone,
    required this.onOpenHandover,
    required this.onMessageBuyer,
    required this.onShareProgress,
  });

  final Reservation reservation;
  final Listing? listing;
  final String? nextStageLabel;
  final String holdLabel;
  final VoidCallback? onAdvance, onCancel, onOpenListing;
  final VoidCallback onCopyEmail, onCopyPhone;
  final VoidCallback onOpenHandover, onMessageBuyer, onShareProgress;

  Widget _contactLine({
    required IconData icon,
    required String value,
    required VoidCallback onCopy,
  }) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return InkWell(
      onTap: onCopy,
      borderRadius: BorderRadius.circular(KsnRadius.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Icon(icon, size: 16, color: KsnColors.onSurfaceVariant),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                value,
                style: KsnText.labelMd,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(Icons.copy_rounded, size: 14, color: KsnColors.outline),
          ],
        ),
      ),
    );
  }

  Widget _fact(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: KsnText.labelSm.variant.weight(FontWeight.w700),
      ),
      const SizedBox(height: 2),
      Text(value, style: KsnText.labelMd),
    ],
  );

  Widget _trackerStep(
    int number,
    String label, {
    required bool done,
    required bool inProgress,
    required String status,
  }) {
    final active = done || inProgress;
    final icon = done
        ? Icons.check_circle
        : inProgress
        ? Icons.timelapse
        : Icons.radio_button_unchecked;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            icon,
            size: 18,
            color: active ? KsnColors.primary : KsnColors.outline,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$number. $label',
              style: KsnText.labelMd
                  .colored(
                    active ? KsnColors.onSurface : KsnColors.onSurfaceVariant,
                  )
                  .weight(active ? FontWeight.w600 : FontWeight.w500),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            status,
            style: KsnText.labelSm
                .colored(
                  inProgress ? KsnColors.primary : KsnColors.onSurfaceVariant,
                )
                .weight(inProgress ? FontWeight.w700 : FontWeight.w500),
          ),
        ],
      ),
    );
  }

  Widget _trackerPanel(int stageIndex) {
    final paidOn = _dateLabel(
      DateTime.tryParse(reservation.reservedAt)?.toLocal(),
    );
    final step2Done = stageIndex >= 2;
    final step3Done = stageIndex >= 3;
    final step4Done = stageIndex >= 3;
    return Container(
      key: ValueKey('closing-tracker-${reservation.reference}'),
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: KsnColors.surfaceLow,
        borderRadius: BorderRadius.circular(KsnRadius.md),
        border: Border.all(color: KsnColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Closing & title tracker',
                  style: KsnText.labelMd.weight(FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Stage ${stageIndex + 1} of ${kReservationStages.length}',
                style: KsnText.labelSm.colored(KsnColors.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _trackerStep(
            1,
            'Hold fee paid in escrow',
            done: true,
            inProgress: false,
            status: 'Paid $paidOn',
          ),
          _trackerStep(
            2,
            'Share certified TCT & Tax Dec',
            done: step2Done,
            inProgress: !step2Done,
            status: step2Done ? 'Done' : 'In progress',
          ),
          _trackerStep(
            3,
            'Deed of Sale & BIR eCAR',
            done: step3Done,
            inProgress: !step3Done && stageIndex == 2,
            status: step3Done
                ? 'Done'
                : (stageIndex == 2 ? 'In progress' : 'Pending'),
          ),
          _trackerStep(
            4,
            'Title transferred & payout',
            done: step4Done,
            inProgress: false,
            status: step4Done ? 'Done' : 'Pending',
          ),
        ],
      ),
    );
  }

  Widget _progressPanel(int stageIndex) {
    final milestones = [
      '1. Notarized Deed of Absolute Sale',
      '2. BIR CGT & Doc Stamp Tax paid',
      '3. BIR eCAR issued',
      '4. ROD Title (TCT) transferred',
      '5. Assessor Tax Dec updated',
    ];
    final doneCount = reservation.isCompleted ? 5 : 3;
    final fraction = doneCount / milestones.length;
    final percent = (fraction * 100).round();
    return Container(
      key: ValueKey('closing-progress-${reservation.reference}'),
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: KsnColors.surfaceLow,
        borderRadius: BorderRadius.circular(KsnRadius.md),
        border: Border.all(color: KsnColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${reservation.isCompleted ? 'Closed Deal' : 'In Closing'} · '
            'Stage ${stageIndex + 1} of ${kReservationStages.length}',
            style: KsnText.labelSm
                .colored(KsnColors.primary)
                .weight(FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  'BIR & ROD Title Transfer',
                  style: KsnText.labelMd.weight(FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$doneCount/${milestones.length} · $percent%',
                key: ValueKey('closing-progress-count-${reservation.reference}'),
                style: KsnText.labelSm
                    .colored(KsnColors.primary)
                    .weight(FontWeight.w600)
                    .tabular,
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(KsnRadius.full),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 6,
              backgroundColor: KsnColors.surfaceContainer,
              valueColor: const AlwaysStoppedAnimation(KsnColors.primary),
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < milestones.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Icon(
                    i < doneCount
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    size: 16,
                    color: i < doneCount
                        ? KsnColors.primary
                        : KsnColors.outline,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      milestones[i],
                      style: KsnText.labelMd.colored(
                        i < doneCount
                            ? KsnColors.onSurface
                            : KsnColors.onSurfaceVariant,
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

  @override
  Widget build(BuildContext context) {
    final stageIndex = reservationStageIndex(reservation.status);
    final stage = stageIndex >= 0 ? kReservationStages[stageIndex] : null;
    final stageLine = reservation.isCancelled
        ? 'Released — parcel back on the market'
        : stage == null
        ? reservationStatusLabel(reservation.status)
        : 'Stage ${stageIndex + 1} of ${kReservationStages.length} · ${stage.label}';
    final holdRemaining = reservationHoldRemainingLabel(reservation);
    final showProgress =
        reservation.status == 'payments' || reservation.status == 'completed';
    return KsnCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ReservationStatusBadge(reservation.status),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  reservation.reference,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KsnText.labelSm.variant,
                ),
              ),
            ],
          ),
          if (reservation.status == 'reserved') ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.lock_clock_outlined,
                  size: 16,
                  color: KsnColors.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '7-Day Hold · '
                    '${holdRemaining.isEmpty ? 'Hold window elapsed' : holdRemaining}',
                    key: ValueKey(
                      'hold-countdown-${reservation.reference}',
                    ),
                    style: KsnText.labelMd
                        .colored(KsnColors.primary)
                        .weight(FontWeight.w600),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Text(
            reservation.contactName.trim().isEmpty
                ? 'Buyer'
                : reservation.contactName.trim(),
            style: KsnText.titleMd,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          _contactLine(
            icon: Icons.mail_outline,
            value: reservation.contactEmail,
            onCopy: onCopyEmail,
          ),
          _contactLine(
            icon: Icons.phone_outlined,
            value: reservation.contactPhone,
            onCopy: onCopyPhone,
          ),
          const SizedBox(height: 10),
          NegotiationListingSummary(
            listing: listing,
            listingId: reservation.listingId,
            onTap: onOpenListing,
          ),
          const SizedBox(height: 12),
          const KsnDivider(),
          const SizedBox(height: 12),
          Text(
            stageLine,
            style: KsnText.labelMd
                .colored(KsnColors.primary)
                .weight(FontWeight.w600),
          ),
          if (stage != null && reservation.isActive && stage.description.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(stage.description, style: KsnText.labelSm.variant),
          ],
          if (nextStageLabel != null) ...[
            const SizedBox(height: 3),
            Text(
              'Next step: $nextStageLabel',
              style: KsnText.labelSm.variant.weight(FontWeight.w600),
            ),
          ],
          if (reservation.isActive && stageIndex >= 0)
            _trackerPanel(stageIndex),
          if (showProgress && stageIndex >= 0) _progressPanel(stageIndex),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _fact(
                  reservation.isClosed ? 'RESERVED ON' : 'HOLD EXPIRES',
                  reservation.isClosed
                      ? _dateLabel(
                          DateTime.tryParse(reservation.reservedAt)?.toLocal(),
                        )
                      : holdLabel,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _fact(
                  reservation.isClosed
                      ? 'FEE'
                      : 'Reservation fee '
                            '(${reservationMethodLabel(reservation.method)})',
                  reservation.isClosed
                      ? '${php(reservation.fee)} · '
                            '${reservationMethodLabel(reservation.method)}'
                      : _pesoDecimal(reservation.fee),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            reservation.isClosed
                ? 'Reserved ${negotiationDateLabel(reservation.reservedAt)}'
                : 'Escrow locked · Reserved ${negotiationDateLabel(reservation.reservedAt)}',
            style: KsnText.labelSm.variant,
          ),
          if (reservation.isActive) ...[
            const SizedBox(height: 12),
            KsnButton(
              key: ValueKey(
                'agent-reservation-upload-${reservation.reference}',
              ),
              label: 'Upload certified TCT & Tax Dec',
              icon: Icons.upload_file_outlined,
              style: KsnButtonStyle.tonal,
              height: 44,
              onPressed: onOpenHandover,
            ),
            const SizedBox(height: 8),
            KsnButton(
              key: ValueKey(
                'agent-reservation-message-${reservation.reference}',
              ),
              label: 'Message buyer',
              icon: Icons.chat_bubble_outline,
              style: KsnButtonStyle.outlined,
              height: 44,
              onPressed: onMessageBuyer,
            ),
            const SizedBox(height: 8),
            KsnButton(
              label: 'Advance stage',
              icon: Icons.arrow_forward,
              height: 44,
              onPressed: onAdvance,
            ),
            const SizedBox(height: 8),
            KsnButton(
              label: 'Cancel reservation',
              icon: Icons.cancel_outlined,
              style: KsnButtonStyle.outlined,
              height: 44,
              onPressed: onCancel,
            ),
          ] else if (reservation.isCompleted) ...[
            const SizedBox(height: 12),
            KsnButton(
              key: ValueKey(
                'agent-reservation-share-${reservation.reference}',
              ),
              label: 'Share progress',
              icon: Icons.ios_share_outlined,
              style: KsnButtonStyle.tonal,
              height: 44,
              onPressed: onShareProgress,
            ),
            const SizedBox(height: 8),
            KsnButton(
              key: ValueKey(
                'agent-reservation-message-${reservation.reference}',
              ),
              label: 'Message buyer',
              icon: Icons.chat_bubble_outline,
              style: KsnButtonStyle.outlined,
              height: 44,
              onPressed: onMessageBuyer,
            ),
            const SizedBox(height: 8),
            KsnButton(
              key: ValueKey(
                'agent-reservation-packet-${reservation.reference}',
              ),
              label: 'Open client handover packet',
              icon: Icons.folder_shared_outlined,
              height: 44,
              onPressed: onOpenHandover,
            ),
          ],
        ],
      ),
    );
  }
}
