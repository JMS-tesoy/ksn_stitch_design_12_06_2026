import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/listing.dart';
import '../../router/navigation.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';
import 'buyer_account.dart' show LotSummary;

/// Finds a listing in the active catalog. Historical offers and reservations can
/// point at parcels that were sold or unlisted, so callers treat null as a
/// graceful "no longer public" state instead of dropping the record.
Listing? findNegotiationListing(List<Listing> catalog, String listingId) {
  for (final lot in catalog) {
    if (lot.id == listingId) return lot;
  }
  return null;
}

/// Lot summary with a neutral fallback for listings outside the active catalog.
class NegotiationListingSummary extends StatelessWidget {
  const NegotiationListingSummary({
    super.key,
    required this.listing,
    required this.listingId,
    this.onTap,
    this.size = 64,
  });

  final Listing? listing;
  final String listingId;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final lot = listing;
    if (lot != null) {
      return LotSummary(lot: lot, onTap: onTap, size: size);
    }
    return Row(
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: KsnColors.surfaceContainer,
            borderRadius: BorderRadius.circular(KsnRadius.md),
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.landscape_outlined,
            color: KsnColors.outline,
            size: 28,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Listing no longer public',
                style: KsnText.titleMd.copyWith(fontSize: 15),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                'Reference $listingId',
                style: KsnText.labelMd.variant,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Signed-out gate used by offer and reservation screens pushed from a listing
/// detail page. Signing in returns straight to [redirectPath].
class NegotiationAuthGate extends StatelessWidget {
  const NegotiationAuthGate({
    super.key,
    required this.title,
    required this.redirectPath,
    required this.heading,
    required this.message,
    this.listing,
    this.listingId,
  });

  final String title, redirectPath, heading, message;
  final Listing? listing;
  final String? listingId;

  @override
  Widget build(BuildContext context) {
    final encoded = Uri.encodeQueryComponent(redirectPath);
    final lot = listing;
    final id = lot?.id ?? listingId;
    return KsnPage(
      title: title,
      onBack: () => ksnPop(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: KsnColors.primaryContainer,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.lock_outline,
              color: KsnColors.primary,
              size: 26,
            ),
          ),
          const SizedBox(height: 16),
          Text(heading, style: KsnText.headlineSm),
          const SizedBox(height: 8),
          Text(message, style: KsnText.bodyMd.variant),
          if (lot != null || id != null) ...[
            const SizedBox(height: 16),
            KsnCard(
              padding: const EdgeInsets.all(12),
              child: NegotiationListingSummary(
                listing: lot,
                listingId: id ?? '',
              ),
            ),
          ],
          const SizedBox(height: 24),
          KsnButton(
            label: 'Sign in',
            icon: Icons.login,
            onPressed: () => context.push(
              '/auth?mode=login&redirect=${Uri.encodeQueryComponent(redirectPath)}',
            ),
          ),
          const SizedBox(height: 8),
          KsnButton(
            label: 'Create account',
            style: KsnButtonStyle.outlined,
            onPressed: () =>
                context.push('/auth?redirect=$encoded'),
          ),
          const SizedBox(height: 4),
          Center(
            child: TextButton(
              onPressed: () => ksnPop(context),
              child: Text('Not now', style: KsnText.labelLg.variant),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dialog styling shared by the withdraw and cancel confirmations.
Future<bool> showNegotiationConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required String cancelLabel,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: KsnColors.surface,
      title: Text(title, style: KsnText.headlineSm),
      content: Text(message, style: KsnText.bodyMd.variant),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(
            cancelLabel,
            style: KsnText.labelLg.colored(KsnColors.onSurfaceVariant),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(
            confirmLabel,
            style: KsnText.labelLg.colored(KsnColors.error),
          ),
        ),
      ],
    ),
  );
  return ok == true;
}
