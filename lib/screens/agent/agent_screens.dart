import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/auth_controller.dart';
import '../../auth/auth_models.dart';
import '../../config/supabase_config.dart';
import '../../data/repositories/repo_errors.dart';
import '../../data/schedule.dart';
import '../../models/agent_services.dart';
import '../../models/listing.dart';
import '../../models/negotiation.dart';
import '../../state/agent_leads_providers.dart';
import '../../state/agent_listings_providers.dart';
import '../../state/agent_services_providers.dart';
import '../../state/messages_providers.dart';
import '../../state/reservations_providers.dart';
import '../../state/visits_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';
import 'agent_common.dart';

const Map<String, int> _listingStatusOrder = {
  'active': 0,
  'pending_review': 1,
  'draft': 2,
  'paused': 3,
  'sold': 4,
};

List<Listing> _sortedListings(
  List<Listing> rows,
  String filter, {
  Set<String> reservedIds = const {},
}) {
  final filtered = switch (filter) {
    'all' => [...rows],
    'reserved' => [
      for (final row in rows)
        if (reservedIds.contains(row.id)) row,
    ],
    _ => [
      for (final row in rows)
        if (row.status == filter) row,
    ],
  };
  filtered.sort((a, b) {
    final order =
        (_listingStatusOrder[a.status] ?? 9) -
        (_listingStatusOrder[b.status] ?? 9);
    if (order != 0) return order;
    return (b.listedAt ?? '').compareTo(a.listedAt ?? '');
  });
  return filtered;
}

String _firstName(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return 'there';
  return trimmed.split(RegExp(r'\s+')).first;
}

String _nextViewingLabel(Viewing viewing) {
  if (viewing.status == 'confirmed') return 'Confirmed';
  if (viewing.status == 'requested') return 'Requested';
  return viewing.status;
}

// ───────────────────────── Dashboard ─────────────────────────

class AgentDashboardScreen extends ConsumerStatefulWidget {
  const AgentDashboardScreen({super.key});

  @override
  ConsumerState<AgentDashboardScreen> createState() =>
      _AgentDashboardScreenState();
}

class _AgentDashboardScreenState extends ConsumerState<AgentDashboardScreen> {
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final profile = auth.profile;
    if (profile == null) {
      return const Scaffold(
        backgroundColor: KsnColors.surface,
        body: SafeArea(child: KsnLoading(label: 'Loading workspace…')),
      );
    }
    final userId = profile.id;
    final listingsAsync = ref.watch(agentListingsProvider);
    final listings = listingsAsync.valueOrNull ?? const <Listing>[];
    final services =
        ref.watch(agentServicesProvider).valueOrNull ??
        AgentServicesState.initial();
    final threads = ref.watch(agentThreadsProvider);
    final advisorUnread = ref.watch(advisorUnreadMessagesProvider);
    final allVisits =
        ref.watch(visitsProvider).valueOrNull ?? const <Viewing>[];
    final agentVisits = [
      for (final viewing in allVisits)
        if (viewing.agentId == userId) viewing,
    ];
    final requestedVisitCount = agentVisits
        .where((viewing) => viewing.status == 'requested')
        .length;
    final activeVisitCount = agentVisits.where((v) => v.isActive).length;
    final activeVisits =
        [
          for (final viewing in agentVisits)
            if (viewing.isActive) viewing,
        ]..sort((a, b) {
          final byDate = a.dateKey.compareTo(b.dateKey);
          return byDate != 0 ? byDate : a.time.compareTo(b.time);
        });
    final nextViewing = activeVisits.isEmpty ? null : activeVisits.first;
    final leadCount = ref.watch(newLeadsCountProvider);
    final agentOffers =
        ref.watch(agentOffersProvider).valueOrNull ?? const <Offer>[];
    final submittedOfferCount = agentOffers
        .where((offer) => offer.status == 'submitted')
        .length;
    final activeOfferCount = agentOffers
        .where((offer) => offer.isActive)
        .length;
    final agentReservations =
        ref.watch(agentReservationsProvider).valueOrNull ??
        const <Reservation>[];
    final activeReservationCount = agentReservations
        .where((reservation) => reservation.isActive)
        .length;
    final activeReservations = [
      for (final reservation in agentReservations)
        if (reservation.isActive) reservation,
    ];
    final reservedIds = {
      for (final reservation in activeReservations) reservation.listingId,
    };
    Reservation? reservationFor(String listingId) {
      for (final reservation in activeReservations) {
        if (reservation.listingId == listingId) return reservation;
      }
      return null;
    }
    final followUpLeads = leadFollowUpQueue(ref.watch(agentLeadsProvider));

    final counts = <String, int>{
      'all': listings.length,
      'active': listings.where((l) => l.status == 'active').length,
      'reserved': listings.where((l) => reservedIds.contains(l.id)).length,
      'pending_review': listings
          .where((l) => l.status == 'pending_review')
          .length,
      'draft': listings.where((l) => l.status == 'draft').length,
      'paused': listings.where((l) => l.status == 'paused').length,
      'sold': listings.where((l) => l.status == 'sold').length,
    };
    final visible = _sortedListings(
      listings,
      _filter,
      reservedIds: reservedIds,
    );

    int signals(Listing listing) =>
        listingInquiryCount(threads, listing.id) +
        listingVisitCount(agentVisits, listing.id, userId);
    final performers =
        [
          for (final listing in listings)
            if (listing.status == 'active' || listing.status == 'paused')
              listing,
        ]..sort((a, b) {
          final diff = signals(b) - signals(a);
          if (diff != 0) return diff;
          return (b.listedAt ?? '').compareTo(a.listedAt ?? '');
        });
    final topPerformers = performers.take(3).toList();
    final maxSignals = topPerformers.isEmpty
        ? 1
        : (signals(topPerformers.first) > 0 ? signals(topPerformers.first) : 1);

    String listingTitle(String id) {
      for (final listing in listings) {
        if (listing.id == id) return listing.title;
      }
      return 'Listing';
    }

    final verificationMeta =
        kVerificationStatusMeta[services.verification.status] ??
        kVerificationStatusMeta['action_required']!;
    final missingDocs = services.missingDocCount;
    final dueInvoices = services.dueInvoiceCount;
    final awaitingInvoices = services.awaitingInvoiceCount;
    final billingNote = [
      if (dueInvoices > 0)
        '$dueInvoices ${dueInvoices == 1 ? 'invoice' : 'invoices'} awaiting payment',
      if (awaitingInvoices > 0)
        '$awaitingInvoices ${awaitingInvoices == 1 ? 'invoice' : 'invoices'} awaiting confirmation',
    ].join(' · ');
    final openBoostRequests = services.openBoostRequestCount;

    final tools = <({String label, String value, String note, IconData icon, VoidCallback onTap})>[
      (
        label: 'Inquiries',
        value: advisorUnread > 0
            ? '$advisorUnread unread'
            : '${threads.length} ${threads.length == 1 ? 'thread' : 'threads'}',
        note: 'Buyer conversations in KSN',
        icon: Icons.chat_bubble_outline,
        onTap: () => context.push('/agent/inbox'),
      ),
      (
        label: 'Visit requests',
        value: requestedVisitCount > 0
            ? '$requestedVisitCount awaiting confirmation'
            : '$activeVisitCount upcoming',
        note: 'Confirm, reschedule, or complete',
        icon: Icons.calendar_month_outlined,
        onTap: () => context.push('/agent/visits'),
      ),
      (
        label: 'Offers',
        value: submittedOfferCount > 0
            ? '$submittedOfferCount awaiting response'
            : '$activeOfferCount active ${activeOfferCount == 1 ? 'offer' : 'offers'}',
        note: 'Accept, counter, or decline buyer offers',
        icon: Icons.handshake_outlined,
        onTap: () => context.push('/agent/offers'),
      ),
      (
        label: 'Reservations',
        value:
            '$activeReservationCount active ${activeReservationCount == 1 ? 'hold' : 'holds'}',
        note: 'Advance stages and manage holds',
        icon: Icons.verified_user_outlined,
        onTap: () => context.push('/agent/reservations'),
      ),
      (
        label: 'Verification',
        value: verificationMeta.label,
        note: services.verification.status == 'verified'
            ? 'Documents on file'
            : services.verification.status == 'in_review'
            ? 'Admin review in progress'
            : '$missingDocs ${missingDocs == 1 ? 'document' : 'documents'} left to attach',
        icon: Icons.shield_outlined,
        onTap: () => context.push('/agent/verification'),
      ),
      (
        label: 'Billing',
        value: '${services.plan.name} · ${billingCycleLabel(services.cycle)}',
        note: billingNote.isEmpty ? 'All invoices paid' : billingNote,
        icon: Icons.credit_card_outlined,
        onTap: () => context.push('/agent/billing'),
      ),
      (
        label: 'Boosts',
        value: services.activeBoostCount > 0
            ? '${services.activeBoostCount} active'
            : openBoostRequests > 0
            ? '$openBoostRequests awaiting payment'
            : 'None running',
        note:
            '${counts['active']} live ${counts['active'] == 1 ? 'listing' : 'listings'} available to boost',
        icon: Icons.rocket_launch_outlined,
        onTap: () => context.push('/agent/boost-listing'),
      ),
    ];

    final attention =
        requestedVisitCount > 0 ||
        submittedOfferCount > 0 ||
        followUpLeads.isNotEmpty ||
        (counts['draft'] ?? 0) > 0 ||
        (counts['paused'] ?? 0) > 0;

    final tone = ksnAvatarToneColors(profile.avatarTone);

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, kDockInset + 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'AGENT WORKSPACE',
                  style: KsnText.labelSm.variant.weight(FontWeight.w700),
                ),
              ),
              GestureDetector(
                onTap: () => context.push('/agent/profile'),
                child: Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.6,
                  ),
                  padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
                  decoration: BoxDecoration(
                    color: KsnColors.primaryContainer,
                    borderRadius: BorderRadius.circular(KsnRadius.full),
                    border: Border.all(
                      color: KsnColors.primary.withValues(alpha: .15),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      KsnAvatar(
                        initials: getInitials(profile.name),
                        url: SupabaseConfig.avatarPublicUrl(profile.avatarPath),
                        size: 24,
                        bg: tone.bg,
                        fg: tone.fg,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Signed in · ${_firstName(profile.name)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KsnText.labelSm
                              .colored(KsnColors.primary)
                              .weight(FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Your parcels, '),
                TextSpan(
                  text: 'in hand.',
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
            'Inquiries and visit requests sync live with buyers. Listings, statuses, and services are saved to your account — published parcels appear in the public catalog.',
            style: KsnText.bodyMd.variant,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: KsnButton(
                  label: 'New listing',
                  icon: Icons.add,
                  height: 44,
                  onPressed: () => context.push('/agent/post-listing'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: KsnButton(
                  label: leadCount > 0
                      ? 'Leads inbox · $leadCount'
                      : 'Leads inbox',
                  icon: Icons.inbox_outlined,
                  style: KsnButtonStyle.outlined,
                  height: 44,
                  onPressed: () => context.go('/agent/leads'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          KsnButton(
            label: 'View public catalog',
            icon: Icons.arrow_outward,
            style: KsnButtonStyle.outlined,
            height: 44,
            onPressed: () => context.push('/search'),
          ),
          const SizedBox(height: 12),
          KsnCard(
            color: KsnColors.surfaceLow,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                _GrowthLink(
                  icon: Icons.insights_outlined,
                  label: 'Analytics',
                  note: 'Views, funnel & area pricing',
                  onTap: () => context.push('/agent/analytics'),
                ),
                const KsnDivider(),
                _GrowthLink(
                  icon: Icons.diversity_3_outlined,
                  label: 'Co-Broke',
                  note: 'PRC-safe broker splits',
                  onTap: () => context.push('/agent/co-broke'),
                ),
                const KsnDivider(),
                _GrowthLink(
                  icon: Icons.qr_code_2,
                  label: 'Flyer & QR',
                  note: 'FB/Viber copy & signboard',
                  onTap: () => context.push('/agent/flyer'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  icon: Icons.home_work_outlined,
                  value: '${counts['active']}',
                  label: 'Live listings',
                  note: '${counts['all']} parcels managed',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatCard(
                  icon: Icons.rocket_launch_outlined,
                  value: '${services.activeBoostCount}',
                  label: 'Active boosts',
                  note: 'Confirmed by KSN admin',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  icon: Icons.chat_bubble_outline,
                  value: '${threads.length}',
                  label: 'Buyer inquiries',
                  note: 'Live buyer conversations',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatCard(
                  icon: Icons.calendar_month_outlined,
                  value: '$activeVisitCount',
                  label: 'Visits booked',
                  note: requestedVisitCount > 0
                      ? '$requestedVisitCount awaiting confirmation'
                      : 'No visits awaiting confirmation',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final tool in tools)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: KsnCard(
                padding: const EdgeInsets.all(12),
                color: KsnColors.surfaceLow,
                onTap: tool.onTap,
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        color: KsnColors.primaryContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        tool.icon,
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
                            tool.label.toUpperCase(),
                            style: KsnText.labelSm.variant.weight(
                              FontWeight.w700,
                            ),
                          ),
                          Text(tool.value, style: KsnText.labelLg),
                          Text(tool.note, style: KsnText.labelSm.variant),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.arrow_outward,
                      size: 18,
                      color: KsnColors.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          if (followUpLeads.isNotEmpty) ...[
            const SizedBox(height: 12),
            KsnCard(
              color: KsnColors.secondaryContainer,
              borderColor: KsnColors.secondary.withValues(alpha: .4),
              padding: const EdgeInsets.all(12),
              onTap: () => context.go('/agent/leads'),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(
                      color: KsnColors.surface,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.schedule_send_outlined,
                      size: 18,
                      color: KsnColors.tertiary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Follow-up queue · ${followUpLeads.length} waiting 48h+',
                          style: KsnText.labelLg
                              .colored(KsnColors.onSecondaryContainer)
                              .weight(FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Tap to send financing sample or video tour',
                          style: KsnText.labelSm.variant,
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.arrow_forward,
                    size: 18,
                    color: KsnColors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ],
          if (nextViewing != null) ...[
            const SizedBox(height: 8),
            _NextViewingCard(
              viewing: nextViewing,
              listingTitle: listingTitle(nextViewing.listingId),
              label: _nextViewingLabel(nextViewing),
            ),
          ],
          const SizedBox(height: 8),
          _PlanSummaryCard(
            planName: services.plan.priceMonthly > 0
                ? '${services.plan.name} Agent Plan'
                : 'Free plan',
            payment: services.paymentMethod,
            note: billingNote.isEmpty
                ? 'Billing, boost receipts & payouts'
                : billingNote,
            onTap: () => context.push('/agent/billing'),
          ),
          const SizedBox(height: 24),
          Text('Your parcels', style: KsnText.headlineSm),
          const SizedBox(height: 4),
          Text(
            'Everything in this workspace · ${counts['all']} ${counts['all'] == 1 ? 'listing' : 'listings'}. Listing edits and statuses are saved to your account; inquiries and visits come from live records.',
            style: KsnText.labelMd.variant,
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final option in const [
                  ('all', 'All'),
                  ('active', 'Live'),
                  ('reserved', 'Reserved'),
                  ('pending_review', 'In review'),
                  ('draft', 'Drafts'),
                  ('paused', 'Paused'),
                  ('sold', 'Sold'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: KsnChip(
                      '${option.$2} (${counts[option.$1] ?? 0})',
                      compact: true,
                      selected: _filter == option.$1,
                      onTap: () => setState(() => _filter = option.$1),
                    ),
                  ),
              ],
            ),
          ),
          if (attention) ...[
            const SizedBox(height: 12),
            KsnCard(
              color: KsnColors.secondaryContainer,
              borderColor: KsnColors.secondary.withValues(alpha: .4),
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'NEEDS ATTENTION',
                    style: KsnText.labelSm
                        .colored(KsnColors.tertiary)
                        .weight(FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (requestedVisitCount > 0)
                        KsnChip(
                          '$requestedVisitCount visit ${requestedVisitCount == 1 ? 'request' : 'requests'} to confirm',
                          compact: true,
                          onTap: () => context.push('/agent/visits'),
                        ),
                      if (submittedOfferCount > 0)
                        KsnChip(
                          '$submittedOfferCount ${submittedOfferCount == 1 ? 'offer' : 'offers'} to answer',
                          compact: true,
                          onTap: () => context.push('/agent/offers'),
                        ),
                      if (followUpLeads.isNotEmpty)
                        KsnChip(
                          '${followUpLeads.length} ${followUpLeads.length == 1 ? 'lead' : 'leads'} waiting 48h+',
                          compact: true,
                          onTap: () => context.go('/agent/leads'),
                        ),
                      if ((counts['draft'] ?? 0) > 0)
                        KsnChip(
                          '${counts['draft']} ${counts['draft'] == 1 ? 'draft' : 'drafts'} to review',
                          compact: true,
                          onTap: () => setState(() => _filter = 'draft'),
                        ),
                      if ((counts['paused'] ?? 0) > 0)
                        KsnChip(
                          '${counts['paused']} paused ${counts['paused'] == 1 ? 'parcel' : 'parcels'}',
                          compact: true,
                          onTap: () => setState(() => _filter = 'paused'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          switch (listingsAsync) {
            AsyncLoading() when listings.isEmpty => const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: KsnLoading(label: 'Loading listings…'),
            ),
            AsyncError(:final error) => KsnErrorView(
              message: repositoryErrorMessage(
                error,
                'Unable to load your listings. Please try again.',
              ),
              onRetry: () => ref.read(agentListingsProvider.notifier).refresh(),
            ),
            _ =>
              visible.isEmpty
                  ? KsnCard(
                      color: KsnColors.surfaceLow,
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: const BoxDecoration(
                              color: KsnColors.primaryContainer,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.home_work_outlined,
                              size: 20,
                              color: KsnColors.primary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text('This shelf is empty.', style: KsnText.titleMd),
                          const SizedBox(height: 4),
                          Text(
                            'No parcels in this filter yet. Switch tabs or add a new listing to the workspace.',
                            textAlign: TextAlign.center,
                            style: KsnText.labelMd.variant,
                          ),
                          const SizedBox(height: 14),
                          KsnButton(
                            label: 'Create a listing',
                            icon: Icons.add,
                            style: KsnButtonStyle.outlined,
                            height: 44,
                            onPressed: () =>
                                context.push('/agent/post-listing'),
                          ),
                        ],
                      ),
                    )
                  : Column(
                      children: [
                        for (final listing in visible)
                          AgentListingCard(
                            listing: listing,
                            reservation: reservationFor(listing.id),
                          ),
                      ],
                    ),
          },
          const SizedBox(height: 16),
          KsnCard(
            color: KsnColors.surfaceLow,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TOP PERFORMERS',
                  style: KsnText.labelMd.variant.weight(FontWeight.w700),
                ),
                if (topPerformers.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      'Publish a listing to start collecting inquiries and visits.',
                      style: KsnText.labelMd.variant,
                    ),
                  )
                else
                  for (final listing in topPerformers)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Builder(
                        builder: (context) {
                          final inquiries = listingInquiryCount(
                            threads,
                            listing.id,
                          );
                          final visitCount = listingVisitCount(
                            agentVisits,
                            listing.id,
                            userId,
                          );
                          final fraction =
                              ((inquiries + visitCount) / maxSignals).clamp(
                                0.08,
                                1.0,
                              );
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      listing.title,
                                      style: KsnText.labelMd.weight(
                                        FontWeight.w600,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '$inquiries inq · $visitCount visits',
                                    style: KsnText.labelSm.variant.weight(
                                      FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  KsnRadius.full,
                                ),
                                child: LinearProgressIndicator(
                                  value: fraction.toDouble(),
                                  minHeight: 6,
                                  backgroundColor: KsnColors.surfaceContainer,
                                  color: KsnColors.primary,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                const SizedBox(height: 14),
                const KsnDivider(),
                const SizedBox(height: 10),
                Text(
                  'Ranked by inquiries and visits from live records.',
                  style: KsnText.labelSm.variant,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Listings, statuses, and services are saved to your account and sync live. Boosts activate after a KSN admin confirms payment.',
            style: KsnText.labelSm.variant,
          ),
        ],
      ),
    );
  }
}

class _PlanSummaryCard extends StatelessWidget {
  const _PlanSummaryCard({
    required this.planName,
    required this.payment,
    required this.note,
    required this.onTap,
  });

  final String planName, note;
  final SavedPaymentMethod? payment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final line = payment == null
        ? planName
        : '$planName · ${payment!.label} ${payment!.detail}';
    return KsnCard(
      color: KsnColors.surfaceLow,
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              color: KsnColors.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.workspace_premium_outlined,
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
                  line,
                  style: KsnText.labelLg.weight(FontWeight.w700),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(note, style: KsnText.labelSm.variant),
              ],
            ),
          ),
          const Icon(
            Icons.arrow_outward,
            size: 18,
            color: KsnColors.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

class _GrowthLink extends StatelessWidget {
  const _GrowthLink({
    required this.icon,
    required this.label,
    required this.note,
    required this.onTap,
  });

  final IconData icon;
  final String label, note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(
              color: KsnColors.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18, color: KsnColors.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: KsnText.labelLg),
                Text(
                  note,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KsnText.labelSm.variant,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(
            Icons.arrow_outward,
            size: 16,
            color: KsnColors.onSurfaceVariant,
          ),
        ],
      ),
    ),
  );
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.note,
  });

  final IconData icon;
  final String value, label, note;

  @override
  Widget build(BuildContext context) => KsnCard(
    color: KsnColors.surfaceLow,
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: KsnColors.onSurfaceVariant),
        const SizedBox(height: 6),
        Text(
          value,
          style: KsnText.headlineMd.tabular.colored(KsnColors.onSurface),
        ),
        const SizedBox(height: 2),
        Text(
          label.toUpperCase(),
          style: KsnText.labelSm.variant.weight(FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(note, style: KsnText.labelSm.variant),
      ],
    ),
  );
}

class _NextViewingCard extends StatelessWidget {
  const _NextViewingCard({
    required this.viewing,
    required this.listingTitle,
    required this.label,
  });

  final Viewing viewing;
  final String listingTitle, label;

  @override
  Widget build(BuildContext context) => KsnCard(
    color: KsnColors.primaryContainer.withValues(alpha: .35),
    borderColor: KsnColors.primaryContainer,
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.event_available_outlined,
              color: KsnColors.primary,
            ),
            const SizedBox(width: 8),
            Expanded(child: Text('Next buyer viewing', style: KsnText.titleMd)),
            label == 'Confirmed' ? KsnPill(label) : KsnPill.sand(label),
          ],
        ),
        const SizedBox(height: 8),
        Text('${viewing.contactName} · $listingTitle', style: KsnText.labelLg),
        Text(
          formatVisitWhen(viewing.dateKey, viewing.time),
          style: KsnText.labelMd.variant,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: KsnButton(
                label: 'Message buyer',
                height: 40,
                onPressed: () => context.push('/agent/inbox'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: KsnButton(
                label: 'Visit requests',
                style: KsnButtonStyle.outlined,
                height: 40,
                onPressed: () => context.push('/agent/visits'),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

// ───────────────────────── Manage listings ─────────────────────────

class ManageListingsScreen extends ConsumerStatefulWidget {
  const ManageListingsScreen({super.key});

  @override
  ConsumerState<ManageListingsScreen> createState() =>
      _ManageListingsScreenState();
}

class _ManageListingsScreenState extends ConsumerState<ManageListingsScreen> {
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final listingsAsync = ref.watch(agentListingsProvider);
    final listings = listingsAsync.valueOrNull ?? const <Listing>[];
    final agentReservations =
        ref.watch(agentReservationsProvider).valueOrNull ??
        const <Reservation>[];
    final activeReservations = [
      for (final reservation in agentReservations)
        if (reservation.isActive) reservation,
    ];
    final reservedIds = {
      for (final reservation in activeReservations) reservation.listingId,
    };
    Reservation? reservationFor(String listingId) {
      for (final reservation in activeReservations) {
        if (reservation.listingId == listingId) return reservation;
      }
      return null;
    }
    final counts = <String, int>{
      'all': listings.length,
      'active': listings.where((l) => l.status == 'active').length,
      'reserved': listings.where((l) => reservedIds.contains(l.id)).length,
      'pending_review': listings
          .where((l) => l.status == 'pending_review')
          .length,
      'draft': listings.where((l) => l.status == 'draft').length,
      'paused': listings.where((l) => l.status == 'paused').length,
      'sold': listings.where((l) => l.status == 'sold').length,
    };
    final visible = _sortedListings(
      listings,
      _filter,
      reservedIds: reservedIds,
    );

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, kDockInset + 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Manage listings', style: KsnText.headlineMd),
              ),
              SizedBox(
                width: 120,
                child: KsnButton(
                  label: 'Post lot',
                  icon: Icons.add,
                  height: 40,
                  onPressed: () => context.push('/agent/post-listing'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final option in const [
                  ('all', 'All'),
                  ('active', 'Live'),
                  ('reserved', 'Reserved'),
                  ('pending_review', 'In review'),
                  ('draft', 'Drafts'),
                  ('paused', 'Paused'),
                  ('sold', 'Sold'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: KsnChip(
                      '${option.$2} (${counts[option.$1] ?? 0})',
                      compact: true,
                      selected: _filter == option.$1,
                      onTap: () => setState(() => _filter = option.$1),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          switch (listingsAsync) {
            AsyncLoading() when listings.isEmpty => const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: KsnLoading(label: 'Loading listings…'),
            ),
            AsyncError(:final error) => KsnErrorView(
              message: repositoryErrorMessage(
                error,
                'Unable to load your listings. Please try again.',
              ),
              onRetry: () => ref.read(agentListingsProvider.notifier).refresh(),
            ),
            _ =>
              visible.isEmpty
                  ? const KsnEmptyView(
                      message:
                          'No parcels in this filter yet. Switch tabs or add a new listing to the workspace.',
                      icon: Icons.home_work_outlined,
                    )
                  : Column(
                      children: [
                        for (final listing in visible)
                          AgentListingCard(
                            listing: listing,
                            reservation: reservationFor(listing.id),
                            manageActions: true,
                          ),
                      ],
                    ),
          },
        ],
      ),
    );
  }
}
