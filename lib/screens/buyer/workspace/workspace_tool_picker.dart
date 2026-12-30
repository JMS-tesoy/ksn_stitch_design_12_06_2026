import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/repositories/repo_errors.dart';
import '../../../models/listing.dart';
import '../../../models/workspace.dart';
import '../../../router/navigation.dart';
import '../../../state/listings_providers.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/ksn_widgets.dart';
import 'workspace_routes.dart';

/// Resolves a listing for a workspace tool from its saved record first, then
/// the active catalog. Screens handle the null result with a loading, error,
/// or missing state depending on the catalog request state.
WorkspaceListingRef? workspaceResolveListing(
  WidgetRef ref,
  String listingId, {
  WorkspaceListingRef? saved,
}) {
  if (saved != null) return saved;
  final listing = ref.watch(listingByIdProvider(listingId));
  return listing == null ? null : WorkspaceListingRef.fromListing(listing);
}

class WorkspaceToolListingPicker extends ConsumerWidget {
  const WorkspaceToolListingPicker({
    super.key,
    required this.title,
    required this.subtitle,
    required this.routeBase,
    this.message = 'Choose a property to use this tool.',
  });

  final String title, subtitle, routeBase, message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listingsAsync = ref.watch(listingsProvider);
    final listings = listingsAsync.valueOrNull ?? const <Listing>[];

    final Widget body;
    if (listingsAsync.isLoading && !listingsAsync.hasValue) {
      body = const SizedBox(
        height: 320,
        child: KsnLoading(label: 'Loading properties…'),
      );
    } else if (listingsAsync.hasError && !listingsAsync.hasValue) {
      body = SizedBox(
        height: 320,
        child: KsnErrorView(
          message: repositoryErrorMessage(
            listingsAsync.error,
            'Unable to load properties. Check your connection and try again.',
          ),
          onRetry: () => ref.read(listingsProvider.notifier).refresh(),
        ),
      );
    } else if (listings.isEmpty) {
      body = KsnCard(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(
              Icons.landscape_outlined,
              size: 36,
              color: KsnColors.outline,
            ),
            const SizedBox(height: KsnSpace.md),
            Text(
              'No active properties yet',
              style: KsnText.titleMd,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: KsnSpace.xs),
            Text(
              'Explore the catalog to find a property to use in your workspace.',
              style: KsnText.bodyMd.variant,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: KsnSpace.lg),
            KsnButton(
              label: 'Explore Properties',
              icon: Icons.explore_outlined,
              onPressed: () => context.go(kBuyerHome),
            ),
          ],
        ),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Choose a property', style: KsnText.headlineSm),
          const SizedBox(height: KsnSpace.xs),
          Text(message, style: KsnText.bodyMd.variant),
          const SizedBox(height: KsnSpace.md),
          for (var i = 0; i < listings.length; i++) ...[
            if (i > 0) const SizedBox(height: KsnSpace.md),
            _ToolPickerRow(listing: listings[i], routeBase: routeBase),
          ],
        ],
      );
    }

    return KsnPage(
      title: title,
      subtitle: subtitle,
      onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
      onRefresh: () async {
        await ref.read(listingsProvider.notifier).refresh();
      },
      child: body,
    );
  }
}

class _ToolPickerRow extends StatelessWidget {
  const _ToolPickerRow({required this.listing, required this.routeBase});

  final Listing listing;
  final String routeBase;

  @override
  Widget build(BuildContext context) {
    final price = listing.price != null && listing.price! > 0
        ? php(listing.price!)
        : 'Price on request';
    final area = listing.areaSqm > 0
        ? sqm(listing.areaSqm.round())
        : 'Area on request';
    final location = [
      if ((listing.barangay ?? '').trim().isNotEmpty)
        'Brgy. ${listing.barangay}',
      listing.city,
    ].where((part) => part.trim().isNotEmpty).join(', ');
    return KsnCard(
      key: ValueKey('workspace-tool-pick-${listing.id}'),
      padding: const EdgeInsets.all(12),
      onTap: () =>
          context.push(workspaceListingToolRoute(routeBase, listing.id)),
      child: Row(
        children: [
          KsnImage(listing.cover, width: 64, height: 64, radius: KsnRadius.md),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$price · $area',
                  style: KsnText.labelMd.colored(KsnColors.primary).tabular,
                ),
                const SizedBox(height: 2),
                Text(
                  listing.title,
                  style: KsnText.titleMd,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  location.isEmpty ? 'Location not recorded' : location,
                  style: KsnText.labelSm.variant,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.chevron_right, color: KsnColors.onSurfaceVariant),
        ],
      ),
    );
  }
}
