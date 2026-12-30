import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/auth_models.dart';
import '../../data/repositories/repo_errors.dart';
import '../../data/schedule.dart';
import '../../models/agent_services.dart';
import '../../models/listing.dart';
import '../../models/negotiation.dart';
import '../../state/agent_leads_providers.dart';
import '../../state/agent_listings_providers.dart';
import '../../state/listings_providers.dart';
import '../../state/messages_providers.dart';
import '../../state/reservations_providers.dart';
import '../../state/visits_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';
import 'agent_common.dart';

const List<({String value, String label})> _statusFilters = [
  (value: 'all', label: 'All'),
  (value: 'new', label: 'New'),
  (value: 'contacted', label: 'Contacted'),
  (value: 'qualified', label: 'Qualified'),
  (value: 'closed', label: 'Closed'),
];

const List<({String value, String label})> _sourceFilters = [
  (value: 'all', label: 'All sources'),
  (value: 'viewing', label: 'Visit requests'),
  (value: 'offer', label: 'Offers'),
  (value: 'inquiry', label: 'Inquiries'),
  (value: 'direct', label: 'Direct'),
];

const Map<String, ({String label, IconData icon})> _advanceMeta = {
  'new': (label: 'Mark contacted', icon: Icons.check),
  'contacted': (label: 'Qualify', icon: Icons.auto_awesome_outlined),
  'qualified': (label: 'Close lead', icon: Icons.verified_outlined),
};

List<AgentLead> _sortedLeads(List<AgentLead> leads, String status, String source) {
  final filtered = [
    for (final lead in leads)
      if ((status == 'all' || lead.status == status) &&
          (source == 'all' || lead.source == source))
        lead,
  ];
  filtered.sort((a, b) {
    final order =
        (kLeadStatusOrder[a.status] ?? 9) - (kLeadStatusOrder[b.status] ?? 9);
    if (order != 0) return order;
    return b.createdAt.compareTo(a.createdAt);
  });
  return filtered;
}

class AgentLeadsScreen extends ConsumerStatefulWidget {
  const AgentLeadsScreen({super.key});

  @override
  ConsumerState<AgentLeadsScreen> createState() => _AgentLeadsScreenState();
}

class _AgentLeadsScreenState extends ConsumerState<AgentLeadsScreen> {
  String _statusFilter = 'all';
  String _sourceFilter = 'all';
  String? _busy;

  Listing? _findListing(String id, List<Listing> agentListings, List<Listing> catalog) {
    if (id.isEmpty) return null;
    for (final listing in agentListings) {
      if (listing.id == id) return listing;
    }
    for (final listing in catalog) {
      if (listing.id == id) return listing;
    }
    return null;
  }

  Future<void> _advance(AgentLead lead) async {
    final next = lead.nextStatus;
    if (next == null || _busy != null) return;
    setState(() => _busy = lead.id);
    try {
      await ref.read(agentLeadsStoreProvider.notifier).updateStatus(lead.id, next);
      if (!mounted) return;
      showKsnToast(
        context,
        next == 'closed'
            ? '${lead.name} closed out of the pipeline.'
            : '${lead.name} moved to ${leadStatusLabel(next).toLowerCase()}.',
      );
    } catch (error) {
      if (mounted) showKsnToast(context, agentActionError(error));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  void _resetFilters() => setState(() {
    _statusFilter = 'all';
    _sourceFilter = 'all';
  });

  void _copy(String value, String label) {
    Clipboard.setData(ClipboardData(text: value));
    showKsnToast(context, '$label copied: $value');
  }

  InquiryThread? _threadFor(AgentLead lead, List<InquiryThread> threads) {
    final name = lead.name.trim().toLowerCase();
    if (name.isEmpty) return null;
    for (final thread in threads) {
      if (thread.listingId == lead.listingId &&
          thread.buyerName.trim().toLowerCase() == name) {
        return thread;
      }
    }
    return null;
  }

  Future<void> _openOutreach(
    AgentLead lead, {
    required String eyebrow,
    required String title,
    required String body,
  }) async {
    final thread = _threadFor(lead, ref.read(agentThreadsProvider));
    final outcome = await showKsnSheet<String>(
      context,
      (_) => _LeadOutreachSheet(
        lead: lead,
        eyebrow: eyebrow,
        title: title,
        body: body,
        threadId: thread?.id,
      ),
    );
    if (outcome != null && mounted) {
      showKsnToast(
        context,
        outcome == 'sent'
            ? 'Message sent to ${lead.name}.'
            : 'Message copied for ${lead.name}.',
      );
    }
  }

  String _mapPinBody(AgentLead lead, Listing? listing) {
    final lot = listing;
    if (lot == null) {
      return 'Hi ${lead.name}, here is the location for listing ${lead.listingId}.';
    }
    return [
      'Hi ${lead.name}, here is the map pin for ${lot.title}:',
      '${lot.title} · ${lot.locationLine}',
      if (lot.latitude != null && lot.longitude != null)
        '${lot.latitude}, ${lot.longitude}',
      'Ref: ${lead.reference.isEmpty ? lot.id : lead.reference}',
    ].join('\n');
  }

  String _tctBody(AgentLead lead, Listing? listing) {
    final lot = listing;
    if (lot == null) {
      return 'Hi ${lead.name}, the title documents for listing ${lead.listingId} are not in this workspace yet. I will follow up with a copy.';
    }
    return [
      'Hi ${lead.name}, here is a quick title summary for ${lot.title}:',
      'Title: ${lot.titleLabel}',
      if (lot.titleStatus != null && lot.titleStatus!.trim().isNotEmpty)
        'Title type: ${lot.titleStatus}',
      ...lot.legalDetails.take(3),
      if (lot.hasPrice) 'Asking: ${php(lot.price!)}',
    ].join('\n');
  }

  String _financingBody(AgentLead lead, Listing? listing) {
    final lotTitle = listing?.title ?? 'your shortlisted lot';
    final price = listing?.price;
    return [
      'Hi ${lead.name}, here is a financing sample for $lotTitle:',
      if (price != null) 'Asking price: ${php(price)}',
      '20% down payment, balance spread over up to 12 monthly installments.',
      'Reply if you would like the full payment schedule.',
    ].join('\n');
  }

  String _videoTourBody(AgentLead lead, Listing? listing) {
    final lotTitle = listing?.title ?? 'the lot';
    return 'Hi ${lead.name}, I can record a live video walk-through of $lotTitle showing the frontage, road access, and boundaries. Which time today works for you?';
  }

  Future<void> _confirmViewing(AgentLead lead, Viewing viewing) async {
    if (_busy != null) return;
    setState(() => _busy = 'visit:${viewing.id}');
    try {
      await ref.read(visitsProvider.notifier).confirm(viewing.reference);
      if (!mounted) return;
      showKsnToast(
        context,
        'Visit confirmed. The buyer has been notified in KSN.',
      );
    } catch (error) {
      if (mounted) {
        showKsnToast(
          context,
          error is KsnActionException
              ? error.message
              : 'Unable to confirm this visit.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Viewing? _requestedViewingFor(AgentLead lead, List<Viewing> visits) {
    if (lead.source != 'viewing') return null;
    for (final visit in visits) {
      if (visit.reference == lead.reference && visit.status == 'requested') {
        return visit;
      }
    }
    return null;
  }

  bool _hasActiveHold(String listingId, List<Reservation> reservations) {
    if (listingId.isEmpty) return false;
    for (final reservation in reservations) {
      if (reservation.listingId == listingId && reservation.isActive) {
        return true;
      }
    }
    return false;
  }

  Future<void> _pickSource() async {
    final picked = await showKsnSheet<String>(
      context,
      (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const KsnSheetHandle(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Filter by source', style: KsnText.headlineSm),
              ),
            ),
            for (final option in _sourceFilters)
              ListTile(
                title: Text(
                  option.label,
                  style: KsnText.bodyLg.weight(
                    option.value == _sourceFilter
                        ? FontWeight.w600
                        : FontWeight.w400,
                  ),
                ),
                trailing: option.value == _sourceFilter
                    ? const Icon(Icons.check, color: KsnColors.primary)
                    : null,
                onTap: () => Navigator.of(sheetContext).pop(option.value),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _sourceFilter = picked);
  }

  @override
  Widget build(BuildContext context) {
    final leads = ref.watch(agentLeadsProvider);
    final counts = ref.watch(leadStatusCountsProvider);
    final storeAsync = ref.watch(agentLeadsStoreProvider);
    final agentListings =
        ref.watch(agentListingsProvider).valueOrNull ?? const <Listing>[];
    final catalog = ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];
    final visible = _sortedLeads(leads, _statusFilter, _sourceFilter);
    final newCount = counts['new'] ?? 0;
    final offers =
        ref.watch(agentOffersProvider).valueOrNull ?? const <Offer>[];
    final openOffers = offers
        .where(
          (offer) => offer.status == 'submitted' || offer.status == 'countered',
        )
        .length;
    final visits = ref.watch(visitsProvider).valueOrNull ?? const <Viewing>[];
    final reservations =
        ref.watch(agentReservationsProvider).valueOrNull ??
        const <Reservation>[];
    final threads = ref.watch(agentThreadsProvider);
    final followUpLeads = leadFollowUpQueue(visible);
    final sourceLabel = _sourceFilters
        .firstWhere(
          (option) => option.value == _sourceFilter,
          orElse: () => _sourceFilters.first,
        )
        .label;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, kDockInset + 24),
        children: [
          Text(
            'AGENT WORKSPACE · LEADS INBOX',
            style: KsnText.labelSm.variant.weight(FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Leads, '),
                TextSpan(
                  text: 'in focus.',
                  style: const TextStyle(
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
            'Walk-ins, visits, and offers across your parcels. Triage each buyer and move the conversation toward a reservation.',
            style: KsnText.bodyMd.variant,
          ),
          const SizedBox(height: 14),
          KsnPill('$newCount new', icon: Icons.inbox_outlined),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: KsnButton(
                  label: 'Calendar',
                  icon: Icons.calendar_month_outlined,
                  style: KsnButtonStyle.outlined,
                  height: 40,
                  onPressed: () => context.push('/agent/visits'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: KsnButton(
                  label: openOffers > 0 ? 'Offers ($openOffers)' : 'Offers',
                  icon: Icons.handshake_outlined,
                  style: KsnButtonStyle.outlined,
                  height: 40,
                  onPressed: () => context.push('/agent/offers'),
                ),
              ),
            ],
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
                      '${option.label} (${option.value == 'all' ? leads.length : counts[option.value] ?? 0})',
                      compact: true,
                      selected: _statusFilter == option.value,
                      onTap: () => setState(() => _statusFilter = option.value),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                'SOURCE',
                style: KsnText.labelSm.variant.weight(FontWeight.w700),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: InkWell(
                  borderRadius: BorderRadius.circular(KsnRadius.full),
                  onTap: _pickSource,
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: KsnColors.surfaceLow,
                      borderRadius: BorderRadius.circular(KsnRadius.full),
                      border: Border.all(color: KsnColors.outlineVariant),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            sourceLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: KsnText.labelMd.variant,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.expand_more,
                          size: 18,
                          color: KsnColors.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (followUpLeads.isNotEmpty) ...[
            const SizedBox(height: 16),
            _FollowUpQueue(
              leads: followUpLeads,
              listingFor: (lead) =>
                  _findListing(lead.listingId, agentListings, catalog),
              actionsDisabled: _busy != null,
              onFinancing: (lead) => _openOutreach(
                lead,
                eyebrow: 'Follow-up · Financing sample',
                title: 'Send financing sample',
                body: _financingBody(
                  lead,
                  _findListing(lead.listingId, agentListings, catalog),
                ),
              ),
              onVideoTour: (lead) => _openOutreach(
                lead,
                eyebrow: 'Follow-up · Video tour',
                title: 'Offer a live video tour',
                body: _videoTourBody(
                  lead,
                  _findListing(lead.listingId, agentListings, catalog),
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  'INBOX',
                  style: KsnText.labelMd.variant.weight(FontWeight.w700),
                ),
              ),
              Text(
                '${visible.length} ${visible.length == 1 ? 'lead' : 'leads'}',
                style: KsnText.labelMd.variant,
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (leads.isEmpty && storeAsync.isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: KsnLoading(label: 'Loading leads…'),
            )
          else if (visible.isEmpty)
            _EmptyInbox(onClear: _resetFilters)
          else
            for (final (index, lead) in visible.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Builder(
                  builder: (_) {
                    final listing = _findListing(
                      lead.listingId,
                      agentListings,
                      catalog,
                    );
                    final thread = _threadFor(lead, threads);
                    final requestedViewing = _requestedViewingFor(
                      lead,
                      visits,
                    );
                    final hasHold = _hasActiveHold(
                      lead.listingId,
                      reservations,
                    );
                    return _LeadCard(
                      lead: lead,
                      listing: listing,
                      tone: kAvatarTones[index % kAvatarTones.length],
                      busy: _busy == lead.id,
                      actionsDisabled: _busy != null,
                      onAdvance: () => _advance(lead),
                      onEmail: lead.email.isBlank
                          ? null
                          : () => _copy(lead.email, 'Email'),
                      onCall: lead.phone.isBlank
                          ? null
                          : () => _copy(lead.phone, 'Phone'),
                      onSendMapPin: listing == null
                          ? null
                          : () => _openOutreach(
                              lead,
                              eyebrow: 'Buyer outreach · Map pin',
                              title: 'Send Map Pin',
                              body: _mapPinBody(lead, listing),
                            ),
                      onSendTct: listing == null
                          ? null
                          : () => _openOutreach(
                              lead,
                              eyebrow: 'Buyer outreach · Title',
                              title: 'Send TCT Summary',
                              body: _tctBody(lead, listing),
                            ),
                      onReplyInChat: () => context.push(
                        thread == null
                            ? '/agent/inbox'
                            : '/agent/inbox?thread=${Uri.encodeQueryComponent(thread.id)}',
                      ),
                      onConfirmViewing: requestedViewing == null
                          ? null
                          : () => _confirmViewing(lead, requestedViewing),
                      onReviewOffer: lead.source == 'offer'
                          ? () => context.push('/agent/offers')
                          : null,
                      onTrackHold: hasHold
                          ? () => context.push('/agent/reservations')
                          : null,
                    );
                  },
                ),
              ),
          const SizedBox(height: 8),
          Text(
            'Leads are saved to your account — visit requests and offers on your listings, plus any inquiries saved to your account. Stage changes persist when you refresh.',
            style: KsnText.labelSm.variant,
          ),
        ],
      ),
    );
  }
}

extension on String {
  bool get isBlank => trim().isEmpty;
}

class _EmptyInbox extends StatelessWidget {
  const _EmptyInbox({required this.onClear});
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 28),
    child: Column(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: const BoxDecoration(
            color: KsnColors.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.inbox_outlined, color: KsnColors.primary),
        ),
        const SizedBox(height: 14),
        Text(
          'INBOX ZERO',
          style: KsnText.labelSm.variant.weight(FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text('Nothing in this view.', style: KsnText.headlineSm),
        const SizedBox(height: 6),
        Text(
          'No leads match this combination of status and source. Clear the filters to see the full inbox.',
          textAlign: TextAlign.center,
          style: KsnText.bodyMd.variant,
        ),
        const SizedBox(height: 14),
        KsnButton(
          label: 'Clear filters',
          style: KsnButtonStyle.outlined,
          height: 44,
          expand: false,
          onPressed: onClear,
        ),
      ],
    ),
  );
}

class _LeadCard extends StatelessWidget {
  const _LeadCard({
    required this.lead,
    required this.listing,
    required this.tone,
    required this.busy,
    required this.actionsDisabled,
    required this.onAdvance,
    required this.onEmail,
    required this.onCall,
    required this.onSendMapPin,
    required this.onSendTct,
    required this.onReplyInChat,
    required this.onConfirmViewing,
    required this.onReviewOffer,
    required this.onTrackHold,
  });

  final AgentLead lead;
  final Listing? listing;
  final String tone;
  final bool busy, actionsDisabled;
  final VoidCallback onAdvance;
  final VoidCallback? onEmail, onCall;
  final VoidCallback? onSendMapPin, onSendTct, onReplyInChat;
  final VoidCallback? onConfirmViewing, onReviewOffer, onTrackHold;

  @override
  Widget build(BuildContext context) {
    final next = lead.nextStatus;
    final advance = next == null ? null : _advanceMeta[lead.status];
    final colors = ksnAvatarToneColors(tone);
    final reference = lead.reference.trim();
    final relative = relativeTimeLabel(lead.createdAt);
    final listingItem = listing;

    Widget iconAction({
      required String tooltip,
      required IconData icon,
      required VoidCallback? onTap,
    }) => Tooltip(
      message: tooltip,
      child: KsnIconButton(
        icon,
        onTap: actionsDisabled ? null : onTap,
        filled: true,
        size: 38,
        color: KsnColors.onSurfaceVariant,
      ),
    );

    return KsnCard(
      color: KsnColors.surfaceLow,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              KsnAvatar(
                initials: getInitials(lead.name),
                size: 44,
                bg: colors.bg,
                fg: colors.fg,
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
                        Text(
                          (reference.isEmpty ? 'Live lead' : reference)
                              .toUpperCase(),
                          style: KsnText.labelSm.variant.weight(
                            FontWeight.w700,
                          ),
                        ),
                        LeadStatusBadge(status: lead.status),
                        Text(
                          leadSourceLabel(lead.source),
                          style: KsnText.labelSm.variant.weight(
                            FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            lead.name,
                            style: KsnText.titleMd,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (relative.isNotEmpty)
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: MediaQuery.sizeOf(context).width * 0.4,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: Text(
                                relative,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.right,
                                style: KsnText.labelSm.variant,
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (listingItem != null) ...[
                      const SizedBox(height: 4),
                      InkWell(
                        onTap: () =>
                            context.push('/property/${listingItem.id}'),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.place_outlined,
                              size: 14,
                              color: KsnColors.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                '${listingItem.title} · ${listingItem.city}',
                                style: KsnText.labelSm.variant,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (lead.note.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        lead.note,
                        style: KsnText.labelMd.variant,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (next != null && advance != null)
                KsnButton(
                  label: busy ? 'Saving...' : advance.label,
                  icon: advance.icon,
                  style: next == 'closed'
                      ? KsnButtonStyle.outlined
                      : KsnButtonStyle.primary,
                  height: 38,
                  expand: false,
                  onPressed: actionsDisabled ? null : onAdvance,
                ),
              if (onConfirmViewing != null)
                KsnButton(
                  label: 'Confirm Viewing',
                  icon: Icons.event_available_outlined,
                  height: 38,
                  expand: false,
                  onPressed: actionsDisabled ? null : onConfirmViewing,
                ),
              if (onReviewOffer != null)
                KsnButton(
                  label: 'Review offer',
                  icon: Icons.handshake_outlined,
                  style: KsnButtonStyle.outlined,
                  height: 38,
                  expand: false,
                  onPressed: actionsDisabled ? null : onReviewOffer,
                ),
              if (onTrackHold != null)
                KsnButton(
                  label: 'Track hold',
                  icon: Icons.lock_clock_outlined,
                  style: KsnButtonStyle.outlined,
                  height: 38,
                  expand: false,
                  onPressed: actionsDisabled ? null : onTrackHold,
                ),
              if (onSendMapPin != null)
                KsnButton(
                  label: 'Send Map Pin',
                  icon: Icons.location_on_outlined,
                  style: KsnButtonStyle.outlined,
                  height: 38,
                  expand: false,
                  onPressed: actionsDisabled ? null : onSendMapPin,
                ),
              if (onSendTct != null)
                KsnButton(
                  label: 'Send TCT Summary',
                  icon: Icons.description_outlined,
                  style: KsnButtonStyle.outlined,
                  height: 38,
                  expand: false,
                  onPressed: actionsDisabled ? null : onSendTct,
                ),
              if (onReplyInChat != null)
                KsnButton(
                  label: 'Reply in chat',
                  icon: Icons.chat_bubble_outline,
                  style: KsnButtonStyle.outlined,
                  height: 38,
                  expand: false,
                  onPressed: actionsDisabled ? null : onReplyInChat,
                ),
              if (onEmail != null)
                iconAction(
                  tooltip: 'Copy email for ${lead.name}',
                  icon: Icons.mail_outline,
                  onTap: onEmail,
                ),
              if (onCall != null)
                iconAction(
                  tooltip: 'Copy phone for ${lead.name}',
                  icon: Icons.phone_outlined,
                  onTap: onCall,
                ),
              if (listingItem != null)
                iconAction(
                  tooltip: 'View ${listingItem.title}',
                  icon: Icons.arrow_outward,
                  onTap: () => context.push('/property/${listingItem.id}'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FollowUpQueue extends StatelessWidget {
  const _FollowUpQueue({
    required this.leads,
    required this.listingFor,
    required this.actionsDisabled,
    required this.onFinancing,
    required this.onVideoTour,
  });

  final List<AgentLead> leads;
  final Listing? Function(AgentLead lead) listingFor;
  final bool actionsDisabled;
  final void Function(AgentLead lead) onFinancing, onVideoTour;

  @override
  Widget build(BuildContext context) => KsnCard(
    color: KsnColors.secondaryContainer.withValues(alpha: .4),
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(
                Icons.hourglass_bottom,
                size: 18,
                color: KsnColors.onSecondaryContainer,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Follow-up queue · ${leads.length} waiting 48h+',
                style: KsnText.titleMd,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Tap to send financing sample or video tour',
          style: KsnText.labelMd.variant,
        ),
        const SizedBox(height: 10),
        for (final (index, lead) in leads.indexed) ...[
          if (index > 0) const SizedBox(height: 10),
          Container(
            key: ValueKey('follow-up-${lead.id}'),
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: KsnColors.surface,
              borderRadius: BorderRadius.circular(KsnRadius.md),
              border: Border.all(color: KsnColors.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lead.name,
                  style: KsnText.labelLg,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${listingFor(lead)?.title ?? 'Listing ${lead.listingId}'} · ${leadSourceLabel(lead.source)}',
                  style: KsnText.labelSm.variant,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    KsnButton(
                      label: 'Send Financing Sample',
                      icon: Icons.calculate_outlined,
                      style: KsnButtonStyle.outlined,
                      height: 36,
                      expand: false,
                      onPressed: actionsDisabled
                          ? null
                          : () => onFinancing(lead),
                    ),
                    KsnButton(
                      label: 'Offer Video Tour',
                      icon: Icons.videocam_outlined,
                      style: KsnButtonStyle.outlined,
                      height: 36,
                      expand: false,
                      onPressed: actionsDisabled
                          ? null
                          : () => onVideoTour(lead),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

class _LeadOutreachSheet extends ConsumerStatefulWidget {
  const _LeadOutreachSheet({
    required this.lead,
    required this.eyebrow,
    required this.title,
    required this.body,
    required this.threadId,
  });

  final AgentLead lead;
  final String eyebrow, title, body;
  final String? threadId;

  @override
  ConsumerState<_LeadOutreachSheet> createState() => _LeadOutreachSheetState();
}

class _LeadOutreachSheetState extends ConsumerState<_LeadOutreachSheet> {
  bool _sending = false;
  String? _error;

  void _copy() {
    Clipboard.setData(ClipboardData(text: widget.body));
    Navigator.pop(context, 'copied');
  }

  Future<void> _send() async {
    final threadId = widget.threadId;
    if (threadId == null || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref
          .read(messagesProvider.notifier)
          .sendMessage(threadId: threadId, body: widget.body);
      if (!mounted) return;
      Navigator.pop(context, 'sent');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = error is KsnActionException
            ? error.message
            : 'Unable to send this message. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final threadId = widget.threadId;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const KsnSheetHandle(),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.eyebrow.toUpperCase(),
                          style: KsnText.labelSm
                              .colored(KsnColors.tertiary)
                              .weight(FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Text(widget.title, style: KsnText.headlineSm),
                      ],
                    ),
                  ),
                  KsnIconButton(
                    Icons.close,
                    onTap: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              KsnNotice(
                message: threadId == null
                    ? 'No KSN chat thread with ${widget.lead.name} yet for this listing. Copy the message and send it from your own channel.'
                    : 'Sending adds this to your KSN chat with ${widget.lead.name} and notifies them.',
                icon: threadId == null
                    ? Icons.info_outline
                    : Icons.chat_bubble_outline,
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: KsnColors.surfaceLow,
                  borderRadius: BorderRadius.circular(KsnRadius.md),
                  border: Border.all(color: KsnColors.outlineVariant),
                ),
                child: SelectableText(widget.body, style: KsnText.bodyMd),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                KsnNotice(
                  message: _error!,
                  tone: KsnNoticeTone.error,
                  icon: Icons.error_outline,
                ),
              ],
              const SizedBox(height: 14),
              if (threadId == null)
                KsnButton(
                  label: 'Copy message',
                  icon: Icons.copy_rounded,
                  height: 46,
                  onPressed: _copy,
                )
              else ...[
                KsnButton(
                  label: _sending ? 'Sending...' : 'Send in chat',
                  icon: Icons.send_outlined,
                  height: 46,
                  onPressed: _sending ? null : _send,
                ),
                const SizedBox(height: 8),
                KsnButton(
                  label: 'Copy instead',
                  icon: Icons.copy_rounded,
                  style: KsnButtonStyle.outlined,
                  height: 44,
                  onPressed: _sending ? null : _copy,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
