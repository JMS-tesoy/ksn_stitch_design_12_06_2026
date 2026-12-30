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

class WorkspaceEvaluationsScreen extends ConsumerStatefulWidget {
  const WorkspaceEvaluationsScreen({super.key});

  @override
  ConsumerState<WorkspaceEvaluationsScreen> createState() =>
      _WorkspaceEvaluationsScreenState();
}

class _WorkspaceEvaluationsScreenState
    extends ConsumerState<WorkspaceEvaluationsScreen> {
  EvaluationClassification? _filter;

  Future<void> _refresh() =>
      ref.read(workspaceEvaluationsProvider.notifier).refresh();

  void _selectAll() => setState(() => _filter = null);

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
        child: KsnLoading(label: 'Loading evaluations…'),
      );
    } else if (error != null) {
      body = SizedBox(
        height: 320,
        child: KsnErrorView(
          message: repositoryErrorMessage(
            error,
            'Unable to load your evaluations. Check your connection and try again.',
          ),
          onRetry: _refresh,
        ),
      );
    } else if (evaluations.isEmpty) {
      body = _EmptyEvaluations(onExplore: () => context.go(kBuyerHome));
    } else {
      final filtered = _filter == null
          ? evaluations
          : evaluations
                .where((item) => item.classification == _filter)
                .toList();
      final countLabel = evaluations.length == 1
          ? '1 evaluated property'
          : '${evaluations.length} evaluated properties';
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: KsnSpace.sm,
            runSpacing: KsnSpace.sm,
            children: [
              KsnChip(
                'All Properties',
                key: const ValueKey('evaluations-filter-all'),
                selected: _filter == null,
                icon: Icons.grid_view_outlined,
                compact: true,
                onTap: _selectAll,
              ),
              for (final classification in EvaluationClassification.values)
                KsnChip(
                  classification.label,
                  key: ValueKey('evaluations-filter-${classification.value}'),
                  selected: _filter == classification,
                  icon: workspaceClassIcon(classification),
                  compact: true,
                  onTap: () => setState(() => _filter = classification),
                ),
            ],
          ),
          const SizedBox(height: KsnSpace.md),
          Text(countLabel, style: KsnText.labelMd.variant),
          const SizedBox(height: KsnSpace.md),
          if (filtered.isEmpty)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                KsnNotice(
                  message: 'No properties marked ${_filter?.label ?? ''} yet.',
                ),
                const SizedBox(height: KsnSpace.md),
                KsnButton(
                  label: 'Show all properties',
                  style: KsnButtonStyle.outlined,
                  onPressed: _selectAll,
                ),
              ],
            )
          else
            for (var i = 0; i < filtered.length; i++) ...[
              if (i > 0) const SizedBox(height: KsnSpace.md),
              _EvaluationCard(evaluation: filtered[i]),
            ],
        ],
      );
    }

    return KsnPage(
      title: 'My Property Evaluations',
      subtitle: 'Keep track of the properties that matter to you.',
      onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
      onRefresh: _refresh,
      trailing: KsnIconButton(
        Icons.workspace_premium_outlined,
        onTap: () => context.go(kWorkspaceRoot),
      ),
      child: body,
    );
  }
}

class _EvaluationCard extends StatelessWidget {
  const _EvaluationCard({required this.evaluation});

  final WorkspaceEvaluation evaluation;

  @override
  Widget build(BuildContext context) {
    final listing = evaluation.listing;
    final remarks = evaluation.remarks.trim();
    final evaluatedOn = formatWorkspaceDate(
      evaluation.updatedAt ?? evaluation.createdAt,
    );
    return KsnCard(
      key: ValueKey('evaluation-card-${evaluation.listing.id}'),
      padding: const EdgeInsets.all(14),
      onTap: () => context.push(workspaceEvaluationRoute(evaluation.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  workspaceListingPrice(listing),
                  style: KsnText.titleMd.colored(KsnColors.primary).tabular,
                ),
              ),
              const SizedBox(width: 8),
              workspaceClassPill(evaluation.classification),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            workspaceListingArea(listing),
            style: KsnText.labelSm.variant.tabular,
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
            listing.locationLine.isEmpty
                ? 'Location not recorded'
                : listing.locationLine,
            style: KsnText.labelSm.variant,
          ),
          if (remarks.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: KsnColors.surfaceLow,
                borderRadius: BorderRadius.circular(KsnRadius.md),
                border: Border.all(color: KsnColors.outlineVariant),
              ),
              child: Text('"$remarks"', style: KsnText.bodyMd.variant),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Evaluated $evaluatedOn',
                  style: KsnText.labelSm.colored(KsnColors.outline),
                ),
              ),
              GestureDetector(
                key: ValueKey('evaluation-edit-${evaluation.id}'),
                onTap: () =>
                    context.push(workspaceEditEvaluationRoute(evaluation.id)),
                child: Text(
                  'Edit Evaluation',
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

class _EmptyEvaluations extends StatelessWidget {
  const _EmptyEvaluations({required this.onExplore});

  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) => KsnCard(
    padding: const EdgeInsets.all(24),
    child: Column(
      children: [
        const Icon(
          Icons.workspace_premium_outlined,
          size: 36,
          color: KsnColors.outline,
        ),
        const SizedBox(height: KsnSpace.md),
        Text(
          'No properties evaluated yet',
          style: KsnText.titleMd,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: KsnSpace.xs),
        Text(
          'Start evaluating properties to organize your preferences and discover your best options.',
          style: KsnText.bodyMd.variant,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: KsnSpace.lg),
        KsnButton(
          label: 'Explore Properties',
          icon: Icons.explore_outlined,
          onPressed: onExplore,
        ),
      ],
    ),
  );
}
