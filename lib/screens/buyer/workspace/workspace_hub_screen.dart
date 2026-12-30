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

class WorkspaceHubScreen extends ConsumerStatefulWidget {
  const WorkspaceHubScreen({super.key});

  @override
  ConsumerState<WorkspaceHubScreen> createState() => _WorkspaceHubScreenState();
}

class _WorkspaceHubScreenState extends ConsumerState<WorkspaceHubScreen> {
  int _pillar = 0;

  Future<void> _refresh() => Future.wait([
    ref.read(workspaceEvaluationsProvider.notifier).refresh(),
    ref.read(workspaceChecklistsProvider.notifier).refresh(),
    ref.read(workspaceTasksProvider.notifier).refresh(),
  ]);

  @override
  Widget build(BuildContext context) {
    final evAsync = ref.watch(workspaceEvaluationsProvider);
    final checklistsAsync = ref.watch(workspaceChecklistsProvider);
    final tasksAsync = ref.watch(workspaceTasksProvider);

    final evaluations = evAsync.valueOrNull ?? const <WorkspaceEvaluation>[];
    final checklists =
        checklistsAsync.valueOrNull ?? const <WorkspaceChecklist>[];
    final tasks = tasksAsync.valueOrNull ?? const <WorkspaceTask>[];

    final loading =
        (evAsync.isLoading && !evAsync.hasValue) ||
        (checklistsAsync.isLoading && !checklistsAsync.hasValue) ||
        (tasksAsync.isLoading && !tasksAsync.hasValue);
    final error = evAsync.error ?? checklistsAsync.error ?? tasksAsync.error;

    return KsnPage(
      title: 'My Property Workspace',
      subtitle: 'Your properties, priorities, and next steps in one place.',
      onBack: () => ksnPop(context, fallback: kBuyerHome),
      onRefresh: _refresh,
      trailing: KsnIconButton(
        Icons.view_kanban_outlined,
        onTap: () => context.push(kWorkspaceBoard),
      ),
      child: loading
          ? const SizedBox(
              height: 360,
              child: KsnLoading(label: 'Loading workspace…'),
            )
          : error != null
          ? SizedBox(
              height: 360,
              child: KsnErrorView(
                message: repositoryErrorMessage(
                  error,
                  'Unable to load your workspace. Check your connection and try again.',
                ),
                onRetry: _refresh,
              ),
            )
          : _HubBody(
              pillar: _pillar,
              onPillarChanged: (value) => setState(() => _pillar = value),
              evaluations: evaluations,
              checklists: checklists,
              tasks: tasks,
            ),
    );
  }
}

class _HubBody extends StatelessWidget {
  const _HubBody({
    required this.pillar,
    required this.onPillarChanged,
    required this.evaluations,
    required this.checklists,
    required this.tasks,
  });

  final int pillar;
  final ValueChanged<int> onPillarChanged;
  final List<WorkspaceEvaluation> evaluations;
  final List<WorkspaceChecklist> checklists;
  final List<WorkspaceTask> tasks;

  @override
  Widget build(BuildContext context) {
    final topChoices = evaluations
        .where(
          (item) => item.classification == EvaluationClassification.topChoice,
        )
        .toList();
    final highPotential = evaluations
        .where(
          (item) =>
              item.classification == EvaluationClassification.highPotential,
        )
        .length;
    final itemsToVerify = [
      for (final checklist in checklists)
        for (final item in kWorkspaceChecklistItems)
          if (checklist.entryFor(item.id).state ==
              ChecklistState.needsVerification)
            (checklist: checklist, item: item),
    ];
    final isEmpty = evaluations.isEmpty && checklists.isEmpty && tasks.isEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Organize your property search, compare your options, and make confident decisions.',
          style: KsnText.bodyMd.variant,
        ),
        const SizedBox(height: KsnSpace.lg),
        KsnTabBarLite(
          tabs: const ['My Evaluations', 'Compare & Decide', 'Readiness'],
          index: pillar,
          onChanged: onPillarChanged,
        ),
        const SizedBox(height: KsnSpace.md),
        _PillarLinks(pillar: pillar),
        const SizedBox(height: KsnSpace.xl),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                label: 'Properties Evaluated',
                value: '${evaluations.length}',
                icon: Icons.fact_check_outlined,
              ),
            ),
            const SizedBox(width: KsnSpace.md),
            Expanded(
              child: _MetricCard(
                label: 'High Potential',
                value: '$highPotential',
                icon: Icons.trending_up_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: KsnSpace.md),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                label: 'Top Choices',
                value: '${topChoices.length}',
                icon: Icons.star_outline,
              ),
            ),
            const SizedBox(width: KsnSpace.md),
            Expanded(
              child: _MetricCard(
                label: 'Items to Verify',
                value: '${itemsToVerify.length}',
                icon: Icons.fact_check_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: KsnSpace.xl),
        KsnButton(
          label: 'View Evaluations',
          icon: Icons.list_alt_outlined,
          onPressed: () => context.push(kWorkspaceEvaluations),
        ),
        const SizedBox(height: KsnSpace.sm),
        KsnButton(
          label: 'Compare Properties',
          style: KsnButtonStyle.outlined,
          icon: Icons.compare_arrows,
          onPressed: () => context.push(kWorkspaceCompare),
        ),
        const SizedBox(height: KsnSpace.sm),
        KsnButton(
          label: 'Review Checklist',
          style: KsnButtonStyle.outlined,
          icon: Icons.checklist,
          onPressed: () => context.push(kWorkspaceChecklist),
        ),
        const SizedBox(height: KsnSpace.x2),
        if (isEmpty)
          _EmptyWorkspaceCard(onExplore: () => context.go(kBuyerHome))
        else ...[
          KsnSectionHeader(
            'Your Top Choices',
            action: 'Decision Board',
            onAction: () => context.push(kWorkspaceBoard),
          ),
          const SizedBox(height: KsnSpace.sm),
          if (topChoices.isEmpty)
            const KsnNotice(
              message:
                  'No top choices yet. Classify a property as Top Choice to see it here.',
            )
          else
            SizedBox(
              height: 214,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: topChoices.length,
                separatorBuilder: (_, _) => const SizedBox(width: KsnSpace.md),
                itemBuilder: (context, index) =>
                    _TopChoiceCard(evaluation: topChoices[index]),
              ),
            ),
          const SizedBox(height: KsnSpace.x2),
          KsnSectionHeader(
            'Continue Your Evaluation',
            action: 'See all (${evaluations.length})',
            onAction: () => context.push(kWorkspaceEvaluations),
          ),
          const SizedBox(height: KsnSpace.sm),
          if (evaluations.isEmpty)
            const KsnNotice(
              message:
                  'No property evaluations yet. Start with Explore Properties.',
            )
          else
            KsnCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < evaluations.length; i++) ...[
                    if (i > 0) const KsnDivider(),
                    _EvaluationRow(evaluation: evaluations[i]),
                  ],
                ],
              ),
            ),
          const SizedBox(height: KsnSpace.x2),
          KsnSectionHeader(
            'Things to Verify',
            action: 'Checklist (${checklists.length})',
            onAction: () => context.push(kWorkspaceChecklist),
          ),
          const SizedBox(height: KsnSpace.sm),
          if (itemsToVerify.isEmpty)
            const KsnNotice(
              message:
                  'Nothing is marked for verification. Open a checklist to flag items to verify.',
            )
          else
            KsnCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < itemsToVerify.length; i++) ...[
                    if (i > 0) const KsnDivider(),
                    KsnListRow(
                      icon: Icons.fact_check_outlined,
                      title: itemsToVerify[i].item.label,
                      subtitle:
                          itemsToVerify[i].checklist.listing.titleOrFallback,
                      trailing: KsnPill.sand(
                        'Needs Verification',
                        key: const ValueKey('workspace-verify-pill'),
                      ),
                      onTap: () => context.push(
                        workspaceListingToolRoute(
                          kWorkspaceChecklist,
                          itemsToVerify[i].checklist.listing.id,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: KsnSpace.x2),
          KsnSectionHeader(
            'Your Next Steps',
            action: 'All tasks',
            onAction: () => context.push(kWorkspaceNextSteps),
          ),
          const SizedBox(height: KsnSpace.sm),
          if (tasks.isEmpty)
            const KsnNotice(
              message: 'No next steps yet. Add a task to plan what to do next.',
            )
          else
            KsnCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < tasks.length && i < 4; i++) ...[
                    if (i > 0) const KsnDivider(),
                    _TaskRow(task: tasks[i]),
                  ],
                ],
              ),
            ),
        ],
        const SizedBox(height: KsnSpace.x2),
        const KsnSectionHeader('Decision Tools'),
        const SizedBox(height: KsnSpace.sm),
        const _DecisionToolsGrid(),
      ],
    );
  }
}

class _PillarLinks extends StatelessWidget {
  const _PillarLinks({required this.pillar});

  final int pillar;

  @override
  Widget build(BuildContext context) {
    final links = switch (pillar) {
      1 => const [
        ('Smart Comparison', Icons.compare_arrows, kWorkspaceCompare),
        ('Affordability', Icons.calculate_outlined, kWorkspaceAffordability),
        ('Preferences Match', Icons.tune_outlined, kWorkspacePreferences),
      ],
      2 => const [
        ('Verification Checklist', Icons.checklist, kWorkspaceChecklist),
        ('Visit Notes', Icons.edit_note_outlined, kWorkspaceVisitNotes),
        ('Agent Questions', Icons.help_outline, kWorkspaceQuestions),
        ('Location Notes', Icons.location_on_outlined, kWorkspaceLocation),
        ('My Next Steps', Icons.task_alt_outlined, kWorkspaceNextSteps),
      ],
      _ => const [
        ('All Evaluations', Icons.list_alt_outlined, kWorkspaceEvaluations),
        ('Decision Board', Icons.view_kanban_outlined, kWorkspaceBoard),
        ('Evaluate Property', Icons.fact_check_outlined, kWorkspaceEvaluate),
      ],
    };
    return Wrap(
      spacing: KsnSpace.sm,
      runSpacing: KsnSpace.sm,
      children: [
        for (final link in links)
          KsnChip(
            link.$1,
            icon: link.$2,
            compact: true,
            onTap: () => context.push(link.$3),
          ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label, value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => KsnCard(
    key: ValueKey('workspace-metric-$label'),
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label, style: KsnText.labelSm.variant, maxLines: 2),
            ),
            Icon(icon, size: 18, color: KsnColors.primary),
          ],
        ),
        const SizedBox(height: KsnSpace.sm),
        Text(value, style: KsnText.headlineMd),
      ],
    ),
  );
}

class _TopChoiceCard extends StatelessWidget {
  const _TopChoiceCard({required this.evaluation});

  final WorkspaceEvaluation evaluation;

  @override
  Widget build(BuildContext context) {
    final listing = evaluation.listing;
    final area = listing.areaSqm > 0 ? ' · ${sqm(listing.areaSqm)}' : '';
    final price = listing.pricePhp > 0
        ? php(listing.pricePhp)
        : 'Price on request';
    return SizedBox(
      width: 248,
      child: KsnCard(
        padding: EdgeInsets.zero,
        onTap: () => context.push(workspaceEvaluationRoute(evaluation.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(KsnRadius.lg),
              ),
              child: KsnImage(listing.cover, height: 88, width: 248),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KsnPill.sand('Top Choice'),
                  const SizedBox(height: 8),
                  Text(
                    listing.titleOrFallback,
                    style: KsnText.titleMd,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    listing.locationLine,
                    style: KsnText.labelSm.variant,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$price$area',
                    style: KsnText.labelMd.colored(KsnColors.primary).tabular,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EvaluationRow extends StatelessWidget {
  const _EvaluationRow({required this.evaluation});

  final WorkspaceEvaluation evaluation;

  @override
  Widget build(BuildContext context) {
    final listing = evaluation.listing;
    final price = listing.pricePhp > 0
        ? php(listing.pricePhp)
        : 'Price on request';
    final area = listing.areaSqm > 0 ? ' · ${sqm(listing.areaSqm)}' : '';
    final trailing = evaluation.remarks.trim().isEmpty ? 'Edit' : 'Update';
    return KsnListRow(
      icon: Icons.landscape_outlined,
      title: listing.titleOrFallback,
      subtitle: '$price$area · ${evaluation.classification.label}',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(trailing, style: KsnText.labelMd.colored(KsnColors.primary)),
          const Icon(Icons.chevron_right, color: KsnColors.onSurfaceVariant),
        ],
      ),
      onTap: () => context.push(workspaceEvaluationRoute(evaluation.id)),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.task});

  final WorkspaceTask task;

  @override
  Widget build(BuildContext context) {
    final parts = <String>[
      if (task.listingTitle.trim().isNotEmpty)
        task.listingTitle.trim()
      else
        'General',
      if (task.dueDate != null) 'Due ${workspaceDateKey(task.dueDate)}',
    ];
    return KsnListRow(
      icon: task.done
          ? Icons.check_circle_outline
          : Icons.radio_button_unchecked,
      title: task.title,
      subtitle: parts.join(' · '),
      onTap: () => context.push(kWorkspaceNextSteps),
    );
  }
}

class _EmptyWorkspaceCard extends StatelessWidget {
  const _EmptyWorkspaceCard({required this.onExplore});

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

class _DecisionToolsGrid extends StatelessWidget {
  const _DecisionToolsGrid();

  static const _tools = [
    ('Visit Notes', Icons.edit_note_outlined, kWorkspaceVisitNotes),
    ('Affordability', Icons.calculate_outlined, kWorkspaceAffordability),
    ('Preferences', Icons.tune_outlined, kWorkspacePreferences),
    ('Agent Questions', Icons.help_outline, kWorkspaceQuestions),
    (
      'Location & Surroundings Assessment',
      Icons.location_on_outlined,
      kWorkspaceLocation,
    ),
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = (constraints.maxWidth - KsnSpace.md) / 2;
      return Wrap(
        spacing: KsnSpace.md,
        runSpacing: KsnSpace.md,
        children: [
          for (final tool in _tools)
            SizedBox(
              width: width,
              child: KsnCard(
                padding: const EdgeInsets.all(14),
                onTap: () => context.push(tool.$3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(tool.$2, size: 22, color: KsnColors.primary),
                    const SizedBox(height: KsnSpace.md),
                    Text(
                      tool.$1,
                      style: KsnText.labelLg,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}
