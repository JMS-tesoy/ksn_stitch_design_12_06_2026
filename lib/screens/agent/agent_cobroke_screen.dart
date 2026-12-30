import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/agent_growth_copy.dart';
import '../../data/repositories/repo_errors.dart';
import '../../models/agent_growth.dart';
import '../../models/listing.dart';
import '../../router/navigation.dart';
import '../../state/agent_growth_providers.dart';
import '../../state/agent_listings_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';

Listing? _findListing(List<Listing> listings, String id) {
  for (final listing in listings) {
    if (listing.id == id) return listing;
  }
  return null;
}

class AgentCobrokeScreen extends ConsumerStatefulWidget {
  const AgentCobrokeScreen({super.key});

  @override
  ConsumerState<AgentCobrokeScreen> createState() => _AgentCobrokeScreenState();
}

class _AgentCobrokeScreenState extends ConsumerState<AgentCobrokeScreen> {
  final Set<String> _busy = {};

  Future<void> _refresh() async {
    await Future.wait([
      ref.read(agentListingsProvider.notifier).refresh(),
      ref.read(agentCobrokeProvider.notifier).refresh(),
    ]);
  }

  Future<void> _toggle(Listing listing, bool open) async {
    if (_busy.contains(listing.id)) return;
    setState(() => _busy.add(listing.id));
    try {
      await ref
          .read(agentCobrokeProvider.notifier)
          .setOpen(listing.id, open);
      if (mounted) {
        showKsnToast(
          context,
          open
              ? 'Co-broke opened for ${listing.title}'
              : 'Co-broke paused for ${listing.title}',
        );
      }
    } on KsnActionException catch (error) {
      if (mounted) showKsnToast(context, error.message);
    } catch (_) {
      if (mounted) {
        showKsnToast(
          context,
          'Unable to update co-broke. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy.remove(listing.id));
    }
  }

  Future<void> _showBriefSheet(
    Listing listing,
    CobrokeSetting setting,
  ) async {
    await showKsnSheet<void>(
      context,
      (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const KsnSheetHandle(),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'PRC-Safe Co-Broke Brief',
                        style: KsnText.labelSm.variant.weight(
                          FontWeight.w700,
                        ),
                      ),
                    ),
                    KsnIconButton(
                      Icons.close,
                      onTap: () => Navigator.of(sheetContext).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  cobrokeBriefTitle(listing),
                  style: KsnText.headlineMd,
                ),
                const SizedBox(height: 4),
                Text(
                  '${bareLocation(listing)} (${listing.id})',
                  style: KsnText.labelMd.variant,
                ),
                const SizedBox(height: 14),
                Text(
                  cobrokeBriefPriceLine(listing),
                  style: KsnText.titleMd.tabular.colored(KsnColors.primary),
                ),
                const SizedBox(height: 4),
                Text(
                  setting.splitLineLabel,
                  style: KsnText.labelMd.variant,
                ),
                const SizedBox(height: 12),
                const KsnNotice(
                  message: kCobrokeMaskedNotice,
                  icon: Icons.lock_outline,
                ),
                const SizedBox(height: 16),
                KsnButton(
                  label: 'Copy to clipboard',
                  icon: Icons.content_copy,
                  height: 44,
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: cobrokeBriefText(listing, setting)),
                    );
                    if (sheetContext.mounted) {
                      Navigator.of(sheetContext).pop();
                    }
                    if (mounted) {
                      showKsnToast(
                        context,
                        'Copied ${setting.splitRatioLabel} Co-Broke Brief for ${listing.title}',
                      );
                    }
                  },
                ),
                const SizedBox(height: 8),
                KsnButton(
                  label: 'Done',
                  style: KsnButtonStyle.outlined,
                  height: 44,
                  onPressed: () => Navigator.of(sheetContext).pop(),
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
    final listingsAsync = ref.watch(agentListingsProvider);
    final cobrokeAsync = ref.watch(agentCobrokeProvider);
    final listings = listingsAsync.valueOrNull ?? const <Listing>[];
    final state = cobrokeAsync.valueOrNull ?? CobrokeState.empty;
    final loading =
        (listingsAsync.isLoading && listingsAsync.valueOrNull == null) ||
        (cobrokeAsync.isLoading && cobrokeAsync.valueOrNull == null);
    final Object? error =
        cobrokeAsync.hasError && cobrokeAsync.valueOrNull == null
        ? cobrokeAsync.error
        : listingsAsync.hasError && listingsAsync.valueOrNull == null
        ? listingsAsync.error
        : null;

    final coBrokeListings = [
      for (final listing in listings)
        if (listing.status == 'active' || listing.status == 'paused') listing,
    ];
    var netSplit = 0.0;
    for (final listing in coBrokeListings) {
      final setting = state.settingFor(listing.id);
      if (!setting.isOpen) continue;
      final price = listing.price;
      if (price != null && price > 0) {
        netSplit += setting.advisorShareFor(price);
      }
    }
    final openCount = state.openListingCount;

    return KsnPage(
      title: 'Co-Broke & Referrals',
      subtitle: 'PRC-safe broker splits',
      trailing: const KsnPill('50/50 Split'),
      onBack: () => ksnPop(context, fallback: '/agent/dashboard'),
      onRefresh: _refresh,
      child: loading
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: KsnLoading(label: 'Loading co-broke listings…'),
            )
          : error != null
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: KsnErrorView(
                message: growthErrorMessage(error),
                onRetry: _refresh,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: KsnCard(
                        color: KsnColors.surfaceLow,
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Active co-brokes',
                              style: KsnText.labelSm.variant,
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '$openCount ${openCount == 1 ? 'Partner' : 'Partners'}',
                                style: KsnText.headlineSm.tabular.colored(
                                  KsnColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: KsnCard(
                        color: KsnColors.secondaryContainer.withValues(
                          alpha: .5,
                        ),
                        borderColor: KsnColors.warmSand,
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Est. net split',
                              style: KsnText.labelSm.variant,
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                php(netSplit.round()),
                                style: KsnText.headlineSm.tabular.colored(
                                  KsnColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Your co-broke listings',
                        style: KsnText.titleMd,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Flexible(
                      child: KsnPill(
                        'Owner info masked',
                        bg: KsnColors.surfaceContainer,
                        fg: KsnColors.onSurfaceVariant,
                        icon: Icons.lock_outline,
                        wrapLabel: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (coBrokeListings.isEmpty)
                  KsnCard(
                    color: KsnColors.surfaceLow.withValues(alpha: .5),
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.diversity_3_outlined,
                          size: 32,
                          color: KsnColors.outline,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'No listings open for co-broke yet.',
                          style: KsnText.titleMd,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Post a lot, keep it live or paused, then open it to PRC brokers here.',
                          textAlign: TextAlign.center,
                          style: KsnText.labelMd.variant,
                        ),
                        const SizedBox(height: 12),
                        KsnButton(
                          label: 'Post a lot',
                          icon: Icons.add,
                          style: KsnButtonStyle.outlined,
                          height: 42,
                          onPressed: () => context.push('/agent/post-listing'),
                        ),
                      ],
                    ),
                  )
                else
                  for (final listing in coBrokeListings)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _listingCard(listing, state.settingFor(listing.id)),
                    ),
                const SizedBox(height: 14),
                Text('Partner referrals', style: KsnText.titleMd),
                const SizedBox(height: 4),
                Text(
                  'Referred buyers from co-broke partners and the milestones they reach.',
                  style: KsnText.labelMd.variant,
                ),
                const SizedBox(height: 10),
                if (state.referrals.isEmpty)
                  KsnCard(
                    color: KsnColors.surfaceLow.withValues(alpha: .5),
                    padding: const EdgeInsets.all(18),
                    child: Text(
                      'No partner referrals yet. Open a listing to co-broke to start receiving referrals.',
                      style: KsnText.labelMd.variant,
                    ),
                  )
                else
                  for (final referral in state.referrals)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _referralCard(
                        referral,
                        _findListing(listings, referral.listingId),
                        state,
                      ),
                    ),
                const SizedBox(height: 8),
                Text(
                  'Owner contact and exact TCT details stay masked in shared briefs until a referred buyer registers and a viewing slot is confirmed. KSN operations records partner referrals.',
                  style: KsnText.labelSm.variant,
                ),
              ],
            ),
    );
  }

  Widget _listingCard(Listing listing, CobrokeSetting setting) {
    final busy = _busy.contains(listing.id);
    return KsnCard(
      color: KsnColors.surfaceLow,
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
                      '${growthListingPrice(listing)} · ${sqm(listing.areaSqm.round())}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KsnText.titleMd.tabular.colored(
                        KsnColors.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${listing.title} · ${listing.id}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KsnText.bodyMd,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      setting.splitLineLabel,
                      style: KsnText.labelSm.variant,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                label: 'Open co-broke for ${listing.title}',
                checked: setting.isOpen,
                child: InkWell(
                  borderRadius: BorderRadius.circular(KsnRadius.md),
                  onTap: busy ? null : () => _toggle(listing, !setting.isOpen),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Checkbox(
                          value: setting.isOpen,
                          onChanged: busy
                              ? null
                              : (value) => _toggle(listing, value ?? false),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                        const SizedBox(width: 2),
                        Text('Open', style: KsnText.labelSm),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: KsnButton(
                  label: 'Preview & copy',
                  icon: Icons.content_copy,
                  style: setting.isOpen
                      ? KsnButtonStyle.primary
                      : KsnButtonStyle.outlined,
                  height: 40,
                  onPressed: () => _showBriefSheet(listing, setting),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: KsnButton(
                  label: 'Flyer & QR',
                  style: KsnButtonStyle.outlined,
                  height: 40,
                  onPressed: () =>
                      context.push('/agent/flyer?lot=${listing.id}'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _referralCard(
    CobrokeReferral referral,
    Listing? listing,
    CobrokeState state,
  ) {
    final setting = state.settingFor(referral.listingId);
    final isVisitSet = referral.status == 'visit_set';
    final (bg, fg) = switch (referral.status) {
      'hold' => (KsnColors.secondaryContainer, KsnColors.onSecondaryContainer),
      'closed' => (KsnColors.primary, KsnColors.onPrimary),
      _ => (KsnColors.primaryContainer, KsnColors.onPrimaryContainer),
    };
    return KsnCard(
      color: KsnColors.surfaceLow,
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
                      referral.partnerLine,
                      style: KsnText.titleMd,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      referral.buyerLine,
                      style: KsnText.labelMd.variant,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: KsnPill(
                  referral.statusLabel,
                  bg: bg,
                  fg: fg,
                  wrapLabel: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            cobrokeReferralSplitLine(referral, listing, setting),
            style: KsnText.labelSm.variant,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (isVisitSet) ...[
                KsnButton(
                  label: 'View slot',
                  style: KsnButtonStyle.outlined,
                  height: 36,
                  expand: false,
                  onPressed: () => context.push('/agent/visits'),
                ),
                KsnButton(
                  label: 'Message broker',
                  style: KsnButtonStyle.outlined,
                  height: 36,
                  expand: false,
                  onPressed: () => context.push('/agent/inbox'),
                ),
              ] else
                KsnButton(
                  label: 'Track closing milestones',
                  style: KsnButtonStyle.outlined,
                  height: 36,
                  expand: false,
                  onPressed: () => context.push('/agent/reservations'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
