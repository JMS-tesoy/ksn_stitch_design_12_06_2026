import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../models/listing.dart';
import '../state/compare_providers.dart';
import '../theme/app_theme.dart';
import 'ksn_widgets.dart';

void toggleCompareLot(BuildContext context, WidgetRef ref, Listing lot) {
  final result = ref.read(compareIdsProvider.notifier).toggle(lot.id);
  switch (result) {
    case CompareToggleResult.added:
      final count = ref.read(compareIdsProvider).length;
      showKsnToast(
        context,
        '${lot.title} added to compare ($count of $kMaxCompare).',
      );
    case CompareToggleResult.removed:
      showKsnToast(context, '${lot.title} removed from compare.');
    case CompareToggleResult.full:
      showKsnToast(
        context,
        'Compare holds $kMaxCompare lots. Remove one to add another.',
      );
  }
}

/// Floating compare bar shown above the buyer dock and on property details
/// while at least one parcel is selected.
class CompareTray extends ConsumerWidget {
  const CompareTray({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(compareListingsProvider);
    if (selected.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: KsnColors.surface,
          borderRadius: BorderRadius.circular(KsnRadius.lg),
          border: Border.all(color: KsnColors.outlineVariant),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: .12),
              blurRadius: 14,
              offset: const Offset(0, 8),
              spreadRadius: -4,
            ),
          ],
        ),
        child: Row(
          children: [
            SizedBox(
              width: selected.length == 1 ? 30 : 30 + 18 * (selected.length - 1),
              height: 30,
              child: Stack(
                children: [
                  for (var i = 0; i < selected.length; i++)
                    Positioned(
                      left: i * 18,
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: KsnColors.surface, width: 2),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: KsnImage(selected[i].cover),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${selected.length} of $kMaxCompare selected',
                style: KsnText.labelMd,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            IconButton(
              tooltip: 'Clear comparison',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 32, height: 32),
              icon: const Icon(
                Icons.close,
                size: 18,
                color: KsnColors.onSurfaceVariant,
              ),
              onPressed: () =>
                  ref.read(compareIdsProvider.notifier).clear(),
            ),
            const SizedBox(width: 6),
            KsnButton(
              label: 'Compare',
              icon: Icons.compare_arrows,
              height: 40,
              expand: false,
              onPressed: () => context.push('/compare-lots'),
            ),
          ],
        ),
      ),
    );
  }
}
