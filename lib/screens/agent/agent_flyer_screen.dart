import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../data/agent_growth_copy.dart';
import '../../data/repositories/repo_errors.dart';
import '../../models/listing.dart';
import '../../router/navigation.dart';
import '../../state/agent_listings_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';

Listing? _findListing(List<Listing> listings, String id) {
  for (final listing in listings) {
    if (listing.id == id) return listing;
  }
  return null;
}

class AgentFlyerScreen extends ConsumerStatefulWidget {
  const AgentFlyerScreen({super.key, this.lotId = ''});
  final String lotId;

  @override
  ConsumerState<AgentFlyerScreen> createState() => _AgentFlyerScreenState();
}

class _AgentFlyerScreenState extends ConsumerState<AgentFlyerScreen> {
  late String _selectedId = widget.lotId.trim();

  Future<void> _copy(BuildContext context, String text, String toast) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) showKsnToast(context, toast);
  }

  @override
  Widget build(BuildContext context) {
    final listingsAsync = ref.watch(agentListingsProvider);
    final listings = listingsAsync.valueOrNull ?? const <Listing>[];
    final activeListings = [
      for (final listing in listings)
        if (listing.status == 'active') listing,
    ];
    final loading = listingsAsync.isLoading && listingsAsync.valueOrNull == null;
    final error = listingsAsync.hasError && listingsAsync.valueOrNull == null
        ? listingsAsync.error
        : null;

    final picked = _findListing(activeListings, _selectedId);
    final selected = picked ??
        _findListing(activeListings, widget.lotId.trim()) ??
        (activeListings.isEmpty ? null : activeListings.first);
    final resolvedId = selected?.id ?? '';

    return KsnPage(
      title: 'Flyer & Share Kit',
      subtitle: 'Ready for FB, Viber & signboards',
      trailing: GestureDetector(
        onTap: () => context.push('/agent/co-broke'),
        child: const KsnPill('Co-Broke'),
      ),
      onBack: () => ksnPop(context, fallback: '/agent/dashboard'),
      onRefresh: () => ref.read(agentListingsProvider.notifier).refresh(),
      child: loading
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: KsnLoading(label: 'Loading share kit…'),
            )
          : error != null
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: KsnErrorView(
                message: growthErrorMessage(error),
                onRetry: () =>
                    ref.read(agentListingsProvider.notifier).refresh(),
              ),
            )
          : activeListings.isEmpty || selected == null
          ? Column(
              children: [
                const KsnEmptyView(
                  message:
                      'No live listings yet. Publish a lot to create its flyer and QR signboard.',
                  icon: Icons.qr_code_2,
                ),
                KsnButton(
                  label: 'Post a lot',
                  icon: Icons.add,
                  style: KsnButtonStyle.outlined,
                  height: 44,
                  onPressed: () => context.push('/agent/post-listing'),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var i = 0; i < activeListings.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        KsnChip(
                          flyerChipLabel(activeListings[i]),
                          selected: activeListings[i].id == resolvedId,
                          onTap: () => setState(
                            () => _selectedId = activeListings[i].id,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _specCard(selected),
                const SizedBox(height: 16),
                _postCopyCard(selected),
                const SizedBox(height: 16),
                _qrCard(selected),
                const SizedBox(height: 14),
                Text(
                  'The QR code and lot link open the public listing page with the current price, map pin, and title status.',
                  style: KsnText.labelSm.variant,
                ),
              ],
            ),
    );
  }

  Widget _specCard(Listing listing) => KsnCard(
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
            height: 176,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                KsnImage(listing.cover),
                Positioned(
                  left: 12,
                  top: 12,
                  right: 12,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: KsnPill(
                      flyerTitlePill(listing),
                      bg: KsnColors.primaryContainer,
                      fg: KsnColors.onPrimaryContainer,
                      icon: listing.isVerified ? Icons.verified : null,
                      wrapLabel: true,
                    ),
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
              Text(
                flyerSpecLine(listing),
                style: KsnText.headlineSm.tabular.colored(KsnColors.primary),
              ),
              const SizedBox(height: 4),
              Text(flyerLocationLine(listing), style: KsnText.titleMd),
              const SizedBox(height: 2),
              Text(
                flyerMetaLine(listing),
                style: KsnText.labelSm.variant,
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _postCopyCard(Listing listing) {
    final post = flyerPostText(listing);
    return KsnCard(
      color: KsnColors.surfaceLow,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'FB & Viber Post Copy',
                  style: KsnText.titleMd,
                ),
              ),
              const SizedBox(width: 8),
              Text('Ready to paste', style: KsnText.labelSm.variant),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: KsnColors.surface,
              borderRadius: BorderRadius.circular(KsnRadius.md),
              border: Border.all(color: KsnColors.outlineVariant),
            ),
            child: Text(post, style: KsnText.bodyMd.variant),
          ),
          const SizedBox(height: 12),
          KsnButton(
            label: 'Copy FB / Viber post',
            icon: Icons.content_copy,
            height: 44,
            onPressed: () => _copy(
              context,
              post,
              'Copied formatted FB & Viber post copy',
            ),
          ),
        ],
      ),
    );
  }

  Widget _qrCard(Listing listing) {
    final url = listingPublicUrl(listing);
    return KsnCard(
      color: KsnColors.surfaceLow,
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('On-site QR signboard', style: KsnText.titleMd),
                const SizedBox(height: 2),
                Text(
                  'Scan for price, map pin & TCT status',
                  style: KsnText.labelSm.variant,
                ),
                const SizedBox(height: 10),
                KsnButton(
                  label: 'Copy lot link',
                  style: KsnButtonStyle.tonal,
                  height: 36,
                  expand: false,
                  onPressed: () =>
                      _copy(context, url, 'Copied lot QR link to clipboard'),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 80,
            height: 80,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: KsnColors.surface,
              borderRadius: BorderRadius.circular(KsnRadius.md),
              border: Border.all(color: KsnColors.outlineVariant),
            ),
            child: QrImageView(
              data: url,
              version: QrVersions.auto,
              size: 68,
              padding: EdgeInsets.zero,
              backgroundColor: KsnColors.surface,
              eyeStyle: const QrEyeStyle(
                eyeShape: QrEyeShape.square,
                color: KsnColors.onSurface,
              ),
              dataModuleStyle: const QrDataModuleStyle(
                dataModuleShape: QrDataModuleShape.square,
                color: KsnColors.onSurface,
              ),
              semanticsLabel: 'QR code for ${listing.title}',
            ),
          ),
        ],
      ),
    );
  }
}
