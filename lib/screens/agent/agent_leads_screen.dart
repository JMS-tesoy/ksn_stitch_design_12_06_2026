import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/auth_models.dart';
import '../../data/schedule.dart';
import '../../models/agent_services.dart';
import '../../models/listing.dart';
import '../../state/agent_leads_providers.dart';
import '../../state/agent_listings_providers.dart';
import '../../state/listings_providers.dart';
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

  Future<void> _simulate(List<Listing> agentListings, List<Listing> catalog) async {
    if (_busy != null) return;
    setState(() => _busy = 'new');
    try {
      final lead = await ref.read(agentLeadsStoreProvider.notifier).simulate();
      if (!mounted) return;
      final listing = _findListing(lead.listingId, agentListings, catalog);
      showKsnToast(
        context,
        'New lead: ${lead.name}${listing != null ? ' · ${listing.title}' : ''}.',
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
          Row(
            children: [
              KsnPill('$newCount new', icon: Icons.inbox_outlined),
              const SizedBox(width: 8),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: KsnButton(
                    label: _busy == 'new' ? 'Adding lead...' : 'Simulate new lead',
                    icon: Icons.person_add_alt_outlined,
                    style: KsnButtonStyle.outlined,
                    height: 40,
                    expand: false,
                    onPressed: _busy == null
                        ? () => _simulate(agentListings, catalog)
                        : null,
                  ),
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
                child: _LeadCard(
                  lead: lead,
                  listing: _findListing(lead.listingId, agentListings, catalog),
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
                ),
              ),
          const SizedBox(height: 8),
          Text(
            'Leads are saved to your account — direct leads added here, plus visit requests and offers on your listings. Stage changes persist when you refresh.',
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
  });

  final AgentLead lead;
  final Listing? listing;
  final String tone;
  final bool busy, actionsDisabled;
  final VoidCallback onAdvance;
  final VoidCallback? onEmail, onCall;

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
                          Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: Text(
                              relative,
                              style: KsnText.labelSm.variant,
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
