import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../auth/auth_controller.dart';
import '../../auth/auth_models.dart';
import '../../auth/auth_policy.dart';
import '../../auth/auth_service.dart';
import '../../auth/avatar_prep.dart';
import '../../config/supabase_config.dart';
import '../../data/listing_filters.dart';
import '../../data/repositories/repo_errors.dart';
import '../../data/repositories/viewings_repository.dart';
import '../../data/schedule.dart';
import '../../data/visit_invite.dart';
import '../../models/agent_application.dart';
import '../../models/listing.dart';
import '../../models/negotiation.dart';
import '../../models/workspace.dart';
import '../../router/navigation.dart';
import '../../state/agent_application_providers.dart';
import '../../state/compare_providers.dart';
import '../../state/favorites_providers.dart';
import '../../state/listings_providers.dart';
import '../../state/messages_providers.dart';
import '../../state/notifications_providers.dart';
import '../../state/offers_providers.dart';
import '../../state/reservations_providers.dart';
import '../../state/search_history.dart';
import '../../state/visits_providers.dart';
import '../../state/workspace_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_compare.dart';
import '../../widgets/ksn_widgets.dart';
import 'workspace/workspace_routes.dart';

/// Small lot summary row used in many account screens.
class LotSummary extends StatelessWidget {
  const LotSummary({
    super.key,
    required this.lot,
    this.onTap,
    this.trailing,
    this.size = 64,
  });
  final Listing lot;
  final VoidCallback? onTap;
  final Widget? trailing;
  final double size;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Row(
      children: [
        KsnImage(lot.cover, radius: KsnRadius.md, width: size, height: size),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${listingPrice(lot)} · ${sqm(lot.areaSqm.round())}',
                style: KsnText.titleMd.copyWith(fontSize: 15).tabular,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                lot.locationLine,
                style: KsnText.labelMd.variant,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

// ───────────────────────── Saved lots ─────────────────────────

class SavedLotsScreen extends ConsumerStatefulWidget {
  const SavedLotsScreen({super.key});
  @override
  ConsumerState<SavedLotsScreen> createState() => _SavedLotsScreenState();
}

class _SavedLotsScreenState extends ConsumerState<SavedLotsScreen> {
  int _tab = 0;

  static String? _listingIdFromHref(String? href) {
    final raw = href?.trim() ?? '';
    if (raw.isEmpty) return null;
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.hasScheme || uri.hasAuthority) return null;
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.length != 2) return null;
    const heads = {'property', 'properties', 'listings'};
    if (!heads.contains(segments.first)) return null;
    return segments[1];
  }

  AppNotification? _priceDropFor(
    List<AppNotification> notifications,
    Set<String> savedIds,
  ) {
    for (final n in notifications) {
      if (!n.type.toLowerCase().contains('price')) continue;
      final id = _listingIdFromHref(n.href);
      if (id != null && savedIds.contains(id)) return n;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final listingsAsync = ref.watch(listingsProvider);
    final favoritesAsync = ref.watch(favoritesProvider);
    final savedIds = favoritesAsync.valueOrNull ?? const <String>{};
    final catalog = listingsAsync.valueOrNull ?? const <Listing>[];
    final all = catalog.where((l) => savedIds.contains(l.id)).toList();
    final cities = <String>[];
    for (final l in all) {
      if (l.city.trim().isNotEmpty && !cities.contains(l.city)) {
        cities.add(l.city);
      }
    }
    final tab = _tab.clamp(0, cities.length);
    final shown = tab == 0
        ? all
        : all.where((l) => l.city == cities[tab - 1]).toList();
    final loading =
        (listingsAsync.isLoading && catalog.isEmpty) ||
        (favoritesAsync.isLoading && auth.isSignedIn && savedIds.isEmpty);
    final error = listingsAsync.hasError && catalog.isEmpty
        ? listingsAsync.error
        : favoritesAsync.hasError && auth.isSignedIn && savedIds.isEmpty
        ? favoritesAsync.error
        : null;
    final priceDrop = auth.isSignedIn
        ? _priceDropFor(
            ref.watch(notificationsProvider).valueOrNull ??
                const <AppNotification>[],
            savedIds,
          )
        : null;
    final priceDropId = priceDrop == null
        ? null
        : _listingIdFromHref(priceDrop.href);

    Widget body;
    if (!auth.isSignedIn) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Column(
          children: [
            const KsnEmptyView(
              message: 'Sign in to save parcels.',
              icon: Icons.favorite_border,
            ),
            const SizedBox(height: 12),
            KsnButton(
              label: 'Sign in',
              onPressed: () => context.push(
                '$kLoginRoute&redirect=${Uri.encodeQueryComponent('/buyer/saved')}',
              ),
            ),
          ],
        ),
      );
    } else if (loading) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: KsnLoading(),
      );
    } else if (error != null) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: KsnErrorView(
          message: repositoryErrorMessage(
            error,
            'Unable to load your saved lots. Check your connection and try again.',
          ),
          onRetry: () {
            ref.invalidate(listingsProvider);
            ref.read(favoritesProvider.notifier).refresh();
          },
        ),
      );
    } else if (all.isEmpty) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: KsnEmptyView(
          message:
              'No saved lots yet. Tap the heart on any listing to keep it here.',
          icon: Icons.favorite_border,
        ),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KsnCard(
            color: KsnColors.surfaceLow,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            onTap: () => context.push('/compare-lots'),
            child: Row(
              children: [
                const Icon(Icons.compare_arrows, color: KsnColors.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Compare lots side-by-side', style: KsnText.titleMd),
                      Text(
                        'Keep up to 4 saved lots in one shortlist',
                        style: KsnText.labelMd.variant,
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
          const SizedBox(height: 8),
          KsnCard(
            color: KsnColors.surfaceLow,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            onTap: () => context.push(kWorkspaceRoot),
            child: Row(
              children: [
                const Icon(
                  Icons.workspace_premium_outlined,
                  color: KsnColors.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Open property decision workspace',
                        style: KsnText.titleMd,
                      ),
                      Text(
                        'Score lots, track documents and next steps',
                        style: KsnText.labelMd.variant,
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (cities.isNotEmpty) ...[
            KsnTabBarLite(
              tabs: [
                'All (${all.length})',
                for (final c in cities)
                  '$c (${all.where((l) => l.city == c).length})',
              ],
              index: tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
            const SizedBox(height: 16),
          ],
          for (final l in shown) ...[
            _SavedCard(lot: l),
            const SizedBox(height: 16),
          ],
        ],
      );
    }

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: KsnColors.primary,
        onRefresh: () async {
          await ref.read(listingsProvider.notifier).refresh();
          await ref.read(favoritesProvider.notifier).refresh();
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, kDockInset + 24),
          children: [
            Row(
              children: [
                Text('Saved lots', style: KsnText.headlineMd),
                const SizedBox(width: 8),
                KsnPill('${all.length}'),
                const Spacer(),
                GestureDetector(
                  onTap: () => context.go('/buyer/map'),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.map_outlined,
                        size: 18,
                        color: KsnColors.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Map view',
                        style: KsnText.labelMd.colored(KsnColors.primary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (priceDrop != null) ...[
              KsnCard(
                color: KsnColors.secondaryContainer.withValues(alpha: .5),
                borderColor: KsnColors.warmSand,
                padding: const EdgeInsets.all(12),
                onTap: priceDropId == null
                    ? null
                    : () => context.push('/property/$priceDropId'),
                child: Row(
                  children: [
                    const Icon(Icons.trending_down, color: KsnColors.secondary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            priceDrop.title,
                            style: KsnText.titleMd.copyWith(fontSize: 15),
                          ),
                          Text(priceDrop.body, style: KsnText.labelMd.variant),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            body,
          ],
        ),
      ),
    );
  }
}

class _SavedCard extends ConsumerWidget {
  const _SavedCard({required this.lot});
  final Listing lot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(KsnRadius.lg),
        border: Border.all(color: KsnColors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                KsnImage(lot.cover),
                Positioned(
                  left: 12,
                  top: 12,
                  child: KsnPill(
                    lot.isVerified ? 'Verified' : lot.propertyType,
                    icon: lot.isVerified ? Icons.verified : Icons.sell_outlined,
                  ),
                ),
                Positioned(
                  right: 12,
                  top: 12,
                  child: KsnFavoriteButton(
                    saved: true,
                    onTap: () async {
                      try {
                        await ref
                            .read(favoritesProvider.notifier)
                            .toggle(lot.id);
                      } on KsnActionException catch (e) {
                        if (context.mounted) showKsnToast(context, e.message);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        listingPrice(lot),
                        style: KsnText.headlineSm.tabular.colored(
                          KsnColors.primary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (lot.effectivePricePerSqm != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        '${php(lot.effectivePricePerSqm!.round())} / sqm',
                        style: KsnText.labelMd.variant.tabular,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${sqm(lot.areaSqm.round())} · ${lot.propertyType}',
                  style: KsnText.bodyMd,
                ),
                const SizedBox(height: 4),
                Text(lot.locationLine, style: KsnText.labelMd.variant),
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: () => toggleCompareLot(context, ref, lot),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.compare_arrows,
                        size: 16,
                        color: KsnColors.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        ref.watch(compareIdsProvider).contains(lot.id)
                            ? 'In compare'
                            : 'Compare',
                        style: KsnText.labelMd.colored(KsnColors.primary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: KsnButton(
                        label: 'View details',
                        style: KsnButtonStyle.outlined,
                        height: 44,
                        onPressed: () => context.push('/property/${lot.id}'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: KsnButton(
                        label: 'Schedule visit',
                        height: 44,
                        onPressed: () =>
                            context.push('/property/${lot.id}/schedule-visit'),
                      ),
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
}

// ───────────────────────── Compare lots ─────────────────────────

const double _compareLabelWidth = 112;
const double _compareColumnWidth = 190;

class _CompareRowSpec {
  const _CompareRowSpec(this.label, this.value, {this.best, this.flag});
  final String label;
  final String Function(Listing) value;
  final bool Function(Listing)? best;
  final String? flag;
}

String _listedOnLabel(String? raw) {
  final d = DateTime.tryParse(raw ?? '');
  if (d == null) return 'Not provided';
  const months = [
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
  final local = d.toLocal();
  return '${months[local.month - 1]} ${local.day}, ${local.year}';
}

class CompareLotsScreen extends ConsumerWidget {
  const CompareLotsScreen({super.key});

  static int? _perSqm(Listing l) => l.effectivePricePerSqm?.round();

  void _remove(BuildContext context, WidgetRef ref, Listing l) {
    ref.read(compareIdsProvider.notifier).remove(l.id);
    showKsnToast(context, '${l.title} removed from compare.');
  }

  void _clear(BuildContext context, WidgetRef ref) {
    ref.read(compareIdsProvider.notifier).clear();
    showKsnToast(context, 'Comparison cleared.');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(compareListingsProvider);
    if (items.isEmpty) {
      return KsnPage(
        title: 'Compare lots',
        onBack: () => ksnPop(context),
        child: Column(
          children: [
            const SizedBox(height: 24),
            const KsnEmptyView(
              message:
                  'Tap the compare icon on any listing to add it here. Compare up to four parcels at a time — your selection lasts for this session.',
              icon: Icons.compare_arrows,
            ),
            KsnButton(
              label: 'Browse listings',
              onPressed: () => context.push('/results'),
            ),
          ],
        ),
      );
    }

    final showBests = items.length > 1;
    int? lowestPrice;
    int? lowestPerSqm;
    double? largestArea;
    if (showBests) {
      for (final l in items) {
        if (l.price != null &&
            (lowestPrice == null || l.price! < lowestPrice)) {
          lowestPrice = l.price;
        }
        final rate = _perSqm(l);
        if (rate != null && (lowestPerSqm == null || rate < lowestPerSqm)) {
          lowestPerSqm = rate;
        }
        if (largestArea == null || l.areaSqm > largestArea) {
          largestArea = l.areaSqm;
        }
      }
    }

    final rows = <_CompareRowSpec>[
      _CompareRowSpec(
        'Asking price',
        listingPrice,
        best: (l) => l.price != null && l.price == lowestPrice,
        flag: 'Lowest price',
      ),
      _CompareRowSpec(
        'Price per sqm',
        (l) {
          final rate = _perSqm(l);
          return rate == null ? 'Not provided' : '${php(rate)} / sqm';
        },
        best: (l) => _perSqm(l) != null && _perSqm(l) == lowestPerSqm,
        flag: 'Best per m²',
      ),
      _CompareRowSpec(
        'Lot area',
        (l) => sqm(l.areaSqm.round()),
        best: (l) => l.areaSqm == largestArea,
        flag: 'Largest',
      ),
      _CompareRowSpec('Property type', (l) => l.propertyType),
      _CompareRowSpec(
        'Title status',
        (l) =>
            l.titleStatus ??
            (l.verificationStatus == 'needs_verification'
                ? 'Needs verification'
                : 'Verification not shown'),
      ),
      _CompareRowSpec(
        'Road & access',
        (l) => l.accessibility.isNotEmpty
            ? l.accessibility.join(' · ')
            : (l.roadAccess ?? 'Not provided'),
      ),
      _CompareRowSpec(
        'Legal details',
        (l) => l.legalDetails.isEmpty
            ? 'Not provided'
            : '${l.legalDetails.first}${l.legalDetails.length > 1 ? ' (+${l.legalDetails.length - 1} more)' : ''}',
      ),
      _CompareRowSpec(
        'Payment options',
        (l) => l.paymentTerms.isNotEmpty
            ? l.paymentTerms.join(' · ')
            : 'Not provided',
      ),
      _CompareRowSpec('Listed on', (l) => _listedOnLabel(l.listedAt)),
      _CompareRowSpec('Agency', (l) => 'KSN Property Finder'),
    ];

    return KsnPage(
      title: 'Compare lots',
      subtitle: '${items.length} of $kMaxCompare selected',
      onBack: () => ksnPop(context),
      trailing: TextButton(
        onPressed: () => _clear(context, ref),
        child: Text(
          'Clear all',
          style: KsnText.labelMd.colored(KsnColors.primary),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${items.length} ${items.length == 1 ? 'parcel' : 'parcels'} compared',
            style: KsnText.titleMd,
          ),
          const SizedBox(height: 4),
          Text(
            'Best values are highlighted when two or more lots are selected.',
            style: KsnText.labelMd.variant,
          ),
          if (items.length == 1) ...[
            const SizedBox(height: 12),
            const KsnNotice(
              message: 'Add at least one more parcel to see them side by side.',
            ),
          ],
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: _compareLabelWidth + _compareColumnWidth * items.length,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(KsnRadius.lg),
                child: Table(
                  defaultVerticalAlignment: TableCellVerticalAlignment.top,
                  border: TableBorder.all(color: KsnColors.outlineVariant),
                  columnWidths: {
                    0: const FixedColumnWidth(_compareLabelWidth),
                    for (var i = 0; i < items.length; i++)
                      i + 1: const FixedColumnWidth(_compareColumnWidth),
                  },
                  children: [
                    TableRow(
                      decoration: const BoxDecoration(
                        color: KsnColors.surfaceLow,
                      ),
                      children: [
                        Container(
                          color: KsnColors.surfaceContainer,
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Parcel',
                                style: KsnText.labelSm.colored(
                                  KsnColors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text('Details', style: KsnText.labelSm.variant),
                            ],
                          ),
                        ),
                        for (final l in items) _headerCard(context, ref, l),
                      ],
                    ),
                    for (final row in rows)
                      TableRow(
                        children: [
                          Container(
                            color: KsnColors.surfaceLow,
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              row.label,
                              style: KsnText.labelSm.colored(
                                KsnColors.onSurfaceVariant,
                              ),
                            ),
                          ),
                          for (final l in items) _valueCell(l, row, showBests),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const KsnNotice(
            message:
                'Comparison reflects listing data only. Visit in person and verify title documents with your KSN advisor before making an offer.',
          ),
          if (items.length < kMaxCompare) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => context.push('/results'),
                child: Text(
                  'Add another parcel',
                  style: KsnText.labelMd.colored(KsnColors.primary),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _headerCard(BuildContext context, WidgetRef ref, Listing l) =>
      Container(
        color: KsnColors.surface,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                AspectRatio(
                  aspectRatio: 4 / 3,
                  child: KsnImage(
                    l.cover,
                    radius: KsnRadius.md,
                    width: double.infinity,
                  ),
                ),
                Positioned(
                  right: 6,
                  top: 6,
                  child: Semantics(
                    button: true,
                    label: 'Remove ${l.title} from compare',
                    child: GestureDetector(
                      key: ValueKey('compare-remove-${l.id}'),
                      onTap: () => _remove(context, ref, l),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: .92),
                        ),
                        child: const Icon(
                          Icons.close,
                          size: 16,
                          color: KsnColors.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l.propertyType.toUpperCase(),
              style: KsnText.labelSm.colored(KsnColors.onSurfaceVariant),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            GestureDetector(
              onTap: () => context.push('/property/${l.id}'),
              child: Text(
                l.title,
                style: KsnText.titleMd.copyWith(fontSize: 15),
              ),
            ),
            const SizedBox(height: 2),
            Text('${l.city}, ${l.province}', style: KsnText.labelSm.variant),
            const SizedBox(height: 10),
            KsnButton(
              label: 'Request a visit',
              height: 40,
              onPressed: () => context.push('/property/${l.id}/schedule-visit'),
            ),
            const SizedBox(height: 6),
            KsnButton(
              label: 'View listing',
              style: KsnButtonStyle.outlined,
              height: 40,
              onPressed: () => context.push('/property/${l.id}'),
            ),
          ],
        ),
      );

  Widget _valueCell(Listing l, _CompareRowSpec row, bool showBests) {
    final highlighted = showBests && (row.best?.call(l) ?? false);
    return Container(
      color: highlighted
          ? KsnColors.primaryContainer.withValues(alpha: .55)
          : null,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            row.value(l),
            style: KsnText.bodyMd.copyWith(fontWeight: FontWeight.w600),
          ),
          if (highlighted && row.flag != null) ...[
            const SizedBox(height: 6),
            KsnPill(row.flag!),
          ],
        ],
      ),
    );
  }
}

// ───────────────────────── Messages ─────────────────────────

class MessagesScreen extends ConsumerStatefulWidget {
  const MessagesScreen({super.key, this.isAgent = false, this.initialThreadId});
  final bool isAgent;
  final String? initialThreadId;

  @override
  ConsumerState<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends ConsumerState<MessagesScreen> {
  static const _monthsShort = [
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
  final _c = TextEditingController();
  final _scroll = ScrollController();
  String? _selectedId;
  bool _sending = false;
  int _lastCount = -1;

  bool get isAgent => widget.isAgent;

  @override
  void dispose() {
    _c.dispose();
    _scroll.dispose();
    super.dispose();
  }

  InquiryThread? _selectedThread(List<InquiryThread> threads) {
    if (threads.isEmpty) return null;
    for (final t in threads) {
      if (t.id == _selectedId) return t;
    }
    for (final t in threads) {
      if (t.id == widget.initialThreadId) return t;
    }
    return threads.first;
  }

  Listing? _listingFor(List<Listing> catalog, String listingId) {
    for (final l in catalog) {
      if (l.id == listingId) return l;
    }
    return null;
  }

  String _timeLabel(String iso) {
    final d = DateTime.tryParse(iso)?.toLocal();
    if (d == null) return '';
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final ap = d.hour >= 12 ? 'PM' : 'AM';
    final hm = '$h:${d.minute.toString().padLeft(2, '0')} $ap';
    final now = DateTime.now();
    return DateUtils.isSameDay(d, now)
        ? hm
        : '${_monthsShort[d.month - 1]} ${d.day} · $hm';
  }

  Future<void> _send(InquiryThread? thread) async {
    if (thread == null || _sending) return;
    final body = _c.text.trim();
    if (body.isEmpty) return;
    if (body.characters.length > 600) {
      showKsnToast(context, 'Messages are limited to 600 characters.');
      return;
    }
    setState(() => _sending = true);
    try {
      await ref
          .read(messagesProvider.notifier)
          .sendMessage(threadId: thread.id, body: body);
      _c.clear();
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

  void _selectThread(InquiryThread t) {
    setState(() {
      _selectedId = t.id;
      _c.clear();
      _lastCount = -1;
    });
  }

  void _showChats(List<InquiryThread> threads, List<Listing> catalog) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: KsnColors.surface,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * .7,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Chats (${threads.length})', style: KsnText.headlineSm),
                const SizedBox(height: 8),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: threads.length,
                    separatorBuilder: (_, _) => const KsnDivider(),
                    itemBuilder: (_, i) {
                      final t = threads[i];
                      final lot = _listingFor(catalog, t.listingId);
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const KsnAvatar(
                          initials: 'KS',
                          size: 40,
                          bg: KsnColors.primaryContainer,
                          fg: KsnColors.onPrimaryContainer,
                        ),
                        title: Text(
                          lot == null
                              ? 'Listing'
                              : '${listingPrice(lot)} · ${lot.cityShort}',
                          style: KsnText.labelLg,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          t.lastMessage?.body ?? 'No messages yet',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: t.unread > 0 ? KsnPill('${t.unread}') : null,
                        selected:
                            t.id == _selectedId ||
                            (t.id == widget.initialThreadId &&
                                _selectedId == null),
                        onTap: () {
                          _selectThread(t);
                          Navigator.pop(sheetContext);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final async = ref.watch(messagesProvider);
    final threads = async.valueOrNull ?? const <InquiryThread>[];
    final catalog =
        ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];
    final t = _selectedThread(threads);
    final lot = t == null ? null : _listingFor(catalog, t.listingId);

    if (t != null && t.unread > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(messagesProvider.notifier).markRead(t.id);
      });
    }
    final count = t?.messages.length ?? 0;
    if (count != _lastCount) {
      _lastCount = count;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    }

    final len = _c.text.characters.length;
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            InkWell(
              customBorder: const CircleBorder(),
              onTap: () => ksnPop(context),
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: KsnColors.outlineVariant),
                ),
                child: const Icon(Icons.arrow_back, size: 18),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Messages',
                style: KsnText.headlineSm,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (isAgent) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: KsnColors.secondaryContainer,
                  borderRadius: BorderRadius.circular(KsnRadius.full),
                ),
                child: Text(
                  'Agent',
                  style: KsnText.labelSm.colored(
                    KsnColors.onSecondaryContainer,
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            if (threads.isNotEmpty) ...[
              _chatChip(
                'Chats (${threads.length})',
                selected: false,
                onTap: () => _showChats(threads, catalog),
              ),
              if (constraints.maxWidth >= 360) ...[
                const SizedBox(width: 4),
                _chatChip(
                  'KSN advisory desk',
                  selected: true,
                  onTap: () => _showChats(threads, catalog),
                ),
              ],
            ],
          ],
        ),
      ),
    );

    if (!auth.isSignedIn) {
      return SafeArea(
        child: Column(
          children: [
            header,
            const KsnDivider(),
            const Expanded(
              child: KsnEmptyView(
                message: 'Sign in to view your conversations.',
                icon: Icons.chat_bubble_outline,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: KsnButton(
                label: 'Sign in',
                onPressed: () => context.push(
                  '$kLoginRoute&redirect=${Uri.encodeQueryComponent('/messages')}',
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (async.isLoading && threads.isEmpty) {
      return SafeArea(
        child: Column(
          children: [
            header,
            const KsnDivider(),
            const Expanded(child: KsnLoading(label: 'Loading messages…')),
          ],
        ),
      );
    }
    if (async.hasError && threads.isEmpty) {
      return SafeArea(
        child: Column(
          children: [
            header,
            const KsnDivider(),
            Expanded(
              child: KsnErrorView(
                message: repositoryErrorMessage(
                  async.error,
                  'Unable to load your messages. Check your connection and try again.',
                ),
                onRetry: () => ref.read(messagesProvider.notifier).refresh(),
              ),
            ),
          ],
        ),
      );
    }
    if (t == null) {
      return SafeArea(
        child: Column(
          children: [
            header,
            const KsnDivider(),
            const Expanded(
              child: KsnEmptyView(
                message:
                    'No conversations yet. Send an inquiry from any listing to start one.',
                icon: Icons.forum_outlined,
              ),
            ),
          ],
        ),
      );
    }

    return SafeArea(
      child: Column(
        children: [
          header,
          const KsnDivider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: lot == null
                ? KsnCard(
                    color: KsnColors.surfaceLow,
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.landscape_outlined,
                          color: KsnColors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'This listing is no longer available.',
                            style: KsnText.labelMd.variant,
                          ),
                        ),
                      ],
                    ),
                  )
                : KsnCard(
                    color: KsnColors.surfaceLow,
                    padding: const EdgeInsets.all(7),
                    onTap: () => context.push('/property/${lot.id}'),
                    child: LotSummary(
                      lot: lot,
                      size: 42,
                      trailing: Text(
                        'View',
                        style: KsnText.labelSm.colored(KsnColors.primary),
                      ),
                    ),
                  ),
          ),
          const KsnDivider(),
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              children: [
                if (t.messages.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: KsnEmptyView(
                      message:
                          'No messages yet. Say hello to the advisory desk.',
                      icon: Icons.waving_hand_outlined,
                    ),
                  )
                else
                  for (final m in t.messages)
                    _bubble(
                      m.body,
                      isAgent ? m.fromAdvisor : m.fromBuyer,
                      _timeLabel(m.sentAt),
                    ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              children: [
                const KsnDivider(),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _c,
                        onSubmitted: (_) => _send(t),
                        onChanged: (_) => setState(() {}),
                        inputFormatters: [
                          LengthLimitingTextInputFormatter(600),
                        ],
                        minLines: 1,
                        maxLines: 4,
                        style: KsnText.bodyMd,
                        decoration: InputDecoration(
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          hintText: isAgent
                              ? 'Reply as KSN advisory desk…'
                              : 'Message the KSN advisory desk…',
                          fillColor: KsnColors.surfaceLow,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(KsnRadius.full),
                            borderSide: const BorderSide(
                              color: KsnColors.outlineVariant,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(KsnRadius.full),
                            borderSide: const BorderSide(
                              color: KsnColors.outlineVariant,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(KsnRadius.full),
                            borderSide: const BorderSide(
                              color: KsnColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: _sending || _c.text.trim().isEmpty
                          ? null
                          : () => _send(t),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: _sending || _c.text.trim().isEmpty
                              ? KsnColors.outlineVariant
                              : KsnColors.primary,
                          shape: BoxShape.circle,
                        ),
                        child: _sending
                            ? const Padding(
                                padding: EdgeInsets.all(10),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons.send,
                                size: 17,
                                color: Colors.white,
                              ),
                      ),
                    ),
                  ],
                ),
                if (len > 0) ...[
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      '$len / 600',
                      style: KsnText.labelSm.colored(KsnColors.outline),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chatChip(
    String label, {
    required bool selected,
    required VoidCallback onTap,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(KsnRadius.full),
    child: Container(
      constraints: const BoxConstraints(maxWidth: 110),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: selected ? KsnColors.primary : KsnColors.surfaceLow,
        border: Border.all(
          color: selected ? KsnColors.primary : KsnColors.outlineVariant,
        ),
        borderRadius: BorderRadius.circular(KsnRadius.full),
      ),
      child: Text(
        label,
        style: KsnText.labelSm.colored(
          selected ? Colors.white : KsnColors.onSurface,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    ),
  );

  Widget _bubble(String text, bool mine, String time) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (!mine) ...[
          const KsnAvatar(
            initials: 'KS',
            size: 28,
            bg: KsnColors.primaryContainer,
            fg: KsnColors.onPrimaryContainer,
          ),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Column(
            crossAxisAlignment: mine
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: mine ? KsnColors.primary : KsnColors.surfaceContainer,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(KsnRadius.lg),
                    topRight: const Radius.circular(KsnRadius.lg),
                    bottomLeft: Radius.circular(mine ? KsnRadius.lg : 4),
                    bottomRight: Radius.circular(mine ? 4 : KsnRadius.lg),
                  ),
                ),
                child: Text(
                  text,
                  style: KsnText.bodyMd.colored(
                    mine ? Colors.white : KsnColors.onSurface,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(time, style: KsnText.labelSm.colored(KsnColors.outline)),
            ],
          ),
        ),
      ],
    ),
  );
}

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final profile = auth.profile;
    if (!auth.isSignedIn || profile == null) {
      return const _SignedOutProfile();
    }
    final saved = ref.watch(favoritesProvider).valueOrNull ?? const <String>{};
    final catalog =
        ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];
    final recent = catalog.where((l) => saved.contains(l.id)).take(6).toList();
    final visits = ref.watch(visitsProvider).valueOrNull ?? const <Viewing>[];
    final activeVisits = ref.watch(activeVisitsProvider);
    final activeOffers = ref.watch(activeOffersCountProvider);
    final activeReservations = ref.watch(activeReservationsCountProvider);
    final reservations =
        ref.watch(reservationsProvider).valueOrNull ?? const <Reservation>[];
    Reservation? handoverReservation;
    for (final r in reservations) {
      if (r.status.toLowerCase() != 'cancelled' &&
          r.reference.trim().isNotEmpty) {
        handoverReservation = r;
        break;
      }
    }
    final savedSearches =
        ref.watch(searchHistoryProvider).valueOrNull?.saved ?? const [];
    final nextVisit = ref.watch(nextVisitProvider);
    final threads =
        ref.watch(messagesProvider).valueOrNull ?? const <InquiryThread>[];
    final unreadReplies = threads.fold<int>(0, (s, t) => s + t.unread);
    final nextCity = nextVisit == null
        ? ''
        : () {
            for (final l in catalog) {
              if (l.id == nextVisit.listingId) return l.cityShort;
            }
            return '';
          }();
    final tone = ksnAvatarToneColors(profile.avatarTone);
    final roleLabel = auth.isAgentMode ? 'Agent' : 'Buyer';
    final location = profile.location.trim().isEmpty
        ? 'Negros Island'
        : profile.location;
    final prefs = profile.preferences;
    final typesLabel = prefs.propertyTypes.isEmpty
        ? 'Any land type'
        : prefs.propertyTypes.join(', ');
    final applicationStatus =
        ref.watch(agentApplicationProvider).valueOrNull?.status ??
        (profile.agentStatus == 'none' ? null : profile.agentStatus);
    final workspaceEvaluations =
        ref.watch(workspaceEvaluationsProvider).valueOrNull ??
        const <WorkspaceEvaluation>[];
    final workspaceChecklists =
        ref.watch(workspaceChecklistsProvider).valueOrNull ??
        const <WorkspaceChecklist>[];
    final workspaceToVerify = workspaceChecklists.fold<int>(
      0,
      (sum, item) => sum + item.needsVerificationCount,
    );
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, kDockInset + 24),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Profile', style: KsnText.headlineMd),
              KsnIconButton(
                Icons.settings_outlined,
                filled: true,
                onTap: () => context.push('/profile/settings'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              KsnAvatar(
                initials: getInitials(profile.name),
                size: 72,
                url: SupabaseConfig.avatarPublicUrl(profile.avatarPath),
                bg: tone.bg,
                fg: tone.fg,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.name.trim().isEmpty ? 'KSN member' : profile.name,
                      style: KsnText.headlineSm,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Row(
                      children: [
                        Icon(
                          profile.emailConfirmed
                              ? Icons.verified
                              : Icons.person_outline,
                          size: 16,
                          color: KsnColors.primary,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '$roleLabel · $location',
                            style: KsnText.labelMd.variant,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'Member since ${formatMemberSince(profile.memberSince)}',
                      style: KsnText.labelSm.colored(KsnColors.outline),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => context.push('/profile/edit'),
                child: Text(
                  'Edit',
                  style: KsnText.labelLg.colored(KsnColors.primary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              profile.emailConfirmed
                  ? const KsnPill('Email verified', icon: Icons.mail_outline)
                  : const KsnPill(
                      'Email unverified',
                      bg: KsnColors.secondaryContainer,
                      fg: KsnColors.onSecondaryContainer,
                      icon: Icons.mail_outline,
                    ),
              if (profile.phone.trim().isNotEmpty)
                const KsnPill('Mobile on file', icon: Icons.phone_iphone),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _stat('${saved.length}', 'Saved lots'),
              const SizedBox(width: 12),
              _stat('${visits.length}', 'Site visits'),
              const SizedBox(width: 12),
              _stat('${threads.length}', 'Inquiries'),
            ],
          ),
          const SizedBox(height: 24),
          KsnCard(
            color: KsnColors.surfaceLow,
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.account_balance_wallet_outlined,
                      color: KsnColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('Buyer profile', style: KsnText.titleMd),
                    ),
                    GestureDetector(
                      onTap: () => context.push('/profile/edit'),
                      child: Text(
                        'Update',
                        style: KsnText.labelMd.colored(KsnColors.primary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _kv('Looking for', intentLabel(profile.intent)),
                _kv(
                  'Target budget',
                  '${php(prefs.minBudget)} – ${php(prefs.maxBudget)}',
                ),
                _kv('Land types', typesLabel),
                if (prefs.preferredProvince.trim().isNotEmpty)
                  _kv('Preferred province', prefs.preferredProvince),
                if (prefs.targetCities.isNotEmpty)
                  _kv('Priority towns', prefs.targetCities.join(', ')),
                _kv('Contact', contactPreferenceLabel(prefs.contactPreference)),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text('Decision workspace', style: KsnText.headlineSm),
          const SizedBox(height: 8),
          _group([
            KsnListRow(
              key: const ValueKey('profile-workspace-entry'),
              icon: Icons.workspace_premium_outlined,
              title: 'My Property Workspace',
              subtitle: workspaceEvaluations.isEmpty
                  ? 'Evaluate lots and compare your options'
                  : '${workspaceEvaluations.length} evaluated · $workspaceToVerify to verify',
              onTap: () => context.push(kWorkspaceRoot),
            ),
            KsnListRow(
              key: const ValueKey('profile-evaluations-entry'),
              icon: Icons.fact_check_outlined,
              title: 'Property evaluations',
              subtitle: workspaceEvaluations.isEmpty
                  ? 'No evaluations yet'
                  : '${workspaceEvaluations.length} propert${workspaceEvaluations.length == 1 ? 'y' : 'ies'} evaluated',
              onTap: () => context.push(kWorkspaceEvaluations),
            ),
            KsnListRow(
              key: const ValueKey('profile-evaluate-entry'),
              icon: Icons.rate_review_outlined,
              title: 'Evaluate a property',
              subtitle: 'Rate a lot and record private notes',
              onTap: () => context.push(kWorkspaceEvaluate),
            ),
            KsnListRow(
              key: const ValueKey('profile-compare-entry'),
              icon: Icons.compare_arrows,
              title: 'Smart comparison',
              subtitle: 'Compare up to 3 evaluated properties',
              onTap: () => context.push(kWorkspaceCompare),
            ),
          ]),
          const SizedBox(height: 24),
          if (recent.isNotEmpty) ...[
            KsnSectionHeader(
              'Recently saved lots',
              action: 'View all (${saved.length})',
              onAction: () => context.go('/buyer/saved'),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 188,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: recent.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (c, i) => GestureDetector(
                  onTap: () => c.push('/property/${recent[i].id}'),
                  child: SizedBox(
                    width: 150,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AspectRatio(
                          aspectRatio: 4 / 3,
                          child: KsnImage(
                            recent[i].cover,
                            radius: KsnRadius.md,
                            width: double.infinity,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          listingPrice(recent[i]),
                          style: KsnText.titleMd.copyWith(fontSize: 15).tabular,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${sqm(recent[i].areaSqm.round())} · ${recent[i].cityShort}',
                          style: KsnText.labelSm.variant,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          Text('Activity & alerts', style: KsnText.headlineSm),
          const SizedBox(height: 8),
          _group([
            KsnListRow(
              icon: Icons.calendar_today_outlined,
              title: 'Scheduled site visits',
              subtitle: nextVisit == null
                  ? (activeVisits.isEmpty
                        ? 'No upcoming visits'
                        : 'Awaiting schedule')
                  : 'Next: ${formatVisitWhen(nextVisit.dateKey, nextVisit.time)}${nextCity.isEmpty ? '' : ' · $nextCity'}',
              onTap: () => context.push('/profile/visits'),
            ),
            KsnListRow(
              icon: Icons.forum_outlined,
              title: 'Sent inquiries & offers',
              subtitle: threads.isEmpty
                  ? 'No conversations yet'
                  : '${threads.length} active thread${threads.length == 1 ? '' : 's'}${unreadReplies > 0 ? ' · $unreadReplies new' : ''}',
              onTap: () => context.push('/buyer/inquiries'),
            ),
            KsnListRow(
              icon: Icons.local_offer_outlined,
              title: 'My offers',
              subtitle: activeOffers == 0
                  ? 'No active offers'
                  : '$activeOffers active offer${activeOffers == 1 ? '' : 's'}',
              onTap: () => context.push('/buyer/offers'),
            ),
            KsnListRow(
              icon: Icons.verified_user_outlined,
              title: 'My reservations',
              subtitle: activeReservations == 0
                  ? 'No active holds'
                  : '$activeReservations active hold${activeReservations == 1 ? '' : 's'}',
              onTap: () => context.push('/buyer/reservations'),
            ),
            if (handoverReservation != null)
              KsnListRow(
                icon: Icons.description_outlined,
                title: 'Reservation handover',
                subtitle:
                    'Continue documents for ${handoverReservation.reference}',
                onTap: () => context.push(
                  '/buyer/reservations/${handoverReservation!.reference}/handover',
                ),
              ),
            KsnListRow(
              icon: Icons.notifications_active_outlined,
              title: 'Saved search alerts',
              subtitle: savedSearches.isEmpty
                  ? (prefs.newListings
                        ? 'New lot alerts on'
                        : 'New lot alerts off')
                  : '${savedSearches.length} saved search${savedSearches.length == 1 ? '' : 'es'} · ${prefs.newListings ? 'alerts on' : 'alerts off'}',
              onTap: () => context.push('/profile/settings'),
            ),
          ]),
          const SizedBox(height: 24),
          _AdvisorApplicationCard(status: applicationStatus),
          const SizedBox(height: 24),
          Text('Preferences & guide', style: KsnText.headlineSm),
          const SizedBox(height: 8),
          _group([
            KsnListRow(
              icon: Icons.tune,
              title: 'Land preferences',
              subtitle:
                  '${intentLabel(profile.intent)} · ${prefs.propertyTypes.length} land types',
              onTap: () => context.push('/profile/edit'),
            ),
            KsnListRow(
              icon: Icons.menu_book_outlined,
              title: 'Negros land buying guide',
              subtitle: 'TCT check, DAR clearance & transfer taxes',
              onTap: () => context.push('/buying-guide'),
            ),
            KsnListRow(
              icon: Icons.support_agent,
              title: 'Help & KSN support',
              subtitle: 'Report a listing or verify an agent',
              onTap: () =>
                  showKsnToast(context, 'KSN support: 8 AM – 6 PM PHT'),
            ),
          ]),
          const SizedBox(height: 24),
          KsnButton(
            label: 'Log out',
            style: KsnButtonStyle.outlined,
            icon: Icons.logout,
            onPressed: () async {
              try {
                await ref.read(authProvider.notifier).signOut();
              } catch (error) {
                if (context.mounted) {
                  showKsnToast(context, authFailureMessage(error));
                }
                return;
              }
              if (!context.mounted) return;
              showKsnToast(context, 'Signed out.');
              context.go('/buyer/home');
            },
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              'Kogihan Sa Negros v2.4 · Verified Land Marketplace',
              style: KsnText.labelSm.colored(KsnColors.outline),
            ),
          ),
        ],
      ),
    );
  }

  Widget _group(List<Widget> rows) => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(KsnRadius.lg),
      border: Border.all(color: KsnColors.outlineVariant),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const KsnDivider(),
          rows[i],
        ],
      ],
    ),
  );

  Widget _stat(String v, String l) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(KsnRadius.lg),
        border: Border.all(color: KsnColors.outlineVariant),
      ),
      child: Column(
        children: [
          Text(v, style: KsnText.headlineMd.tabular.colored(KsnColors.primary)),
          Text(l, style: KsnText.labelSm.variant),
        ],
      ),
    ),
  );

  Widget _kv(String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(k, style: KsnText.bodyMd.variant),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            v,
            textAlign: TextAlign.right,
            style: KsnText.labelLg.copyWith(fontSize: 14).tabular,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    ),
  );
}

class _AdvisorApplicationCard extends ConsumerStatefulWidget {
  const _AdvisorApplicationCard({required this.status});
  final String? status;

  @override
  ConsumerState<_AdvisorApplicationCard> createState() =>
      _AdvisorApplicationCardState();
}

class _AdvisorApplicationCardState
    extends ConsumerState<_AdvisorApplicationCard> {
  bool _switching = false;

  Future<void> _openAgentWorkspace() async {
    if (_switching) return;
    setState(() => _switching = true);
    try {
      await ref.read(authProvider.notifier).switchPersona(kAccountTypeAgent);
      if (mounted) context.go('/agent/dashboard');
    } catch (error) {
      if (mounted) showKsnToast(context, authFailureMessage(error));
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.status;
    final meta = agentApplicationStatusMeta(status);
    final String eyebrow;
    final String heading;
    final String description;
    final String actionLabel;
    final IconData icon;
    final VoidCallback onTap;
    if (status == 'active') {
      eyebrow = 'Advisor account';
      heading = 'Agent workspace active';
      description =
          'Manage your parcel portfolio, buyer inquiries, and visit requests.';
      actionLabel = _switching ? 'Opening…' : 'Open agent workspace';
      icon = Icons.verified_outlined;
      onTap = _switching ? () {} : _openAgentWorkspace;
    } else if (status != null && meta != null) {
      eyebrow = 'Advisor application';
      heading = meta.label;
      description = meta.description;
      actionLabel = status == 'rejected'
          ? 'Review note and reapply'
          : status == 'pending'
          ? 'View application status'
          : 'View application record';
      icon = status == 'pending'
          ? Icons.schedule_outlined
          : status == 'rejected'
          ? Icons.gpp_maybe_outlined
          : Icons.shield_outlined;
      onTap = () => context.push('/become-agent');
    } else {
      eyebrow = 'Advisor applications';
      heading = 'Want to advise KSN buyers?';
      description =
          'Apply to become a KSN advisor. An administrator reviews every application before workspace access is activated.';
      actionLabel = 'Become an agent';
      icon = Icons.verified_outlined;
      onTap = () => context.push('/become-agent');
    }
    return KsnCard(
      color: KsnColors.surfaceLow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: KsnColors.primaryContainer,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 20, color: KsnColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      eyebrow.toUpperCase(),
                      style: KsnText.labelSm.variant.weight(FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      heading,
                      style: KsnText.titleMd,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(description, style: KsnText.bodyMd.variant),
          const SizedBox(height: 12),
          KsnButton(
            label: actionLabel,
            style: KsnButtonStyle.outlined,
            trailingIcon: Icons.arrow_forward,
            height: 44,
            onPressed: onTap,
          ),
        ],
      ),
    );
  }
}

class _SignedOutProfile extends StatelessWidget {
  const _SignedOutProfile();

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, kDockInset + 24),
      children: [
        Text('Profile', style: KsnText.headlineMd),
        const SizedBox(height: 16),
        KsnCard(
          color: KsnColors.surfaceLow,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  color: KsnColors.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.person_outline,
                  color: KsnColors.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 16),
              Text('Sign in to your KSN account', style: KsnText.headlineSm),
              const SizedBox(height: 6),
              Text(
                'Save lots, track inquiries and site visits, and keep your land preferences in sync across devices.',
                style: KsnText.bodyMd.variant,
              ),
              const SizedBox(height: 20),
              KsnButton(
                label: 'Log in',
                onPressed: () => context.push(kLoginRoute),
              ),
              const SizedBox(height: 8),
              KsnButton(
                label: 'Create account',
                style: KsnButtonStyle.outlined,
                onPressed: () => context.push(kAuthRoute),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text('Explore & guide', style: KsnText.headlineSm),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(KsnRadius.lg),
            border: Border.all(color: KsnColors.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              KsnListRow(
                icon: Icons.menu_book_outlined,
                title: 'Negros land buying guide',
                subtitle: 'TCT check, DAR clearance & transfer taxes',
                onTap: () => context.push('/buying-guide'),
              ),
              const KsnDivider(),
              KsnListRow(
                icon: Icons.support_agent,
                title: 'Help & KSN support',
                subtitle: 'Report a listing or verify an agent',
                onTap: () =>
                    showKsnToast(context, 'KSN support: 8 AM – 6 PM PHT'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Center(
          child: Text(
            'Kogihan Sa Negros v2.4 · Verified Land Marketplace',
            style: KsnText.labelSm.colored(KsnColors.outline),
          ),
        ),
      ],
    ),
  );
}

// ───────────────────────── Edit profile ─────────────────────────

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});
  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _location;
  late final TextEditingController _bio;
  late final TextEditingController _minBudget;
  late final TextEditingController _maxBudget;

  late String _intent;
  late String _avatarTone;
  late String _contactPreference;
  late Set<String> _propertyTypes;
  late bool _viewingReminders;
  late bool _newListings;
  late bool _priceDrops;
  late bool _advisorNotes;
  late String _preferredProvince;
  late Set<String> _targetCities;

  bool _busy = false;
  bool _avatarBusy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(authProvider).profile;
    final prefs = profile?.preferences ?? const UserPreferences();
    _name = TextEditingController(text: profile?.name ?? '');
    _phone = TextEditingController(text: profile?.phone ?? '');
    _location = TextEditingController(text: profile?.location ?? '');
    _bio = TextEditingController(text: profile?.bio ?? '');
    _minBudget = TextEditingController(text: '${prefs.minBudget}');
    _maxBudget = TextEditingController(text: '${prefs.maxBudget}');
    _intent = profile?.intent ?? 'browsing';
    _avatarTone = profile?.avatarTone ?? 'forest';
    _contactPreference = prefs.contactPreference;
    _propertyTypes = {...prefs.propertyTypes};
    _viewingReminders = prefs.viewingReminders;
    _newListings = prefs.newListings;
    _priceDrops = prefs.priceDrops;
    _advisorNotes = prefs.advisorNotes;
    _preferredProvince = prefs.preferredProvince;
    _targetCities = {...prefs.targetCities};
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _location.dispose();
    _bio.dispose();
    _minBudget.dispose();
    _maxBudget.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    if (_avatarBusy) return;
    XFile? picked;
    try {
      picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    } on MissingPluginException {
      if (mounted) {
        setState(
          () => _error = 'Photo picker is not available on this device.',
        );
      }
      return;
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'We could not open your photo library.');
      }
      return;
    }
    if (picked == null || !mounted) return;
    setState(() {
      _avatarBusy = true;
      _error = null;
    });
    try {
      final bytes = await picked.readAsBytes();
      final prepared = prepareAvatar(bytes);
      await ref.read(authProvider.notifier).changeAvatar(prepared);
      if (mounted) showKsnToast(context, 'Profile photo updated.');
    } catch (error) {
      if (mounted) setState(() => _error = authFailureMessage(error));
    } finally {
      if (mounted) setState(() => _avatarBusy = false);
    }
  }

  Future<void> _removePhoto() async {
    if (_avatarBusy) return;
    setState(() {
      _avatarBusy = true;
      _error = null;
    });
    try {
      await ref.read(authProvider.notifier).removeAvatar();
      if (mounted) showKsnToast(context, 'Profile photo removed.');
    } catch (error) {
      if (mounted) setState(() => _error = authFailureMessage(error));
    } finally {
      if (mounted) setState(() => _avatarBusy = false);
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter your full name.');
      return;
    }
    final phone = _phone.text.trim();
    final phoneProblem = phone.isEmpty ? null : phoneError(phone);
    if (phoneProblem != null) {
      setState(() => _error = phoneProblem);
      return;
    }
    final min = int.tryParse(_minBudget.text.trim());
    final max = int.tryParse(_maxBudget.text.trim());
    if (min == null || max == null || min < 0 || max < 0) {
      setState(() => _error = 'Enter a valid budget range in pesos.');
      return;
    }
    if (min > max) {
      setState(
        () => _error = 'Set a minimum budget no higher than the maximum.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final notifier = ref.read(authProvider.notifier);
      await notifier.updateProfile(
        name: name,
        phone: phone.isEmpty ? '' : (normalizePhone(phone) ?? ''),
        location: _location.text.trim(),
        bio: _bio.text.trim(),
        avatarTone: _avatarTone,
        intent: _intent,
      );
      await notifier.updatePreferences(
        UserPreferences(
          propertyTypes: kPropertyTypeOptions
              .where(_propertyTypes.contains)
              .toList(),
          minBudget: min,
          maxBudget: max,
          contactPreference: _contactPreference,
          viewingReminders: _viewingReminders,
          newListings: _newListings,
          priceDrops: _priceDrops,
          advisorNotes: _advisorNotes,
          preferredProvince: _preferredProvince,
          targetCities: kCityList.where(_targetCities.contains).toList(),
        ),
      );
      if (!mounted) return;
      showKsnToast(context, 'Profile & preferences updated.');
      ksnPop(context);
    } catch (error) {
      if (mounted) setState(() => _error = authFailureMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(authProvider).profile;
    if (profile == null) {
      return KsnPage(
        title: 'Edit profile',
        onBack: () => ksnPop(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),
            const KsnNotice(
              message:
                  'Your session ended. Sign in again to edit your profile.',
              tone: KsnNoticeTone.error,
            ),
            const SizedBox(height: 16),
            KsnButton(
              label: 'Go to Log In',
              onPressed: () => context.go(kLoginRoute),
            ),
          ],
        ),
      );
    }
    final tone = ksnAvatarToneColors(_avatarTone);
    return KsnPage(
      title: 'Edit profile',
      onBack: () => ksnPop(context),
      bottom: KsnButton(
        label: _busy ? 'Saving…' : 'Save changes',
        onPressed: _busy ? null : _save,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_error != null) ...[
            KsnNotice(message: _error!, tone: KsnNoticeTone.error),
            const SizedBox(height: 16),
          ],
          Center(
            child: Column(
              children: [
                KsnAvatar(
                  initials: getInitials(_name.text),
                  size: 88,
                  url: SupabaseConfig.avatarPublicUrl(profile.avatarPath),
                  bg: tone.bg,
                  fg: tone.fg,
                ),
                const SizedBox(height: 4),
                if (_avatarBusy)
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else
                  TextButton(
                    onPressed: _pickPhoto,
                    child: Text(
                      profile.avatarPath == null ? 'Add photo' : 'Change photo',
                      style: KsnText.labelMd.colored(KsnColors.primary),
                    ),
                  ),
                if (profile.avatarPath != null && !_avatarBusy)
                  TextButton(
                    onPressed: _removePhoto,
                    child: Text(
                      'Remove photo',
                      style: KsnText.labelMd.colored(KsnColors.error),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text('Personal details', style: KsnText.headlineSm),
          const SizedBox(height: 12),
          KsnTextField(
            key: const ValueKey('profile-name'),
            controller: _name,
            label: 'Full name',
            icon: Icons.person_outline,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          KsnTextField(
            key: const ValueKey('profile-email'),
            label: 'Email',
            icon: Icons.mail_outline,
            initialValue: profile.email,
            readOnly: true,
            enabled: false,
          ),
          const SizedBox(height: 4),
          Text(
            'Email changes are not available in the app yet.',
            style: KsnText.labelSm.variant,
          ),
          const SizedBox(height: 12),
          KsnTextField(
            key: const ValueKey('profile-phone'),
            controller: _phone,
            label: 'Mobile number',
            hint: phoneHint,
            icon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 12),
          KsnTextField(
            key: const ValueKey('profile-location'),
            controller: _location,
            label: 'Current city / municipality',
            hint: 'Bacolod City',
            icon: Icons.location_on_outlined,
          ),
          const SizedBox(height: 12),
          KsnTextField(
            key: const ValueKey('profile-bio'),
            controller: _bio,
            label: 'About you (optional)',
            hint: 'Tell agents what you are looking for',
            maxLines: 3,
          ),
          const SizedBox(height: 20),
          Text('Avatar colour', style: KsnText.labelMd.variant),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final toneName in kAvatarTones)
                KsnChip(
                  '${toneName[0].toUpperCase()}${toneName.substring(1)}',
                  selected: _avatarTone == toneName,
                  onTap: () => setState(() => _avatarTone = toneName),
                ),
            ],
          ),
          const SizedBox(height: 24),
          Text('Land preferences', style: KsnText.headlineSm),
          const SizedBox(height: 12),
          Text('What brings you to KSN?', style: KsnText.labelMd.variant),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in kIntentOptions)
                KsnChip(
                  option.label,
                  selected: _intent == option.value,
                  onTap: () => setState(() => _intent = option.value),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Preferred land types', style: KsnText.labelMd.variant),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final type in kPropertyTypeOptions)
                KsnChip(
                  type,
                  selected: _propertyTypes.contains(type),
                  onTap: () => setState(() {
                    if (!_propertyTypes.remove(type)) _propertyTypes.add(type);
                  }),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Target budget (₱)', style: KsnText.labelMd.variant),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: KsnTextField(
                  key: const ValueKey('profile-min-budget'),
                  controller: _minBudget,
                  label: 'Minimum',
                  hint: '2000000',
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: KsnTextField(
                  key: const ValueKey('profile-max-budget'),
                  controller: _maxBudget,
                  label: 'Maximum',
                  hint: '8000000',
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Preferred province', style: KsnText.labelMd.variant),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final province in kProvinceList)
                KsnChip(
                  province,
                  selected: _preferredProvince == province,
                  onTap: () => setState(
                    () => _preferredProvince = _preferredProvince == province
                        ? ''
                        : province,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Target cities & towns', style: KsnText.labelMd.variant),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final city in kCityList)
                KsnChip(
                  city,
                  selected: _targetCities.contains(city),
                  onTap: () => setState(() {
                    if (!_targetCities.remove(city)) _targetCities.add(city);
                  }),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Preferred contact method', style: KsnText.labelMd.variant),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in kContactPreferences)
                KsnChip(
                  contactPreferenceLabel(option),
                  selected: _contactPreference == option,
                  onTap: () => setState(() => _contactPreference = option),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Settings & alerts ─────────────────────────

class SettingsAlertsScreen extends ConsumerStatefulWidget {
  const SettingsAlertsScreen({super.key});
  @override
  ConsumerState<SettingsAlertsScreen> createState() =>
      _SettingsAlertsScreenState();
}

class _SettingsAlertsScreenState extends ConsumerState<SettingsAlertsScreen> {
  bool _saving = false;

  Future<void> _save(UserPreferences next) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await ref.read(authProvider.notifier).updatePreferences(next);
    } catch (error) {
      if (mounted) showKsnToast(context, authFailureMessage(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _switch(String title, String sub, bool v, ValueChanged<bool> on) =>
      SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        value: v,
        onChanged: _saving ? null : on,
        activeThumbColor: KsnColors.onPrimary,
        activeTrackColor: KsnColors.primary,
        title: Text(title, style: KsnText.titleMd.copyWith(fontSize: 15)),
        subtitle: Text(sub, style: KsnText.labelMd.variant),
      );

  Widget _nav(String title, String? sub, VoidCallback onTap) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: KsnText.titleMd.copyWith(fontSize: 15)),
                if (sub != null) Text(sub, style: KsnText.labelMd.variant),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: KsnColors.onSurfaceVariant),
        ],
      ),
    ),
  );

  Widget _group(List<Widget> rows) => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(KsnRadius.lg),
      border: Border.all(color: KsnColors.outlineVariant),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const KsnDivider(),
          rows[i],
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(authProvider).profile;
    if (profile == null) {
      return KsnPage(
        title: 'Settings & alerts',
        onBack: () => ksnPop(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),
            const KsnNotice(
              message: 'Please sign in to manage your alerts and security.',
              tone: KsnNoticeTone.error,
            ),
            const SizedBox(height: 16),
            KsnButton(
              label: 'Go to Log In',
              onPressed: () => context.go(kLoginRoute),
            ),
          ],
        ),
      );
    }
    final prefs = profile.preferences;
    final savedSearchCount =
        ref.watch(searchHistoryProvider).valueOrNull?.saved.length ?? 0;
    return KsnPage(
      title: 'Settings & alerts',
      onBack: () => ksnPop(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Appearance', style: KsnText.headlineSm),
          const SizedBox(height: 8),
          _group([
            _nav(
              'Light mode · Negros Forest',
              'Active theme for this version',
              () => showKsnToast(
                context,
                'Light mode is active. Dark mode is not available yet.',
              ),
            ),
            _nav(
              'Dusk Charcoal',
              'Dark theme · coming soon',
              () => showKsnToast(
                context,
                'Dark mode is coming soon in a future update.',
              ),
            ),
          ]),
          const SizedBox(height: 24),
          Text('Notifications & alerts', style: KsnText.headlineSm),
          const SizedBox(height: 8),
          _group([
            _switch(
              'New lot alerts',
              'Alerts when matching lots are listed',
              prefs.newListings,
              (v) => _save(prefs.copyWith(newListings: v)),
            ),
            _switch(
              'Price drop alerts',
              'Notify when a saved lot drops price',
              prefs.priceDrops,
              (v) => _save(prefs.copyWith(priceDrops: v)),
            ),
            _switch(
              'Site visit reminders',
              'Reminders before your scheduled viewings',
              prefs.viewingReminders,
              (v) => _save(prefs.copyWith(viewingReminders: v)),
            ),
            _switch(
              'Agent follow-up messages',
              'Updates from your KSN land advisor',
              prefs.advisorNotes,
              (v) => _save(prefs.copyWith(advisorNotes: v)),
            ),
          ]),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => context.push('/profile/edit'),
              child: Text(
                'Edit preferences',
                style: KsnText.labelMd.colored(KsnColors.primary),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text('Account & security', style: KsnText.headlineSm),
          const SizedBox(height: 8),
          _group([
            _nav(
              'Profile details',
              'Name, contact info & land preferences',
              () => context.push('/profile/edit'),
            ),
            _nav(
              'Saved searches',
              savedSearchCount == 0
                  ? 'No saved searches yet'
                  : '$savedSearchCount saved search${savedSearchCount == 1 ? '' : 'es'}',
              () => context.push('/search'),
            ),
            _nav(
              'Government ID verification',
              'Optional buyer verification · not available in app yet',
              () => showKsnToast(
                context,
                'Government ID upload is not available in the app yet.',
              ),
            ),
            _nav(
              'Two-factor SMS login',
              'Extra sign-in protection · coming soon',
              () => showKsnToast(
                context,
                'Two-factor SMS login is not available yet.',
              ),
            ),
            _nav(
              'Password & account security',
              'Change password or delete your account',
              () => context.push('/profile/security'),
            ),
          ]),
          const SizedBox(height: 24),
          Text('Support & trust', style: KsnText.headlineSm),
          const SizedBox(height: 8),
          _group([
            _nav(
              'Verify a PRC broker or agent',
              'Check accreditation before transacting',
              () => showKsnToast(context, 'Enter a PRC license number'),
            ),
            _nav(
              'Report a listing or issue',
              'Daily support · 8 AM – 6 PM PHT',
              () => showKsnToast(context, 'Support will reach out shortly'),
            ),
            _nav(
              'Deactivate buyer account',
              'Manage account closure from security settings',
              () => context.push('/profile/security'),
            ),
          ]),
        ],
      ),
    );
  }
}

// ───────────────────────── Site visits ─────────────────────────

const _advisoryDesk = 'KSN advisory desk';

class MySiteVisitsScreen extends ConsumerStatefulWidget {
  const MySiteVisitsScreen({super.key});
  @override
  ConsumerState<MySiteVisitsScreen> createState() => _MySiteVisitsScreenState();
}

class _MySiteVisitsScreenState extends ConsumerState<MySiteVisitsScreen> {
  int _tab = 0;

  Listing? _listingFor(List<Listing> catalog, String id) {
    for (final l in catalog) {
      if (l.id == id) return l;
    }
    return null;
  }

  Future<void> _cancel(Viewing v) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: KsnColors.surface,
        title: Text('Cancel site visit?', style: KsnText.headlineSm),
        content: Text(
          'This frees your slot for other buyers. You can book a new visit anytime.',
          style: KsnText.bodyMd.variant,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              'Keep visit',
              style: KsnText.labelLg.colored(KsnColors.onSurfaceVariant),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              'Cancel visit',
              style: KsnText.labelLg.colored(KsnColors.error),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(visitsProvider.notifier).cancel(v.reference);
      if (mounted) showKsnToast(context, 'Site visit cancelled.');
    } on KsnActionException catch (e) {
      if (mounted) showKsnToast(context, e.message);
    } catch (_) {
      if (mounted) {
        showKsnToast(context, 'Unable to cancel this visit. Please try again.');
      }
    }
  }

  void _reschedule(Viewing v) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: KsnColors.surface,
      builder: (_) => _RescheduleSheet(viewing: v),
    );
  }

  Future<void> _addToCalendar(Viewing v, Listing lot) async {
    try {
      await shareVisitInvite(lot, v);
    } catch (_) {
      if (mounted) {
        showKsnToast(context, 'Unable to share the calendar invite.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(visitsProvider);
    final catalog =
        ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];
    final visits = async.valueOrNull ?? const <Viewing>[];
    final upcoming = visits.where((v) => v.isActive).toList();
    final past = visits.where((v) => v.isCompleted).toList();
    final cancelled = visits.where((v) => v.isCancelled).toList();
    final tab = _tab.clamp(0, 2);
    final shown = tab == 0
        ? upcoming
        : tab == 1
        ? past
        : cancelled;
    final nextVisit = ref.watch(nextVisitProvider);

    Widget body;
    if (async.isLoading && visits.isEmpty) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: KsnLoading(label: 'Loading site visits…'),
      );
    } else if (async.hasError && visits.isEmpty) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: KsnErrorView(
          message: repositoryErrorMessage(
            async.error,
            'Unable to load your site visits. Check your connection and try again.',
          ),
          onRetry: () => ref.read(visitsProvider.notifier).refresh(),
        ),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (tab == 0 && nextVisit != null) ...[
            KsnCard(
              color: KsnColors.primaryContainer.withValues(alpha: .4),
              borderColor: KsnColors.primaryContainer,
              child: Row(
                children: [
                  Icon(
                    nextVisit.isConfirmed
                        ? Icons.event_available_outlined
                        : Icons.schedule,
                    color: KsnColors.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nextVisit.isConfirmed
                              ? 'Next confirmed viewing'
                              : 'Next requested viewing',
                          style: KsnText.titleMd.copyWith(fontSize: 15),
                        ),
                        Text(
                          formatVisitWhen(nextVisit.dateKey, nextVisit.time),
                          style: KsnText.labelMd.variant.tabular,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: KsnEmptyView(
                message: tab == 0
                    ? 'No upcoming site visits. Book a visit from any listing.'
                    : tab == 1
                    ? 'No completed site visits yet.'
                    : 'No cancelled site visits.',
                icon: Icons.event_outlined,
              ),
            )
          else
            for (final v in shown) ...[
              _visitCard(v, _listingFor(catalog, v.listingId)),
              const SizedBox(height: 16),
            ],
          const SizedBox(height: 8),
          KsnButton(
            label: 'Browse more Negros lots',
            style: KsnButtonStyle.outlined,
            onPressed: () => context.go('/buyer/home'),
          ),
        ],
      );
    }

    return KsnPage(
      title: 'My site visits',
      onBack: () => ksnPop(context),
      trailing: TextButton(
        onPressed: () => context.go('/buyer/home'),
        child: Text(
          '+ New visit',
          style: KsnText.labelMd.colored(KsnColors.primary),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KsnTabBarLite(
            tabs: [
              'Upcoming (${upcoming.length})',
              'Past (${past.length})',
              'Cancelled (${cancelled.length})',
            ],
            index: tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: 16),
          body,
        ],
      ),
    );
  }

  Widget _visitCard(Viewing v, Listing? lot) {
    final done = v.isCompleted;
    final cancelled = v.isCancelled;
    final confirmed = v.isConfirmed;
    Widget statusPill = confirmed
        ? const KsnPill('Confirmed', icon: Icons.check_circle)
        : v.isRequested
        ? KsnPill.sand('Pending')
        : cancelled
        ? KsnPill.error('Cancelled')
        : KsnPill.sand('Completed');
    return KsnCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              statusPill,
              Text('#${v.reference}', style: KsnText.labelSm.variant),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            formatVisitWhen(v.dateKey, v.time),
            style: KsnText.labelMd.tabular,
          ),
          if (v.localRepresentative.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.groups_outlined,
                  size: 18,
                  color: KsnColors.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Local representative: ${v.localRepresentative.trim()}',
                    style: KsnText.labelMd.variant,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          if (lot != null)
            LotSummary(
              lot: lot,
              onTap: () => context.push('/property/${lot.id}'),
            )
          else
            Text(
              'This listing is no longer available.',
              style: KsnText.labelMd.variant,
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.support_agent,
                size: 18,
                color: KsnColors.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(_advisoryDesk, style: KsnText.labelMd.variant),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                v.isLiveVideo ? Icons.videocam_outlined : Icons.directions_walk,
                size: 18,
                color: KsnColors.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  visitFormatLabel(v.visitFormat),
                  style: KsnText.labelMd.variant,
                ),
              ),
            ],
          ),
          if (v.note.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.sticky_note_2_outlined,
                  size: 18,
                  color: KsnColors.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Note: ${v.note.trim()}',
                    style: KsnText.labelMd.variant,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                confirmed
                    ? Icons.checklist
                    : cancelled
                    ? Icons.cancel_outlined
                    : done
                    ? Icons.task_alt
                    : Icons.schedule,
                size: 18,
                color: KsnColors.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  confirmed
                      ? 'Confirmed — bring 1 valid ID; the advisory desk will meet you at the property.'
                      : cancelled
                      ? (v.rescheduledBy != null
                            ? 'This visit was cancelled or replaced by a reschedule.'
                            : 'This visit was cancelled.')
                      : done
                      ? 'This visit is completed.'
                      : 'Awaiting advisory desk confirmation.',
                  style: KsnText.labelMd.variant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (v.isActive) ...[
            Row(
              children: [
                Expanded(
                  child: KsnButton(
                    label: 'Reschedule',
                    style: KsnButtonStyle.outlined,
                    height: 44,
                    onPressed: () => _reschedule(v),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: KsnButton(
                    label: 'Cancel',
                    style: KsnButtonStyle.outlined,
                    height: 44,
                    onPressed: () => _cancel(v),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: KsnButton(
                    label: 'Message',
                    height: 44,
                    onPressed: () => context.push('/messages'),
                  ),
                ),
              ],
            ),
            if (lot != null) ...[
              const SizedBox(height: 8),
              KsnButton(
                label: 'Add to calendar',
                icon: Icons.calendar_month_outlined,
                style: KsnButtonStyle.outlined,
                height: 44,
                onPressed: () => _addToCalendar(v, lot),
              ),
            ],
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: KsnButton(
                    label: 'View property',
                    style: KsnButtonStyle.outlined,
                    height: 44,
                    onPressed: lot == null
                        ? null
                        : () => context.push('/property/${lot.id}'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: KsnButton(
                    label: 'Book again',
                    height: 44,
                    onPressed: lot == null
                        ? null
                        : () => context.push(
                            '/property/${lot.id}/schedule-visit',
                          ),
                  ),
                ),
              ],
            ),
            if (done && lot != null) ...[
              const SizedBox(height: 8),
              KsnButton(
                label: 'Send offer',
                icon: Icons.local_offer_outlined,
                style: KsnButtonStyle.outlined,
                height: 44,
                onPressed: () => context.push('/property/${lot.id}/offer'),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _RescheduleSheet extends ConsumerStatefulWidget {
  const _RescheduleSheet({required this.viewing});
  final Viewing viewing;
  @override
  ConsumerState<_RescheduleSheet> createState() => _RescheduleSheetState();
}

class _RescheduleSheetState extends ConsumerState<_RescheduleSheet> {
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
  late DateTime _month;
  DateTime? _selected;
  String? _slot;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final first = DateTime(now.year, now.month);
    final last = maxBookableDate(now);
    final lastMonth = DateTime(last.year, last.month);
    var initial = first;
    final parsed = parseDateKey(widget.viewing.dateKey);
    if (parsed != null) {
      final m = DateTime(parsed.year, parsed.month);
      if (!m.isBefore(first) && !m.isAfter(lastMonth)) initial = m;
    }
    _month = initial;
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

  Future<void> _submit() async {
    if (_saving || _selected == null || _slot == null) return;
    setState(() => _saving = true);
    final v = widget.viewing;
    try {
      await ref
          .read(visitsProvider.notifier)
          .reschedule(
            reference: v.reference,
            request: ViewingRequest(
              dateKey: toDateKey(_selected!),
              time: _slot!,
              contactName: v.contactName,
              contactEmail: v.contactEmail,
              contactPhone: v.contactPhone,
              note: v.note,
              visitFormat: v.visitFormat,
              localRepresentative: v.localRepresentative,
            ),
          );
      ref.invalidate(availableSlotsProvider(v.listingId));
      if (!mounted) return;
      Navigator.pop(context);
      showKsnToast(context, 'Visit rescheduled.');
    } on KsnActionException catch (e) {
      if (mounted) {
        showKsnToast(context, e.message);
        ref.invalidate(availableSlotsProvider(v.listingId));
        setState(() => _saving = false);
      }
    } catch (_) {
      if (mounted) {
        showKsnToast(context, 'Unable to reschedule. Please try again.');
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.viewing;
    final slotsAsync = ref.watch(availableSlotsProvider(v.listingId));
    final slots = slotsAsync.valueOrNull ?? const <String, List<String>>{};
    final now = DateTime.now();
    final firstMonth = DateTime(now.year, now.month);
    final lastMonth = maxBookableDate(now);
    final last = DateTime(lastMonth.year, lastMonth.month);
    final first = DateTime(_month.year, _month.month, 1);
    final days = DateUtils.getDaysInMonth(_month.year, _month.month);
    final lead = first.weekday % 7;
    final selectedKey = _selected == null ? null : toDateKey(_selected!);
    final daySlots = selectedKey == null
        ? const <String>[]
        : slots[selectedKey] ?? const <String>[];
    final canSubmit =
        !_saving &&
        _selected != null &&
        _slot != null &&
        daySlots.contains(_slot);

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * .85,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Reschedule site visit',
                        style: KsnText.headlineSm,
                      ),
                    ),
                    KsnIconButton(
                      Icons.close,
                      onTap: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Currently ${formatVisitWhen(v.dateKey, v.time)} · #${v.reference}',
                  style: KsnText.labelMd.variant.tabular,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_months[_month.month - 1]} ${_month.year}',
                        style: KsnText.titleMd,
                      ),
                    ),
                    KsnIconButton(
                      Icons.chevron_left,
                      filled: true,
                      size: 36,
                      color: _month.isAfter(firstMonth)
                          ? null
                          : KsnColors.outline,
                      onTap: _month.isAfter(firstMonth)
                          ? () => _changeMonth(-1)
                          : null,
                    ),
                    const SizedBox(width: 8),
                    KsnIconButton(
                      Icons.chevron_right,
                      filled: true,
                      size: 36,
                      color: _month.isBefore(last) ? null : KsnColors.outline,
                      onTap: _month.isBefore(last)
                          ? () => _changeMonth(1)
                          : null,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final d in [
                      'Sun',
                      'Mon',
                      'Tue',
                      'Wed',
                      'Thu',
                      'Fri',
                      'Sat',
                    ])
                      Expanded(
                        child: Center(
                          child: Text(d, style: KsnText.labelSm.variant),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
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
                          onPressed: () => ref.invalidate(
                            availableSlotsProvider(v.listingId),
                          ),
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

                    return GridView.count(
                      crossAxisCount: 7,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 4,
                      crossAxisSpacing: 4,
                      children: [
                        for (var i = 0; i < lead; i++) const SizedBox.shrink(),
                        for (var d = 1; d <= days; d++)
                          Builder(
                            builder: (_) {
                              final day = DateTime(
                                _month.year,
                                _month.month,
                                d,
                              );
                              final isEnabled = enabled(day);
                              final sel =
                                  _selected != null &&
                                  DateUtils.isSameDay(day, _selected);
                              return GestureDetector(
                                onTap: isEnabled
                                    ? () => setState(() {
                                        _selected = day;
                                        final list =
                                            slotMap[toDateKey(day)] ??
                                            const <String>[];
                                        if (_slot == null ||
                                            !list.contains(_slot)) {
                                          _slot = null;
                                        }
                                      })
                                    : null,
                                child: Container(
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: sel
                                        ? KsnColors.primary
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(
                                      KsnRadius.md,
                                    ),
                                  ),
                                  child: Text(
                                    '$d',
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
                            },
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),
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
                KsnButton(
                  label: _saving ? 'Saving…' : 'Confirm new schedule',
                  onPressed: canSubmit ? _submit : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Inquiries & offers ─────────────────────────

class MyInquiriesScreen extends ConsumerStatefulWidget {
  const MyInquiriesScreen({super.key});
  @override
  ConsumerState<MyInquiriesScreen> createState() => _MyInquiriesScreenState();
}

class _MyInquiriesScreenState extends ConsumerState<MyInquiriesScreen> {
  int _tab = 0;

  Listing? _listingFor(List<Listing> catalog, String id) {
    for (final l in catalog) {
      if (l.id == id) return l;
    }
    return null;
  }

  bool _isReplied(InquiryThread t) {
    final last = t.lastMessage;
    return t.unread > 0 || (last != null && !last.fromBuyer);
  }

  String? _latestAdvisorReply(InquiryThread t) {
    for (final message in t.messages.reversed) {
      if (!message.fromBuyer && message.body.trim().isNotEmpty) {
        return message.body.trim();
      }
    }
    return null;
  }

  InquiryThread? _threadForListing(
    List<InquiryThread> threads,
    String listingId,
  ) {
    for (final thread in threads) {
      if (thread.listingId == listingId) return thread;
    }
    return null;
  }

  int _stamp(String iso) => DateTime.tryParse(iso)?.millisecondsSinceEpoch ?? 0;

  Future<void> _refresh() async {
    await Future.wait([
      ref.read(messagesProvider.notifier).refresh(),
      ref.read(offersProvider.notifier).refresh(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final messagesAsync = ref.watch(messagesProvider);
    final offersAsync = ref.watch(offersProvider);
    final catalog =
        ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];
    final threads = messagesAsync.valueOrNull ?? const <InquiryThread>[];
    final activeOffers = (offersAsync.valueOrNull ?? const <Offer>[])
        .where((offer) => offer.isActive)
        .toList();
    final replied = threads.where(_isReplied).toList();
    final allCount = threads.length + activeOffers.length;
    final tab = _tab.clamp(0, 2);

    final entries = <({int kind, int index, int stamp})>[
      for (var i = 0; i < threads.length; i++)
        if (tab != 2 && (tab == 0 || _isReplied(threads[i])))
          (kind: 0, index: i, stamp: _stamp(threads[i].lastMessageAt)),
      for (var i = 0; i < activeOffers.length; i++)
        if (tab == 0 || tab == 2)
          (
            kind: 1,
            index: i,
            stamp: _stamp(
              activeOffers[i].respondedAt ?? activeOffers[i].createdAt,
            ),
          ),
    ]..sort((a, b) => b.stamp.compareTo(a.stamp));

    final loading =
        messagesAsync.isLoading &&
        offersAsync.isLoading &&
        threads.isEmpty &&
        activeOffers.isEmpty;
    final hasError =
        (messagesAsync.hasError || offersAsync.hasError) &&
        threads.isEmpty &&
        activeOffers.isEmpty;

    Widget body;
    if (loading) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: KsnLoading(label: 'Loading inquiries…'),
      );
    } else if (hasError) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: KsnErrorView(
          message: repositoryErrorMessage(
            messagesAsync.error ?? offersAsync.error,
            'Unable to load your inquiries. Check your connection and try again.',
          ),
          onRetry: _refresh,
        ),
      );
    } else if (entries.isEmpty) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: KsnEmptyView(
          message: switch (tab) {
            0 =>
              'No inquiries or active offers yet. Message the advisory desk from any listing.',
            1 => 'No advisor replies yet.',
            _ => 'No active offers. Open any parcel and choose Make an offer.',
          },
          icon: Icons.forum_outlined,
        ),
      );
    } else {
      body = Column(
        children: [
          for (final entry in entries) ...[
            if (entry.kind == 0)
              _threadCard(threads[entry.index], catalog)
            else
              _offerCard(
                activeOffers[entry.index],
                _listingFor(catalog, activeOffers[entry.index].listingId),
                threads,
              ),
            const SizedBox(height: 16),
          ],
        ],
      );
    }

    return KsnPage(
      title: 'Inquiries & offers',
      trailing: allCount == 0 ? null : KsnPill('$allCount active'),
      onBack: () => ksnPop(context),
      child: Column(
        children: [
          KsnTabBarLite(
            tabs: [
              'All ($allCount)',
              'Replied (${replied.length})',
              'Offers (${activeOffers.length})',
            ],
            index: tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: 16),
          body,
        ],
      ),
    );
  }

  Widget _threadCard(InquiryThread t, List<Listing> catalog) {
    final lot = _listingFor(catalog, t.listingId);
    final replied = _isReplied(t);
    final reply = _latestAdvisorReply(t);
    return KsnCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: replied
                    ? KsnPill('Agent Replied', wrapLabel: true)
                    : KsnPill(
                        'Sent',
                        bg: KsnColors.surfaceContainer,
                        fg: KsnColors.onSurfaceVariant,
                        wrapLabel: true,
                      ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  relativeTimeLabel(t.lastMessageAt),
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KsnText.labelSm.variant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (lot != null)
            LotSummary(
              lot: lot,
              onTap: () => context.push('/property/${lot.id}'),
            )
          else
            Text(
              'This listing is no longer available.',
              style: KsnText.labelMd.variant,
            ),
          const SizedBox(height: 6),
          Text(_advisoryDesk, style: KsnText.labelSm.variant),
          if (reply != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: KsnColors.surfaceLow,
                borderRadius: BorderRadius.circular(KsnRadius.md),
                border: Border.all(
                  color: KsnColors.outlineVariant.withValues(alpha: .6),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Latest reply',
                    style: KsnText.labelSm.colored(KsnColors.primary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '“$reply”',
                    style: KsnText.bodyMd.variant,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (!replied)
            KsnButton(
              label: 'Follow up in chat',
              style: KsnButtonStyle.outlined,
              height: 44,
              onPressed: () => context.push('/messages?thread=${t.id}'),
            )
          else if (lot == null)
            KsnButton(
              label: 'Chat',
              style: KsnButtonStyle.outlined,
              height: 44,
              onPressed: () => context.push('/messages?thread=${t.id}'),
            )
          else
            Row(
              children: [
                Expanded(
                  child: KsnButton(
                    label: 'Chat',
                    style: KsnButtonStyle.outlined,
                    height: 44,
                    onPressed: () => context.push('/messages?thread=${t.id}'),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: KsnButton(
                    label: 'Visit',
                    style: KsnButtonStyle.tonal,
                    height: 44,
                    onPressed: () =>
                        context.push('/property/${lot.id}/schedule-visit'),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: KsnButton(
                    label: 'Reserve',
                    height: 44,
                    onPressed: () =>
                        context.push('/property/${lot.id}/reserve'),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _offerCard(Offer offer, Listing? lot, List<InquiryThread> threads) {
    final countered = offer.isCountered && offer.counterAmount != null;
    final badge = countered
        ? (offer.isExpired() ? 'Counter Expired' : 'Counter Received')
        : offer.isCounterSent
        ? 'Counter Sent'
        : 'Offer Pending';
    final label = countered
        ? 'Seller counter'
        : offer.isCounterSent
        ? 'Your revised offer'
        : 'Your offer (Negotiable)';
    final amount = countered ? offer.counterAmount! : offer.amount;
    return KsnCard(
      onTap: () => context.push('/buyer/offers/${offer.reference}'),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: countered
                    ? KsnPill(badge, wrapLabel: true)
                    : KsnPill.sand(badge),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  relativeTimeLabel(offer.respondedAt ?? offer.createdAt),
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KsnText.labelSm.variant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (lot != null)
            LotSummary(
              lot: lot,
              onTap: () => context.push('/property/${lot.id}'),
            )
          else
            Text(
              'This listing is no longer available.',
              style: KsnText.labelMd.variant,
            ),
          const SizedBox(height: 6),
          Text(_advisoryDesk, style: KsnText.labelSm.variant),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: KsnColors.secondaryContainer.withValues(alpha: .4),
              borderRadius: BorderRadius.circular(KsnRadius.md),
              border: Border.all(
                color: KsnColors.warmSand.withValues(alpha: .7),
              ),
            ),
            child: Row(
              children: [
                Expanded(child: Text(label, style: KsnText.labelMd)),
                const SizedBox(width: 8),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      php(amount),
                      style: KsnText.titleMd.colored(KsnColors.primary).tabular,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: KsnButton(
                  label: 'Message agent',
                  style: KsnButtonStyle.tonal,
                  height: 44,
                  onPressed: () {
                    final thread = _threadForListing(threads, offer.listingId);
                    context.push(
                      thread == null
                          ? '/messages'
                          : '/messages?thread=${thread.id}',
                    );
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: KsnButton(
                  label: 'Review counter',
                  height: 44,
                  onPressed: () =>
                      context.push('/buyer/offers/${offer.reference}'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------- Land buying guide

class BuyingGuideScreen extends StatefulWidget {
  const BuyingGuideScreen({super.key});
  @override
  State<BuyingGuideScreen> createState() => _BuyingGuideScreenState();
}

class _BuyingGuideScreenState extends State<BuyingGuideScreen> {
  final _checked = <int>{0};
  static const _steps = [
    (
      '1. Verify Certified True Copy (TCT / OCT)',
      'Confirm the title number at the Dumaguete or Bacolod Registry of Deeds has no liens or mortgages.',
    ),
    (
      '2. Check Tax Declaration & RPT receipts',
      "Request the latest Tax Clearance from the City or Municipal Treasurer's Office to ensure zero unpaid taxes.",
    ),
    (
      '3. Confirm zoning & DAR clearance',
      'For former sugarcane or agricultural lots, verify DAR Conversion or Exemption Clearance before building.',
    ),
    (
      '4. Budget for closing taxes & transfer',
      'Clarify who pays Capital Gains Tax (6%, usually seller) vs. Doc Stamp (1.5%), Transfer Tax, and Registration Fee.',
    ),
  ];

  @override
  Widget build(BuildContext context) => KsnPage(
    title: 'Land buying guide',
    onBack: () => ksnPop(context),
    bottom: KsnButton(
      label: 'Ask a verified KSN agent',
      icon: Icons.support_agent,
      onPressed: () => context.push('/messages'),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        KsnCard(
          color: KsnColors.primary,
          borderColor: KsnColors.primary,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.verified_user_outlined, color: Colors.white),
              const SizedBox(height: 8),
              Text('Negros Due Diligence', style: KsnText.headlineSm.onPrimary),
              Text(
                '4 steps before you pay a reservation',
                style: KsnText.titleMd.colored(KsnColors.primaryContainer),
              ),
              const SizedBox(height: 8),
              Text(
                'Use this checklist during your site visit in Negros Occidental or Negros Oriental.',
                style: KsnText.bodyMd.colored(
                  Colors.white.withValues(alpha: .9),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: Text('Buyer checklist', style: KsnText.headlineSm)),
            const SizedBox(width: 8),
            Text(
              '${_checked.length} of 4 checked',
              style: KsnText.labelMd.variant,
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < _steps.length; i++) ...[
          KsnCard(
            onTap: () => setState(
              () => _checked.contains(i) ? _checked.remove(i) : _checked.add(i),
            ),
            color: _checked.contains(i)
                ? KsnColors.primaryContainer.withValues(alpha: .3)
                : KsnColors.surface,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  _checked.contains(i)
                      ? Icons.check_box
                      : Icons.check_box_outline_blank,
                  color: KsnColors.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _steps[i].$1,
                        style: KsnText.titleMd.copyWith(fontSize: 15),
                      ),
                      const SizedBox(height: 4),
                      Text(_steps[i].$2, style: KsnText.labelMd.variant),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 12),
        Text(
          'Sample buyer closing costs (₱2.7M Dauin lot)',
          style: KsnText.headlineSm,
        ),
        const SizedBox(height: 12),
        KsnCard(
          color: KsnColors.surfaceLow,
          child: Column(
            children: [
              _cost('Documentary Stamp (1.5%)', '₱40,500'),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: KsnDivider(),
              ),
              _cost('Transfer Tax (~0.5%–0.75%)', '₱13,500 – ₱20,250'),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: KsnDivider(),
              ),
              _cost('Registry & Notarial', '~₱27,000'),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _cost(String k, String v) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Flexible(child: Text(k, style: KsnText.bodyMd.variant)),
      const SizedBox(width: 8),
      Text(v, style: KsnText.labelLg.tabular),
    ],
  );
}
