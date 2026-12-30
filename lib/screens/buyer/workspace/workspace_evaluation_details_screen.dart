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

class WorkspaceEvaluationDetailsScreen extends ConsumerWidget {
  const WorkspaceEvaluationDetailsScreen({
    super.key,
    required this.evaluationId,
  });

  final String evaluationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(workspaceEvaluationsProvider);
    final evaluations = async.valueOrNull ?? const <WorkspaceEvaluation>[];

    if (async.isLoading && !async.hasValue) {
      return KsnPage(
        title: 'Evaluation Details',
        onBack: () => ksnPop(context, fallback: kWorkspaceEvaluations),
        child: const SizedBox(
          height: 320,
          child: KsnLoading(label: 'Loading evaluation…'),
        ),
      );
    }
    if (async.hasError && !async.hasValue) {
      return KsnPage(
        title: 'Evaluation Details',
        onBack: () => ksnPop(context, fallback: kWorkspaceEvaluations),
        child: SizedBox(
          height: 320,
          child: KsnErrorView(
            message: repositoryErrorMessage(
              async.error,
              'Unable to load this evaluation. Check your connection and try again.',
            ),
            onRetry: () =>
                ref.read(workspaceEvaluationsProvider.notifier).refresh(),
          ),
        ),
      );
    }

    WorkspaceEvaluation? evaluation;
    for (final item in evaluations) {
      if (item.id == evaluationId) {
        evaluation = item;
        break;
      }
    }
    if (evaluation == null) {
      return WorkspaceMissingView(
        title: 'Evaluation Details',
        message:
            'This evaluation could not be found. It may have been removed.',
        onBack: () => context.go(kWorkspaceEvaluations),
        onWorkspace: () => context.go(kWorkspaceRoot),
      );
    }
    return _EvaluationDetailsBody(evaluation: evaluation);
  }
}

class _EvaluationDetailsBody extends ConsumerWidget {
  const _EvaluationDetailsBody({required this.evaluation});

  final WorkspaceEvaluation evaluation;

  Future<void> _changeClassification(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final selected = await showKsnSheet<EvaluationClassification>(
      context,
      (sheetContext) => _ClassificationSheet(
        current: evaluation.classification,
        onSelected: (value) => Navigator.pop(sheetContext, value),
        onClose: () => Navigator.pop(sheetContext),
      ),
    );
    if (selected == null || selected == evaluation.classification) return;
    try {
      await ref
          .read(workspaceEvaluationsProvider.notifier)
          .save(
            listingId: evaluation.listing.id,
            classification: selected,
            remarks: evaluation.remarks,
          );
      if (context.mounted) {
        showKsnToast(context, 'Classification updated to ${selected.label}.');
      }
    } catch (error) {
      if (!context.mounted) return;
      showKsnToast(
        context,
        error is KsnActionException
            ? error.message
            : repositoryErrorMessage(
                error,
                'Unable to update this classification.',
              ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listing = evaluation.listing;
    final remarks = evaluation.remarks.trim();
    final evaluatedOn = formatWorkspaceDate(
      evaluation.updatedAt ?? evaluation.createdAt,
    );
    return KsnPage(
      title: 'Evaluation Details',
      onBack: () => ksnPop(context, fallback: kWorkspaceEvaluations),
      trailing: KsnChip(
        'Edit',
        key: const ValueKey('evaluation-details-edit'),
        icon: Icons.edit_outlined,
        compact: true,
        onTap: () => context.push(workspaceEditEvaluationRoute(evaluation.id)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WorkspaceListingSummaryCard(listing: listing),
          const SizedBox(height: KsnSpace.x2),
          KsnSectionHeader('My Evaluation'),
          const SizedBox(height: KsnSpace.xs),
          Text(
            'Evaluated $evaluatedOn',
            style: KsnText.labelSm.colored(KsnColors.outline),
          ),
          const SizedBox(height: KsnSpace.md),
          KsnCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Current classification',
                        style: KsnText.labelMd.variant,
                      ),
                    ),
                    GestureDetector(
                      key: const ValueKey('evaluation-change-classification'),
                      onTap: () => _changeClassification(context, ref),
                      child: Text(
                        'Change',
                        style: KsnText.labelMd.colored(KsnColors.primary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: KsnSpace.sm),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    workspaceClassPill(evaluation.classification),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        evaluation.classification.description,
                        style: KsnText.labelSm.variant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: KsnSpace.md),
          KsnCard(
            color: KsnColors.surfaceLow,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.lock_outline,
                      size: 18,
                      color: KsnColors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('Personal remarks', style: KsnText.titleMd),
                    ),
                    const KsnPill('Private'),
                  ],
                ),
                const SizedBox(height: KsnSpace.sm),
                Text(
                  remarks.isEmpty ? 'No personal remarks added yet.' : remarks,
                  style: remarks.isEmpty
                      ? KsnText.bodyMd.variant
                      : KsnText.bodyMd,
                ),
              ],
            ),
          ),
          const SizedBox(height: KsnSpace.x2),
          KsnButton(
            label: 'Edit Evaluation',
            icon: Icons.edit_outlined,
            onPressed: () =>
                context.push(workspaceEditEvaluationRoute(evaluation.id)),
          ),
          const SizedBox(height: KsnSpace.sm),
          KsnButton(
            label: 'View Property Listing',
            style: KsnButtonStyle.outlined,
            icon: Icons.open_in_new,
            onPressed: () => context.push('/property/${listing.id}'),
          ),
          const SizedBox(height: KsnSpace.sm),
          KsnButton(
            label: 'Open Property Workspace',
            style: KsnButtonStyle.outlined,
            icon: Icons.workspace_premium_outlined,
            onPressed: () => context.go(kWorkspaceRoot),
          ),
          const SizedBox(height: KsnSpace.sm),
          KsnButton(
            label: 'Remove Evaluation',
            style: KsnButtonStyle.outlined,
            icon: Icons.delete_outline,
            onPressed: () =>
                confirmRemoveWorkspaceEvaluation(context, ref, evaluation),
          ),
        ],
      ),
    );
  }
}

class _ClassificationSheet extends StatelessWidget {
  const _ClassificationSheet({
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
              Expanded(
                child: Text('Change classification', style: KsnText.headlineSm),
              ),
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
                      key: ValueKey('details-class-${classification.value}'),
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
