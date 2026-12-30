import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/schedule.dart';
import '../../models/agent_services.dart';
import '../../models/listing.dart';
import '../../router/navigation.dart';
import '../../state/agent_listings_providers.dart';
import '../../state/agent_services_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';
import 'agent_common.dart';

Listing? _findListing(List<Listing> listings, String id) {
  for (final listing in listings) {
    if (listing.id == id) return listing;
  }
  return null;
}

class BoostListingScreen extends ConsumerStatefulWidget {
  const BoostListingScreen({super.key, this.lotId = ''});
  final String lotId;

  @override
  ConsumerState<BoostListingScreen> createState() => _BoostListingScreenState();
}

class _BoostListingScreenState extends ConsumerState<BoostListingScreen> {
  String _selectedListingId = '';
  String _selectedPackageId = 'featured';
  String _paymentMethod = 'gcash';

  Future<void> _pickListing(List<Listing> liveListings, String currentId) async {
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
                child: Text('Live listing', style: KsnText.headlineSm),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                children: [
                  for (final listing in liveListings)
                    ListTile(
                      title: Text(
                        '${listing.title} · ${listing.city}',
                        style: KsnText.bodyLg.weight(
                          listing.id == currentId
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                      trailing: listing.id == currentId
                          ? const Icon(Icons.check, color: KsnColors.primary)
                          : null,
                      onTap: () => Navigator.of(sheetContext).pop(listing.id),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() => _selectedListingId = picked);
    }
  }

  Future<void> _confirmStart(Listing listing, BoostPackage pkg) async {
    AgentBoostRequest? created;
    await showAgentActionDialog(
      context,
      eyebrow: 'Boost listing',
      title: 'Boost ${listing.title}?',
      body:
          '${pkg.name} for ${pkg.days} days · ${php(pkg.price)}. ${pkg.placement}. Pay via ${boostPaymentLabel(_paymentMethod)}.',
      notice: const KsnNotice(
        message:
            'This creates a payment request. Boosts activate only after a KSN admin confirms your payment reference.',
      ),
      cancelLabel: 'Not now',
      confirmLabel: 'Request boost',
      busyLabel: 'Creating request...',
      confirmIcon: Icons.rocket_launch_outlined,
      onConfirm: () async {
        created = await ref
            .read(agentServicesProvider.notifier)
            .requestBoost(listing.id, pkg.id);
      },
    );
    final request = created;
    if (request != null && mounted) {
      showKsnToast(
        context,
        'Payment request created for ${listing.title}. Submit your payment reference to continue.',
      );
      await _openBoostPaymentSheet(request);
    }
  }

  Future<void> _openBoostPaymentSheet(AgentBoostRequest request) async {
    final listings =
        ref.read(agentListingsProvider).valueOrNull ?? const <Listing>[];
    final listing = _findListing(listings, request.listingId);
    final pkg = boostPackageById(request.packageId);
    final submitted = await showPaymentReferenceSheet(
      context,
      eyebrow: 'Submit boost payment',
      title: '${pkg.name} · ${php(request.amount)}',
      summary: '${listing?.title ?? request.listingId} · request ${request.id}.',
      instructions:
          'Send ${php(request.amount)} via ${boostPaymentLabel(_paymentMethod)} for ${pkg.name} (${pkg.days} days), then enter the transaction reference below. A KSN admin confirms the payment and activates the boost.',
      confirmLabel: 'Submit reference',
      onSubmit: (reference) async {
        await ref
            .read(agentServicesProvider.notifier)
            .submitBoostPayment(request.id, reference);
      },
    );
    if (submitted && mounted) {
      showKsnToast(
        context,
        'Payment reference submitted. A KSN admin will activate the boost once confirmed.',
      );
    }
  }

  void _confirmCancel(AgentBoostRequest request, Listing? listing) {
    final pkg = boostPackageById(request.packageId);
    showAgentActionDialog(
      context,
      eyebrow: 'Cancel boost request',
      title: 'Cancel this boost request?',
      body:
          '${listing?.title ?? 'This listing'} · ${pkg.name} · ${php(request.amount)}. You can create a new request later.',
      cancelLabel: 'Keep request',
      confirmLabel: 'Cancel request',
      busyLabel: 'Cancelling...',
      confirmIcon: Icons.stop_circle_outlined,
      onConfirm: () async {
        await ref
            .read(agentServicesProvider.notifier)
            .cancelBoostRequest(request.id);
        if (mounted) {
          showKsnToast(context, 'Boost request cancelled.');
        }
      },
    );
  }

  void _confirmEnd(AgentBoost boost, Listing? listing, BoostPackage pkg) {
    showAgentActionDialog(
      context,
      eyebrow: 'End boost',
      title: 'End this boost early?',
      body:
          '${listing?.title ?? 'This listing'} · ${pkg.name}. It moves to Past boosts.',
      cancelLabel: 'Keep boost',
      confirmLabel: 'End boost',
      busyLabel: 'Ending...',
      confirmIcon: Icons.stop_circle_outlined,
      onConfirm: () async {
        await ref.read(agentServicesProvider.notifier).endBoost(boost.id);
        if (mounted) {
          showKsnToast(
            context,
            listing != null ? 'Boost ended for ${listing.title}.' : 'Boost ended.',
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final servicesAsync = ref.watch(agentServicesProvider);
    final services =
        servicesAsync.valueOrNull ?? AgentServicesState.initial();
    final listingsAsync = ref.watch(agentListingsProvider);
    final listings = listingsAsync.valueOrNull ?? const <Listing>[];
    final liveListings = [
      for (final listing in listings)
        if (listing.status == 'active') listing,
    ];

    final requestedId = widget.lotId.trim();
    final requested = _findListing(liveListings, requestedId);
    final initialListingId = requested?.id ??
        (liveListings.isEmpty ? '' : liveListings.first.id);
    final picked = _findListing(liveListings, _selectedListingId);
    final selectedListing = picked ?? _findListing(liveListings, initialListingId);
    final resolvedListingId = selectedListing?.id ?? '';
    final selectedPackage = boostPackageById(_selectedPackageId);
    final selectedAlreadyBoosted = selectedListing != null &&
        services.isListingBoosted(selectedListing.id);
    final selectedOpenRequest = selectedListing == null
        ? null
        : services.openBoostRequestFor(selectedListing.id);

    final activeBoosts = [
      for (final boost in services.boosts)
        if (boost.isActive) boost,
    ];
    final endedBoosts = [
      for (final boost in services.boosts)
        if (boost.status == 'ended') boost,
    ];
    final openRequests = services.openBoostRequests;
    final closedRequests = [
      for (final request in services.boostRequests)
        if (request.isClosed) request,
    ];

    final loading =
        (servicesAsync.isLoading && servicesAsync.valueOrNull == null) ||
        (listingsAsync.isLoading && listingsAsync.valueOrNull == null);

    return KsnPage(
      title: 'Boost listing',
      subtitle: 'Agent workspace',
      onBack: () => ksnPop(context, fallback: '/agent/dashboard'),
      onRefresh: () => ref.read(agentServicesProvider.notifier).refresh(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'AGENT WORKSPACE · BOOSTS',
            style: KsnText.labelSm.variant.weight(FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'More eyes, '),
                const TextSpan(
                  text: 'on purpose.',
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
            'Put a live parcel in front of more buyers for a few days. Request a package, submit your payment reference, and a KSN admin activates the boost once payment is confirmed.',
            style: KsnText.bodyMd.variant,
          ),
          const SizedBox(height: 12),
          KsnPill(
            '${services.activeBoostCount} active ${services.activeBoostCount == 1 ? 'boost' : 'boosts'}',
            bg: KsnColors.surfaceLow,
            fg: KsnColors.onSurfaceVariant,
            icon: Icons.rocket_launch_outlined,
            wrapLabel: true,
          ),
          const SizedBox(height: 18),
          if (loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: KsnLoading(label: 'Loading boosts…'),
            )
          else ...[
            KsnCard(
              color: KsnColors.surfaceLow,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.auto_awesome,
                        size: 16,
                        color: KsnColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Create a boost',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KsnText.titleMd,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (liveListings.isEmpty) ...[
                    Text(
                      'You have no live listings to boost right now. Publish one in the workspace first.',
                      style: KsnText.labelMd.variant,
                    ),
                    const SizedBox(height: 12),
                    KsnButton(
                      label: 'Go to workspace',
                      trailingIcon: Icons.arrow_forward,
                      style: KsnButtonStyle.outlined,
                      height: 42,
                      onPressed: () => context.go('/agent/dashboard'),
                    ),
                  ] else ...[
                    Text('Live listing', style: KsnText.labelMd.variant),
                    const SizedBox(height: 6),
                    InkWell(
                      borderRadius: BorderRadius.circular(KsnRadius.md),
                      onTap: () => _pickListing(liveListings, resolvedListingId),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          suffixIcon: Icon(
                            Icons.expand_more,
                            color: KsnColors.onSurfaceVariant,
                          ),
                          constraints: BoxConstraints(minHeight: 48),
                        ),
                        child: Text(
                          selectedListing == null
                              ? 'Select a listing'
                              : '${selectedListing.title} · ${selectedListing.city}',
                          style: selectedListing == null
                              ? KsnText.bodyMd.variant
                              : KsnText.bodyMd,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    if (selectedAlreadyBoosted) ...[
                      const SizedBox(height: 8),
                      _blockedNotice(
                        'This listing already has an active boost. Pick another live listing or end its boost first.',
                      ),
                    ] else if (selectedOpenRequest != null) ...[
                      const SizedBox(height: 8),
                      _blockedNotice(
                        'This listing already has a boost request awaiting payment or confirmation. Submit its reference or cancel it first.',
                      ),
                    ],
                    const SizedBox(height: 14),
                    Text('Package', style: KsnText.labelMd.variant),
                    const SizedBox(height: 6),
                    for (final pkg in kBoostPackages)
                      _packageOption(pkg, pkg.id == _selectedPackageId),
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: KsnColors.primaryContainer.withValues(alpha: .35),
                        borderRadius: BorderRadius.circular(KsnRadius.md),
                        border: Border.all(
                          color: KsnColors.primary.withValues(alpha: .2),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Estimated reach',
                                  style: KsnText.labelSm.variant.weight(
                                    FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  selectedPackage.estimatedReach,
                                  style: KsnText.labelLg
                                      .colored(KsnColors.primary)
                                      .weight(FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.trending_up,
                            size: 20,
                            color: KsnColors.primary,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text('Payment method', style: KsnText.labelMd.variant),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        for (final option in kBoostPaymentOptions)
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(
                                right: option == kBoostPaymentOptions.last
                                    ? 0
                                    : 8,
                              ),
                              child: GestureDetector(
                                key: Key('boost-payment-${option.value}'),
                                onTap: () => setState(
                                  () => _paymentMethod = option.value,
                                ),
                                child: AnimatedContainer(
                                  duration: KsnMotion.state,
                                  height: 40,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: _paymentMethod == option.value
                                        ? KsnColors.primary
                                        : KsnColors.surface,
                                    borderRadius: BorderRadius.circular(
                                      KsnRadius.md,
                                    ),
                                    border: Border.all(
                                      color: _paymentMethod == option.value
                                          ? KsnColors.primary
                                          : KsnColors.outlineVariant,
                                    ),
                                  ),
                                  child: Text(
                                    option.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: KsnText.labelMd
                                        .colored(
                                          _paymentMethod == option.value
                                              ? KsnColors.onPrimary
                                              : KsnColors.onSurfaceVariant,
                                        )
                                        .weight(FontWeight.w700),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const KsnDivider(),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'TOTAL',
                            style: KsnText.labelMd.variant.weight(
                              FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          php(selectedPackage.price),
                          style: KsnText.headlineSm.tabular,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    KsnButton(
                      label: 'Promote lot for ${php(selectedPackage.price)}',
                      icon: Icons.rocket_launch_outlined,
                      height: 44,
                      onPressed:
                          selectedListing == null ||
                              selectedAlreadyBoosted ||
                              selectedOpenRequest != null
                          ? null
                          : () => _confirmStart(
                              selectedListing,
                              selectedPackage,
                            ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Boosts activate only after a KSN admin confirms your payment reference.',
                      style: KsnText.labelSm.variant,
                    ),
                  ],
                ],
              ),
            ),
            if (openRequests.isNotEmpty) ...[
              const SizedBox(height: 22),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Payment requests', style: KsnText.headlineSm),
                        const SizedBox(height: 2),
                        Text(
                          'Submit your payment reference or cancel an open request.',
                          style: KsnText.labelMd.variant,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${openRequests.length} open',
                    style: KsnText.labelMd.variant,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (final request in openRequests)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _requestCard(
                    request,
                    _findListing(listings, request.listingId),
                  ),
                ),
            ],
            const SizedBox(height: 22),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Active boosts', style: KsnText.headlineSm),
                      const SizedBox(height: 2),
                      Text(
                        'Placements running on your account.',
                        style: KsnText.labelMd.variant,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${activeBoosts.length} running',
                  style: KsnText.labelMd.variant,
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (activeBoosts.isEmpty)
              KsnCard(
                color: KsnColors.surfaceLow.withValues(alpha: .5),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 24,
                ),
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
                        Icons.rocket_launch_outlined,
                        size: 20,
                        color: KsnColors.primary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No boosts running right now.',
                      style: KsnText.titleMd,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pick a live listing and a package to request a boost.',
                      textAlign: TextAlign.center,
                      style: KsnText.labelMd.variant,
                    ),
                  ],
                ),
              )
            else
              for (final boost in activeBoosts)
                if (_findListing(listings, boost.listingId) case final listing?)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _activeBoostCard(boost, listing),
                  ),
            if (endedBoosts.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('Past boosts', style: KsnText.headlineSm),
              const SizedBox(height: 2),
              Text(
                'Finished placements, kept for reference.',
                style: KsnText.labelMd.variant,
              ),
              const SizedBox(height: 10),
              for (final boost in endedBoosts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _pastBoostCard(
                    boost,
                    _findListing(listings, boost.listingId),
                  ),
                ),
            ],
            if (closedRequests.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('Recent requests', style: KsnText.headlineSm),
              const SizedBox(height: 2),
              Text(
                'Closed boost requests, kept for reference.',
                style: KsnText.labelMd.variant,
              ),
              const SizedBox(height: 10),
              for (final request in closedRequests)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _closedRequestCard(
                    request,
                    _findListing(listings, request.listingId),
                  ),
                ),
            ],
            const SizedBox(height: 14),
            Text(
              'Boosts activate only after a KSN admin confirms your payment. Approved placements appear in Active boosts for the length of the package.',
              style: KsnText.labelSm.variant,
            ),
          ],
        ],
      ),
    );
  }

  Widget _blockedNotice(String message) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: KsnColors.secondaryContainer,
      borderRadius: BorderRadius.circular(KsnRadius.md),
      border: Border.all(color: KsnColors.secondary.withValues(alpha: .4)),
    ),
    child: Text(
      message,
      style: KsnText.labelMd.colored(KsnColors.onSecondaryContainer),
    ),
  );

  Widget _packageOption(BoostPackage pkg, bool selected) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: GestureDetector(
      onTap: () => setState(() => _selectedPackageId = pkg.id),
      child: AnimatedContainer(
        duration: KsnMotion.state,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: KsnColors.surface,
          borderRadius: BorderRadius.circular(KsnRadius.md),
          border: Border.all(
            color: selected ? KsnColors.primary : KsnColors.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        pkg.name,
                        style: KsnText.labelLg.weight(FontWeight.w700),
                      ),
                      if (pkg.badge.isNotEmpty)
                        KsnPill(
                          pkg.badge,
                          bg: KsnColors.secondaryContainer,
                          fg: KsnColors.onSecondaryContainer,
                          wrapLabel: true,
                        ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: KsnColors.surfaceContainer,
                          borderRadius: BorderRadius.circular(KsnRadius.full),
                        ),
                        child: Text(
                          '${pkg.days} days',
                          style: KsnText.labelSm.variant.weight(FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  php(pkg.price),
                  style: KsnText.bodyMd.tabular.weight(FontWeight.w700),
                ),
              ],
            ),
            if (selected) ...[
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check, size: 12, color: KsnColors.primary),
                  const SizedBox(width: 2),
                  Text(
                    'Selected',
                    style: KsnText.labelSm
                        .colored(KsnColors.primary)
                        .weight(FontWeight.w700),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 4),
            Text(pkg.tagline, style: KsnText.labelSm.variant),
            const SizedBox(height: 1),
            Text(pkg.placement, style: KsnText.labelSm.variant),
          ],
        ),
      ),
    ),
  );

  Widget _requestCard(AgentBoostRequest request, Listing? listing) {
    final pkg = boostPackageById(request.packageId);
    final pending = request.isPendingPayment;
    final statusLabel = boostRequestStatusLabel(request.status);
    final statusBg = pending
        ? KsnColors.secondaryContainer
        : KsnColors.surfaceContainer;
    final statusFg = pending
        ? KsnColors.onSecondaryContainer
        : KsnColors.onSurfaceVariant;
    final reference = request.paymentReference?.trim() ?? '';
    final submitted = request.submittedAt?.trim() ?? '';
    return KsnCard(
      color: KsnColors.surfaceLow,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: KsnColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(KsnRadius.md),
                ),
                child: const Icon(
                  Icons.receipt_long_outlined,
                  size: 18,
                  color: KsnColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request.id.toUpperCase(),
                      style: KsnText.labelSm.variant.weight(FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      listing?.title ?? 'Listing ${request.listingId}',
                      style: KsnText.labelLg.weight(FontWeight.w600),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${pkg.name} · ${pkg.days} days · ${php(request.amount)}',
                      style: KsnText.labelMd.variant,
                    ),
                    if (reference.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Reference $reference',
                        style: KsnText.labelMd.weight(FontWeight.w600),
                      ),
                    ],
                    if (submitted.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Submitted ${formatShortDate(submitted)}',
                        style: KsnText.labelSm.variant,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: KsnPill(
                  statusLabel,
                  bg: statusBg,
                  fg: statusFg,
                  wrapLabel: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            pending
                ? 'Pay ${php(request.amount)} through your KSN payment channel, then submit the reference. The boost activates after a KSN admin confirms it.'
                : 'Your reference is with the KSN admin team. The boost activates once payment is confirmed.',
            style: KsnText.labelSm.variant,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (pending)
                KsnButton(
                  label: 'Submit payment',
                  style: KsnButtonStyle.outlined,
                  height: 36,
                  expand: false,
                  onPressed: () => _openBoostPaymentSheet(request),
                ),
              KsnButton(
                label: 'Cancel request',
                style: KsnButtonStyle.text,
                height: 36,
                expand: false,
                onPressed: () => _confirmCancel(request, listing),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _closedRequestCard(AgentBoostRequest request, Listing? listing) {
    final pkg = boostPackageById(request.packageId);
    final statusLabel = boostRequestStatusLabel(request.status);
    final note = switch (request.status) {
      'rejected' =>
        'Not approved by a KSN admin. You can start a new request any time.',
      'cancelled' => 'Cancelled before activation.',
      'approved' => 'Approved — the placement is now active.',
      _ => 'This request is closed.',
    };
    return KsnCard(
      color: KsnColors.surfaceLow,
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: KsnColors.surfaceContainer,
              borderRadius: BorderRadius.circular(KsnRadius.md),
            ),
            child: const Icon(
              Icons.receipt_long_outlined,
              size: 18,
              color: KsnColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  listing?.title ?? 'Listing ${request.listingId}',
                  style: KsnText.labelMd.weight(FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${pkg.name} · ${php(request.amount)} · ${formatShortDate(request.createdAt)}',
                  style: KsnText.labelMd.variant,
                ),
                const SizedBox(height: 4),
                KsnPill(
                  statusLabel,
                  bg: KsnColors.surfaceContainer,
                  fg: KsnColors.onSurfaceVariant,
                  wrapLabel: true,
                ),
                const SizedBox(height: 4),
                Text(note, style: KsnText.labelSm.variant),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _activeBoostCard(AgentBoost boost, Listing listing) {
    final pkg = boostPackageById(boost.packageId);
    final remaining = boostDaysLeft(boost);
    final isLive = listing.status == 'active';
    return KsnCard(
      color: KsnColors.surfaceLow,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(KsnRadius.lg - 1),
            ),
            child: SizedBox(
              height: 150,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  KsnImage(listing.cover),
                  Positioned(
                    left: 10,
                    top: 10,
                    child: KsnPill(
                      'Boosted',
                      bg: KsnColors.primary,
                      fg: KsnColors.onPrimary,
                      icon: Icons.rocket_launch_outlined,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${pkg.name} · ${pkg.days} days'.toUpperCase(),
                            style: KsnText.labelSm.variant.weight(
                              FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(listing.title, style: KsnText.titleMd),
                          const SizedBox(height: 2),
                          Text(
                            listing.locationLine,
                            style: KsnText.labelMd.variant,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    KsnPill(
                      remaining == 0
                          ? 'Ends today'
                          : '$remaining ${remaining == 1 ? 'day' : 'days'} left',
                      bg: KsnColors.primaryContainer.withValues(alpha: .6),
                      fg: KsnColors.primary,
                      icon: Icons.schedule,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 14,
                      color: KsnColors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${formatShortDate(boost.startedAt)} – ${formatShortDate(boost.expiresAt)}',
                        style: KsnText.labelSm.variant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const KsnDivider(),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: isLive
                          ? InkWell(
                              onTap: () => context.push('/property/${listing.id}'),
                              child: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      'View public page',
                                      style: KsnText.labelMd.variant.weight(
                                        FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 3),
                                  const Icon(
                                    Icons.arrow_outward,
                                    size: 14,
                                    color: KsnColors.onSurfaceVariant,
                                  ),
                                ],
                              ),
                            )
                          : Text(
                              'Created in this workspace',
                              style: KsnText.labelSm.variant,
                            ),
                    ),
                    KsnButton(
                      label: 'End boost',
                      style: KsnButtonStyle.text,
                      height: 36,
                      expand: false,
                      onPressed: () => _confirmEnd(boost, listing, pkg),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pastBoostCard(AgentBoost boost, Listing? listing) {
    final pkg = boostPackageById(boost.packageId);
    return KsnCard(
      color: KsnColors.surfaceLow,
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: KsnColors.surfaceContainer,
              borderRadius: BorderRadius.circular(KsnRadius.md),
            ),
            child: const Icon(
              Icons.rocket_launch_outlined,
              size: 18,
              color: KsnColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  listing?.title ?? 'Removed listing',
                  style: KsnText.labelMd.weight(FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${pkg.name} · ${formatShortDate(boost.startedAt)} – ${formatShortDate(boost.expiresAt)}',
                  style: KsnText.labelMd.variant,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
