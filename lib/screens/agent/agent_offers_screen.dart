import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/repositories/repo_errors.dart';
import '../../models/listing.dart';
import '../../models/negotiation.dart';
import '../../router/navigation.dart';
import '../../state/agent_leads_providers.dart';
import '../../state/agent_listings_providers.dart';
import '../../state/listings_providers.dart';
import '../../state/reservations_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';
import '../buyer/negotiation_common.dart';
import '../buyer/offers_screens.dart' show OfferStatusBadge;
import 'agent_common.dart';

const List<({String value, String label})> _statusFilters = [
  (value: 'all', label: 'All'),
  (value: 'submitted', label: 'Submitted'),
  (value: 'countered', label: 'Countered'),
  (value: 'accepted', label: 'Accepted'),
  (value: 'declined', label: 'Declined'),
  (value: 'withdrawn', label: 'Withdrawn'),
];

const Map<String, int> _statusOrder = {
  'submitted': 0,
  'countered': 1,
  'accepted': 2,
  'declined': 3,
  'withdrawn': 4,
};

List<Offer> _sortedOffers(List<Offer> offers, String status) {
  final filtered = [
    for (final offer in offers)
      if (status == 'all' || offer.status == status) offer,
  ];
  filtered.sort((a, b) {
    final order =
        (_statusOrder[a.status] ?? 9) - (_statusOrder[b.status] ?? 9);
    if (order != 0) return order;
    return b.createdAt.compareTo(a.createdAt);
  });
  return filtered;
}

class AgentOffersScreen extends ConsumerStatefulWidget {
  const AgentOffersScreen({super.key});

  @override
  ConsumerState<AgentOffersScreen> createState() => _AgentOffersScreenState();
}

class _AgentOffersScreenState extends ConsumerState<AgentOffersScreen> {
  String _filter = 'all';

  Listing? _findListing(List<Listing> agentListings, List<Listing> catalog, String id) {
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

  Future<void> _accept(Offer offer, Listing? listing) async {
    if (offer.status != 'submitted') return;
    final title = listing?.title ?? 'Listing ${offer.listingId}';
    await showAgentActionDialog(
      context,
      eyebrow: 'Accept offer',
      title: 'Accept ${offer.reference}?',
      body:
          '${offer.buyerName} offered ${php(offer.amount)} for $title. Accepting locks the parcel to this buyer and notifies them in KSN so they can reserve the lot next.',
      cancelLabel: 'Not yet',
      confirmLabel: 'Accept offer',
      busyLabel: 'Accepting...',
      confirmIcon: Icons.check_circle_outline,
      onConfirm: () async {
        await ref
            .read(agentOffersProvider.notifier)
            .agentRespond(offer.reference, 'accept');
        if (mounted) {
          showKsnToast(
            context,
            'Offer ${offer.reference} accepted. ${offer.buyerName} has been notified in KSN.',
          );
        }
      },
    );
  }

  Future<void> _counter(Offer offer, Listing? listing) async {
    if (offer.status != 'submitted') return;
    final message = await showKsnSheet<String>(
      context,
      (_) => _AgentCounterSheet(offer: offer, listing: listing),
    );
    if (message != null && mounted) showKsnToast(context, message);
  }

  Future<void> _decline(Offer offer, Listing? listing) async {
    final releasing = offer.isAccepted;
    final title = listing?.title ?? 'Listing ${offer.listingId}';
    await showAgentActionDialog(
      context,
      eyebrow: releasing ? 'Release accepted offer' : 'Decline offer',
      title: releasing
          ? 'Release ${offer.reference}?'
          : 'Decline ${offer.reference}?',
      body: releasing
          ? '${offer.buyerName}\'s accepted offer of ${php(offer.amount)} for $title will be released and the parcel returns to open offers. This cannot be undone, and an active reservation blocks releasing the offer.'
          : '${offer.buyerName}\'s offer of ${php(offer.amount)} for $title will be declined. The buyer will be notified in KSN. This cannot be undone.',
      cancelLabel: 'Keep it',
      confirmLabel: releasing ? 'Release offer' : 'Decline offer',
      busyLabel: 'Saving...',
      confirmIcon: releasing
          ? Icons.lock_open_outlined
          : Icons.cancel_outlined,
      onConfirm: () async {
        await ref
            .read(agentOffersProvider.notifier)
            .agentRespond(offer.reference, 'decline');
        if (mounted) {
          showKsnToast(
            context,
            releasing
                ? 'Offer ${offer.reference} released. The parcel is open to offers again.'
                : 'Offer ${offer.reference} declined. ${offer.buyerName} has been notified in KSN.',
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final offersAsync = ref.watch(agentOffersProvider);
    final all = offersAsync.valueOrNull ?? const <Offer>[];
    final counts = <String, int>{
      'all': all.length,
      'submitted': all.where((offer) => offer.status == 'submitted').length,
      'countered': all.where((offer) => offer.status == 'countered').length,
      'accepted': all.where((offer) => offer.status == 'accepted').length,
      'declined': all.where((offer) => offer.status == 'declined').length,
      'withdrawn': all.where((offer) => offer.status == 'withdrawn').length,
    };
    final submittedCount = counts['submitted'] ?? 0;
    final visible = _sortedOffers(all, _filter);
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
    final reservations =
        ref.watch(agentReservationsProvider).valueOrNull ??
        const <Reservation>[];

    String closingRoute(Offer offer) {
      for (final reservation in reservations) {
        if (reservation.listingId == offer.listingId &&
            reservation.isActive) {
          return '/agent/reservations/${Uri.encodeComponent(reservation.reference)}/handover';
        }
      }
      return '/agent/reservations';
    }

    return KsnPage(
      title: 'Offers',
      subtitle: 'Agent workspace',
      onBack: () => ksnPop(context, fallback: '/agent/dashboard'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'AGENT WORKSPACE · OFFERS',
            style: KsnText.labelSm.variant.weight(FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              children: const [
                TextSpan(text: 'Offers, '),
                TextSpan(
                  text: 'in focus.',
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
            'Review offers on your listings. Accept, counter, or decline — the buyer is notified in KSN and every response is recorded in the negotiation trail.',
            style: KsnText.bodyMd.variant,
          ),
          const SizedBox(height: 12),
          KsnPill(
            '$submittedCount awaiting response',
            icon: Icons.handshake_outlined,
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Offers', style: KsnText.headlineSm),
                    const SizedBox(height: 2),
                    Text(
                      '${visible.length} ${visible.length == 1 ? 'offer' : 'offers'} · $filterLabel',
                      style: KsnText.labelMd.variant,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (offersAsync.isLoading && all.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: KsnLoading(label: 'Loading offers…'),
            )
          else if (offersAsync.hasError && all.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: KsnErrorView(
                message: repositoryErrorMessage(
                  offersAsync.error,
                  'Unable to load offers. Check your connection and try again.',
                ),
                onRetry: () => ref.read(agentOffersProvider.notifier).refresh(),
              ),
            )
          else if (visible.isEmpty)
            _emptyState(filtered: _filter != 'all')
          else
            for (final offer in visible)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _OfferCard(
                  offer: offer,
                  listing: _findListing(agentListings, catalog, offer.listingId),
                  onAccept: offer.status == 'submitted'
                      ? () => _accept(
                          offer,
                          _findListing(
                            agentListings,
                            catalog,
                            offer.listingId,
                          ),
                        )
                      : null,
                  onCounter: offer.status == 'submitted'
                      ? () => _counter(
                          offer,
                          _findListing(
                            agentListings,
                            catalog,
                            offer.listingId,
                          ),
                        )
                      : null,
                  onDecline: (offer.status == 'submitted' || offer.isAccepted)
                      ? () => _decline(
                          offer,
                          _findListing(
                            agentListings,
                            catalog,
                            offer.listingId,
                          ),
                        )
                      : null,
                  onOpenListing: () => context.push('/property/${offer.listingId}'),
                  onCopyEmail: () => _copy(offer.buyerEmail, 'Email for ${offer.buyerName}'),
                  onCopyPhone: () => _copy(offer.buyerPhone, 'Phone for ${offer.buyerName}'),
                  onTrackClosing: offer.isAccepted
                      ? () => context.push(closingRoute(offer))
                      : null,
                ),
              ),
          const SizedBox(height: 8),
          KsnNotice(
            message:
                'Only offers for your listings appear here. Accepting or countering updates the buyer’s offer and sends a KSN notification; an active reservation must be cancelled before an accepted offer can be released.',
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
              Icons.handshake_outlined,
              color: KsnColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'No offers here.',
            textAlign: TextAlign.center,
            style: KsnText.titleMd,
          ),
          const SizedBox(height: 6),
          Text(
            filtered
                ? 'No offers match this status. Show all offers to see the rest.'
                : 'Offers submitted on your listings will appear here.',
            textAlign: TextAlign.center,
            style: KsnText.bodyMd.variant,
          ),
          if (filtered) ...[
            const SizedBox(height: 16),
            KsnButton(
              label: 'Show all offers',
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

class _OfferCard extends StatelessWidget {
  const _OfferCard({
    required this.offer,
    required this.listing,
    required this.onAccept,
    required this.onCounter,
    required this.onDecline,
    required this.onOpenListing,
    required this.onCopyEmail,
    required this.onCopyPhone,
    required this.onTrackClosing,
  });

  final Offer offer;
  final Listing? listing;
  final VoidCallback? onAccept, onCounter, onDecline, onOpenListing;
  final VoidCallback onCopyEmail, onCopyPhone;
  final VoidCallback? onTrackClosing;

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

  @override
  Widget build(BuildContext context) {
    final price = listing?.price;
    final percent = price != null && price > 0
        ? (offer.amount / price * 100).round()
        : null;
    final history = offer.history.reversed.toList();
    return KsnCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              OfferStatusBadge(offer.status),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  offer.reference,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KsnText.labelSm.variant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            offer.buyerName.trim().isEmpty ? 'Buyer' : offer.buyerName.trim(),
            style: KsnText.titleMd,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          _contactLine(
            icon: Icons.mail_outline,
            value: offer.buyerEmail,
            onCopy: onCopyEmail,
          ),
          _contactLine(
            icon: Icons.phone_outlined,
            value: offer.buyerPhone,
            onCopy: onCopyPhone,
          ),
          const SizedBox(height: 10),
          NegotiationListingSummary(
            listing: listing,
            listingId: offer.listingId,
            onTap: onOpenListing,
          ),
          const SizedBox(height: 12),
          const KsnDivider(),
          const SizedBox(height: 12),
          Text(php(offer.amount), style: KsnText.headlineSm.tabular),
          const SizedBox(height: 2),
          Text(
            percent == null
                ? offerTermsLabel(offer.terms)
                : '${offerTermsLabel(offer.terms)} · $percent% of asking',
            style: KsnText.labelMd.variant,
          ),
          if (offer.isCountered && offer.counterAmount != null) ...[
            const SizedBox(height: 8),
            Text(
              'Countered at ${php(offer.counterAmount!)} · awaiting buyer response',
              style: KsnText.labelMd
                  .colored(KsnColors.secondary)
                  .weight(FontWeight.w600),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            'Submitted ${negotiationDateLabel(offer.createdAt)}',
            style: KsnText.labelSm.variant,
          ),
          if (offer.message.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'BUYER NOTE',
              style: KsnText.labelSm.variant.copyWith(letterSpacing: 1.1),
            ),
            const SizedBox(height: 4),
            Text('“${offer.message.trim()}”', style: KsnText.bodyMd.variant),
          ],
          if (history.isNotEmpty) ...[
            const SizedBox(height: 10),
            const KsnDivider(),
            const SizedBox(height: 8),
            Text(
              'HISTORY',
              style: KsnText.labelSm.variant.copyWith(letterSpacing: 1.1),
            ),
            const SizedBox(height: 6),
            for (final event in history)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.label,
                      style: KsnText.bodyMd.weight(FontWeight.w600),
                    ),
                    if (event.note != null && event.note!.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(event.note!.trim(), style: KsnText.labelMd.variant),
                    ],
                    const SizedBox(height: 2),
                    Text(
                      negotiationDateLabel(event.at).toUpperCase(),
                      style: KsnText.labelSm.variant,
                    ),
                  ],
                ),
              ),
          ],
          if (offer.status == 'submitted') ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: KsnButton(
                    label: 'Accept',
                    height: 44,
                    onPressed: onAccept,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: KsnButton(
                    label: 'Decline',
                    style: KsnButtonStyle.outlined,
                    height: 44,
                    onPressed: onDecline,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            KsnButton(
              label: 'Counter',
              icon: Icons.swap_horiz,
              style: KsnButtonStyle.outlined,
              height: 44,
              onPressed: onCounter,
            ),
          ] else if (offer.isAccepted) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: KsnButton(
                    label: 'Track closing',
                    icon: Icons.handshake_outlined,
                    height: 44,
                    onPressed: onTrackClosing,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: KsnButton(
                    label: 'Release',
                    icon: Icons.lock_open_outlined,
                    style: KsnButtonStyle.outlined,
                    height: 44,
                    onPressed: onDecline,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _AgentCounterSheet extends ConsumerStatefulWidget {
  const _AgentCounterSheet({required this.offer, required this.listing});
  final Offer offer;
  final Listing? listing;

  @override
  ConsumerState<_AgentCounterSheet> createState() => _AgentCounterSheetState();
}

class _AgentCounterSheetState extends ConsumerState<_AgentCounterSheet> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  int? _parseAmount(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleaned.isEmpty) return null;
    return int.tryParse(cleaned);
  }

  String? _validate(int? amount) {
    if (amount == null) return 'Enter a counter amount in pesos.';
    if (amount < 100000) return 'Counter must be at least ₱100,000.';
    if (amount < widget.offer.amount) {
      return 'Counter must be at least the buyer’s offer of ${php(widget.offer.amount)}.';
    }
    final price = widget.listing?.price;
    if (price != null && price > 0) {
      final cap = (price * 1.2).floor();
      if (amount > cap) {
        return 'Counter cannot exceed 120% of the asking price (${php(cap)}).';
      }
    }
    return null;
  }

  Future<void> _submit() async {
    if (_saving) return;
    final amount = _parseAmount(_amount.text);
    final problem = _validate(amount);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final note = _note.text.trim();
    setState(() {
      _error = null;
      _saving = true;
    });
    try {
      await ref
          .read(agentOffersProvider.notifier)
          .agentRespond(
            widget.offer.reference,
            'counter',
            counterAmount: amount,
            note: note.isEmpty ? null : note,
          );
      if (!mounted) return;
      Navigator.pop(
        context,
        'Counteroffer of ${php(amount!)} sent to ${widget.offer.buyerName}.',
      );
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error is KsnActionException
              ? error.message
              : 'Something went wrong with your offer. Please try again.';
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final offer = widget.offer;
    final listing = widget.listing;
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
                          'AGENT WORKSPACE · OFFER',
                          style: KsnText.labelSm
                              .colored(KsnColors.tertiary)
                              .weight(FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Text('Send a counteroffer.', style: KsnText.headlineSm),
                      ],
                    ),
                  ),
                  KsnIconButton(
                    Icons.close,
                    onTap: _saving ? null : () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              KsnCard(
                color: KsnColors.surfaceLow,
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      listing?.title ?? 'Listing ${offer.listingId}',
                      style: KsnText.titleMd,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${offer.buyerName} · ${offer.reference}',
                      style: KsnText.labelSm.variant,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Buyer offered ${php(offer.amount)} · ${offerTermsLabel(offer.terms)}',
                      style: KsnText.labelMd
                          .colored(KsnColors.primary)
                          .weight(FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              KsnTextField(
                key: const ValueKey('agent-counter-amount'),
                label: 'Counter amount (₱)',
                hint: 'e.g. 2600000',
                controller: _amount,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
              const SizedBox(height: 12),
              KsnTextField(
                key: const ValueKey('agent-counter-note'),
                label: 'Note to buyer (optional)',
                hint: 'Explain the counter or suggest next steps.',
                controller: _note,
                maxLines: 3,
                inputFormatters: [LengthLimitingTextInputFormatter(400)],
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  '${_note.text.length} / 400',
                  style: KsnText.labelSm.variant,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                KsnNotice(message: _error!, tone: KsnNoticeTone.error),
              ],
              const SizedBox(height: 16),
              KsnButton(
                label: _saving ? 'Sending…' : 'Send counteroffer',
                icon: Icons.swap_horiz,
                height: 46,
                onPressed: _saving ? null : _submit,
              ),
              const SizedBox(height: 8),
              KsnButton(
                label: 'Keep as is',
                style: KsnButtonStyle.outlined,
                height: 46,
                onPressed: _saving ? null : () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
