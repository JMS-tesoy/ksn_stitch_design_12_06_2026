import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/repositories/repo_errors.dart';
import '../../../models/workspace.dart';
import '../../../state/workspace_providers.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/ksn_widgets.dart';
import 'workspace_routes.dart';

IconData workspaceClassIcon(EvaluationClassification classification) =>
    switch (classification) {
      EvaluationClassification.highPotential => Icons.trending_up_outlined,
      EvaluationClassification.considering => Icons.balance_outlined,
      EvaluationClassification.topChoice => Icons.bookmark_outline,
      EvaluationClassification.notSuitable => Icons.do_not_disturb_on_outlined,
    };

Widget workspaceClassPill(
  EvaluationClassification classification, {
  Key? key,
}) => switch (classification) {
  EvaluationClassification.topChoice => KsnPill.sand(
    classification.label,
    key: key,
  ),
  EvaluationClassification.highPotential => KsnPill(
    classification.label,
    key: key,
  ),
  EvaluationClassification.considering => KsnPill(
    classification.label,
    key: key,
    bg: KsnColors.surfaceContainer,
    fg: KsnColors.onSurface,
  ),
  EvaluationClassification.notSuitable => KsnPill(
    classification.label,
    key: key,
    bg: KsnColors.surfaceContainer,
    fg: KsnColors.onSurfaceVariant,
  ),
};

String workspaceListingPrice(WorkspaceListingRef listing) =>
    listing.pricePhp > 0 ? php(listing.pricePhp) : 'Price on request';

String workspaceListingArea(WorkspaceListingRef listing) =>
    listing.areaSqm > 0 ? sqm(listing.areaSqm) : 'Area on request';

class WorkspaceListingSummaryCard extends StatelessWidget {
  const WorkspaceListingSummaryCard({
    super.key,
    required this.listing,
    this.trailing,
  });

  final WorkspaceListingRef listing;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => KsnCard(
    padding: const EdgeInsets.all(12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        KsnImage(listing.cover, width: 84, height: 84, radius: KsnRadius.md),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${workspaceListingPrice(listing)} · ${workspaceListingArea(listing)}',
                style: KsnText.labelMd.colored(KsnColors.primary).tabular,
              ),
              const SizedBox(height: 4),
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
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    ),
  );
}

class WorkspaceClassificationOption extends StatelessWidget {
  const WorkspaceClassificationOption({
    super.key,
    required this.classification,
    required this.selected,
    this.onTap,
  });

  final EvaluationClassification classification;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: KsnMotion.state,
      curve: Curves.easeOut,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: selected
            ? KsnColors.primaryContainer.withValues(alpha: .45)
            : KsnColors.surface,
        borderRadius: BorderRadius.circular(KsnRadius.lg),
        border: Border.all(
          color: selected ? KsnColors.primary : KsnColors.outlineVariant,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            workspaceClassIcon(classification),
            size: 22,
            color: selected ? KsnColors.primary : KsnColors.onSurfaceVariant,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(classification.label, style: KsnText.titleMd),
                const SizedBox(height: 2),
                Text(
                  classification.description,
                  style: KsnText.labelSm.variant,
                ),
              ],
            ),
          ),
          if (selected) ...[
            const SizedBox(width: 8),
            const Icon(Icons.check_circle, size: 20, color: KsnColors.primary),
          ],
        ],
      ),
    ),
  );
}

Future<void> confirmRemoveWorkspaceEvaluation(
  BuildContext context,
  WidgetRef ref,
  WorkspaceEvaluation evaluation,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Remove this evaluation?'),
      content: const Text(
        'This property will be removed from your personal evaluations.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          key: const ValueKey('workspace-remove-confirm'),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Remove Evaluation'),
        ),
      ],
    ),
  );
  if (confirmed != true) return;
  try {
    await ref.read(workspaceEvaluationsProvider.notifier).delete(evaluation.id);
    if (!context.mounted) return;
    showKsnToast(context, 'Evaluation removed.');
    context.go(kWorkspaceEvaluations);
  } catch (error) {
    if (!context.mounted) return;
    showKsnToast(
      context,
      error is KsnActionException
          ? error.message
          : repositoryErrorMessage(error, 'Unable to remove this evaluation.'),
    );
  }
}

class WorkspaceMissingView extends StatelessWidget {
  const WorkspaceMissingView({
    super.key,
    required this.title,
    required this.message,
    required this.onBack,
    this.backLabel = 'Back to Evaluations',
    this.backIcon = Icons.list_alt_outlined,
    this.onWorkspace,
  });

  final String title, message;
  final VoidCallback onBack;
  final String backLabel;
  final IconData backIcon;
  final VoidCallback? onWorkspace;

  @override
  Widget build(BuildContext context) => KsnPage(
    title: title,
    onBack: onBack,
    child: Column(
      children: [
        const SizedBox(height: 40),
        KsnCard(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Icon(
                Icons.search_off_outlined,
                size: 36,
                color: KsnColors.outline,
              ),
              const SizedBox(height: KsnSpace.md),
              Text(
                message,
                style: KsnText.bodyMd.variant,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: KsnSpace.lg),
              KsnButton(label: backLabel, icon: backIcon, onPressed: onBack),
              if (onWorkspace != null) ...[
                const SizedBox(height: KsnSpace.sm),
                KsnButton(
                  label: 'Open Property Workspace',
                  style: KsnButtonStyle.outlined,
                  icon: Icons.workspace_premium_outlined,
                  onPressed: onWorkspace,
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}
