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

class WorkspaceEvaluationFormScreen extends ConsumerWidget {
  const WorkspaceEvaluationFormScreen({
    super.key,
    this.evaluationId,
    this.listingId,
  });

  final String? evaluationId, listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editing = evaluationId != null && evaluationId!.trim().isNotEmpty;
    final async = ref.watch(workspaceEvaluationsProvider);
    final evaluations = async.valueOrNull ?? const <WorkspaceEvaluation>[];

    if (async.isLoading && !async.hasValue) {
      return KsnPage(
        title: editing ? 'Edit Evaluation' : 'Evaluate Property',
        onBack: () => ksnPop(context, fallback: kWorkspaceEvaluations),
        child: const SizedBox(
          height: 320,
          child: KsnLoading(label: 'Loading evaluation…'),
        ),
      );
    }
    if (async.hasError && !async.hasValue) {
      return KsnPage(
        title: editing ? 'Edit Evaluation' : 'Evaluate Property',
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

    if (editing) {
      final existing = _evaluationById(evaluations, evaluationId!);
      if (existing == null) {
        return WorkspaceMissingView(
          title: 'Edit Evaluation',
          message:
              'This evaluation could not be found. It may have been removed.',
          onBack: () => context.go(kWorkspaceEvaluations),
          onWorkspace: () => context.go(kWorkspaceRoot),
        );
      }
      return _EvaluationFormBody(
        key: ValueKey('edit-${existing.id}'),
        existing: existing,
        listing: existing.listing,
        editing: true,
      );
    }

    final listingIdValue = listingId?.trim() ?? '';
    if (listingIdValue.isEmpty) {
      return const _EvaluationPicker();
    }

    final existing = _evaluationByListing(evaluations, listingIdValue);
    if (existing != null) {
      return _EvaluationFormBody(
        key: ValueKey('evaluate-$listingIdValue'),
        existing: existing,
        listing: existing.listing,
        editing: false,
      );
    }

    final listingsAsync = ref.watch(listingsProvider);
    final listing = ref.watch(listingByIdProvider(listingIdValue));
    if (listing == null && listingsAsync.isLoading && !listingsAsync.hasValue) {
      return KsnPage(
        title: 'Evaluate Property',
        onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
        child: const SizedBox(
          height: 320,
          child: KsnLoading(label: 'Loading property…'),
        ),
      );
    }
    if (listing == null && listingsAsync.hasError && !listingsAsync.hasValue) {
      return KsnPage(
        title: 'Evaluate Property',
        onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
        child: SizedBox(
          height: 320,
          child: KsnErrorView(
            message: repositoryErrorMessage(
              listingsAsync.error,
              'Unable to load this property. Check your connection and try again.',
            ),
            onRetry: () => ref.read(listingsProvider.notifier).refresh(),
          ),
        ),
      );
    }
    if (listing == null) {
      return WorkspaceMissingView(
        title: 'Evaluate Property',
        message:
            'This property is not available in your active catalog right now.',
        onBack: () => context.go(kWorkspaceEvaluations),
        onWorkspace: () => context.go(kWorkspaceRoot),
      );
    }
    return _EvaluationFormBody(
      key: ValueKey('evaluate-${listing.id}'),
      listing: WorkspaceListingRef.fromListing(listing),
      editing: false,
    );
  }
}

WorkspaceEvaluation? _evaluationById(
  List<WorkspaceEvaluation> evaluations,
  String id,
) {
  for (final item in evaluations) {
    if (item.id == id) return item;
  }
  return null;
}

WorkspaceEvaluation? _evaluationByListing(
  List<WorkspaceEvaluation> evaluations,
  String listingId,
) {
  for (final item in evaluations) {
    if (item.listing.id == listingId) return item;
  }
  return null;
}

class _EvaluationPicker extends ConsumerWidget {
  const _EvaluationPicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listingsAsync = ref.watch(listingsProvider);
    final listings = listingsAsync.valueOrNull ?? const <Listing>[];
    final evaluations =
        ref.watch(workspaceEvaluationsProvider).valueOrNull ??
        const <WorkspaceEvaluation>[];
    final evaluatedIds = evaluations.map((e) => e.listing.id).toSet();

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
              'Explore the catalog to find a property to evaluate.',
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
          const SizedBox(height: KsnSpace.sm),
          for (var i = 0; i < listings.length; i++) ...[
            if (i > 0) const SizedBox(height: KsnSpace.md),
            _PickerRow(
              listing: listings[i],
              evaluated: evaluatedIds.contains(listings[i].id),
            ),
          ],
        ],
      );
    }

    return KsnPage(
      title: 'Evaluate Property',
      subtitle: 'Choose a property to evaluate first.',
      onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
      onRefresh: () async {
        await ref.read(listingsProvider.notifier).refresh();
        await ref.read(workspaceEvaluationsProvider.notifier).refresh();
      },
      child: body,
    );
  }
}

class _PickerRow extends StatelessWidget {
  const _PickerRow({required this.listing, required this.evaluated});

  final Listing listing;
  final bool evaluated;

  @override
  Widget build(BuildContext context) {
    final price = listing.price != null && listing.price! > 0
        ? php(listing.price!)
        : 'Price on request';
    final area = listing.areaSqm > 0
        ? sqm(listing.areaSqm.round())
        : 'Area on request';
    return KsnCard(
      key: ValueKey('evaluate-pick-${listing.id}'),
      padding: const EdgeInsets.all(12),
      onTap: () => context.push(
        workspaceListingToolRoute(kWorkspaceEvaluate, listing.id),
      ),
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
                  listing.locationLine,
                  style: KsnText.labelSm.variant,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          KsnChip(
            evaluated ? 'Update' : 'Evaluate',
            compact: true,
            selected: !evaluated,
          ),
        ],
      ),
    );
  }
}

class _EvaluationFormBody extends ConsumerStatefulWidget {
  const _EvaluationFormBody({
    super.key,
    this.existing,
    required this.listing,
    required this.editing,
  });

  final WorkspaceEvaluation? existing;
  final WorkspaceListingRef listing;
  final bool editing;

  @override
  ConsumerState<_EvaluationFormBody> createState() =>
      _EvaluationFormBodyState();
}

class _EvaluationFormBodyState extends ConsumerState<_EvaluationFormBody> {
  late final TextEditingController _remarks;
  EvaluationClassification? _classification;
  bool _saving = false, _saved = false;
  EvaluationClassification? _savedClassification;
  String? _savedId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _classification = widget.existing?.classification;
    _remarks = TextEditingController(text: widget.existing?.remarks ?? '');
  }

  @override
  void dispose() {
    _remarks.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final selected = _classification;
    if (selected == null) {
      setState(() => _error = 'Choose a classification before saving.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await ref
          .read(workspaceEvaluationsProvider.notifier)
          .save(
            listingId: widget.listing.id,
            classification: selected,
            remarks: _remarks.text,
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saved = true;
        _savedClassification = saved.classification;
        _savedId = saved.id.isNotEmpty ? saved.id : widget.existing?.id ?? '';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error is KsnActionException
            ? error.message
            : repositoryErrorMessage(
                error,
                'Unable to save this evaluation. Please try again.',
              );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.editing ? 'Edit Evaluation' : 'Evaluate Property';
    final subtitle = widget.editing
        ? 'Update your classification or personal notes.'
        : 'Organize your thoughts about this property.';
    void onBack() => ksnPop(
      context,
      fallback: widget.editing && (widget.existing?.id.isNotEmpty ?? false)
          ? workspaceEvaluationRoute(widget.existing!.id)
          : kWorkspaceRoot,
    );

    if (_saved) {
      return KsnPage(
        title: title,
        subtitle: subtitle,
        onBack: onBack,
        child: _SavedEvaluationBody(
          listing: widget.listing,
          editing: widget.editing,
          classification: _savedClassification ?? _classification,
          savedId: _savedId ?? widget.existing?.id ?? '',
          existing: widget.existing,
        ),
      );
    }

    return KsnPage(
      title: title,
      subtitle: subtitle,
      onBack: onBack,
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          KsnButton(
            key: const ValueKey('evaluation-save'),
            label: widget.editing ? 'Save Changes' : 'Save Evaluation',
            icon: Icons.save_outlined,
            onPressed: _saving ? null : _save,
          ),
          const SizedBox(height: KsnSpace.sm),
          KsnButton(
            label: 'Cancel',
            style: KsnButtonStyle.outlined,
            height: 44,
            onPressed: () => onBack(),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WorkspaceListingSummaryCard(listing: widget.listing),
          const SizedBox(height: KsnSpace.x2),
          Text(
            'How would you classify this property?',
            style: KsnText.headlineSm,
          ),
          const SizedBox(height: KsnSpace.md),
          for (final classification in EvaluationClassification.values) ...[
            WorkspaceClassificationOption(
              key: ValueKey('evaluation-class-${classification.value}'),
              classification: classification,
              selected: _classification == classification,
              onTap: () => setState(() {
                _classification = classification;
                _error = null;
              }),
            ),
            const SizedBox(height: KsnSpace.sm),
          ],
          const SizedBox(height: KsnSpace.md),
          KsnTextField(
            key: const ValueKey('evaluation-remarks'),
            label: 'Personal Remarks',
            hint:
                'What stood out to you? Add your observations, concerns, or reasons for this classification.',
            controller: _remarks,
            maxLines: 5,
          ),
          const SizedBox(height: KsnSpace.md),
          Row(
            children: [
              const Icon(
                Icons.lock_outline,
                size: 16,
                color: KsnColors.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Only you can see these notes.',
                  style: KsnText.labelSm.variant,
                ),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: KsnSpace.md),
            KsnNotice(message: _error!, tone: KsnNoticeTone.error),
          ],
        ],
      ),
    );
  }
}

class _SavedEvaluationBody extends ConsumerWidget {
  const _SavedEvaluationBody({
    required this.listing,
    required this.editing,
    required this.classification,
    required this.savedId,
    this.existing,
  });

  final WorkspaceListingRef listing;
  final bool editing;
  final EvaluationClassification? classification;
  final String savedId;
  final WorkspaceEvaluation? existing;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      WorkspaceListingSummaryCard(listing: listing),
      const SizedBox(height: KsnSpace.lg),
      KsnCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Icon(
              Icons.check_circle_outline,
              size: 36,
              color: KsnColors.primary,
            ),
            const SizedBox(height: KsnSpace.md),
            Text(
              editing ? 'Changes saved' : 'Evaluation saved',
              style: KsnText.headlineSm,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: KsnSpace.xs),
            Text(
              editing
                  ? 'Your evaluation has been updated.'
                  : 'Added to your private evaluations under ${classification?.label ?? 'your selected classification'}.',
              style: KsnText.bodyMd.variant,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
      const SizedBox(height: KsnSpace.lg),
      if (editing && savedId.isNotEmpty) ...[
        KsnButton(
          label: 'Back to Evaluation Details',
          icon: Icons.description_outlined,
          onPressed: () => context.go(workspaceEvaluationRoute(savedId)),
        ),
        const SizedBox(height: KsnSpace.sm),
      ],
      KsnButton(
        label: 'View My Property Evaluations',
        style: editing ? KsnButtonStyle.outlined : KsnButtonStyle.primary,
        icon: Icons.list_alt_outlined,
        onPressed: () => context.go(kWorkspaceEvaluations),
      ),
      const SizedBox(height: KsnSpace.sm),
      if (!editing) ...[
        KsnButton(
          label: 'Open Property Workspace',
          style: KsnButtonStyle.outlined,
          icon: Icons.workspace_premium_outlined,
          onPressed: () => context.go(kWorkspaceRoot),
        ),
        const SizedBox(height: KsnSpace.sm),
      ],
      if (editing && existing != null)
        KsnButton(
          label: 'Remove Evaluation',
          style: KsnButtonStyle.outlined,
          icon: Icons.delete_outline,
          onPressed: () =>
              confirmRemoveWorkspaceEvaluation(context, ref, existing!),
        ),
    ],
  );
}
