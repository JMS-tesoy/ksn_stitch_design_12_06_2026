import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/mock_data.dart';
import '../../models/models.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_map.dart';
import '../../widgets/ksn_overlay.dart';
import '../../widgets/ksn_widgets.dart';

Widget _lotCard(
  BuildContext context,
  WidgetRef ref,
  LotListing l, {
  double? width,
  double aspect = 16 / 9,
  bool perSqm = false,
}) {
  final saved = ref.watch(savedLotsProvider).contains(l.id);
  return KsnLotCard(
    lot: l,
    width: width,
    aspect: aspect,
    showPerSqm: perSqm,
    saved: saved,
    onTap: () => context.push('/property/${l.id}'),
    onToggleSaved: () => ref.read(savedLotsProvider.notifier).toggle(l.id),
  );
}

// ───────────────────────── Home ─────────────────────────

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String _province = 'Negros Occidental';
  int _category = 0;

  @override
  Widget build(BuildContext context) {
    final featured = [lots[0], lots[1]];
    final visit = siteVisits.first;
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, kDockInset + 24),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: PopupMenuButton<String>(
                  onSelected: (v) => setState(() => _province = v),
                  offset: const Offset(0, 40),
                  color: KsnColors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(KsnRadius.md),
                    side: const BorderSide(color: KsnColors.outlineVariant),
                  ),
                  itemBuilder: (_) => [
                    for (final p in ['Negros Occidental', 'Negros Oriental'])
                      PopupMenuItem(
                        value: p,
                        child: Row(
                          children: [
                            Expanded(child: Text(p, style: KsnText.bodyMd)),
                            if (p == _province)
                              const Icon(
                                Icons.check,
                                size: 18,
                                color: KsnColors.primary,
                              ),
                          ],
                        ),
                      ),
                  ],
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.location_on,
                        size: 22,
                        color: KsnColors.primary,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          _province,
                          style: KsnText.titleMd,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const Icon(Icons.expand_more, size: 22),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              KsnIconButton(
                Icons.notifications_none,
                filled: true,
                onTap: () => context.push('/notifications'),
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
                            'Search city, barangay, or lot size',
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
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < 4; i++) ...[
                  KsnChip(
                    ['Lots', 'House & Lot', 'Farm', 'Commercial'][i],
                    selected: _category == i,
                    onTap: () {
                      setState(() => _category = i);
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
            'Featured lots',
            action: 'See all',
            onAction: () => context.push('/results'),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < featured.length; i++) ...[
                  if (i > 0) const SizedBox(width: 12),
                  _lotCard(
                    context,
                    ref,
                    featured[i],
                    width: 280,
                    aspect: 16 / 10,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text('Browse by city', style: KsnText.headlineSm),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final c in cityChips) ...[
                  KsnChip(
                    c,
                    icon: Icons.location_city_outlined,
                    onTap: () => context.push('/results'),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),
          KsnSectionHeader(
            'Newly listed',
            action: 'View all',
            onAction: () => context.push('/results'),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _newCard(context, lots[2], 'Bago City · Agricultural'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _newCard(context, lots[3], 'Valencia · Highland Lot'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text('Top agent teams', style: KsnText.headlineSm),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final a in agents)
                Expanded(
                  child: Column(
                    children: [
                      Stack(
                        children: [
                          KsnAvatar(asset: a.avatarAsset, size: 64),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.verified,
                                size: 18,
                                color: KsnColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        a.agency,
                        style: KsnText.labelMd,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${a.activeLots} lots',
                        style: KsnText.labelSm.variant,
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 24),
          KsnSectionHeader(
            'Map pins nearby',
            action: 'Open map',
            onAction: () => context.go('/buyer/map'),
          ),
          const SizedBox(height: 4),
          Text('4 verified lots', style: KsnText.bodyMd.variant),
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
              child: const IgnorePointer(
                child: KsnMapCanvas(
                  lotIds: [
                    'silay-500',
                    'bacolod-1200',
                    'bago-2400',
                    'valencia-750',
                  ],
                ),
              ),
            ),
          ),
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
                      Text(
                        'Upcoming Site Visit',
                        style: KsnText.labelMd.variant,
                      ),
                      Text('Wed, Dec 9 · 10:30 AM', style: KsnText.titleMd),
                      Text(
                        '${lotById(visit.lotId).locationLine.replaceFirst('Brgy. ', 'Brgy. ')} with ${agentById(visit.agentId).name}',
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
      ),
    );
  }

  Widget _newCard(BuildContext context, LotListing l, String sub) =>
      GestureDetector(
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
                child: Image.asset(
                  l.cover,
                  fit: BoxFit.cover,
                  width: double.infinity,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      php(l.pricePhp),
                      style: KsnText.titleMd.tabular.colored(KsnColors.primary),
                    ),
                    const SizedBox(height: 4),
                    KsnPill(
                      l.tag == 'Price Reduced' ? 'Tax Dec' : 'Clean Title',
                      icon: Icons.verified,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      sub,
                      style: KsnText.labelSm.variant,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(sqm(l.areaSqm), style: KsnText.labelMd.tabular),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

// ───────────────────────── Search ─────────────────────────

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});
  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _c = TextEditingController();
  final _recent = <(String, String)>[
    ('Silay City · Clean Title', 'Residential · 300–800 sqm'),
    ('Agricultural lot in Bago City', 'Farm · 1+ hectare'),
    ('Beachfront Dauin', 'Negros Oriental · TCT'),
  ];

  static const _suggestions = [
    ('Brgy. Guinhalaran, Silay City', 'Negros Occidental', '34 lots'),
    ('Brgy. Mandalagan, Bacolod City', 'Negros Occidental', '52 lots'),
    ('Brgy. Ma-ao, Bago City', 'Negros Occidental', '19 lots'),
    ('Brgy. Palinpinon, Valencia', 'Negros Oriental', '24 lots'),
    ('Brgy. Masaplod, Dauin', 'Negros Oriental', '15 lots'),
  ];

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _go(String q) {
    final f = ref.read(listingFilterProvider);
    ref.read(listingFilterProvider.notifier).set(f.copyWith(query: ''));
    context.push('/results');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 20, 8),
            child: Row(
              children: [
                KsnIconButton(Icons.arrow_back, onTap: () => context.pop()),
                const SizedBox(width: 4),
                Expanded(
                  child: TextField(
                    controller: _c,
                    autofocus: false,
                    textInputAction: TextInputAction.search,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: _go,
                    style: KsnText.bodyLg,
                    decoration: InputDecoration(
                      hintText: 'Search city, barangay, or lot size',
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
                if (_recent.isNotEmpty) ...[
                  KsnSectionHeader(
                    'Recent searches',
                    action: 'Clear all',
                    onAction: () => setState(_recent.clear),
                  ),
                  const SizedBox(height: 4),
                  for (final r in _recent.toList())
                    InkWell(
                      onTap: () => _go(r.$1),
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
                                    r.$1,
                                    style: KsnText.titleMd.copyWith(
                                      fontSize: 15,
                                    ),
                                  ),
                                  Text(r.$2, style: KsnText.labelMd.variant),
                                ],
                              ),
                            ),
                            GestureDetector(
                              onTap: () => setState(() => _recent.remove(r)),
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
                Text(
                  'Suggested cities and barangays',
                  style: KsnText.headlineSm,
                ),
                const SizedBox(height: 8),
                for (final s in _suggestions)
                  InkWell(
                    onTap: () => _go(s.$1),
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
                            child: const Icon(
                              Icons.location_on_outlined,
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
                                  s.$1,
                                  style: KsnText.titleMd.copyWith(fontSize: 15),
                                ),
                                Text(s.$2, style: KsnText.labelMd.variant),
                              ],
                            ),
                          ),
                          Text(s.$3, style: KsnText.labelMd.variant),
                        ],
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

// ───────────────────────── Filter sheet ─────────────────────────

class FilterSheetScreen extends ConsumerStatefulWidget {
  const FilterSheetScreen({super.key});
  @override
  ConsumerState<FilterSheetScreen> createState() => _FilterSheetScreenState();
}

class _FilterSheetScreenState extends ConsumerState<FilterSheetScreen> {
  late RangeValues _price;
  late Set<String> _land, _title;
  bool _hectare = false;
  final _access = <String>{};

  @override
  void initState() {
    super.initState();
    final f = ref.read(listingFilterProvider);
    _price = RangeValues(500000, f.maxPrice.toDouble());
    _land = {...f.landTypes};
    _title = {...f.titleTypes};
  }

  String _short(double v) => v >= 15000000 ? '₱15M+' : phpShort(v);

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
              Expanded(child: Text('Filters', style: KsnText.headlineSm)),
              KsnIconButton(Icons.close, onTap: () => context.pop()),
            ],
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Price range', style: KsnText.titleMd),
                const SizedBox(height: 4),
                Text(
                  '${_short(_price.start)} – ${_short(_price.end)}',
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
                    min: 500000,
                    max: 15000000,
                    values: _price,
                    onChanged: (v) => setState(() => _price = v),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('₱500K', style: KsnText.labelSm.variant),
                    Text('₱15M+', style: KsnText.labelSm.variant),
                  ],
                ),
                const SizedBox(height: 20),
                Text('Lot area', style: KsnText.titleMd),
                const SizedBox(height: 8),
                Row(
                  children: [
                    KsnChip(
                      'sqm',
                      selected: !_hectare,
                      onTap: () => setState(() => _hectare = false),
                    ),
                    const SizedBox(width: 8),
                    KsnChip(
                      'hectare',
                      selected: _hectare,
                      onTap: () => setState(() => _hectare = true),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: KsnTextField(
                        hint: 'Min area',
                        keyboardType: TextInputType.number,
                        suffix: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Text(
                            _hectare ? 'ha' : 'sqm',
                            style: KsnText.labelSm.variant,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: KsnTextField(
                        hint: 'Max area',
                        keyboardType: TextInputType.number,
                        suffix: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Text(
                            _hectare ? 'ha' : 'sqm',
                            style: KsnText.labelSm.variant,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text('Land type', style: KsnText.titleMd),
                const SizedBox(height: 8),
                _multi([
                  'Residential',
                  'Agricultural',
                  'Commercial',
                  'Beachfront',
                  'Farm',
                ], _land),
                const SizedBox(height: 20),
                Text('Title type', style: KsnText.titleMd),
                const SizedBox(height: 8),
                _multi(['TCT', 'OCT', 'Tax Declaration'], _title),
                const SizedBox(height: 20),
                Text('Access & utilities', style: KsnText.titleMd),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (label, icon) in [
                      ('Road access', Icons.directions_car_outlined),
                      ('Water', Icons.water_drop_outlined),
                      ('Electricity', Icons.bolt_outlined),
                    ])
                      KsnChip(
                        label,
                        icon: icon,
                        selected: _access.contains(label),
                        onTap: () => setState(
                          () => _access.contains(label)
                              ? _access.remove(label)
                              : _access.add(label),
                        ),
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
                    _price = const RangeValues(500000, 15000000);
                    _land.clear();
                    _title.clear();
                    _access.clear();
                  }),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: KsnButton(
                  label: 'Show 86 results',
                  onPressed: () {
                    ref
                        .read(listingFilterProvider.notifier)
                        .set(
                          ListingFilter(
                            maxPrice: _price.end.round(),
                            landTypes: _land,
                            titleTypes: _title,
                          ),
                        );
                    context.pop();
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

  Widget _multi(List<String> options, Set<String> sel) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final o in options)
        KsnChip(
          o,
          selected: sel.contains(o),
          onTap: () =>
              setState(() => sel.contains(o) ? sel.remove(o) : sel.add(o)),
        ),
    ],
  );
}

// ───────────────────────── Results list ─────────────────────────

class ResultsListScreen extends ConsumerStatefulWidget {
  const ResultsListScreen({super.key});
  @override
  ConsumerState<ResultsListScreen> createState() => _ResultsListScreenState();
}

class _ResultsListScreenState extends ConsumerState<ResultsListScreen> {
  static const _sorts = [
    'Recommended',
    'Price: Low to High',
    'Price: High to Low',
    'Area: Largest first',
  ];
  String _sort = _sorts.first;

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(listingFilterProvider);
    final items = applyListingFilter(filter);
    switch (_sort) {
      case 'Price: Low to High':
        items.sort((a, b) => a.pricePhp.compareTo(b.pricePhp));
      case 'Price: High to Low':
        items.sort((a, b) => b.pricePhp.compareTo(a.pricePhp));
      case 'Area: Largest first':
        items.sort((a, b) => b.areaSqm.compareTo(a.areaSqm));
    }
    return KsnPage(
      title: 'Silay & Bacolod',
      subtitle: '86 verified lots',
      onBack: () => context.pop(),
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
                PopupMenuButton<String>(
                  onSelected: (v) => setState(() => _sort = v),
                  color: KsnColors.surface,
                  itemBuilder: (_) => [
                    for (final s in _sorts)
                      PopupMenuItem(
                        value: s,
                        child: Text(s, style: KsnText.bodyMd),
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
                        Text('Sort: $_sort', style: KsnText.labelMd),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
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
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Text(
                      'No lots match your filters.',
                      style: KsnText.bodyMd.variant,
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 16),
                    itemBuilder: (c, i) =>
                        _lotCard(c, ref, items[i], perSqm: true),
                  ),
          ),
        ],
      ),
    );
  }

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

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  int _tab = 0;
  bool _allRead = false;

  static const _items = [
    (
      Icons.trending_down,
      'Price drop in Valencia',
      '750 sqm Highland View Lot reduced by ₱150,000 (now ₱1,950,000).',
      '2 hours ago',
      1,
      '/property/valencia-750',
    ),
    (
      Icons.event_available_outlined,
      'Site visit confirmed',
      'Silay 500 sqm lot viewing set for Wed, Dec 9 at 10:30 AM.',
      'Yesterday',
      2,
      '/profile/visits',
    ),
    (
      Icons.chat_bubble_outline,
      'New message from Clarisse',
      '“I attached the certified TCT copy and barangay road map.”',
      '2 days ago',
      0,
      '/buyer/messages',
    ),
    (
      Icons.notifications_active_outlined,
      'New lot matching your alert',
      '600 sqm Clean Title residential lot listed in Talisay City.',
      '4 days ago',
      0,
      '/results',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final shown = _items.where((e) => _tab == 0 || e.$5 == _tab).toList();
    return KsnPage(
      title: 'Notifications',
      onBack: () => context.pop(),
      padding: EdgeInsets.zero,
      trailing: TextButton(
        onPressed: () => setState(() => _allRead = true),
        child: Text(
          'Mark all read',
          style: KsnText.labelMd.colored(KsnColors.primary),
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: KsnTabBarLite(
              tabs: const ['All (4)', 'Price drops', 'Site visits'],
              index: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
          ),
          for (var i = 0; i < shown.length; i++)
            InkWell(
              onTap: () => context.push(shown[i].$6),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                color: !_allRead && shown[i].$5 != 0
                    ? KsnColors.primaryContainer.withValues(alpha: .2)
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
                        shown[i].$1,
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
                            shown[i].$2,
                            style: KsnText.titleMd.copyWith(fontSize: 15),
                          ),
                          const SizedBox(height: 2),
                          Text(shown[i].$3, style: KsnText.bodyMd.variant),
                          const SizedBox(height: 4),
                          Text(
                            shown[i].$4,
                            style: KsnText.labelSm.colored(KsnColors.outline),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ───────────────────────── Map view ─────────────────────────

class MapViewScreen extends ConsumerWidget {
  const MapViewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mf = ref.watch(mapFilterProvider);
    final sel = lotById(ref.watch(selectedMapLotProvider));
    return Stack(
      children: [
        Positioned.fill(
          child: KsnMapCanvas(
            style: mf.mapStyle,
            pinDisplay: mf.pinDisplay,
            boundaries: mf.layers['boundaries'] ?? false,
            selectedId: sel.id,
            lotIds: const ['silay-500', 'bacolod-1200', 'bago-2400'],
            onPinTap: (id) =>
                ref.read(selectedMapLotProvider.notifier).select(id),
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
                      onTap: () => context.go('/buyer/home'),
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
                                  'Silay & Bacolod',
                                  style: KsnText.labelLg,
                                ),
                              ),
                              Text('86 lots', style: KsnText.labelMd.variant),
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
                      () => showKsnToast(context, 'Showing lots in this area'),
                    ),
                    _mapChip(
                      Icons.view_list,
                      'List view',
                      () => context.push('/results'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Positioned(
          right: 16,
          bottom: kDockInset + 148,
          child: KsnIconButton(
            Icons.my_location,
            filled: true,
            size: 44,
            color: KsnColors.primary,
            onTap: () => showKsnToast(context, 'Centered on your location'),
          ),
        ),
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
                                php(sel.pricePhp),
                                style: KsnText.headlineSm.tabular.colored(
                                  KsnColors.primary,
                                ),
                              ),
                            ),
                            Text(
                              sqm(sel.areaSqm),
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
                                sel.titleLabel,
                                icon: Icons.verified,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              'View lot',
                              style: KsnText.labelMd.colored(KsnColors.primary),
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
                    Text('Map display & layers', style: KsnText.headlineSm),
                    Text(
                      'Customize map view, overlays, and pins',
                      style: KsnText.labelMd.variant,
                    ),
                  ],
                ),
              ),
              KsnIconButton(Icons.close, onTap: () => context.pop()),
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
                      (MapStyle.satellite, Icons.satellite_alt, 'Satellite'),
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
                const SizedBox(height: 20),
                Text('Map layers', style: KsnText.titleMd),
                const SizedBox(height: 4),
                for (final (key, icon, label) in [
                  ('boundaries', Icons.polyline, 'Lot boundaries'),
                  ('roads', Icons.directions_car_outlined, 'Road network'),
                  ('floodHazard', Icons.flood_outlined, 'Flood & hazard'),
                  (
                    'landmarks',
                    Icons.location_city_outlined,
                    'Nearby landmarks',
                  ),
                ])
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: _s.layers[key] ?? false,
                    activeThumbColor: KsnColors.onPrimary,
                    activeTrackColor: KsnColors.primary,
                    onChanged: (v) => setState(
                      () => _s = _s.copyWith(layers: {..._s.layers, key: v}),
                    ),
                    title: Row(
                      children: [
                        Icon(icon, size: 20, color: KsnColors.onSurfaceVariant),
                        const SizedBox(width: 12),
                        Text(label, style: KsnText.bodyMd),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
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
                const SizedBox(height: 20),
                Text('Search area', style: KsnText.titleMd),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (km, label) in [
                      (0, 'Visible map'),
                      (-2, 'In view'),
                      (5, '5 km'),
                      (15, '15 km'),
                      (-1, 'Negros'),
                    ])
                      KsnChip(
                        label,
                        selected: _s.searchRadiusKm == km,
                        onTap: () => setState(
                          () => _s = _s.copyWith(searchRadiusKm: km),
                        ),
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
                    context.pop();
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
