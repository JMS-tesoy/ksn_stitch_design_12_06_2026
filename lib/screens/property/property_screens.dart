import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/auth_controller.dart';
import '../../auth/auth_policy.dart';
import '../../data/geo.dart';
import '../../data/repositories/repo_errors.dart';
import '../../data/repositories/viewings_repository.dart';
import '../../data/schedule.dart';
import '../../data/visit_invite.dart';
import '../../models/listing.dart';
import '../../models/negotiation.dart';
import '../../router/navigation.dart';
import '../../state/compare_providers.dart';
import '../../state/favorites_providers.dart';
import '../../state/listings_providers.dart';
import '../../state/messages_providers.dart';
import '../../state/offers_providers.dart';
import '../../state/providers.dart';
import '../../state/reservations_providers.dart';
import '../../state/visits_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_live_map.dart';
import '../../widgets/ksn_compare.dart';
import '../../widgets/ksn_widgets.dart';
import '../buyer/buyer_account.dart' show LotSummary;
import '../buyer/buyer_discovery.dart' show toggleSavedLot;
import '../buyer/workspace/workspace_routes.dart';

/// Monthly amortization for a loan at an annual percentage rate.
double amortization(double principal, double annualPct, int years) {
  final r = annualPct / 100 / 12;
  final n = years * 12;
  return principal * r / (1 - math.pow(1 + r, -n));
}

const String kAdvisoryDesk = 'KSN advisory desk';

Listing? _byId(List<Listing> all, String id) {
  for (final l in all) {
    if (l.id == id) return l;
  }
  return null;
}

Widget _kv(String k, String v) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 6),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(flex: 2, child: Text(k, style: KsnText.bodyMd.variant)),
      Expanded(
        flex: 3,
        child: Text(
          v,
          textAlign: TextAlign.right,
          style: KsnText.labelLg.copyWith(fontSize: 14),
        ),
      ),
    ],
  ),
);

class _PinnedTabsDelegate extends SliverPersistentHeaderDelegate {
  const _PinnedTabsDelegate({required this.height, required this.child});
  final double height;
  final Widget child;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => Container(
    color: KsnColors.surface,
    alignment: Alignment.center,
    child: child,
  );

  @override
  bool shouldRebuild(covariant _PinnedTabsDelegate oldDelegate) =>
      oldDelegate.height != height || oldDelegate.child != child;
}

// ───────────────────────── Property details ─────────────────────────

class PropertyDetailsScreen extends ConsumerStatefulWidget {
  const PropertyDetailsScreen({
    super.key,
    required this.lotId,
    this.initialTab = 0,
  });
  final String lotId;
  final int initialTab;
  @override
  ConsumerState<PropertyDetailsScreen> createState() =>
      _PropertyDetailsScreenState();
}

class _PropertyDetailsScreenState extends ConsumerState<PropertyDetailsScreen> {
  static const _tabs = ['Overview', 'Land & Payment', 'Agent & Similar'];
  static const _tabLineHeight = 18.0;
  static const _tabChrome = 40.0;
  late int _tab = widget.initialTab.clamp(0, _tabs.length - 1);
  final _sectionKeys = List.generate(_tabs.length, (_) => GlobalKey());
  final _scroll = ScrollController();
  String? _viewTrackedFor;

  Future<void> _trackView(Listing listing) async {
    if (!mounted) return;
    final userId = ref.read(authUserIdProvider);
    if (userId == null || userId == listing.agentId) return;
    try {
      await ref
          .read(agentGrowthRepositoryProvider)
          .trackEvent(listing.id, 'view');
    } catch (_) {
      // Analytics must never interrupt viewing a listing.
    }
  }

  @override
  void initState() {
    super.initState();
    if (_tab != 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _selectTab(_tab));
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    if (index < 0 || index >= _tabs.length) return;
    setState(() => _tab = index);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _sectionKeys[index].currentContext;
      if (target == null) return;
      Scrollable.ensureVisible(
        target,
        duration: KsnMotion.surface,
        curve: KsnMotion.surfaceCurve,
        alignment: .1,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(listingsProvider);
    final all = async.valueOrNull ?? const <Listing>[];
    final listing = _byId(all, widget.lotId);
    if (listing == null) {
      return Scaffold(
        body: switch (async) {
          AsyncLoading() => const SafeArea(child: KsnLoading()),
          AsyncError(:final error) => SafeArea(
            child: KsnErrorView(
              message: repositoryErrorMessage(
                error,
                'Unable to load this listing. Check your connection and try again.',
              ),
              onRetry: () => ref.read(listingsProvider.notifier).refresh(),
            ),
          ),
          _ => SafeArea(
            child: Column(
              children: [
                KsnHeader(title: 'Listing', onBack: () => ksnPop(context)),
                const Expanded(
                  child: KsnEmptyView(
                    message: 'This listing is no longer available.',
                    icon: Icons.landscape_outlined,
                  ),
                ),
              ],
            ),
          ),
        },
      );
    }

    if (_viewTrackedFor != listing.id) {
      _viewTrackedFor = listing.id;
      WidgetsBinding.instance.addPostFrameCallback((_) => _trackView(listing));
    }

    final saved =
        ref.watch(favoritesProvider).valueOrNull?.contains(listing.id) ?? false;
    final comparing = ref.watch(compareIdsProvider).contains(listing.id);
    final photos = listing.photoUrls;
    final activeReservation = ref.watch(
      activeReservationForListingProvider(listing.id),
    );
    final activeOffer = ref.watch(activeOfferForListingProvider(listing.id));

    final tabBarHeight =
        _tabChrome + MediaQuery.textScalerOf(context).scale(_tabLineHeight);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                color: KsnColors.primary,
                onRefresh: () => ref.read(listingsProvider.notifier).refresh(),
                child: CustomScrollView(
                  controller: _scroll,
                  slivers: [
                    SliverToBoxAdapter(
                      child: _hero(context, listing, saved, photos),
                    ),
                    SliverToBoxAdapter(child: _titleBlock(listing)),
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _PinnedTabsDelegate(
                        height: tabBarHeight,
                        child: _propertyTabs(),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                      sliver: SliverList(
                        delegate: SliverChildListDelegate([
                          _overviewSection(
                            listing,
                            activeReservation,
                            comparing,
                          ),
                          const SizedBox(height: 24),
                          _landPaymentSection(
                            context,
                            listing,
                            activeReservation,
                          ),
                          const SizedBox(height: 24),
                          _agentSection(context, listing, all),
                        ]),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                12 + MediaQuery.of(context).padding.bottom,
              ),
              decoration: const BoxDecoration(
                color: KsnColors.surface,
                border: Border(
                  top: BorderSide(color: KsnColors.outlineVariant),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: KsnButton(
                          label: activeReservation == null
                              ? 'Reserve this lot'
                              : 'View reservation',
                          height: 46,
                          onPressed: () => context.push(
                            activeReservation == null
                                ? '/property/${listing.id}/reserve'
                                : '/buyer/reservations/${activeReservation.reference}',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: KsnButton(
                          label: activeOffer == null
                              ? 'Make an offer'
                              : 'View your offer',
                          style: KsnButtonStyle.tonal,
                          height: 46,
                          onPressed: () => context.push(
                            activeOffer == null
                                ? '/property/${listing.id}/offer'
                                : '/buyer/offers/${activeOffer.reference}',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: KsnButton(
                          label: 'Schedule Site Visit',
                          style: KsnButtonStyle.outlined,
                          height: 46,
                          onPressed: () => context.push(
                            '/property/${listing.id}/schedule-visit',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: KsnButton(
                          label: 'Text KSN Agent',
                          style: KsnButtonStyle.outlined,
                          height: 46,
                          onPressed: () =>
                              context.push('/property/${listing.id}/inquiry'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const CompareTray(),
          ],
        ),
      ),
    );
  }

  Widget _propertyTabs() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
    child: Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: KsnColors.surface,
        borderRadius: BorderRadius.circular(KsnRadius.md),
        border: Border.all(color: KsnColors.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .06),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        children: [
          for (var i = 0; i < _tabs.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _selectTab(i),
                child: AnimatedContainer(
                  duration: KsnMotion.state,
                  curve: KsnMotion.surfaceCurve,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: i == _tab ? KsnColors.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(KsnRadius.sm),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _tabs[i],
                      maxLines: 1,
                      style: KsnText.labelMd
                          .colored(
                            i == _tab
                                ? KsnColors.onPrimary
                                : KsnColors.onSurfaceVariant,
                          )
                          .weight(
                            i == _tab ? FontWeight.w600 : FontWeight.w500,
                          ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _titleBlock(Listing listing) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            KsnPill.sand('For Sale'),
            const SizedBox(width: 8),
            if (!listing.isVerified) ...[
              const KsnPill(
                'Needs verification',
                bg: KsnColors.surfaceContainer,
                fg: KsnColors.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(
                'ID: ${listing.id}',
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KsnText.labelMd.variant.tabular,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Flexible(
              child: Text(
                listingPrice(listing),
                style: KsnText.headlineLg.tabular.colored(KsnColors.primary),
              ),
            ),
            if (listing.effectivePricePerSqm != null) ...[
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '${php(listing.effectivePricePerSqm!.round())} / sqm',
                  style: KsnText.labelMd.variant.tabular,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Text(listing.title, style: KsnText.headlineSm),
        const SizedBox(height: 6),
        Row(
          children: [
            const Icon(
              Icons.location_on_outlined,
              size: 18,
              color: KsnColors.primary,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                '${listing.locationLine}, ${listing.province}',
                style: KsnText.bodyMd.variant,
              ),
            ),
          ],
        ),
        if (listing.listedAt != null) ...[
          const SizedBox(height: 6),
          Text(
            'Listed ${_listedLabel(listing.listedAt!)}',
            style: KsnText.labelMd.variant,
          ),
        ],
      ],
    ),
  );

  String _listedLabel(String raw) {
    final d = DateTime.tryParse(raw);
    if (d == null) return raw;
    return formatViewingDate(toDateKey(d));
  }

  void _share(Listing listing) {
    Clipboard.setData(
      ClipboardData(
        text:
            '${listing.title} — ${listing.locationLine} — ${listingPrice(listing)}',
      ),
    );
    showKsnToast(context, 'Listing details copied');
  }

  Widget _hero(
    BuildContext context,
    Listing listing,
    bool saved,
    List<String> photos,
  ) => Column(
    children: [
      SizedBox(
        height: 300,
        child: Stack(
          fit: StackFit.expand,
          children: [
            KsnImage(listing.cover),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.center,
                  colors: [
                    Colors.black.withValues(alpha: .35),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    KsnIconButton(
                      Icons.arrow_back,
                      filled: true,
                      onTap: () => ksnPop(context),
                    ),
                    const Spacer(),
                    KsnIconButton(
                      Icons.share_outlined,
                      filled: true,
                      onTap: () => _share(listing),
                    ),
                    const SizedBox(width: 8),
                    KsnIconButton(
                      saved ? Icons.favorite : Icons.favorite_border,
                      filled: true,
                      color: saved ? KsnColors.error : null,
                      onTap: () => toggleSavedLot(context, ref, listing.id),
                    ),
                  ],
                ),
              ),
            ),
            if (photos.isNotEmpty)
              Positioned(
                right: 16,
                bottom: 16,
                child: GestureDetector(
                  onTap: () => context.push('/property/${listing.id}/gallery'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: .65),
                      borderRadius: BorderRadius.circular(KsnRadius.full),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.photo_library_outlined,
                          size: 16,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '1 / ${photos.length} · View all',
                          style: KsnText.labelMd.colored(Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      if (photos.length > 1)
        SizedBox(
          height: 72,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            itemCount: photos.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (c, i) => GestureDetector(
              onTap: () => context.push('/property/${listing.id}/gallery'),
              child: Container(
                width: 88,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(KsnRadius.sm),
                  border: Border.all(
                    color: i == 0
                        ? KsnColors.primary
                        : KsnColors.outlineVariant,
                    width: i == 0 ? 2 : 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: KsnImage(photos[i]),
              ),
            ),
          ),
        ),
    ],
  );

  Widget _overviewSection(
    Listing listing,
    Reservation? activeReservation,
    bool comparing,
  ) {
    final access =
        listing.roadAccess ??
        (listing.accessibility.isNotEmpty
            ? listing.accessibility.first
            : 'Not specified');
    final specs = <(IconData, String, String)>[
      (Icons.square_foot, 'Lot Area', sqm(listing.areaSqm.round())),
      (Icons.home_work_outlined, 'Property Type', listing.propertyType),
      (
        Icons.verified_outlined,
        'Title Status',
        listing.titleStatus ?? 'Not specified',
      ),
      (Icons.add_road, 'Access', access),
    ];
    return Column(
      key: _sectionKeys[0],
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          mainAxisExtent: MediaQuery.textScalerOf(context).scale(60) + 28,
          children: [
            for (final s in specs)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: KsnColors.surfaceLow,
                  borderRadius: BorderRadius.circular(KsnRadius.lg),
                  border: Border.all(color: KsnColors.outlineVariant),
                ),
                child: Row(
                  children: [
                    Icon(s.$1, size: 24, color: KsnColors.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.$2, style: KsnText.labelSm.variant),
                          Text(
                            s.$3,
                            style: KsnText.titleMd
                                .copyWith(fontSize: 15)
                                .tabular,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: Text('Property description', style: KsnText.headlineSm),
            ),
            const SizedBox(width: 12),
            GestureDetector(
              onTap: () => _selectTab(1),
              child: Text(
                'Full specs & docs',
                style: KsnText.labelMd.colored(KsnColors.primary),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          listing.description.trim().isEmpty
              ? 'No description has been published for this listing yet.'
              : listing.description,
          style: KsnText.bodyMd.variant,
        ),
        if (listing.features.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('Highlights', style: KsnText.headlineSm),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in listing.features)
                KsnChip(f, icon: Icons.check_circle_outline, wrapLabel: true),
            ],
          ),
        ],
        const SizedBox(height: 24),
        _paymentSummaryCard(listing, activeReservation, comparing),
      ],
    );
  }

  Widget _paymentSummaryCard(
    Listing listing,
    Reservation? activeReservation,
    bool comparing,
  ) {
    final price = listing.price;
    final canEstimate = price != null && price > 0;
    final monthly = canEstimate
        ? amortization((price * .8).roundToDouble(), 6.5, 15)
        : 0.0;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: KsnColors.secondaryContainer.withValues(alpha: .4),
        borderRadius: BorderRadius.circular(KsnRadius.lg),
        border: Border.all(color: KsnColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Payment & reservation', style: KsnText.titleMd),
              ),
              const SizedBox(width: 8),
              Flexible(child: KsnPill('60/40% or 35/35/30%', wrapLabel: true)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  activeReservation == null
                      ? 'Staggered payment terms available'
                      : 'Your reservation is active until ${negotiationDateLabel(activeReservation.holdExpiresAt)}',
                  style: KsnText.bodyMd.variant,
                ),
              ),
              if (canEstimate) ...[
                const SizedBox(width: 8),
                Text(
                  '${php(monthly.round())} / mo',
                  style: KsnText.titleMd.tabular.colored(KsnColors.primary),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: KsnButton(
                  label: 'Loan calculator',
                  icon: Icons.calculate_outlined,
                  style: KsnButtonStyle.outlined,
                  height: 44,
                  onPressed: () =>
                      context.push('/loan-calculator?lot=${listing.id}'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: KsnButton(
                  label: activeReservation == null
                      ? 'Reserve lot'
                      : 'Manage reservation',
                  height: 44,
                  onPressed: () => context.push(
                    activeReservation == null
                        ? '/property/${listing.id}/reserve'
                        : '/buyer/reservations/${activeReservation.reference}',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          KsnButton(
            label: comparing ? 'Comparing' : 'Compare',
            icon: Icons.compare_arrows,
            style: KsnButtonStyle.outlined,
            height: 44,
            onPressed: () => toggleCompareLot(context, ref, listing),
          ),
          const SizedBox(height: 8),
          KsnButton(
            key: const ValueKey('property-evaluate-cta'),
            label: 'Evaluate Property',
            icon: Icons.fact_check_outlined,
            style: KsnButtonStyle.outlined,
            height: 44,
            onPressed: () => context.push(
              workspaceListingToolRoute(kWorkspaceEvaluate, listing.id),
            ),
          ),
        ],
      ),
    );
  }

  Widget _similarCard(Listing l) => GestureDetector(
    onTap: () => context.push('/property/${l.id}'),
    child: Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(KsnRadius.lg),
        border: Border.all(color: KsnColors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 4 / 3,
            child: Stack(
              fit: StackFit.expand,
              children: [
                KsnImage(l.cover),
                Positioned(
                  left: 8,
                  top: 8,
                  child: KsnPill(
                    l.isVerified ? 'Verified' : l.propertyType,
                    icon: l.isVerified ? Icons.verified : Icons.sell_outlined,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  listingPrice(l),
                  style: KsnText.titleMd.tabular.colored(KsnColors.primary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${sqm(l.areaSqm.round())} · ${l.cityShort}',
                  style: KsnText.labelSm.variant.tabular,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  l.locationLine,
                  style: KsnText.labelSm.variant,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _landPaymentSection(
    BuildContext context,
    Listing listing,
    Reservation? activeReservation,
  ) {
    final access =
        listing.roadAccess ??
        (listing.accessibility.isNotEmpty
            ? listing.accessibility.first
            : 'Not specified');
    return Column(
      key: _sectionKeys[1],
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 1, color: KsnColors.outlineVariant),
        const SizedBox(height: 24),
        Text('Property description', style: KsnText.headlineSm),
        const SizedBox(height: 8),
        Text(
          listing.description.trim().isEmpty
              ? 'No description has been published for this listing yet.'
              : listing.description,
          style: KsnText.bodyMd.variant,
        ),
        const SizedBox(height: 24),
        Text('Land information', style: KsnText.headlineSm),
        const SizedBox(height: 8),
        KsnCard(
          color: KsnColors.surfaceLow,
          child: Column(
            children: [
              _kv('Title status', listing.titleStatus ?? 'Not specified'),
              _kv('Property type', listing.propertyType),
              _kv('Road access', access),
              _kv('Utilities', listing.utilities ?? 'Not specified'),
            ],
          ),
        ),
        if (!listing.amenities.isEmpty) ...[
          const SizedBox(height: 24),
          Text('Utilities & amenities', style: KsnText.headlineSm),
          const SizedBox(height: 8),
          KsnCard(
            color: KsnColors.surfaceLow,
            child: Column(
              children: [
                if (listing.amenities.existing.isNotEmpty)
                  _kv('Existing', listing.amenities.existing.join(', ')),
                if (listing.amenities.advertisedOrUnconfirmed.isNotEmpty)
                  _kv(
                    'Advertised / unconfirmed',
                    listing.amenities.advertisedOrUnconfirmed.join(', '),
                  ),
                if (listing.amenities.planned.isNotEmpty)
                  _kv('Planned', listing.amenities.planned.join(', ')),
              ],
            ),
          ),
        ],
        const SizedBox(height: 24),
        _documents(listing),
        const SizedBox(height: 24),
        _location(listing),
        const SizedBox(height: 24),
        _financing(listing),
        const SizedBox(height: 24),
        Text('Reserve via KSN Escrow', style: KsnText.headlineSm),
        const SizedBox(height: 8),
        KsnCard(
          color: KsnColors.surfaceLow,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.verified_user_outlined,
                    size: 20,
                    color: KsnColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '7-day refundable hold · Coordinated with KSN Property Finder',
                      style: KsnText.bodyMd.variant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    php(kReservationFee),
                    style: KsnText.headlineSm.tabular.colored(
                      KsnColors.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Refundable reservation fee, held in escrow and deducted from your downpayment upon signing.',
                      style: KsnText.labelSm.variant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              KsnButton(
                label: activeReservation == null
                    ? 'Reserve Lot Now'
                    : 'Manage reservation',
                icon: Icons.lock_outline,
                onPressed: () => context.push(
                  activeReservation == null
                      ? '/property/${listing.id}/reserve'
                      : '/buyer/reservations/${activeReservation.reference}',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _agentSection(
    BuildContext context,
    Listing listing,
    List<Listing> all,
  ) {
    final others = all.where((l) => l.id != listing.id).toList();
    final sameProvince = listing.province.isEmpty
        ? <Listing>[]
        : others.where((l) => l.province == listing.province).toList();
    final similar = (sameProvince.isNotEmpty ? sameProvince : others)
        .take(4)
        .toList();
    final location = [
      if (listing.city.isNotEmpty) listing.city,
      if (listing.province.isNotEmpty) listing.province,
    ].join(', ');
    return Column(
      key: _sectionKeys[2],
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 1, color: KsnColors.outlineVariant),
        const SizedBox(height: 24),
        Text('Verified listing agency', style: KsnText.headlineSm),
        const SizedBox(height: 8),
        KsnCard(
          color: KsnColors.surfaceLow,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const KsnAvatar(
                    initials: 'KS',
                    size: 48,
                    bg: KsnColors.primaryContainer,
                    fg: KsnColors.onPrimaryContainer,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                'KSN Property Finder',
                                style: KsnText.titleMd,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.verified,
                              size: 18,
                              color: KsnColors.primary,
                            ),
                          ],
                        ),
                        Text(
                          '${location.isEmpty ? 'Negros Island' : location} · Credible. Reliable. Thorough.',
                          style: KsnText.labelSm.variant,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  const KsnPill('Text Only', icon: Icons.sms_outlined),
                  KsnPill(
                    '${all.length} active ${all.length == 1 ? 'lot' : 'lots'}',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: KsnButton(
                      label: 'Text Only',
                      style: KsnButtonStyle.outlined,
                      height: 40,
                      onPressed: () =>
                          context.push('/property/${listing.id}/inquiry'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: KsnButton(
                      label: 'Message',
                      style: KsnButtonStyle.outlined,
                      height: 40,
                      onPressed: () =>
                          context.push('/property/${listing.id}/inquiry'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: KsnButton(
                      label: 'Viewing',
                      height: 40,
                      onPressed: () => context.push(
                        '/property/${listing.id}/schedule-visit',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (similar.isNotEmpty) ...[
          const SizedBox(height: 20),
          KsnSectionHeader(
            'More KSN lots nearby',
            action: 'View all ${others.length}',
            onAction: () => context.push('/results'),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < similar.length; i += 2) ...[
            if (i > 0) const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _similarCard(similar[i])),
                const SizedBox(width: 12),
                if (i + 1 < similar.length)
                  Expanded(child: _similarCard(similar[i + 1]))
                else
                  const Spacer(),
              ],
            ),
          ],
        ],
      ],
    );
  }

  Widget _location(Listing listing) {
    final item = resolveListingPoint(listing);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Address', style: KsnText.headlineSm),
        const SizedBox(height: 8),
        KsnCard(
          color: KsnColors.surfaceLow,
          child: Column(
            children: [
              _kv('Barangay', listing.barangay ?? 'Not specified'),
              _kv(
                'City',
                listing.city.isEmpty ? 'Not specified' : listing.city,
              ),
              _kv(
                'Province',
                listing.province.isEmpty ? 'Not specified' : listing.province,
              ),
              _kv('View', listing.view ?? 'Not specified'),
              _kv('Terrain', listing.terrain ?? 'Not specified'),
              _kv('Road access', listing.roadAccess ?? 'Not specified'),
              _kv('Utilities', listing.utilities ?? 'Not specified'),
            ],
          ),
        ),
        if (listing.accessibility.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('Accessibility', style: KsnText.headlineSm),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final a in listing.accessibility)
                KsnChip(
                  a,
                  icon: Icons.directions_car_outlined,
                  wrapLabel: true,
                ),
            ],
          ),
        ],
        const SizedBox(height: 24),
        Text('Map', style: KsnText.headlineSm),
        const SizedBox(height: 8),
        Container(
          height: 200,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(KsnRadius.lg),
            border: Border.all(color: KsnColors.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: LiveListingsMap(
            listings: [listing],
            selectedId: listing.id,
            interactive: true,
          ),
        ),
        const SizedBox(height: 8),
        KsnNotice(
          message:
              '${item.label}. Exact parcel boundaries are confirmed during your site visit.',
          icon: Icons.info_outline,
        ),
      ],
    );
  }

  Widget _financing(Listing listing) {
    final price = listing.price;
    final canEstimate = price != null && price > 0;
    final dp = canEstimate ? (price * .2).round() : 0;
    final monthly = canEstimate
        ? amortization((price - dp).toDouble(), 6.5, 15)
        : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Pricing', style: KsnText.headlineSm),
        const SizedBox(height: 8),
        KsnCard(
          color: KsnColors.surfaceLow,
          child: Column(
            children: [
              _kv('List price', listingPrice(listing)),
              _kv(
                'Price per sqm',
                listing.effectivePricePerSqm == null
                    ? 'Not specified'
                    : php(listing.effectivePricePerSqm!.round()),
              ),
              _kv('Lot area', sqm(listing.areaSqm.round())),
            ],
          ),
        ),
        if (listing.financialDetails.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('Financial details', style: KsnText.headlineSm),
          const SizedBox(height: 8),
          for (final line in listing.financialDetails)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.check_circle_outline,
                    size: 18,
                    color: KsnColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(line, style: KsnText.bodyMd)),
                ],
              ),
            ),
        ],
        if (listing.paymentTerms.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('Payment terms', style: KsnText.headlineSm),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final term in listing.paymentTerms)
                KsnChip(term, icon: Icons.payments_outlined, wrapLabel: true),
            ],
          ),
        ],
        if (listing.alternativeReportedValues.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('Alternative reported values', style: KsnText.headlineSm),
          const SizedBox(height: 8),
          KsnCard(
            color: KsnColors.surfaceLow,
            child: Column(
              children: [
                for (final v in listing.alternativeReportedValues)
                  _kv('Reported', v),
              ],
            ),
          ),
        ],
        const SizedBox(height: 24),
        Text('Payment estimate', style: KsnText.headlineSm),
        const SizedBox(height: 8),
        if (canEstimate) ...[
          KsnCard(
            color: KsnColors.surfaceLow,
            child: Column(
              children: [
                _kv(
                  'Est. monthly amortization',
                  '${php(monthly.round())} / mo',
                ),
                _kv('20% Downpayment', php(dp)),
                _kv('Loan term (sample)', '15 yrs @ 6.5%'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          KsnButton(
            label: 'Open Pag-IBIG & Bank Calculator',
            icon: Icons.calculate_outlined,
            style: KsnButtonStyle.tonal,
            onPressed: () => context.push('/loan-calculator?lot=${listing.id}'),
          ),
        ] else ...[
          const KsnNotice(
            message:
                'Price is available on request. Message the KSN advisory desk for a tailored payment estimate.',
            icon: Icons.request_quote_outlined,
          ),
          const SizedBox(height: 12),
          KsnButton(
            label: 'Open Loan Calculator',
            icon: Icons.calculate_outlined,
            style: KsnButtonStyle.tonal,
            onPressed: () => context.push('/loan-calculator?lot=${listing.id}'),
          ),
        ],
      ],
    );
  }

  Widget _documents(Listing listing) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text('Verification', style: KsnText.headlineSm)),
          const SizedBox(width: 8),
          Flexible(
            child: Align(
              alignment: Alignment.centerRight,
              child: listing.isVerified
                  ? const KsnPill(
                      'Verified',
                      icon: Icons.verified,
                      wrapLabel: true,
                    )
                  : const KsnPill(
                      'Needs verification',
                      bg: KsnColors.secondaryContainer,
                      fg: KsnColors.onSecondaryContainer,
                      icon: Icons.pending_outlined,
                      wrapLabel: true,
                    ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text(
        listing.isVerified
            ? 'The KSN advisory desk has reviewed the listing details and documents.'
            : 'Details for this listing are still being verified by the KSN advisory desk. Ask for the latest documents before paying any reservation fee.',
        style: KsnText.bodyMd.variant,
      ),
      if (listing.legalDetails.isNotEmpty) ...[
        const SizedBox(height: 24),
        Text('Legal details', style: KsnText.headlineSm),
        const SizedBox(height: 8),
        for (final line in listing.legalDetails)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: KsnCard(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.description_outlined,
                    size: 20,
                    color: KsnColors.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(line, style: KsnText.bodyMd)),
                ],
              ),
            ),
          ),
      ],
      if (listing.verificationNotes.isNotEmpty) ...[
        const SizedBox(height: 24),
        Text('Advisor notes', style: KsnText.headlineSm),
        const SizedBox(height: 8),
        for (final note in listing.verificationNotes)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.sticky_note_2_outlined,
                  size: 18,
                  color: KsnColors.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(note, style: KsnText.bodyMd.variant)),
              ],
            ),
          ),
      ],
      if (listing.legalDetails.isEmpty && listing.verificationNotes.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 16),
          child: KsnNotice(
            message:
                'No document details have been published for this listing yet. Message the advisory desk to request copies.',
            icon: Icons.folder_open_outlined,
          ),
        ),
    ],
  );
}

// ───────────────────────── Photo gallery ─────────────────────────

class PhotoGalleryScreen extends ConsumerStatefulWidget {
  const PhotoGalleryScreen({super.key, required this.lotId});
  final String lotId;
  @override
  ConsumerState<PhotoGalleryScreen> createState() => _PhotoGalleryScreenState();
}

class _PhotoGalleryScreenState extends ConsumerState<PhotoGalleryScreen> {
  final _page = PageController();
  int _i = 0;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    _page.animateToPage(
      index,
      duration: KsnMotion.surface,
      curve: KsnMotion.surfaceCurve,
    );
    setState(() => _i = index);
  }

  Widget _galleryNav({
    required Key key,
    required IconData icon,
    required String tooltip,
    required VoidCallback? onTap,
  }) => Semantics(
    button: true,
    label: tooltip,
    enabled: onTap != null,
    child: Tooltip(
      message: tooltip,
      child: Material(
        key: key,
        color: KsnColors.surface.withValues(alpha: .92),
        shape: const CircleBorder(),
        elevation: 2,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(
              icon,
              size: 22,
              color: onTap == null
                  ? KsnColors.onSurface.withValues(alpha: .38)
                  : KsnColors.onSurface,
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(listingsProvider);
    final all = async.valueOrNull ?? const <Listing>[];
    final listing = _byId(all, widget.lotId);
    if (listing == null) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: const Text('Photos'),
        ),
        body: async.isLoading
            ? const KsnLoading()
            : const KsnEmptyView(
                message: 'This listing is no longer available.',
                icon: Icons.landscape_outlined,
              ),
      );
    }
    final photos = listing.photoUrls;
    final saved =
        ref.watch(favoritesProvider).valueOrNull?.contains(listing.id) ?? false;
    final safeIndex = photos.isEmpty ? 0 : _i.clamp(0, photos.length - 1);
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  KsnIconButton(
                    Icons.arrow_back,
                    color: Colors.white,
                    onTap: () => ksnPop(context),
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        photos.isEmpty
                            ? 'No photos yet'
                            : '${safeIndex + 1} / ${photos.length}',
                        style: KsnText.titleMd.colored(Colors.white),
                      ),
                    ),
                  ),
                  KsnIconButton(
                    saved ? Icons.favorite : Icons.favorite_border,
                    color: saved ? KsnColors.error : Colors.white,
                    onTap: () => toggleSavedLot(context, ref, listing.id),
                  ),
                ],
              ),
            ),
            Expanded(
              child: photos.isEmpty
                  ? const Center(
                      child: KsnEmptyView(
                        message: 'This listing does not have photos yet.',
                        icon: Icons.photo_outlined,
                      ),
                    )
                  : Stack(
                      alignment: Alignment.center,
                      children: [
                        PageView.builder(
                          controller: _page,
                          itemCount: photos.length,
                          onPageChanged: (v) => setState(() => _i = v),
                          itemBuilder: (_, i) => InteractiveViewer(
                            child: Center(
                              child: KsnImage(photos[i], fit: BoxFit.contain),
                            ),
                          ),
                        ),
                        if (photos.length > 1) ...[
                          Positioned(
                            left: 8,
                            child: _galleryNav(
                              key: const ValueKey('gallery-prev'),
                              icon: Icons.chevron_left,
                              tooltip: 'Previous photo',
                              onTap: safeIndex > 0
                                  ? () => _goTo(safeIndex - 1)
                                  : null,
                            ),
                          ),
                          Positioned(
                            right: 8,
                            child: _galleryNav(
                              key: const ValueKey('gallery-next'),
                              icon: Icons.chevron_right,
                              tooltip: 'Next photo',
                              onTap: safeIndex < photos.length - 1
                                  ? () => _goTo(safeIndex + 1)
                                  : null,
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
            if (photos.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Column(
                  children: [
                    Text(
                      safeIndex == 0
                          ? 'Cover View'
                          : 'Photo ${safeIndex + 1} of ${photos.length}',
                      style: KsnText.labelSm.colored(
                        KsnColors.primaryContainer,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${listing.title} · ${listing.locationLine}',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: KsnText.bodyMd.colored(Colors.white70),
                    ),
                  ],
                ),
              ),
            if (photos.length > 1)
              SizedBox(
                height: 64,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: photos.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (c, i) => GestureDetector(
                    onTap: () {
                      _page.jumpToPage(i);
                      setState(() => _i = i);
                    },
                    child: Container(
                      width: 80,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(KsnRadius.sm),
                        border: Border.all(
                          color: i == safeIndex
                              ? Colors.white
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: KsnImage(photos[i]),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          listingPrice(listing),
                          style: KsnText.headlineSm.tabular.colored(
                            Colors.white,
                          ),
                        ),
                        Text(
                          '${sqm(listing.areaSqm.round())} · ${listing.cityShort}',
                          style: KsnText.labelMd.colored(Colors.white70),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 160,
                    child: KsnButton(
                      label: 'Schedule Visit',
                      onPressed: () => context.push(
                        '/property/${listing.id}/schedule-visit',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── Loan calculator ─────────────────────────

class LoanCalculatorScreen extends ConsumerStatefulWidget {
  const LoanCalculatorScreen({super.key, this.lotId});
  final String? lotId;
  @override
  ConsumerState<LoanCalculatorScreen> createState() =>
      _LoanCalculatorScreenState();
}

class _LoanCalculatorScreenState extends ConsumerState<LoanCalculatorScreen> {
  static const _programs = [
    (value: 'pagibig', label: 'Pag-IBIG', rate: 6.25, chip: 'Pag-IBIG · 6.25%'),
    (value: 'bank', label: 'Bank Loan', rate: 7.5, chip: 'Bank Loan · 7.50%'),
  ];
  static const _downpayments = [20, 30, 40];
  static const _terms = [5, 10, 15, 20];

  String _program = 'pagibig';
  int _dp = 20;
  int _years = 15;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(listingsProvider);
    final all = async.valueOrNull ?? const <Listing>[];
    final listing = widget.lotId == null ? null : _byId(all, widget.lotId!);
    final price = listing?.price;
    final canEstimate = price != null && price > 0;
    final program = _programs.firstWhere((p) => p.value == _program);
    final rate = program.rate;
    final dpAmount = canEstimate ? (price * _dp / 100).round() : 0;
    final loan = canEstimate ? price - dpAmount : 0;
    final monthly = canEstimate
        ? amortization(loan.toDouble(), rate, _years)
        : 0.0;

    Widget group(String title, Widget child) => Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: KsnText.titleMd),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );

    return KsnPage(
      title: 'Loan calculator',
      onBack: () => ksnPop(context),
      bottom: listing == null
          ? null
          : Row(
              children: [
                Expanded(
                  child: KsnButton(
                    label: 'Schedule site visit',
                    onPressed: () =>
                        context.push('/property/${listing.id}/schedule-visit'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: KsnButton(
                    label: 'Ask about financing',
                    style: KsnButtonStyle.outlined,
                    onPressed: () =>
                        context.push('/property/${listing.id}/inquiry'),
                  ),
                ),
              ],
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (listing != null)
            KsnCard(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  KsnImage(
                    listing.cover,
                    radius: KsnRadius.md,
                    width: 64,
                    height: 64,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${listing.title} · ${sqm(listing.areaSqm.round())} ${listing.propertyType}',
                          style: KsnText.labelMd,
                        ),
                        Text(
                          listingPrice(listing),
                          style: KsnText.headlineSm.tabular.colored(
                            KsnColors.primary,
                          ),
                        ),
                        Text(
                          listing.locationLine,
                          style: KsnText.labelSm.variant,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else if (async.isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: KsnLoading(label: 'Loading listing…'),
            ),
          const SizedBox(height: 20),
          if (!canEstimate && listing != null)
            const Padding(
              padding: EdgeInsets.only(bottom: 20),
              child: KsnNotice(
                message:
                    'This listing is priced on request. Pick a target price with the advisory desk to run a full estimate.',
                icon: Icons.request_quote_outlined,
              ),
            ),
          if (!canEstimate && listing == null && !async.isLoading)
            const Padding(
              padding: EdgeInsets.only(bottom: 20),
              child: KsnNotice(
                message:
                    'No listing is linked to this calculator. Open it from a priced lot to use that price.',
                icon: Icons.info_outline,
              ),
            ),
          group(
            'Financing option',
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final option in _programs)
                  KsnChip(
                    option.chip,
                    selected: _program == option.value,
                    onTap: () => setState(() => _program = option.value),
                  ),
              ],
            ),
          ),
          group(
            'Downpayment',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  canEstimate ? '${php(dpAmount)} ($_dp%)' : '$_dp%',
                  style: KsnText.headlineSm.tabular,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in _downpayments)
                      KsnChip(
                        '$p%',
                        selected: _dp == p,
                        onTap: () => setState(() => _dp = p),
                      ),
                  ],
                ),
              ],
            ),
          ),
          group(
            'Loan term',
            Wrap(
              spacing: 8,
              children: [
                for (final y in _terms)
                  KsnChip(
                    '$y yrs',
                    selected: _years == y,
                    onTap: () => setState(() => _years = y),
                  ),
              ],
            ),
          ),
          if (canEstimate)
            KsnCard(
              color: KsnColors.primary,
              borderColor: KsnColors.primary,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Estimated monthly amortization',
                    style: KsnText.labelMd.colored(KsnColors.primaryContainer),
                  ),
                  const SizedBox(height: 4),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: php(monthly.round()),
                          style: KsnText.displayMobile.tabular.onPrimary,
                        ),
                        TextSpan(
                          text: ' / mo',
                          style: KsnText.titleMd.colored(
                            KsnColors.primaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _row('Loanable amount', php(loan)),
                  _row(
                    'Interest rate',
                    '${program.label} (${rate.toStringAsFixed(2)}% p.a.)',
                  ),
                  _row(
                    'Est. required income',
                    '${php((monthly * 3).round())} / mo',
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _row(String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(k, style: KsnText.bodyMd.colored(Colors.white70))),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            v,
            textAlign: TextAlign.right,
            style: KsnText.labelLg.tabular.onPrimary,
          ),
        ),
      ],
    ),
  );
}

// ───────────────────────── Send inquiry ─────────────────────────

class SendInquiryScreen extends ConsumerStatefulWidget {
  const SendInquiryScreen({super.key, required this.lotId});
  final String lotId;
  @override
  ConsumerState<SendInquiryScreen> createState() => _SendInquiryScreenState();
}

class _SendInquiryScreenState extends ConsumerState<SendInquiryScreen> {
  static const _quickPrompts = [
    'Is the title clean and transferable?',
    'Can I visit this week?',
    'What utilities reach the lot?',
  ];
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _c = TextEditingController();
  bool _sending = false;
  bool _prefilled = false;
  bool _profilePrefilled = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _c.dispose();
    super.dispose();
  }

  void _prefill(Listing listing) {
    if (!_prefilled) {
      _prefilled = true;
      final area = [listing.barangay, listing.city]
          .whereType<String>()
          .map((part) => part.trim())
          .where((part) => part.isNotEmpty)
          .join(', ');
      _c.text =
          "Hi KSN Property Finder, I'm interested in ${listing.title}"
          "${area.isEmpty ? '' : ' in $area'} for a private residence. "
          'Can we schedule a site viewing?';
    }
    if (!_profilePrefilled) {
      final profile = ref.read(authProvider).profile;
      if (profile != null) {
        _profilePrefilled = true;
        if (_name.text.isEmpty) _name.text = profile.name;
        if (_phone.text.isEmpty) _phone.text = profile.phone;
      }
    }
  }

  Future<void> _send(Listing listing) async {
    final body = _c.text.trim();
    if (body.isEmpty || _sending) return;
    final name = _name.text.trim();
    final phone = _phone.text.trim();
    if (name.isEmpty) {
      showKsnToast(context, 'Please enter your full name.');
      return;
    }
    final phoneProblem = phoneError(phone);
    if (phoneProblem != null) {
      showKsnToast(context, phoneProblem);
      return;
    }
    final auth = ref.read(authProvider);
    if (!auth.isSignedIn) {
      showKsnToast(context, 'Sign in to send an inquiry.');
      context.push(
        '/auth?mode=login&redirect=${Uri.encodeQueryComponent('/property/${listing.id}/inquiry')}',
      );
      return;
    }
    setState(() => _sending = true);
    try {
      final outgoing = '$body\n\nContact: $name · $phone';
      final thread = await ref
          .read(messagesProvider.notifier)
          .startThread(listingId: listing.id, body: outgoing);
      if (!mounted) return;
      showKsnToast(context, 'Inquiry sent to your advisor.');
      context.pushReplacement('/messages?thread=${thread.id}');
    } on KsnActionException catch (e) {
      if (mounted) showKsnToast(context, e.message);
    } catch (_) {
      if (mounted) {
        showKsnToast(context, 'Unable to send your message. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(listingsProvider);
    final profile = ref.watch(authProvider).profile;
    final all = async.valueOrNull ?? const <Listing>[];
    final listing = _byId(all, widget.lotId);
    if (listing == null) {
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              KsnHeader(title: 'Send inquiry', onBack: () => ksnPop(context)),
              Expanded(
                child: async.isLoading
                    ? const KsnLoading()
                    : const KsnEmptyView(
                        message: 'This listing is no longer available.',
                        icon: Icons.landscape_outlined,
                      ),
              ),
            ],
          ),
        ),
      );
    }
    _prefill(listing);
    final len = _c.text.characters.length;
    return KsnPage(
      title: 'Send inquiry',
      onBack: () => ksnPop(context),
      bottom: KsnButton(
        label: _sending ? 'Sending…' : 'Send inquiry',
        onPressed: _sending || _c.text.trim().isEmpty
            ? null
            : () => _send(listing),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KsnCard(
            padding: const EdgeInsets.all(12),
            child: LotSummary(
              lot: listing,
              onTap: () => context.push('/property/${listing.id}'),
            ),
          ),
          const SizedBox(height: 16),
          if (profile != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: KsnNotice(
                message:
                    'Sending as ${profile.name.trim().isEmpty ? profile.email : profile.name}. Replies arrive in Messages and your email.',
                icon: Icons.person_outline,
              ),
            ),
          KsnTextField(
            label: 'Full name',
            hint: 'Juan Dela Cruz',
            controller: _name,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          KsnTextField(
            label: 'Phone number',
            hint: '+63 917 555 0148',
            controller: _phone,
            keyboardType: TextInputType.phone,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          KsnTextField(
            label: 'Message (include name & intended use)',
            hint: 'Ask about title, visits, or utilities',
            maxLines: 5,
            controller: _c,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text('To $kAdvisoryDesk', style: KsnText.labelSm.variant),
              const Spacer(),
              Text(
                '$len / 600',
                style: KsnText.labelSm.colored(
                  len > 600 ? KsnColors.error : KsnColors.outline,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Preferred contact method', style: KsnText.labelMd.variant),
          const SizedBox(height: 8),
          const KsnChip(
            'In-app chat',
            icon: Icons.chat_bubble_outline,
            selected: true,
            onTap: null,
          ),
          const SizedBox(height: 6),
          Text(
            'SMS, phone call, and WhatsApp are not connected yet — replies arrive in Messages.',
            style: KsnText.labelSm.variant,
          ),
          const SizedBox(height: 16),
          Text('Quick questions', style: KsnText.labelMd.variant),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in _quickPrompts)
                KsnChip(
                  p,
                  wrapLabel: true,
                  onTap: () {
                    if (p.length > 600) return;
                    _c.text = p;
                    _c.selection = TextSelection.collapsed(offset: p.length);
                    setState(() {});
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Schedule site visit ─────────────────────────

class ScheduleVisitScreen extends ConsumerStatefulWidget {
  const ScheduleVisitScreen({super.key, required this.lotId});
  final String lotId;
  @override
  ConsumerState<ScheduleVisitScreen> createState() =>
      _ScheduleVisitScreenState();
}

class _ScheduleVisitScreenState extends ConsumerState<ScheduleVisitScreen> {
  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _note = TextEditingController();
  final _representative = TextEditingController();
  late DateTime _month;
  DateTime? _selected;
  String? _slot;
  String _format = kVisitFormatInPerson;
  bool _submitting = false;
  bool _prefilled = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _note.dispose();
    _representative.dispose();
    super.dispose();
  }

  void _prefill() {
    if (_prefilled) return;
    final profile = ref.read(authProvider).profile;
    if (profile == null) return;
    _prefilled = true;
    if (_name.text.isEmpty) _name.text = profile.name;
    if (_email.text.isEmpty) _email.text = profile.email;
    if (_phone.text.isEmpty) _phone.text = profile.phone;
  }

  void _changeMonth(int delta) {
    final next = DateTime(_month.year, _month.month + delta);
    setState(() {
      _month = next;
      if (_selected != null &&
          (_selected!.year != next.year || _selected!.month != next.month)) {
        _selected = null;
        _slot = null;
      }
    });
  }

  Future<void> _confirm(Listing listing) async {
    if (_submitting) return;
    final auth = ref.read(authProvider);
    if (!auth.isSignedIn) {
      showKsnToast(context, 'Sign in to book a site visit.');
      context.push(
        '/auth?mode=login&redirect=${Uri.encodeQueryComponent('/property/${listing.id}/schedule-visit')}',
      );
      return;
    }
    final name = _name.text.trim();
    final email = _email.text.trim();
    final phone = _phone.text.trim();
    if (_selected == null || _slot == null) {
      showKsnToast(context, 'Pick an available date and time.');
      return;
    }
    if (name.isEmpty) {
      showKsnToast(context, 'Please enter your name.');
      return;
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      showKsnToast(context, 'Please enter a valid email address.');
      return;
    }
    setState(() => _submitting = true);
    try {
      final viewing = await ref
          .read(visitsProvider.notifier)
          .request(
            listingId: listing.id,
            request: ViewingRequest(
              dateKey: toDateKey(_selected!),
              time: _slot!,
              contactName: name,
              contactEmail: email,
              contactPhone: phone,
              note: _note.text.trim(),
              visitFormat: _format,
              localRepresentative: _format == kVisitFormatInPerson
                  ? _representative.text.trim()
                  : '',
            ),
          );
      if (!mounted) return;
      ref.invalidate(availableSlotsProvider(widget.lotId));
      context.pushReplacement(
        '/booking-confirmation?ref=${Uri.encodeQueryComponent(viewing.reference)}',
      );
    } on KsnActionException catch (e) {
      if (mounted) {
        showKsnToast(context, e.message);
        ref.invalidate(availableSlotsProvider(widget.lotId));
      }
    } catch (_) {
      if (mounted) {
        showKsnToast(context, 'Unable to book your visit. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    _prefill();
    final async = ref.watch(listingsProvider);
    final all = async.valueOrNull ?? const <Listing>[];
    final listing = _byId(all, widget.lotId);
    if (listing == null) {
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              KsnHeader(
                title: 'Schedule site visit',
                onBack: () => ksnPop(context),
              ),
              Expanded(
                child: async.isLoading
                    ? const KsnLoading()
                    : const KsnEmptyView(
                        message: 'This listing is no longer available.',
                        icon: Icons.landscape_outlined,
                      ),
              ),
            ],
          ),
        ),
      );
    }
    final slotsAsync = ref.watch(availableSlotsProvider(widget.lotId));
    final slots = slotsAsync.valueOrNull ?? const <String, List<String>>{};
    final now = DateTime.now();
    final firstMonth = DateTime(now.year, now.month);
    final maxDay = maxBookableDate(now);
    final lastMonth = DateTime(maxDay.year, maxDay.month);
    final first = DateTime(_month.year, _month.month, 1);
    final days = DateUtils.getDaysInMonth(_month.year, _month.month);
    final lead = first.weekday % 7;
    final selectedKey = _selected == null ? null : toDateKey(_selected!);
    final daySlots = selectedKey == null
        ? const <String>[]
        : slots[selectedKey] ?? const <String>[];
    final canConfirm =
        !_submitting &&
        _selected != null &&
        _slot != null &&
        daySlots.contains(_slot);

    return KsnPage(
      title: 'Schedule site visit',
      onBack: () => ksnPop(context),
      bottom: KsnButton(
        label: _submitting
            ? 'Booking…'
            : _format == kVisitFormatLiveVideo
            ? 'Confirm live video walk'
            : 'Confirm site visit',
        onPressed: canConfirm ? () => _confirm(listing) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KsnCard(
            padding: const EdgeInsets.all(12),
            child: LotSummary(
              lot: listing,
              onTap: () => context.push('/property/${listing.id}'),
            ),
          ),
          const SizedBox(height: 16),
          Text('Select a date', style: KsnText.titleMd),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_months[_month.month - 1]} ${_month.year}',
                  style: KsnText.headlineSm,
                ),
              ),
              KsnIconButton(
                Icons.chevron_left,
                filled: true,
                size: 36,
                color: _month.isAfter(firstMonth) ? null : KsnColors.outline,
                onTap: _month.isAfter(firstMonth)
                    ? () => _changeMonth(-1)
                    : null,
              ),
              const SizedBox(width: 8),
              KsnIconButton(
                Icons.chevron_right,
                filled: true,
                size: 36,
                color: _month.isBefore(lastMonth) ? null : KsnColors.outline,
                onTap: _month.isBefore(lastMonth)
                    ? () => _changeMonth(1)
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final d in ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'])
                Expanded(
                  child: Center(child: Text(d, style: KsnText.labelSm.variant)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          slotsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: LinearProgressIndicator(color: KsnColors.primary),
            ),
            error: (e, _) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  Text(
                    repositoryErrorMessage(
                      e,
                      'Unable to load open times. Please try again.',
                    ),
                    style: KsnText.bodyMd.variant,
                  ),
                  TextButton(
                    onPressed: () =>
                        ref.invalidate(availableSlotsProvider(widget.lotId)),
                    child: Text(
                      'Retry',
                      style: KsnText.labelMd.colored(KsnColors.primary),
                    ),
                  ),
                ],
              ),
            ),
            data: (slotMap) {
              bool enabled(DateTime d) {
                if (!isBookableDay(d, now: now)) return false;
                final list = slotMap[toDateKey(d)];
                return list != null && list.isNotEmpty;
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GridView.count(
                    crossAxisCount: 7,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                    children: [
                      for (var i = 0; i < lead; i++) const SizedBox.shrink(),
                      for (var d = 1; d <= days; d++)
                        _day(DateTime(_month.year, _month.month, d), enabled),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Sundays are closed · visits can be booked from tomorrow up to ${formatViewingDate(toDateKey(maxDay))}.',
                    style: KsnText.labelSm.variant,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          Text('Available time slots', style: KsnText.titleMd),
          const SizedBox(height: 8),
          if (_selected == null)
            Text(
              'Pick an available date to see open times.',
              style: KsnText.bodyMd.variant,
            )
          else if (daySlots.isEmpty)
            Text(
              'No open times remain on ${formatViewingDate(selectedKey!)}.',
              style: KsnText.bodyMd.variant,
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in daySlots)
                  KsnChip(
                    formatViewingTime(s),
                    selected: _slot == s,
                    onTap: () => setState(() => _slot = s),
                  ),
              ],
            ),
          const SizedBox(height: 20),
          Text('Visit format', style: KsnText.titleMd),
          const SizedBox(height: 8),
          Row(
            children: [
              _formatOption(
                label: 'In-person',
                icon: Icons.directions_walk,
                value: kVisitFormatInPerson,
              ),
              const SizedBox(width: 8),
              _formatOption(
                label: 'Live video walk',
                icon: Icons.videocam_outlined,
                value: kVisitFormatLiveVideo,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_format == kVisitFormatLiveVideo)
            const KsnNotice(
              message:
                  'Agent will stream a live GPS-tagged walk of the lot boundaries, road frontage, and nearby landmarks.',
              icon: Icons.videocam_outlined,
            )
          else
            KsnTextField(
              label:
                  'Authorized local representative (optional for OFW buyers)',
              hint: 'e.g., Maria Santos (Sister) · +63 917 555 0199',
              controller: _representative,
            ),
          const SizedBox(height: 24),
          Text('Your details', style: KsnText.titleMd),
          const SizedBox(height: 8),
          KsnTextField(label: 'Full name', controller: _name),
          const SizedBox(height: 12),
          KsnTextField(
            label: 'Email',
            controller: _email,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 12),
          KsnTextField(
            label: 'Phone number',
            controller: _phone,
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 12),
          KsnTextField(
            label: 'Note for the advisor (optional)',
            controller: _note,
            maxLines: 3,
            hint: 'Anything we should know before the visit?',
          ),
          const SizedBox(height: 12),
          Text(
            'A KSN advisor confirms every visit request. You will see the status under My site visits.',
            style: KsnText.labelSm.variant,
          ),
        ],
      ),
    );
  }

  Widget _formatOption({
    required String label,
    required IconData icon,
    required String value,
  }) {
    final selected = _format == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _format = value),
        child: AnimatedContainer(
          duration: KsnMotion.state,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? KsnColors.primary : KsnColors.surfaceLow,
            borderRadius: BorderRadius.circular(KsnRadius.md),
            border: Border.all(
              color: selected ? KsnColors.primary : KsnColors.outlineVariant,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? Colors.white : KsnColors.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: KsnText.labelMd.colored(
                    selected ? Colors.white : KsnColors.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _day(DateTime d, bool Function(DateTime) enabled) {
    final isEnabled = enabled(d);
    final sel = _selected != null && DateUtils.isSameDay(d, _selected);
    return GestureDetector(
      onTap: isEnabled
          ? () => setState(() {
              _selected = d;
              final list =
                  ref
                      .read(availableSlotsProvider(widget.lotId))
                      .valueOrNull?[toDateKey(d)] ??
                  const <String>[];
              if (_slot == null || !list.contains(_slot)) {
                _slot = null;
              }
            })
          : null,
      child: AnimatedContainer(
        duration: KsnMotion.state,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: sel ? KsnColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(KsnRadius.md),
        ),
        child: Text(
          '${d.day}',
          style: KsnText.labelLg.tabular.colored(
            sel
                ? Colors.white
                : isEnabled
                ? KsnColors.onSurface
                : KsnColors.outlineVariant,
          ),
        ),
      ),
    );
  }
}

class BookingConfirmationScreen extends ConsumerWidget {
  const BookingConfirmationScreen({super.key, this.reference});
  final String? reference;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visitsAsync = ref.watch(visitsProvider);
    final listingsAsync = ref.watch(listingsProvider);
    final userId = ref.watch(authProvider.select((s) => s.profile?.id));
    final expected = reference?.trim() ?? '';

    Widget loading() => const Scaffold(body: SafeArea(child: KsnLoading()));
    Widget notFound() => Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const Spacer(),
              const KsnEmptyView(
                message: 'We could not find that site visit booking.',
                icon: Icons.event_busy_outlined,
              ),
              KsnButton(
                label: 'My Site Visits',
                onPressed: () => context.go('/profile/visits'),
              ),
              TextButton(
                onPressed: () => context.go('/buyer/home'),
                child: Text('Back to home', style: KsnText.labelLg.variant),
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );

    if (expected.isEmpty) return notFound();
    if (!visitsAsync.hasValue && visitsAsync.isLoading) return loading();

    Viewing? viewing;
    for (final v in visitsAsync.valueOrNull ?? const <Viewing>[]) {
      if (v.reference == expected && v.buyerId == userId) viewing = v;
    }
    if (viewing == null) return notFound();

    final listing = _byId(
      listingsAsync.valueOrNull ?? const <Listing>[],
      viewing.listingId,
    );
    if (listing == null) {
      return listingsAsync.isLoading ? loading() : notFound();
    }

    final effectiveDate = viewing.dateKey;
    final effectiveTime = viewing.time;
    final confirmed = viewing.isConfirmed;
    final liveVideo = viewing.isLiveVideo;
    final representative = viewing.localRepresentative.trim();
    Widget kv(String k, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(k, style: KsnText.bodyMd.variant),
          Flexible(
            child: Text(v, textAlign: TextAlign.end, style: KsnText.labelLg),
          ),
        ],
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      const SizedBox(height: 24),
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: confirmed
                              ? KsnColors.primary
                              : KsnColors.secondaryContainer,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          confirmed ? Icons.check : Icons.schedule,
                          size: 40,
                          color: confirmed
                              ? Colors.white
                              : KsnColors.onSecondaryContainer,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        confirmed
                            ? 'Site visit confirmed!'
                            : 'Site visit requested',
                        style: KsnText.headlineMd,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        confirmed
                            ? liveVideo
                                  ? 'Your live video walk is confirmed. KSN Property Finder will stream the GPS-tagged walk.'
                                  : 'KSN Property Finder (Bacong, Negros Oriental) will meet you at the property.'
                            : liveVideo
                            ? 'Your live video walk request was sent. KSN Property Finder will confirm it shortly — check My site visits for updates.'
                            : 'Your visit request was sent. KSN Property Finder will confirm it shortly — check My site visits for updates.',
                        textAlign: TextAlign.center,
                        style: KsnText.bodyMd.variant,
                      ),
                      const SizedBox(height: 24),
                      KsnCard(
                        color: KsnColors.surfaceLow,
                        child: Column(
                          children: [
                            LotSummary(lot: listing),
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: KsnDivider(),
                            ),
                            kv('Date', formatViewingDate(effectiveDate)),
                            kv('Time', formatViewingTime(effectiveTime)),
                            kv('Format', visitFormatLabel(viewing.visitFormat)),
                            if (representative.isNotEmpty)
                              kv('Local representative', representative),
                            kv('Status', confirmed ? 'Confirmed' : 'Pending'),
                            kv('Reference', '#${viewing.reference}'),
                            kv('Agency', 'KSN Property Finder'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              KsnButton(
                label: 'Message Agent',
                icon: Icons.chat_bubble_outline,
                onPressed: () => context.push('/messages'),
              ),
              const SizedBox(height: 8),
              KsnButton(
                label: 'Add to calendar',
                icon: Icons.calendar_month_outlined,
                style: KsnButtonStyle.outlined,
                onPressed: () async {
                  try {
                    await shareVisitInvite(listing, viewing!);
                  } catch (_) {
                    if (context.mounted) {
                      showKsnToast(
                        context,
                        'Unable to share the calendar invite.',
                      );
                    }
                  }
                },
              ),
              const SizedBox(height: 8),
              KsnButton(
                label: 'My Site Visits',
                icon: Icons.event_available_outlined,
                style: KsnButtonStyle.outlined,
                onPressed: () => context.go('/profile/visits'),
              ),
              TextButton(
                onPressed: () => context.go('/buyer/home'),
                child: Text('Back to home', style: KsnText.labelLg.variant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
