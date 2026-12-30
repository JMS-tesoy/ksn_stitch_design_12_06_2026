import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/repositories/repo_errors.dart';
import '../../../models/workspace.dart';
import '../../../router/navigation.dart';
import '../../../state/workspace_providers.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/ksn_widgets.dart';
import 'workspace_routes.dart';
import 'workspace_widgets.dart';

const _boardGroups = [
  EvaluationClassification.topChoice,
  EvaluationClassification.highPotential,
  EvaluationClassification.considering,
  EvaluationClassification.notSuitable,
];

class WorkspaceBoardScreen extends ConsumerStatefulWidget {
  const WorkspaceBoardScreen({super.key});

  @override
  ConsumerState<WorkspaceBoardScreen> createState() =>
      _WorkspaceBoardScreenState();
}

class _WorkspaceBoardScreenState extends ConsumerState<WorkspaceBoardScreen> {
  EvaluationClassification _group = EvaluationClassification.topChoice;

  Future<void> _refresh() =>
      ref.read(workspaceEvaluationsProvider.notifier).refresh();

  Future<void> _move(WorkspaceEvaluation evaluation) async {
    final target = await showKsnSheet<EvaluationClassification>(
      context,
      (sheetContext) => _MoveSheet(
        current: evaluation.classification,
        onSelected: (value) => Navigator.pop(sheetContext, value),
        onClose: () => Navigator.pop(sheetContext),
      ),
    );
    if (target == null || target == evaluation.classification) return;
    try {
      await ref
          .read(workspaceEvaluationsProvider.notifier)
          .save(
            listingId: evaluation.listing.id,
            classification: target,
            remarks: evaluation.remarks,
          );
      if (!mounted) return;
      showKsnToast(
        context,
        'Moved "${evaluation.listing.titleOrFallback}" to ${target.label}',
      );
    } catch (error) {
      if (!mounted) return;
      showKsnToast(
        context,
        error is KsnActionException
            ? error.message
            : repositoryErrorMessage(error, 'Unable to move this property.'),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(workspaceEvaluationsProvider);
    final evaluations = async.valueOrNull ?? const <WorkspaceEvaluation>[];
    final loading = async.isLoading && !async.hasValue;
    final error = async.hasValue ? null : async.error;

    Widget body;
    if (loading) {
      body = const SizedBox(
        height: 320,
        child: KsnLoading(label: 'Loading decision board…'),
      );
    } else if (error != null) {
      body = SizedBox(
        height: 320,
        child: KsnErrorView(
          message: repositoryErrorMessage(
            error,
            'Unable to load your decision board. Check your connection and try again.',
          ),
          onRetry: _refresh,
        ),
      );
    } else {
      final filtered = evaluations
          .where((item) => item.classification == _group)
          .toList();
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: KsnSpace.sm,
            runSpacing: KsnSpace.sm,
            children: [
              for (final group in _boardGroups)
                KsnChip(
                  '${group.label} (${evaluations.where((item) => item.classification == group).length})',
                  key: ValueKey('board-group-${group.value}'),
                  selected: _group == group,
                  icon: workspaceClassIcon(group),
                  compact: true,
                  onTap: () => setState(() => _group = group),
                ),
            ],
          ),
          const SizedBox(height: KsnSpace.lg),
          if (filtered.isEmpty)
            KsnNotice(message: 'No properties in ${_group.label}.')
          else
            for (var i = 0; i < filtered.length; i++) ...[
              if (i > 0) const SizedBox(height: KsnSpace.md),
              _BoardCard(
                evaluation: filtered[i],
                onMove: () => _move(filtered[i]),
              ),
            ],
        ],
      );
    }

    return KsnPage(
      title: 'My Decision Board',
      subtitle: 'Board view of My Property Evaluations',
      onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
      onRefresh: _refresh,
      trailing: KsnChip(
        'List View',
        key: const ValueKey('board-list-view'),
        icon: Icons.list_alt_outlined,
        compact: true,
        onTap: () => context.push(kWorkspaceEvaluations),
      ),
      child: body,
    );
  }
}

class _BoardCard extends StatelessWidget {
  const _BoardCard({required this.evaluation, required this.onMove});

  final WorkspaceEvaluation evaluation;
  final VoidCallback onMove;

  @override
  Widget build(BuildContext context) {
    final listing = evaluation.listing;
    final remarks = evaluation.remarks.trim();
    return KsnCard(
      key: ValueKey('board-card-${listing.id}'),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              KsnImage(
                listing.cover,
                width: 76,
                height: 76,
                radius: KsnRadius.md,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        workspaceClassPill(evaluation.classification),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            workspaceListingArea(listing),
                            style: KsnText.labelSm.variant.tabular,
                            textAlign: TextAlign.right,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      listing.titleOrFallback,
                      style: KsnText.titleMd,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${listing.locationLine.isEmpty ? 'Location not recorded' : listing.locationLine} · ${workspaceListingPrice(listing)}',
                      style: KsnText.labelSm.variant,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (remarks.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: KsnColors.surfaceLow,
                borderRadius: BorderRadius.circular(KsnRadius.md),
                border: Border.all(color: KsnColors.outlineVariant),
              ),
              child: Text('"$remarks"', style: KsnText.bodyMd.variant),
            )
          else
            Text('No personal remarks yet.', style: KsnText.labelSm.variant),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  key: ValueKey('board-move-${listing.id}'),
                  onTap: onMove,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(KsnRadius.md),
                      border: Border.all(color: KsnColors.outlineVariant),
                    ),
                    child: Row(
                      children: [
                        Text('Move to:', style: KsnText.labelMd.variant),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            evaluation.classification.label,
                            style: KsnText.labelMd,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const Icon(
                          Icons.expand_more,
                          size: 18,
                          color: KsnColors.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              GestureDetector(
                key: ValueKey('board-details-${listing.id}'),
                onTap: () =>
                    context.push(workspaceEvaluationRoute(evaluation.id)),
                child: Text(
                  'Details',
                  style: KsnText.labelMd.colored(KsnColors.primary),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MoveSheet extends StatelessWidget {
  const _MoveSheet({
    required this.current,
    required this.onSelected,
    required this.onClose,
  });

  final EvaluationClassification current;
  final ValueChanged<EvaluationClassification> onSelected;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => SafeArea(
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
              Expanded(child: Text('Move to', style: KsnText.headlineSm)),
              KsnIconButton(Icons.close, onTap: onClose),
            ],
          ),
          const SizedBox(height: KsnSpace.md),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  for (final classification
                      in EvaluationClassification.values) ...[
                    WorkspaceClassificationOption(
                      key: ValueKey(
                        'board-move-option-${classification.value}',
                      ),
                      classification: classification,
                      selected: classification == current,
                      onTap: () => onSelected(classification),
                    ),
                    const SizedBox(height: KsnSpace.sm),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
