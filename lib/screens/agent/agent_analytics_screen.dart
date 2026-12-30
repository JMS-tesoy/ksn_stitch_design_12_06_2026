import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/agent_growth_copy.dart';
import '../../data/repositories/repo_errors.dart';
import '../../models/agent_growth.dart';
import '../../router/navigation.dart';
import '../../state/agent_growth_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';

const _weekdayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String _weekdayLabel(String date) {
  final parsed = DateTime.tryParse(date);
  if (parsed == null) return '';
  return _weekdayLabels[parsed.weekday - 1];
}

class AgentAnalyticsScreen extends ConsumerStatefulWidget {
  const AgentAnalyticsScreen({super.key, this.listingId = ''});
  final String listingId;

  @override
  ConsumerState<AgentAnalyticsScreen> createState() =>
      _AgentAnalyticsScreenState();
}

class _AgentAnalyticsScreenState extends ConsumerState<AgentAnalyticsScreen> {
  late String _selectedId = widget.listingId.trim();

  @override
  Widget build(BuildContext context) {
    final reportAsync = ref.watch(agentAnalyticsProvider);
    final report = reportAsync.valueOrNull;
    final loading = reportAsync.isLoading && report == null;
    final error = reportAsync.hasError && report == null
        ? reportAsync.error
        : null;
    final days = report?.days ?? 7;
    final resolvedReport = report ?? ListingAnalyticsReport.empty(days: days);

    Widget page(Widget child) => KsnPage(
      title: 'Listing analytics',
      trailing: KsnPill('Last $days days'),
      onBack: () => ksnPop(context, fallback: '/agent/dashboard'),
      onRefresh: () => ref.read(agentAnalyticsProvider.notifier).refresh(),
      child: child,
    );

    if (loading) {
      return page(
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 32),
          child: KsnLoading(label: 'Loading listing analytics…'),
        ),
      );
    }
    if (error != null) {
      return page(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: KsnErrorView(
            message: growthErrorMessage(error),
            onRetry: () => ref.read(agentAnalyticsProvider.notifier).refresh(),
          ),
        ),
      );
    }
    if (resolvedReport.listings.isEmpty) {
      return page(
        Column(
          children: [
            const KsnEmptyView(
              message:
                  'No listings yet. Publish a parcel to see views, saves, and area pricing here.',
              icon: Icons.insights_outlined,
            ),
            KsnButton(
              label: 'Post a lot',
              icon: Icons.add,
              style: KsnButtonStyle.outlined,
              height: 44,
              onPressed: () => context.push('/agent/post-listing'),
            ),
          ],
        ),
      );
    }

    final selectedListingAnalytics = _selectedId == 'all'
        ? null
        : resolvedReport.listingFor(_selectedId) ??
              resolvedReport.listings.first;
    final showingAll = _selectedId == 'all';
    final analytics = showingAll
        ? resolvedReport.aggregateAll()
        : selectedListingAnalytics!;
    final focusedListing = showingAll ? null : selectedListingAnalytics;

    return page(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < resolvedReport.listings.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  KsnChip(
                    analyticsChipLabel(resolvedReport.listings[i]),
                    selected: !showingAll &&
                        resolvedReport.listings[i].listingId ==
                            selectedListingAnalytics?.listingId,
                    onTap: () => setState(
                      () => _selectedId =
                          resolvedReport.listings[i].listingId,
                    ),
                  ),
                ],
                if (resolvedReport.listings.isNotEmpty)
                  const SizedBox(width: 8),
                KsnChip(
                  'All lots',
                  selected: showingAll,
                  onTap: () => setState(() => _selectedId = 'all'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _KpiCard(
                  label: 'Total views',
                  value: formatGrowthCount(analytics.views),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _KpiCard(
                  label: 'Saved lots',
                  value: formatGrowthCount(analytics.saves),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _KpiCard(
                  label: 'Save rate',
                  value: analytics.saveRate == null
                      ? '—'
                      : '${analytics.saveRate!.toStringAsFixed(1)}%',
                  warm: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _dailyViewsCard(analytics),
          const SizedBox(height: 14),
          _funnelCard(analytics),
          const SizedBox(height: 14),
          _pricingCard(analytics, focusedListing),
          const SizedBox(height: 14),
          Text(
            'Showing the last $days days in Asia/Manila. Views and impressions are counted once per signed-in buyer each day.',
            style: KsnText.labelSm.variant,
          ),
        ],
      ),
    );
  }

  Widget _dailyViewsCard(ListingAnalytics analytics) {
    final trendPositive = analytics.previousViews > 0
        ? analytics.views >= analytics.previousViews
        : analytics.views > 0;
    final trendNeutral =
        analytics.views == 0 && analytics.previousViews == 0;
    final trendBg = trendNeutral
        ? KsnColors.surfaceContainer
        : trendPositive
        ? KsnColors.primaryContainer
        : KsnColors.secondaryContainer;
    final trendFg = trendNeutral
        ? KsnColors.onSurfaceVariant
        : trendPositive
        ? KsnColors.onPrimaryContainer
        : KsnColors.onSecondaryContainer;
    final daily = analytics.dailyViews;
    final max = analytics.dailyMax;
    return KsnCard(
      color: KsnColors.surfaceLow,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Daily views', style: KsnText.titleMd),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: KsnPill(
                  analytics.trendLabel,
                  bg: trendBg,
                  fg: trendFg,
                  wrapLabel: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (daily.isEmpty)
            SizedBox(
              height: 72,
              child: Center(
                child: Text(
                  'Daily views will appear once buyers open your listings.',
                  textAlign: TextAlign.center,
                  style: KsnText.labelSm.variant,
                ),
              ),
            )
          else
            SizedBox(
              height: 104,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final day in daily)
                    Expanded(
                      child: Semantics(
                        label: '${day.date}: ${day.views} views',
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Container(
                              height: max > 0
                                  ? (day.views / max * 70)
                                        .clamp(3.0, 70.0)
                                        .toDouble()
                                  : 3.0,
                              margin: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              decoration: BoxDecoration(
                                color: day.views == 0
                                    ? KsnColors.surfaceContainer
                                    : day.views == max
                                    ? KsnColors.primary
                                    : KsnColors.primaryContainer,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _weekdayLabel(day.date),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: KsnText.labelSm.variant,
                            ),
                          ],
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

  Widget _funnelCard(ListingAnalytics analytics) {
    final impressions = analytics.impressions;
    final views = analytics.views;
    final contacts = analytics.contacts;
    final visits = analytics.visits;
    var maxFunnel = 1;
    for (final value in [impressions, views, contacts, visits]) {
      if (value > maxFunnel) maxFunnel = value;
    }
    final viewShare = impressions > 0
        ? ' (${(views / impressions * 100).round()}%)'
        : '';
    return KsnCard(
      color: KsnColors.surfaceLow,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Buyer conversion funnel', style: KsnText.titleMd),
          const SizedBox(height: 12),
          _FunnelRow(
            label: 'Search & map impressions',
            value: formatGrowthCount(impressions),
            fraction: impressions / maxFunnel,
          ),
          const SizedBox(height: 10),
          _FunnelRow(
            label: 'Property detail views',
            value: '${formatGrowthCount(views)}$viewShare',
            fraction: views / maxFunnel,
          ),
          const SizedBox(height: 10),
          _FunnelRow(
            label: 'Inquiries & offers',
            value: formatGrowthCount(contacts),
            fraction: contacts / maxFunnel,
          ),
          const SizedBox(height: 10),
          _FunnelRow(
            label: 'Site visits booked',
            value: formatGrowthCount(visits),
            fraction: visits / maxFunnel,
          ),
        ],
      ),
    );
  }

  Widget _pricingCard(
    ListingAnalytics analytics,
    ListingAnalytics? focusedListing,
  ) {
    final own = analytics.effectivePricePerSqm;
    final average = analytics.areaAvgPricePerSqm;
    final hasBenchmark =
        average != null && average > 0 && analytics.areaSampleSize > 0;
    return KsnCard(
      color: KsnColors.surfaceLow,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.insights_outlined,
                size: 18,
                color: KsnColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Area pricing & boost insight',
                  style: KsnText.titleMd,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Your price / sqm', style: KsnText.labelSm.variant),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        own == null ? '—' : php(own.round()),
                        style: KsnText.titleMd.tabular.weight(
                          FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      analyticsBenchmarkLabel(analytics.areaBasis),
                      style: KsnText.labelSm.variant,
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        hasBenchmark ? php(average.round()) : '—',
                        style: KsnText.titleMd.tabular.weight(
                          FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            analyticsPricingTip(analytics),
            style: KsnText.labelMd.variant,
          ),
          const SizedBox(height: 6),
          Text(kAnalyticsBoostInsight, style: KsnText.labelSm.variant),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: KsnButton(
                  label: 'Adjust price',
                  style: KsnButtonStyle.outlined,
                  height: 42,
                  onPressed: () {
                    final target = focusedListing;
                    if (target != null) {
                      context.push('/agent/post-listing?id=${target.listingId}');
                    } else {
                      context.go('/agent/listings');
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: KsnButton(
                  label: 'Boost listing',
                  icon: Icons.rocket_launch_outlined,
                  height: 42,
                  onPressed: () {
                    final target = focusedListing;
                    if (target != null) {
                      context.push('/agent/boost-listing?lot=${target.listingId}');
                    } else {
                      context.push('/agent/boost-listing');
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    this.warm = false,
  });

  final String label, value;
  final bool warm;

  @override
  Widget build(BuildContext context) => KsnCard(
    color: warm
        ? KsnColors.secondaryContainer.withValues(alpha: .5)
        : KsnColors.surfaceLow,
    borderColor: warm ? KsnColors.warmSand : KsnColors.outlineVariant,
    padding: const EdgeInsets.all(10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(label, style: KsnText.labelSm.variant),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: KsnText.headlineSm.tabular.colored(KsnColors.primary),
          ),
        ),
      ],
    ),
  );
}

class _FunnelRow extends StatelessWidget {
  const _FunnelRow({
    required this.label,
    required this.value,
    required this.fraction,
  });

  final String label, value;
  final double fraction;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(child: Text(label, style: KsnText.labelMd.variant)),
          const SizedBox(width: 8),
          Text(
            value,
            style: KsnText.labelMd.tabular.weight(FontWeight.w700),
          ),
        ],
      ),
      const SizedBox(height: 6),
      ClipRRect(
        borderRadius: BorderRadius.circular(KsnRadius.full),
        child: LinearProgressIndicator(
          value: fraction.clamp(0.0, 1.0).toDouble(),
          minHeight: 7,
          backgroundColor: KsnColors.surfaceContainer,
          color: KsnColors.primary,
        ),
      ),
    ],
  );
}
