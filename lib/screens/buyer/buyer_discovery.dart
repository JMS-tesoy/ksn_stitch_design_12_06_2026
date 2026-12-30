import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/listing_filters.dart';
import '../../data/map_area.dart';
import '../../data/repositories/repo_errors.dart';
import '../../data/schedule.dart';
import '../../models/listing.dart';
import '../../models/models.dart';
import '../../router/navigation.dart';
import '../../state/compare_providers.dart';
import '../../state/favorites_providers.dart';
import '../../state/listings_providers.dart';
import '../../state/notifications_providers.dart';
import '../../state/providers.dart';
import '../../state/search_history.dart';
import '../../state/visits_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_compare.dart';
import '../../widgets/ksn_live_map.dart';
import '../../widgets/ksn_overlay.dart';
import '../../widgets/ksn_widgets.dart';
import '../../widgets/listing_impression_tracker.dart';

Future<void> toggleSavedLot(
  BuildContext context,
  WidgetRef ref,
  String listingId,
) async {
  try {
    await ref.read(favoritesProvider.notifier).toggle(listingId);
  } on KsnActionException catch (e) {
    if (!context.mounted) return;
    showKsnToast(context, e.message);
    if (e.message.toLowerCase().contains('sign in')) {
      context.push(kLoginRoute);
    }
  } catch (_) {
    if (context.mounted) {
      showKsnToast(context, 'Unable to update your saved lots.');
    }
  }
}

Widget _lotCard(
  BuildContext context,
  WidgetRef ref,
  Listing l, {
  double? width,
  double aspect = 16 / 9,
  bool perSqm = false,
}) {
  final saved = ref.watch(favoritesProvider).valueOrNull?.contains(l.id) ?? false;
  final comparing =
      ref.watch(compareIdsProvider).contains(l.id);
  return ListingImpressionTracker(
    listingId: l.id,
    agentId: l.agentId,
    child: KsnLotCard(
      lot: l,
      width: width,
      aspect: aspect,
      showPerSqm: perSqm,
      saved: saved,
      onTap: () => context.push('/property/${l.id}'),
      onToggleSaved: () => toggleSavedLot(context, ref, l.id),
      comparing: comparing,
      onToggleCompare: () => toggleCompareLot(context, ref, l),
    ),
  );
}

String _resultsTitle(ListingFilters filter) {
  if (filter.cities.isNotEmpty) return filter.cities.join(' & ');
  if (filter.query.trim().isNotEmpty) return 'Search: ${filter.query.trim()}';
  return 'All lots';
}

// ───────────────────────── Home ─────────────────────────

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String? _province;
  int _category = 0;

  Future<void> _refresh() async {
    await Future.wait([
      ref.read(listingsProvider.notifier).refresh(),
      ref.read(favoritesProvider.notifier).refresh(),
      ref.read(visitsProvider.notifier).refresh(),
      ref.read(notificationsProvider.notifier).refresh(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final listingsAsync = ref.watch(listingsProvider);
    final provinces = ref.watch(listingProvincesProvider);
    final province = _province != null && provinces.contains(_province)
        ? _province!
        : (provinces.isNotEmpty ? provinces.first : 'Negros Island');
    final unread = ref.watch(unreadNotificationsProvider);
    final nextVisit = ref.watch(nextVisitProvider);
    final all = listingsAsync.valueOrNull ?? const <Listing>[];
    final visitLot = nextVisit == null
        ? null
        : _findListing(all, nextVisit.listingId);

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: KsnColors.primary,
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, kDockInset + 24),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (provinces.length > 1)
                  PopupMenuButton<String>(
                    onSelected: (v) => setState(() => _province = v),
                    offset: const Offset(0, 40),
                    color: KsnColors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(KsnRadius.md),
                      side: const BorderSide(color: KsnColors.outlineVariant),
                    ),
                    itemBuilder: (_) => [
                      for (final p in provinces)
                        PopupMenuItem(
                          value: p,
                          child: Row(
                            children: [
                              Expanded(child: Text(p, style: KsnText.bodyMd)),
                              if (p == province)
                                const Icon(
                                  Icons.check,
                                  size: 18,
                                  color: KsnColors.primary,
                                ),
                            ],
                          ),
                        ),
                    ],
                    child: _locationLabel(province),
                  )
                else
                  _locationLabel(province),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    KsnIconButton(
                      Icons.notifications_none,
                      filled: true,
                      onTap: () => context.push('/notifications'),
                    ),
                    if (unread > 0)
                      Positioned(
                        right: 6,
                        top: 6,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: KsnColors.error,
                            shape: BoxShape.circle,
                            border: Border.all(color: KsnColors.surface, width: 1.5),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => context.push('/search'),
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: KsnColors.surfaceLow,
                        borderRadius: BorderRadius.circular(KsnRadius.md),
                        border: Border.all(color: KsnColors.outlineVariant),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.search,
                            size: 20,
                            color: KsnColors.onSurfaceVariant,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Search Dauin, Bacong, or KSN ID',
                              style: KsnText.bodyMd.colored(KsnColors.outline),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => context.push('/filter-sheet'),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: KsnColors.primary,
                      borderRadius: BorderRadius.circular(KsnRadius.md),
                    ),
                    child: const Icon(Icons.tune, size: 22, color: Colors.white),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            listingsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: KsnLoading(),
              ),
              error: (e, _) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: KsnErrorView(
                  message: repositoryErrorMessage(
                    e,
                    'Unable to load lots. Check your connection and try again.',
                  ),
                  onRetry: () => ref.read(listingsProvider.notifier).refresh(),
                ),
              ),
              data: (loaded) {
                final visible = _province != null &&
                        provinces.contains(_province)
                    ? loaded.where((l) => l.province == _province).toList()
                    : loaded;
                if (visible.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: KsnEmptyView(
                      message: 'No active lots are listed right now. Pull down to refresh.',
                      icon: Icons.landscape_outlined,
                    ),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: _body(visible, nextVisit, visitLot),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _locationLabel(String province) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(Icons.location_on, size: 22, color: KsnColors.primary),
      const SizedBox(width: 4),
      Text(province, style: KsnText.titleMd),
      if (ref.watch(listingProvincesProvider).length > 1)
        const Icon(Icons.expand_more, size: 22),
    ],
  );

  List<Widget> _body(
    List<Listing> all,
    Viewing? nextVisit,
    Listing? visitLot,
  ) {
    final featured = all.where((l) => l.featured).toList();
    final rail = featured.isNotEmpty ? featured : all;
    final cities = <String>[];
    for (final c in kCityList) {
      if (all.any((l) => l.city == c)) cities.add(c);
    }
    for (final l in all) {
      if (l.city.isNotEmpty && !cities.contains(l.city)) cities.add(l.city);
    }
    final types = <String>[];
    for (final l in all) {
      if (l.propertyType.isNotEmpty && !types.contains(l.propertyType)) {
        types.add(l.propertyType);
      }
    }
    final typeOptions = <String?>[null, ...types];
    final category = _category.clamp(0, typeOptions.length - 1);
    final markedNew = all.where((l) => l.isNew).toList();
    final newly = (markedNew.isNotEmpty
            ? markedNew
            : all.where((l) => !l.featured).toList())
        .take(2)
        .toList();
    final barangays = <String>[];
    for (final l in all) {
      final b = l.barangay?.trim() ?? '';
      if (b.isNotEmpty && !barangays.contains(b)) barangays.add(b);
    }
    final provincesShown = <String>[];
    for (final l in all) {
      if (l.province.isNotEmpty && !provincesShown.contains(l.province)) {
        provincesShown.add(l.province);
      }
    }

    return [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < typeOptions.length; i++) ...[
              KsnChip(
                typeOptions[i] ?? 'All lots',
                selected: category == i,
                onTap: () {
                  setState(() => _category = i);
                  final t = typeOptions[i];
                  ref
                      .read(listingFiltersProvider.notifier)
                      .set(
                        ListingFilters(
                          types: t == null ? const <String>{} : {t},
                        ),
                      );
                  context.push('/results');
                },
              ),
              const SizedBox(width: 8),
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text('Title type', style: KsnText.labelMd.variant),
            ),
            for (final t in kTitleTypeOptions) ...[
              KsnChip(
                t,
                icon: Icons.description_outlined,
                compact: true,
                onTap: () {
                  ref
                      .read(listingFiltersProvider.notifier)
                      .set(ListingFilters(titleTypes: {t}));
                  context.push('/results');
                },
              ),
              const SizedBox(width: 8),
            ],
          ],
        ),
      ),
      const SizedBox(height: 24),
      KsnSectionHeader(
        featured.isNotEmpty ? 'Featured lots' : 'Available lots',
        action: 'See all (${all.length})',
        onAction: () {
          ref.read(listingFiltersProvider.notifier).clear();
          context.push('/results');
        },
      ),
      const SizedBox(height: 12),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < rail.length; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              _lotCard(
                context,
                ref,
                rail[i],
                width: 280,
                aspect: 16 / 10,
              ),
            ],
          ],
        ),
      ),
      if (cities.isNotEmpty || barangays.isNotEmpty) ...[
        const SizedBox(height: 24),
        Text('Browse by area', style: KsnText.headlineSm),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final c in cities) ...[
                KsnChip(
                  '$c (${cityCount(c, all)})',
                  icon: Icons.location_city_outlined,
                  onTap: () {
                    ref
                        .read(listingFiltersProvider.notifier)
                        .set(ListingFilters(cities: {c}));
                    context.push('/results');
                  },
                ),
                const SizedBox(width: 8),
              ],
              for (final b in barangays.take(6)) ...[
                KsnChip(
                  '$b (${all.where((l) => l.barangay == b).length})',
                  icon: Icons.place_outlined,
                  compact: true,
                  onTap: () {
                    ref
                        .read(listingFiltersProvider.notifier)
                        .set(ListingFilters(query: b));
                    context.push('/results');
                  },
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
      ],
      if (newly.isNotEmpty) ...[
        const SizedBox(height: 24),
        KsnSectionHeader(
          'Newly listed',
          action: 'View all',
          onAction: () {
            ref.read(listingFiltersProvider.notifier).clear();
            context.push('/results');
          },
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < newly.length; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(child: _newCard(newly[i])),
            ],
          ],
        ),
      ],
      const SizedBox(height: 16),
      KsnCard(
        color: KsnColors.surfaceLow,
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: KsnColors.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.verified_user_outlined,
                size: 20,
                color: KsnColors.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Verified listing agency',
                          style: KsnText.titleMd,
                        ),
                      ),
                      KsnPill(
                        'verified',
                        icon: Icons.verified,
                        wrapLabel: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text('KSN Property Finder', style: KsnText.labelMd),
                  const SizedBox(height: 2),
                  Text(
                    provincesShown.isEmpty
                        ? '${all.length} active ${all.length == 1 ? 'listing' : 'listings'}'
                        : '${provincesShown.join(' · ')} · ${all.length} active ${all.length == 1 ? 'listing' : 'listings'}',
                    style: KsnText.labelSm.variant,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Credible. Reliable. Thorough. · Text-only inquiries',
                    style: KsnText.labelSm.variant,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      KsnSectionHeader(
        'Map pins',
        action: 'Open map',
        onAction: () => context.go('/buyer/map'),
      ),
      const SizedBox(height: 4),
      Text(
        '${all.length} active ${all.length == 1 ? 'lot' : 'lots'} plotted by exact or approximate location',
        style: KsnText.bodyMd.variant,
      ),
      const SizedBox(height: 12),
      GestureDetector(
        onTap: () => context.go('/buyer/map'),
        child: Container(
          height: 160,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(KsnRadius.lg),
            border: Border.all(color: KsnColors.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: IgnorePointer(
            child: LiveListingsMap(listings: all, interactive: false),
          ),
        ),
      ),
      if (nextVisit != null) ...[
        const SizedBox(height: 24),
        KsnCard(
          color: KsnColors.primaryContainer.withValues(alpha: .4),
          borderColor: KsnColors.primaryContainer,
          onTap: () => context.push('/profile/visits'),
          child: Row(
            children: [
              const Icon(
                Icons.event_available_outlined,
                color: KsnColors.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Upcoming site visit', style: KsnText.labelMd.variant),
                    Text(
                      formatVisitWhen(nextVisit.dateKey, nextVisit.time),
                      style: KsnText.titleMd,
                    ),
                    if (visitLot != null)
                      Text(
                        '${visitLot.locationLine} · ${nextVisit.isConfirmed ? 'Confirmed' : 'Awaiting confirmation'}',
                        style: KsnText.labelMd.variant,
                      ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ],
    ];
  }

  Widget _newCard(Listing l) => ListingImpressionTracker(
    listingId: l.id,
    agentId: l.agentId,
    child: GestureDetector(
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
            child: KsnImage(l.cover, width: double.infinity),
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
                const SizedBox(height: 4),
                KsnPill(
                  l.isVerified ? 'Verified' : l.propertyType,
                  icon: l.isVerified ? Icons.verified : Icons.sell_outlined,
                  wrapLabel: true,
                ),
                const SizedBox(height: 4),
                Text(
                  '${l.cityShort} · ${l.propertyType}',
                  style: KsnText.labelSm.variant,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  sqm(l.areaSqm.round()),
                  style: KsnText.labelMd.tabular,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
    ),
  );
}

Listing? _findListing(List<Listing> all, String id) {
  for (final l in all) {
    if (l.id == id) return l;
  }
  return null;
}

// ───────────────────────── Search ─────────────────────────

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});
  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _go(String q, {String? queryValue, String subtitle = ''}) {
    final value = (queryValue ?? q).trim();
    final f = ref.read(listingFiltersProvider);
    ref
        .read(listingFiltersProvider.notifier)
        .set(f.copyWith(query: value));
    final recent = q.trim();
    if (recent.isNotEmpty) {
      unawaited(
        ref
            .read(searchHistoryProvider.notifier)
            .addRecent(recent, subtitle: subtitle),
      );
    }
    context.push('/results');
  }

  void _openSaved(ListingFilters filters) {
    ref.read(listingFiltersProvider.notifier).set(filters);
    context.push('/results');
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];
    final history =
        ref.watch(searchHistoryProvider).valueOrNull ??
        const SearchHistoryState();
    final typed = _c.text.trim().toLowerCase();

    final cities = <String>[];
    final barangays = <String>[];
    final types = <String>[];
    for (final l in all) {
      if (l.city.isNotEmpty && !cities.contains(l.city)) cities.add(l.city);
      final b = l.barangay?.trim() ?? '';
      if (b.isNotEmpty && !barangays.contains(b)) barangays.add(b);
      if (l.propertyType.isNotEmpty && !types.contains(l.propertyType)) {
        types.add(l.propertyType);
      }
    }

    final cityMatches = cities
        .where((c) => typed.isEmpty || c.toLowerCase().contains(typed))
        .toList();
    final barangayMatches = barangays
        .where((b) => typed.isEmpty || b.toLowerCase().contains(typed))
        .toList();
    final typeMatches = types
        .where((t) => typed.isEmpty || t.toLowerCase().contains(typed))
        .toList();
    final idMatches = typed.isEmpty
        ? const <Listing>[]
        : all
              .where(
                (l) =>
                    l.id.toLowerCase().contains(typed) ||
                    l.slug.toLowerCase().contains(typed),
              )
              .take(6)
              .toList();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 20, 8),
              child: Row(
                children: [
                  KsnIconButton(
                    Icons.arrow_back,
                    onTap: () => ksnPop(context),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: TextField(
                      controller: _c,
                      autofocus: false,
                      textInputAction: TextInputAction.search,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (v) => _go(v),
                      style: KsnText.bodyLg,
                      decoration: InputDecoration(
                        hintText: 'Search Dauin, Bacong, or KSN ID',
                        prefixIcon: const Icon(Icons.search, size: 20),
                        suffixIcon: _c.text.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: () => setState(_c.clear),
                              ),
                        constraints: const BoxConstraints(minHeight: 48),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => _go(_c.text),
                    child: Text(
                      'Go',
                      style: KsnText.labelLg.colored(KsnColors.primary),
                    ),
                  ),
                  const SizedBox(width: 8),
                  KsnIconButton(
                    Icons.tune,
                    onTap: () => context.push('/filter-sheet'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                children: [
                  if (history.recents.isNotEmpty) ...[
                    KsnSectionHeader(
                      'Recent searches',
                      action: 'Clear all',
                      onAction: () => unawaited(
                        ref.read(searchHistoryProvider.notifier).clearRecents(),
                      ),
                    ),
                    const SizedBox(height: 4),
                    for (final r in history.recents)
                      InkWell(
                        onTap: () => _go(r.query, subtitle: r.subtitle),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.history,
                                size: 22,
                                color: KsnColors.onSurfaceVariant,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      r.query,
                                      style: KsnText.titleMd.copyWith(
                                        fontSize: 15,
                                      ),
                                    ),
                                    if (r.subtitle.isNotEmpty)
                                      Text(
                                        r.subtitle,
                                        style: KsnText.labelMd.variant,
                                      ),
                                  ],
                                ),
                              ),
                              GestureDetector(
                                onTap: () => unawaited(
                                  ref
                                      .read(searchHistoryProvider.notifier)
                                      .removeRecent(r.query),
                                ),
                                child: const Icon(
                                  Icons.close,
                                  size: 18,
                                  color: KsnColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                  ],
                  if (history.saved.isNotEmpty) ...[
                    Text('Saved searches', style: KsnText.headlineSm),
                    const SizedBox(height: 4),
                    for (final s in history.saved)
                      InkWell(
                        onTap: () => _openSaved(s.filters),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.bookmark_outline,
                                size: 22,
                                color: KsnColors.primary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  listingFiltersSummary(s.filters),
                                  style: KsnText.titleMd.copyWith(fontSize: 15),
                                ),
                              ),
                              GestureDetector(
                                onTap: () => unawaited(
                                  ref
                                      .read(searchHistoryProvider.notifier)
                                      .removeSaved(s.id),
                                ),
                                child: const Icon(
                                  Icons.close,
                                  size: 18,
                                  color: KsnColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                  ],
                  if (idMatches.isNotEmpty) ...[
                    Text('KSN ID lookup', style: KsnText.headlineSm),
                    const SizedBox(height: 8),
                    for (final l in idMatches)
                      _suggestion(
                        l.id,
                        '${l.title} · ${l.locationLine}',
                        listingPrice(l),
                        () => _go(l.id, queryValue: l.id, subtitle: l.title),
                        icon: Icons.tag,
                      ),
                    const SizedBox(height: 16),
                  ],
                  Text(
                    'KSN Property Finder locations',
                    style: KsnText.headlineSm,
                  ),
                  const SizedBox(height: 8),
                  for (final c in cityMatches)
                    _suggestion(
                      c,
                      [
                        'City',
                        ...all
                            .where((l) => l.city == c)
                            .map((l) => l.id)
                            .take(3),
                      ].join(' · '),
                      '${cityCount(c, all)} ${cityCount(c, all) == 1 ? 'lot' : 'lots'}',
                      () => _go(c, queryValue: c, subtitle: 'City'),
                    ),
                  for (final b in barangayMatches)
                    _suggestion(
                      b,
                      [
                        'Barangay',
                        ...all
                            .where((l) => l.barangay == b)
                            .map((l) => l.id)
                            .take(3),
                      ].join(' · '),
                      '${all.where((l) => l.barangay == b).length} lots',
                      () => _go(b, queryValue: b, subtitle: 'Barangay'),
                    ),
                  if (typeMatches.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text('Property types', style: KsnText.headlineSm),
                    const SizedBox(height: 8),
                    for (final t in typeMatches)
                      _suggestion(
                        t,
                        'Land type',
                        '${typeCount(t, all)} lots',
                        () => _go(t, queryValue: t, subtitle: 'Land type'),
                      ),
                  ],
                  if (all.isNotEmpty &&
                      idMatches.isEmpty &&
                      cityMatches.isEmpty &&
                      barangayMatches.isEmpty &&
                      typeMatches.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        'No place or KSN ID matches “${_c.text.trim()}”.',
                        style: KsnText.bodyMd.variant,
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

  Widget _suggestion(
    String primary,
    String secondary,
    String trailing,
    VoidCallback onTap, {
    IconData icon = Icons.location_on_outlined,
  }) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: KsnColors.surfaceLow,
              borderRadius: BorderRadius.circular(KsnRadius.md),
            ),
            child: Icon(icon, size: 20, color: KsnColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(primary, style: KsnText.titleMd.copyWith(fontSize: 15)),
                Text(
                  secondary,
                  style: KsnText.labelMd.variant,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(trailing, style: KsnText.labelMd.variant),
        ],
      ),
    ),
  );
}

// ───────────────────────── Filter sheet ─────────────────────────

class FilterSheetScreen extends ConsumerStatefulWidget {
  const FilterSheetScreen({super.key});
  @override
  ConsumerState<FilterSheetScreen> createState() => _FilterSheetScreenState();
}

class _FilterSheetScreenState extends ConsumerState<FilterSheetScreen> {
  late Set<String> _cities, _types, _titleTypes;
  late double _minPrice, _maxPrice;
  late int _minArea, _maxArea;
  late bool _roadAccess, _water, _electricity;
  late final TextEditingController _maxAreaController;

  @override
  void initState() {
    super.initState();
    final f = ref.read(listingFiltersProvider);
    _cities = {...f.cities};
    _types = {...f.types};
    _titleTypes = {...f.titleTypes};
    _minPrice = (f.minPrice > 0 ? f.minPrice : kMinPrice)
        .clamp(kMinPrice, kMaxPrice)
        .toDouble();
    _maxPrice = f.maxPrice.clamp(kMinPrice, kMaxPrice).toDouble();
    if (_minPrice > _maxPrice) _minPrice = _maxPrice;
    _minArea = f.minArea;
    _maxArea = f.maxArea;
    _roadAccess = f.roadAccess;
    _water = f.water;
    _electricity = f.electricity;
    _maxAreaController = TextEditingController(
      text: f.maxArea > 0 ? '${f.maxArea}' : '',
    );
  }

  @override
  void dispose() {
    _maxAreaController.dispose();
    super.dispose();
  }

  ListingFilters get _draft => ListingFilters(
    query: ref.read(listingFiltersProvider).query,
    cities: {..._cities},
    types: {..._types},
    maxPrice: _maxPrice.round(),
    minArea: _minArea,
    minPrice: _minPrice.round() <= kMinPrice ? 0 : _minPrice.round(),
    maxArea: _maxArea,
    titleTypes: {..._titleTypes},
    roadAccess: _roadAccess,
    water: _water,
    electricity: _electricity,
  );

  @override
  Widget build(BuildContext context) {
    final listings = ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];
    final resultCount = applyListingFilters(
      listings,
      _draft,
      ListingSort.newest,
    ).length;
    final priceAtMax = _maxPrice.round() >= kMaxPrice;
    final priceAtMin = _minPrice.round() <= kMinPrice;
    final priceLabel = priceAtMin && priceAtMax
        ? 'Any price'
        : '${priceAtMin ? 'Up to' : '${phpShort(_minPrice)} –'} '
              '${priceAtMax ? '${phpShort(kMaxPrice)}+' : phpShort(_maxPrice)}';

    return KsnOverlay(
      bottom: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const KsnSheetHandle(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 12, 0),
            child: Row(
              children: [
                Expanded(child: Text('Filters', style: KsnText.headlineSm)),
                KsnIconButton(Icons.close, onTap: () => ksnPop(context)),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('City', style: KsnText.titleMd),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final c in kCityList)
                        KsnChip(
                          '$c (${cityCount(c, listings)})',
                          selected: _cities.contains(c),
                          onTap: () => setState(
                            () => _cities.contains(c)
                                ? _cities.remove(c)
                                : _cities.add(c),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text('Price range', style: KsnText.titleMd),
                  const SizedBox(height: 4),
                  Text(
                    priceLabel,
                    style: KsnText.labelLg.tabular.colored(KsnColors.primary),
                  ),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: KsnColors.primary,
                      inactiveTrackColor: KsnColors.surfaceHigh,
                      thumbColor: KsnColors.primary,
                      overlayColor: KsnColors.primary.withValues(alpha: .12),
                    ),
                    child: RangeSlider(
                      min: kMinPrice.toDouble(),
                      max: kMaxPrice.toDouble(),
                      divisions: 19,
                      values: RangeValues(_minPrice, _maxPrice),
                      onChanged: (v) => setState(() {
                        _minPrice = v.start;
                        _maxPrice = v.end;
                      }),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(phpShort(kMinPrice), style: KsnText.labelSm.variant),
                      Text('${phpShort(kMaxPrice)}+', style: KsnText.labelSm.variant),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text('Minimum lot area', style: KsnText.titleMd),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final o in kAreaOptions)
                        KsnChip(
                          o.label,
                          selected: _minArea == o.value,
                          onTap: () => setState(() => _minArea = o.value),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  KsnTextField(
                    key: const ValueKey('filter-max-area'),
                    label: 'Maximum lot area (m²)',
                    hint: 'e.g. 5000',
                    keyboardType: TextInputType.number,
                    controller: _maxAreaController,
                    onChanged: (v) =>
                        setState(() => _maxArea = int.tryParse(v.trim()) ?? 0),
                  ),
                  const SizedBox(height: 20),
                  Text('Property type', style: KsnText.titleMd),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in kPropertyTypeValues)
                        KsnChip(
                          t,
                          selected: _types.contains(t),
                          onTap: () => setState(
                            () => _types.contains(t)
                                ? _types.remove(t)
                                : _types.add(t),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text('Title type', style: KsnText.titleMd),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in kTitleTypeOptions)
                        KsnChip(
                          t,
                          selected: _titleTypes.contains(t),
                          onTap: () => setState(
                            () => _titleTypes.contains(t)
                                ? _titleTypes.remove(t)
                                : _titleTypes.add(t),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text('Access & utilities', style: KsnText.titleMd),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      KsnChip(
                        'Road access',
                        selected: _roadAccess,
                        onTap: () => setState(() => _roadAccess = !_roadAccess),
                      ),
                      KsnChip(
                        'Water',
                        selected: _water,
                        onTap: () => setState(() => _water = !_water),
                      ),
                      KsnChip(
                        'Electricity',
                        selected: _electricity,
                        onTap: () =>
                            setState(() => _electricity = !_electricity),
                      ),
                    ],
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
              border: Border(top: BorderSide(color: KsnColors.outlineVariant)),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: KsnButton(
                    label: 'Reset',
                    style: KsnButtonStyle.outlined,
                    onPressed: () => setState(() {
                      _cities.clear();
                      _types.clear();
                      _titleTypes.clear();
                      _minPrice = kMinPrice.toDouble();
                      _maxPrice = kMaxPrice.toDouble();
                      _minArea = 0;
                      _maxArea = 0;
                      _maxAreaController.clear();
                      _roadAccess = false;
                      _water = false;
                      _electricity = false;
                    }),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: KsnButton(
                    label:
                        'Show $resultCount ${resultCount == 1 ? 'result' : 'results'}',
                    onPressed: () {
                      ref.read(listingFiltersProvider.notifier).set(_draft);
                      ksnPop(context);
                      context.push('/results');
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Results list ─────────────────────────

class ResultsListScreen extends ConsumerStatefulWidget {
  const ResultsListScreen({super.key});
  @override
  ConsumerState<ResultsListScreen> createState() => _ResultsListScreenState();
}

class _ResultsListScreenState extends ConsumerState<ResultsListScreen> {
  ListingSort _sort = ListingSort.newest;

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(listingFiltersProvider);
    final listingsAsync = ref.watch(listingsProvider);
    final items = applyListingFilters(
      listingsAsync.valueOrNull ?? const <Listing>[],
      filter,
      _sort,
    );
    final countLabel = listingsAsync.isLoading
        ? 'Loading…'
        : '${items.length} ${items.length == 1 ? 'active lot' : 'active lots'}';

    return KsnPage(
      title: _resultsTitle(filter),
      subtitle: countLabel,
      onBack: () => ksnPop(context),
      scroll: false,
      padding: EdgeInsets.zero,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          KsnIconButton(Icons.search, onTap: () => context.push('/search')),
          KsnIconButton(Icons.tune, onTap: () => context.push('/filter-sheet')),
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: PopupMenuButton<ListingSort>(
                      initialValue: _sort,
                      onSelected: (v) => setState(() => _sort = v),
                      color: KsnColors.surface,
                      itemBuilder: (_) => [
                        for (final s in ListingSort.values)
                          PopupMenuItem(
                            value: s,
                            child: Text(s.label, style: KsnText.bodyMd),
                          ),
                      ],
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(KsnRadius.full),
                          border: Border.all(color: KsnColors.outlineVariant),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.sort, size: 18),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Sort: ${_sort.label}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: KsnText.labelMd,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: KsnColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(KsnRadius.md),
                  ),
                  child: Row(
                    children: [
                      _toggle(Icons.view_list, 'List', true, () {}),
                      _toggle(
                        Icons.map_outlined,
                        'Map',
                        false,
                        () => context.go('/buyer/map'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (!filter.isEmpty) _activeFilterBar(filter),
          if (!filter.isEmpty) _saveSearchBanner(filter),
          Expanded(
            child: listingsAsync.when(
              loading: () => const KsnLoading(),
              error: (e, _) => KsnErrorView(
                message: repositoryErrorMessage(
                  e,
                  'Unable to load lots. Check your connection and try again.',
                ),
                onRetry: () => ref.read(listingsProvider.notifier).refresh(),
              ),
              data: (all) {
                if (items.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const KsnEmptyView(
                          message: 'No lots match your filters.',
                        ),
                        if (!filter.isEmpty)
                          KsnButton(
                            label: 'Clear filters',
                            style: KsnButtonStyle.outlined,
                            height: 44,
                            expand: false,
                            onPressed: () => ref
                                .read(listingFiltersProvider.notifier)
                                .clear(),
                          ),
                      ],
                    ),
                  );
                }
                return RefreshIndicator(
                  color: KsnColors.primary,
                  onRefresh: () =>
                      ref.read(listingsProvider.notifier).refresh(),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 16),
                    itemBuilder: (c, i) =>
                        _lotCard(c, ref, items[i], perSqm: true),
                  ),
                );
              },
            ),
          ),
          const CompareTray(),
        ],
      ),
    );
  }

  Widget _saveSearchBanner(ListingFilters filter) {
    final history =
        ref.watch(searchHistoryProvider).valueOrNull ??
        const SearchHistoryState();
    final isSaved = history.hasSavedSignature(filter.signature);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        decoration: BoxDecoration(
          color: KsnColors.primaryContainer.withValues(alpha: .35),
          borderRadius: BorderRadius.circular(KsnRadius.md),
          border: Border.all(color: KsnColors.primaryContainer),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.notifications_active_outlined,
              size: 20,
              color: KsnColors.primary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Get notified on new KSN listings & price drops',
                style: KsnText.labelMd,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            KsnButton(
              key: const ValueKey('save-search-button'),
              label: isSaved ? 'Saved' : 'Save search',
              icon: isSaved ? Icons.bookmark : Icons.bookmark_outline,
              style: KsnButtonStyle.outlined,
              height: 38,
              expand: false,
              onPressed: isSaved
                  ? null
                  : () async {
                      final added = await ref
                          .read(searchHistoryProvider.notifier)
                          .saveSearch(filter);
                      if (!mounted) return;
                      showKsnToast(
                        context,
                        added
                            ? 'Search saved. Open it again from Search.'
                            : 'This search is already saved.',
                      );
                    },
            ),
          ],
        ),
      ),
    );
  }

  Widget _activeFilterBar(ListingFilters filter) {
    final notifier = ref.read(listingFiltersProvider.notifier);
    final chips = <Widget>[
      if (filter.query.trim().isNotEmpty)
        _filterChip(
          '“${filter.query.trim()}”',
          () => notifier.set(filter.copyWith(query: '')),
        ),
      for (final c in filter.cities)
        _filterChip(
          c,
          () => notifier.set(
            filter.copyWith(cities: {...filter.cities}..remove(c)),
          ),
        ),
      for (final t in filter.types)
        _filterChip(
          t,
          () => notifier.set(
            filter.copyWith(types: {...filter.types}..remove(t)),
          ),
        ),
      if (filter.maxPrice < kMaxPrice)
        _filterChip(
          'Up to ${phpShort(filter.maxPrice)}',
          () => notifier.set(filter.copyWith(maxPrice: kMaxPrice)),
        ),
      if (filter.minPrice > 0)
        _filterChip(
          'From ${phpShort(filter.minPrice)}',
          () => notifier.set(filter.copyWith(minPrice: 0)),
        ),
      if (filter.minArea > 0)
        _filterChip(
          '${sqm(filter.minArea)}+',
          () => notifier.set(filter.copyWith(minArea: 0)),
        ),
      if (filter.maxArea > 0)
        _filterChip(
          'Up to ${sqm(filter.maxArea)}',
          () => notifier.set(filter.copyWith(maxArea: 0)),
        ),
      for (final t in filter.titleTypes)
        _filterChip(
          t,
          () => notifier.set(
            filter.copyWith(titleTypes: {...filter.titleTypes}..remove(t)),
          ),
        ),
      if (filter.roadAccess)
        _filterChip(
          'Road access',
          () => notifier.set(filter.copyWith(roadAccess: false)),
        ),
      if (filter.water)
        _filterChip(
          'Water',
          () => notifier.set(filter.copyWith(water: false)),
        ),
      if (filter.electricity)
        _filterChip(
          'Electricity',
          () => notifier.set(filter.copyWith(electricity: false)),
        ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final chip in chips) ...[chip, const SizedBox(width: 8)],
              GestureDetector(
                onTap: notifier.clear,
                child: Text(
                  'Clear all',
                  style: KsnText.labelMd.colored(KsnColors.primary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _filterChip(String label, VoidCallback onRemove) => GestureDetector(
    onTap: onRemove,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: KsnColors.primaryContainer.withValues(alpha: .4),
        borderRadius: BorderRadius.circular(KsnRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: KsnText.labelSm),
          const SizedBox(width: 4),
          const Icon(Icons.close, size: 14),
        ],
      ),
    ),
  );

  Widget _toggle(
    IconData icon,
    String label,
    bool active,
    VoidCallback onTap,
  ) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: active ? KsnColors.surface : Colors.transparent,
        borderRadius: BorderRadius.circular(KsnRadius.sm),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 16,
            color: active ? KsnColors.primary : KsnColors.onSurfaceVariant,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: KsnText.labelSm.colored(
              active ? KsnColors.primary : KsnColors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
  );
}

// ───────────────────────── Notifications ─────────────────────────

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});
  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  static const _filters = <(String, String)>[
    ('all', 'All'),
    ('unread', 'Unread'),
    ('price', 'Price drops'),
    ('visit', 'Visits'),
    ('listing', 'Listings'),
    ('message', 'Messages'),
    ('system', 'System'),
  ];

  String _filter = 'all';

  static bool _matchesType(AppNotification n, String category) {
    if (category == 'price') return n.type.toLowerCase().contains('price');
    return _categoryOf(n.type) == category;
  }

  static String _categoryOf(String type) {
    final t = type.toLowerCase();
    if (t.contains('visit') || t.contains('viewing') || t.contains('schedule')) {
      return 'visit';
    }
    if (t.contains('message') || t.contains('inquiry') || t.contains('chat')) {
      return 'message';
    }
    if (t.contains('listing') ||
        t.contains('offer') ||
        t.contains('reservation') ||
        t.contains('price')) {
      return 'listing';
    }
    return 'system';
  }

  static String _labelOf(String type) {
    switch (_categoryOf(type)) {
      case 'visit':
        return 'Visit';
      case 'listing':
        return 'Listing';
      case 'message':
        return 'Message';
      default:
        return 'System';
    }
  }

  static IconData _iconFor(String type) {
    switch (_categoryOf(type)) {
      case 'visit':
        return Icons.event_available_outlined;
      case 'listing':
        return Icons.local_offer_outlined;
      case 'message':
        return Icons.chat_bubble_outline;
      default:
        return Icons.verified_user_outlined;
    }
  }

  bool _matches(AppNotification n) {
    switch (_filter) {
      case 'all':
        return true;
      case 'unread':
        return !n.read;
      default:
        return _matchesType(n, _filter);
    }
  }

  String get _emptyCopy {
    if (_filter == 'all') return 'No notifications yet.';
    if (_filter == 'unread') return 'You are all caught up.';
    final label = _filters.firstWhere((f) => f.$1 == _filter).$2;
    return 'No ${label.toLowerCase()} updates.';
  }

  Future<void> _open(AppNotification n) async {
    await ref.read(notificationsProvider.notifier).markRead(n.id);
    final route = notificationRoute(n.href);
    if (!mounted || route == null) return;
    context.push(route);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(notificationsProvider);
    final all = async.valueOrNull ?? const <AppNotification>[];
    final unread = ref.watch(unreadNotificationsProvider);
    final counts = <String, int>{
      'all': all.length,
      'unread': unread,
      for (final f in _filters.skip(2))
        f.$1: all.where((n) => _matchesType(n, f.$1)).length,
    };
    final shown = all.where(_matches).toList();

    return KsnPage(
      title: 'Notifications',
      onBack: () => ksnPop(context),
      scroll: false,
      padding: EdgeInsets.zero,
      trailing: TextButton(
        onPressed: unread == 0
            ? null
            : () => ref.read(notificationsProvider.notifier).markAllRead(),
        child: Text(
          'Mark all read',
          style: KsnText.labelMd.colored(
            unread == 0 ? KsnColors.outline : KsnColors.primary,
          ),
        ),
      ),
      child: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Row(
              children: [
                for (final f in _filters) ...[
                  KsnChip(
                    '${f.$2} (${counts[f.$1]})',
                    compact: true,
                    selected: _filter == f.$1,
                    onTap: () => setState(() => _filter = f.$1),
                  ),
                  if (f != _filters.last) const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          Expanded(
            child: async.when(
              loading: () => const KsnLoading(label: 'Loading notifications…'),
              error: (e, _) => KsnErrorView(
                message: repositoryErrorMessage(
                  e,
                  'Unable to load notifications.',
                ),
                onRetry: () => ref.read(notificationsProvider.notifier).refresh(),
              ),
              data: (_) {
                if (shown.isEmpty) {
                  return KsnEmptyView(
                    message: _emptyCopy,
                    icon: Icons.notifications_none,
                  );
                }
                return RefreshIndicator(
                  color: KsnColors.primary,
                  onRefresh: () =>
                      ref.read(notificationsProvider.notifier).refresh(),
                  child: ListView.builder(
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: shown.length,
                    itemBuilder: (c, i) {
                      final n = shown[i];
                      return InkWell(
                        onTap: () => _open(n),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(20, 14, 8, 14),
                          color: !n.read
                              ? KsnColors.primaryContainer.withValues(
                                  alpha: .2,
                                )
                              : null,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: const BoxDecoration(
                                  color: KsnColors.primaryContainer,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  _iconFor(n.type),
                                  size: 20,
                                  color: KsnColors.onPrimaryContainer,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      n.title,
                                      style: KsnText.titleMd.copyWith(
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      n.body,
                                      style: KsnText.bodyMd.variant,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${_labelOf(n.type)} · ${relativeTimeLabel(n.createdAt)}',
                                      style: KsnText.labelSm.colored(
                                        KsnColors.outline,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Dismiss',
                                icon: const Icon(
                                  Icons.close,
                                  size: 18,
                                  color: KsnColors.onSurfaceVariant,
                                ),
                                onPressed: () => ref
                                    .read(notificationsProvider.notifier)
                                    .dismiss(n.id),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Map view ─────────────────────────

class MapViewScreen extends ConsumerStatefulWidget {
  const MapViewScreen({super.key});
  @override
  ConsumerState<MapViewScreen> createState() => _MapViewScreenState();
}

class _MapViewScreenState extends ConsumerState<MapViewScreen> {
  int _fitToken = 0;
  MapViewport? _viewport;
  MapViewport? _areaViewport;
  MapAreaScope? _lastAreaScope;

  @override
  Widget build(BuildContext context) {
    final mf = ref.watch(mapFilterProvider);
    if (_lastAreaScope != mf.areaScope) {
      _lastAreaScope = mf.areaScope;
      _areaViewport = _viewport;
    }
    final filters = ref.watch(listingFiltersProvider);
    final listingsAsync = ref.watch(listingsProvider);
    final all = listingsAsync.valueOrNull ?? const <Listing>[];
    final baseFiltered = applyListingFilters(all, filters, ListingSort.newest);
    final filtered = filterListingsByMapArea(
      baseFiltered,
      viewport: _areaViewport ?? _viewport,
      scope: mf.areaScope,
    );
    final selectedId = ref.watch(selectedMapLotProvider);
    final sel = selectedId == null ? null : _findListing(filtered, selectedId);
    final title = filters.cities.isNotEmpty
        ? filters.cities.join(' & ')
        : filters.query.trim().isNotEmpty
        ? '“${filters.query.trim()}”'
        : 'All lots';

    return Stack(
      children: [
        Positioned.fill(
          child: LiveListingsMap(
            listings: filtered,
            selectedId: sel?.id,
            mapStyle: mf.mapStyle,
            pinDisplay: mf.pinDisplay,
            showLotBoundaries: mf.showLotBoundaries,
            fitToken: _fitToken,
            onViewportChanged: (v) => _viewport = v,
            onPinTap: (id) =>
                ref.read(selectedMapLotProvider.notifier).select(id),
            onDeselect: () =>
                ref.read(selectedMapLotProvider.notifier).select(null),
          ),
        ),
        if (listingsAsync.isLoading)
          const Positioned.fill(
            child: ColoredBox(
              color: Color(0x66FFFFFF),
              child: KsnLoading(),
            ),
          ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Column(
              children: [
                Row(
                  children: [
                    KsnIconButton(
                      Icons.arrow_back,
                      filled: true,
                      onTap: () => ksnPop(context, fallback: '/buyer/home'),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => context.push('/search'),
                        child: Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: KsnColors.surface,
                            borderRadius: BorderRadius.circular(KsnRadius.full),
                            border: Border.all(color: KsnColors.outlineVariant),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.search, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  title,
                                  style: KsnText.labelLg,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                '${filtered.length} ${filtered.length == 1 ? 'lot' : 'lots'}',
                                style: KsnText.labelMd.variant,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    KsnIconButton(
                      Icons.tune,
                      filled: true,
                      onTap: () => context.push('/map-filter-overlay'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _mapChip(
                      Icons.refresh,
                      'Search this area',
                      () {
                        _areaViewport = _viewport;
                        _lastAreaScope = mf.areaScope;
                        if (mf.areaScope == MapAreaScope.negros) {
                          final next = mf.copyWith(
                            areaScope: MapAreaScope.visibleMap,
                          );
                          ref.read(mapFilterProvider.notifier).apply(next);
                          _lastAreaScope = next.areaScope;
                        }
                        setState(() {});
                        final count = filterListingsByMapArea(
                          baseFiltered,
                          viewport: _areaViewport ?? _viewport,
                          scope: _lastAreaScope ?? mf.areaScope,
                        ).length;
                        showKsnToast(
                          context,
                          '$count ${count == 1 ? 'lot' : 'lots'} in this area.',
                        );
                      },
                    ),
                    _mapChip(
                      Icons.view_list,
                      'List view',
                      () => context.push('/results'),
                    ),
                  ],
                ),
                if (mf.areaScope != MapAreaScope.negros) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: KsnChip(
                      '${mapAreaScopeLabel(mf.areaScope)} · Clear',
                      compact: true,
                      selected: true,
                      onTap: () {
                        ref
                            .read(mapFilterProvider.notifier)
                            .apply(
                              mf.copyWith(areaScope: MapAreaScope.negros),
                            );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (filtered.isNotEmpty)
          Positioned(
            right: 16,
            bottom: sel == null ? kDockInset + 8 : kDockInset + 148,
            child: KsnIconButton(
              Icons.my_location,
              filled: true,
              size: 44,
              color: KsnColors.primary,
              onTap: () {
                ref.read(selectedMapLotProvider.notifier).select(null);
                setState(() => _fitToken++);
              },
            ),
          ),
        Positioned(
          left: 16,
          bottom: kDockInset,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: KsnColors.surface.withValues(alpha: .85),
              borderRadius: BorderRadius.circular(KsnRadius.sm),
            ),
            child: Text(
              switch (mf.mapStyle) {
                MapStyle.minimal => '© OpenStreetMap · © CARTO',
                MapStyle.satellite => '© Esri · Maxar · Earthstar Geographics',
                MapStyle.street => '© OpenStreetMap contributors',
                MapStyle.terrain => '© OpenStreetMap · OpenTopoMap',
              },
              style: KsnText.labelSm.colored(KsnColors.onSurfaceVariant),
            ),
          ),
        ),
        if (sel != null)
          Positioned(
            left: 16,
            right: 16,
            bottom: kDockInset,
            child: GestureDetector(
              onTap: () => context.push('/property/${sel.id}'),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: KsnColors.surface,
                  borderRadius: BorderRadius.circular(KsnRadius.lg),
                  border: Border.all(color: KsnColors.outlineVariant),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .12),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    KsnImage(
                      sel.cover,
                      radius: KsnRadius.md,
                      width: 88,
                      height: 88,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  listingPrice(sel),
                                  style: KsnText.headlineSm.tabular.colored(
                                    KsnColors.primary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                sqm(sel.areaSqm.round()),
                                style: KsnText.labelMd.tabular.variant,
                              ),
                            ],
                          ),
                          Text(
                            sel.locationLine,
                            style: KsnText.labelMd.variant,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Flexible(
                                child: KsnPill(
                                  sel.isVerified ? 'Verified' : sel.propertyType,
                                  icon: sel.isVerified
                                      ? Icons.verified
                                      : Icons.sell_outlined,
                                  wrapLabel: true,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                'View lot',
                                style: KsnText.labelMd.colored(
                                  KsnColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _mapChip(IconData icon, String label, VoidCallback onTap) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: KsnColors.surface,
            borderRadius: BorderRadius.circular(KsnRadius.full),
            border: Border.all(color: KsnColors.outlineVariant),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: .1),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: KsnColors.primary),
              const SizedBox(width: 6),
              Text(label, style: KsnText.labelMd),
            ],
          ),
        ),
      );
}

// ───────────────────────── Map filter overlay ─────────────────────────

class MapFilterOverlayScreen extends ConsumerStatefulWidget {
  const MapFilterOverlayScreen({super.key});
  @override
  ConsumerState<MapFilterOverlayScreen> createState() =>
      _MapFilterOverlayScreenState();
}

class _MapFilterOverlayScreenState
    extends ConsumerState<MapFilterOverlayScreen> {
  late MapFilterState _s = ref.read(mapFilterProvider);

  @override
  Widget build(BuildContext context) => KsnOverlay(
    bottom: true,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const KsnSheetHandle(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 12, 0),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Map display & pins', style: KsnText.headlineSm),
                    Text(
                      'Customize map view, overlays, and pins',
                      style: KsnText.labelMd.variant,
                    ),
                  ],
                ),
              ),
              KsnIconButton(Icons.close, onTap: () => ksnPop(context)),
            ],
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Map style', style: KsnText.titleMd),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final (m, icon, label) in [
                      (MapStyle.terrain, Icons.terrain, 'Terrain'),
                      (MapStyle.satellite, Icons.satellite_alt_outlined, 'Satellite'),
                      (MapStyle.street, Icons.map_outlined, 'Street'),
                    ])
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: _optionTile(
                            icon,
                            label,
                            _s.mapStyle == m,
                            () => setState(() => _s = _s.copyWith(mapStyle: m)),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Satellite and street tiles need a network connection. Close-up labels stay readable in light mode.',
                  style: KsnText.labelSm.variant,
                ),
                const SizedBox(height: 20),
                Text('Map layers', style: KsnText.titleMd),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    KsnChip(
                      'Lot boundaries',
                      icon: Icons.crop_free,
                      selected: _s.showLotBoundaries,
                      onTap: () {
                        setState(() {
                          final layers = {..._s.layers};
                          if (!layers.remove(MapLayer.lotBoundaries)) {
                            layers.add(MapLayer.lotBoundaries);
                          }
                          _s = _s.copyWith(layers: layers);
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Lot boundaries draw an approximate outline from each listed area.',
                  style: KsnText.labelSm.variant,
                ),
                const SizedBox(height: 20),
                Text('Search area', style: KsnText.titleMd),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final scope in MapAreaScope.values)
                      KsnChip(
                        mapAreaScopeLabel(scope),
                        selected: _s.areaScope == scope,
                        onTap: () =>
                            setState(() => _s = _s.copyWith(areaScope: scope)),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Radius scopes center on the current map view.',
                  style: KsnText.labelSm.variant,
                ),
                const SizedBox(height: 20),
                Text('Pin display', style: KsnText.titleMd),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _optionTile(
                          Icons.sell_outlined,
                          'Price pins',
                          _s.pinDisplay == PinDisplay.price,
                          () => setState(
                            () =>
                                _s = _s.copyWith(pinDisplay: PinDisplay.price),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: _optionTile(
                        Icons.workspaces_outline,
                        'Cluster counts',
                        _s.pinDisplay == PinDisplay.cluster,
                        () => setState(
                          () =>
                              _s = _s.copyWith(pinDisplay: PinDisplay.cluster),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Clusters group nearby pins; tap a cluster to zoom in.',
                  style: KsnText.labelSm.variant,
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
            border: Border(top: BorderSide(color: KsnColors.outlineVariant)),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: KsnButton(
                  label: 'Reset',
                  style: KsnButtonStyle.outlined,
                  onPressed: () => setState(() => _s = const MapFilterState()),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: KsnButton(
                  label: 'Apply map view',
                  onPressed: () {
                    ref.read(mapFilterProvider.notifier).apply(_s);
                    ksnPop(context);
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _optionTile(
    IconData icon,
    String label,
    bool selected,
    VoidCallback onTap,
  ) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: KsnMotion.state,
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: selected
            ? KsnColors.primaryContainer.withValues(alpha: .35)
            : KsnColors.surface,
        borderRadius: BorderRadius.circular(KsnRadius.md),
        border: Border.all(
          color: selected ? KsnColors.primary : KsnColors.outlineVariant,
          width: selected ? 2 : 1,
        ),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            size: 22,
            color: selected ? KsnColors.primary : KsnColors.onSurfaceVariant,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: KsnText.labelSm.colored(
              selected ? KsnColors.primary : KsnColors.onSurface,
            ),
          ),
        ],
      ),
    ),
  );
}
