import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/repositories/repo_errors.dart';
import '../../../models/listing.dart';
import '../../../models/workspace.dart';
import '../../../router/navigation.dart';
import '../../../state/listings_providers.dart';
import '../../../state/workspace_providers.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/ksn_widgets.dart';
import 'workspace_routes.dart';
import 'workspace_widgets.dart';

const _compareCriteria = [
  'Asking Price',
  'Lot Area',
  'Price / sqm',
  'Road Accessibility',
  'Terrain',
  'Utilities',
  'Evaluation Rating',
];

String _recordedText(String? value) {
  final trimmed = value?.trim() ?? '';
  return trimmed.isEmpty ? 'Not recorded' : trimmed;
}

int _priceOf(WorkspaceEvaluation evaluation, Listing? listing) =>
    evaluation.listing.pricePhp > 0
    ? evaluation.listing.pricePhp
    : (listing?.price ?? 0);

int _areaOf(WorkspaceEvaluation evaluation, Listing? listing) =>
    evaluation.listing.areaSqm > 0
    ? evaluation.listing.areaSqm
    : (listing?.areaSqm.round() ?? 0);

String _criterionValue(
  String label,
  WorkspaceEvaluation evaluation,
  Listing? listing,
) {
  final price = _priceOf(evaluation, listing);
  final area = _areaOf(evaluation, listing);
  return switch (label) {
    'Asking Price' => price > 0 ? php(price) : 'Price on request',
    'Lot Area' => area > 0 ? sqm(area) : 'Area on request',
    'Price / sqm' =>
      price > 0 && area > 0
          ? '${php((price / area).round())} / sqm'
          : 'Not available',
    'Road Accessibility' => _recordedText(listing?.roadAccess),
    'Terrain' => _recordedText(listing?.terrain),
    'Utilities' => _recordedText(listing?.utilities),
    'Evaluation Rating' => evaluation.classification.label,
    _ => '—',
  };
}

class WorkspaceCompareScreen extends ConsumerStatefulWidget {
  const WorkspaceCompareScreen({super.key});

  @override
  ConsumerState<WorkspaceCompareScreen> createState() =>
      _WorkspaceCompareScreenState();
}

class _WorkspaceCompareScreenState
    extends ConsumerState<WorkspaceCompareScreen> {
  final List<String> _selected = [];
  bool _initialized = false;
  bool _highlight = true;

  Future<void> _refresh() async {
    await ref.read(workspaceEvaluationsProvider.notifier).refresh();
    await ref.read(listingsProvider.notifier).refresh();
  }

  Future<void> _openPicker(List<WorkspaceEvaluation> evaluations) async {
    await showKsnSheet<void>(
      context,
      (sheetContext) => _ComparePickerSheet(
        evaluations: evaluations,
        selectedIds: List.of(_selected),
        onAdd: (listingId) {
          Navigator.pop(sheetContext);
          if (!mounted) return;
          setState(() => _selected.add(listingId));
          var title = 'Property';
          for (final item in evaluations) {
            if (item.listing.id == listingId) {
              title = item.listing.titleOrFallback;
              break;
            }
          }
          showKsnToast(context, 'Added $title to comparison.');
        },
        onClose: () => Navigator.pop(sheetContext),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(workspaceEvaluationsProvider);
    final evaluations = async.valueOrNull ?? const <WorkspaceEvaluation>[];
    final loading = async.isLoading && !async.hasValue;
    final error = async.hasValue ? null : async.error;

    if (!_initialized && evaluations.isNotEmpty) {
      _initialized = true;
      _selected.addAll(evaluations.take(3).map((item) => item.listing.id));
    }
    final byId = {for (final item in evaluations) item.listing.id: item};
    _selected.removeWhere((id) => !byId.containsKey(id));
    final selected = [for (final id in _selected) byId[id]!];
    final listings = {
      for (final item in selected)
        item.listing.id: ref.watch(listingByIdProvider(item.listing.id)),
    };
    final criterionValues = <String, List<String>>{
      for (final label in _compareCriteria)
        label: [
          for (final item in selected)
            _criterionValue(label, item, listings[item.listing.id]),
        ],
    };
    final differsByLabel = {
      for (final entry in criterionValues.entries)
        entry.key: entry.value.toSet().length > 1,
    };

    Widget body;
    if (loading) {
      body = const SizedBox(
        height: 320,
        child: KsnLoading(label: 'Loading comparison…'),
      );
    } else if (error != null) {
      body = SizedBox(
        height: 320,
        child: KsnErrorView(
          message: repositoryErrorMessage(
            error,
            'Unable to load your evaluated properties. Check your connection and try again.',
          ),
          onRetry: _refresh,
        ),
      );
    } else if (selected.isEmpty) {
      body = KsnCard(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(
              Icons.compare_arrows,
              size: 36,
              color: KsnColors.outline,
            ),
            const SizedBox(height: KsnSpace.md),
            Text(
              'No properties selected',
              style: KsnText.titleMd,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: KsnSpace.xs),
            Text(
              'Add up to three evaluated properties to compare price per sqm, access, and personal ratings.',
              style: KsnText.bodyMd.variant,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: KsnSpace.lg),
            if (evaluations.isEmpty) ...[
              KsnButton(
                label: 'Evaluate a Property',
                icon: Icons.fact_check_outlined,
                onPressed: () => context.push(kWorkspaceEvaluate),
              ),
              const SizedBox(height: KsnSpace.sm),
            ],
            KsnButton(
              key: const ValueKey('compare-add-property-empty'),
              label: 'Add Property',
              style: evaluations.isEmpty
                  ? KsnButtonStyle.outlined
                  : KsnButtonStyle.primary,
              icon: Icons.add,
              onPressed: () => _openPicker(evaluations),
            ),
          ],
        ),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KsnCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                const Icon(
                  Icons.auto_awesome_outlined,
                  size: 20,
                  color: KsnColors.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Highlight Differences', style: KsnText.titleMd),
                      Text(
                        'Spot where shortlisted lots differ',
                        style: KsnText.labelSm.variant,
                      ),
                    ],
                  ),
                ),
                Switch(
                  key: const ValueKey('compare-highlight-switch'),
                  value: _highlight,
                  onChanged: (value) => setState(() => _highlight = value),
                ),
              ],
            ),
          ),
          const SizedBox(height: KsnSpace.md),
          SizedBox(
            height: 700,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: selected.length,
              separatorBuilder: (_, _) => const SizedBox(width: KsnSpace.md),
              itemBuilder: (context, index) {
                final evaluation = selected[index];
                return _CompareCard(
                  evaluation: evaluation,
                  criteria: [
                    for (final label in _compareCriteria)
                      (
                        label: label,
                        value: criterionValues[label]![index],
                        differs: differsByLabel[label] ?? false,
                      ),
                  ],
                  highlight: _highlight,
                  onRemove: () =>
                      setState(() => _selected.remove(evaluation.listing.id)),
                );
              },
            ),
          ),
        ],
      );
    }

    return KsnPage(
      title: 'Compare Properties',
      subtitle: 'Select up to 3 candidates side by side',
      onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
      onRefresh: _refresh,
      trailing: KsnChip(
        'Add Property',
        key: const ValueKey('compare-add-property'),
        icon: Icons.add,
        compact: true,
        onTap: () => _openPicker(evaluations),
      ),
      child: body,
    );
  }
}

class _CompareCard extends StatelessWidget {
  const _CompareCard({
    required this.evaluation,
    required this.criteria,
    required this.highlight,
    required this.onRemove,
  });

  final WorkspaceEvaluation evaluation;
  final List<({String label, String value, bool differs})> criteria;
  final bool highlight;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final listing = evaluation.listing;
    return SizedBox(
      width: 288,
      child: KsnCard(
        key: ValueKey('compare-card-${listing.id}'),
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                KsnImage(listing.cover, width: 288, height: 136),
                Positioned(
                  top: 8,
                  right: 8,
                  child: KsnIconButton(
                    Icons.close,
                    key: ValueKey('compare-remove-${listing.id}'),
                    filled: true,
                    size: 32,
                    onTap: onRemove,
                  ),
                ),
              ],
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    workspaceClassPill(evaluation.classification),
                    const SizedBox(height: 8),
                    Text(
                      listing.titleOrFallback,
                      style: KsnText.titleMd,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      listing.locationLine.isEmpty
                          ? 'Location not recorded'
                          : listing.locationLine,
                      style: KsnText.labelSm.variant,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    for (final row in criteria)
                      Container(
                        key: ValueKey('compare-row-${listing.id}-${row.label}'),
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: highlight && row.differs
                              ? KsnColors.secondaryContainer.withValues(
                                  alpha: .45,
                                )
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(KsnRadius.sm),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(row.label, style: KsnText.labelSm.variant),
                            Text(
                              row.value,
                              style: KsnText.labelMd,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    const Spacer(),
                    KsnButton(
                      label: 'View Property Details',
                      style: KsnButtonStyle.outlined,
                      icon: Icons.open_in_new,
                      height: 40,
                      onPressed: () => context.push('/property/${listing.id}'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ComparePickerSheet extends StatelessWidget {
  const _ComparePickerSheet({
    required this.evaluations,
    required this.selectedIds,
    required this.onAdd,
    required this.onClose,
  });

  final List<WorkspaceEvaluation> evaluations;
  final List<String> selectedIds;
  final ValueChanged<String> onAdd;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final remaining = evaluations
        .where((item) => !selectedIds.contains(item.listing.id))
        .toList();
    final atLimit = selectedIds.length >= 3;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const KsnSheetHandle(),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Add Property to Compare',
                    style: KsnText.headlineSm,
                  ),
                ),
                KsnIconButton(Icons.close, onTap: onClose),
              ],
            ),
            const SizedBox(height: KsnSpace.md),
            if (atLimit)
              const KsnNotice(
                message:
                    'You already have 3 properties selected. Remove one card first to add another.',
              )
            else if (remaining.isEmpty)
              KsnNotice(
                message: evaluations.isEmpty
                    ? 'No evaluated properties yet. Evaluate a property first.'
                    : 'All evaluated properties are already in your comparison.',
              )
            else
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (final evaluation in remaining)
                        Padding(
                          padding: const EdgeInsets.only(bottom: KsnSpace.sm),
                          child: KsnCard(
                            key: ValueKey(
                              'compare-add-${evaluation.listing.id}',
                            ),
                            padding: const EdgeInsets.all(10),
                            onTap: () => onAdd(evaluation.listing.id),
                            child: Row(
                              children: [
                                KsnImage(
                                  evaluation.listing.cover,
                                  width: 56,
                                  height: 56,
                                  radius: KsnRadius.md,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        evaluation.listing.titleOrFallback,
                                        style: KsnText.titleMd,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        '${workspaceListingPrice(evaluation.listing)} · ${workspaceListingArea(evaluation.listing)}',
                                        style: KsnText.labelSm.variant.tabular,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.add_circle_outline,
                                  color: KsnColors.primary,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
