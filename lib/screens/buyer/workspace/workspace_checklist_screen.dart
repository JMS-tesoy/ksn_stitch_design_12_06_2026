import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/repositories/repo_errors.dart';
import '../../../models/workspace.dart';
import '../../../router/navigation.dart';
import '../../../state/listings_providers.dart';
import '../../../state/workspace_providers.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/ksn_widgets.dart';
import 'workspace_routes.dart';
import 'workspace_tool_picker.dart';
import 'workspace_widgets.dart';

const _checklistTitle = 'Property Verification Checklist';
const _checklistSubtitle =
    'Keep track of important details to review before making a property decision.';
const _checklistDisclaimer =
    'Checklist statuses represent your personal tracking only. They are not official legal verification, certification, or guarantees by KSN.';

WorkspaceChecklistItemDef? _checklistItemById(String id) {
  for (final item in kWorkspaceChecklistItems) {
    if (item.id == id) return item;
  }
  return null;
}

class WorkspaceChecklistScreen extends ConsumerWidget {
  const WorkspaceChecklistScreen({super.key, this.listingId});

  final String? listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = listingId?.trim() ?? '';
    if (id.isEmpty) {
      return const WorkspaceToolListingPicker(
        title: _checklistTitle,
        subtitle: _checklistSubtitle,
        routeBase: kWorkspaceChecklist,
        message: 'Choose a property to review its verification checklist.',
      );
    }

    final async = ref.watch(workspaceChecklistsProvider);
    if (async.isLoading && !async.hasValue) {
      return KsnPage(
        title: _checklistTitle,
        subtitle: _checklistSubtitle,
        onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
        child: const SizedBox(
          height: 320,
          child: KsnLoading(label: 'Loading checklist…'),
        ),
      );
    }
    if (async.hasError && !async.hasValue) {
      return KsnPage(
        title: _checklistTitle,
        subtitle: _checklistSubtitle,
        onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
        child: SizedBox(
          height: 320,
          child: KsnErrorView(
            message: repositoryErrorMessage(
              async.error,
              'Unable to load this checklist. Check your connection and try again.',
            ),
            onRetry: () =>
                ref.read(workspaceChecklistsProvider.notifier).refresh(),
          ),
        ),
      );
    }

    final checklists = async.valueOrNull ?? const <WorkspaceChecklist>[];
    WorkspaceChecklist? existing;
    for (final checklist in checklists) {
      if (checklist.listing.id == id) {
        existing = checklist;
        break;
      }
    }
    final listingsAsync = ref.watch(listingsProvider);
    final listing = workspaceResolveListing(ref, id, saved: existing?.listing);
    if (listing == null) {
      if (listingsAsync.isLoading && !listingsAsync.hasValue) {
        return KsnPage(
          title: _checklistTitle,
          subtitle: _checklistSubtitle,
          onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
          child: const SizedBox(
            height: 320,
            child: KsnLoading(label: 'Loading property…'),
          ),
        );
      }
      if (listingsAsync.hasError && !listingsAsync.hasValue) {
        return KsnPage(
          title: _checklistTitle,
          subtitle: _checklistSubtitle,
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
      return WorkspaceMissingView(
        title: _checklistTitle,
        message:
            'This property is not available in your active catalog right now.',
        backLabel: 'Open Property Workspace',
        backIcon: Icons.workspace_premium_outlined,
        onBack: () => context.go(kWorkspaceRoot),
      );
    }

    return _ChecklistBody(
      key: ValueKey('checklist-$id'),
      listing: listing,
      existingItems: existing?.items ?? const {},
    );
  }
}

class _ChecklistBody extends ConsumerStatefulWidget {
  const _ChecklistBody({
    super.key,
    required this.listing,
    required this.existingItems,
  });

  final WorkspaceListingRef listing;
  final Map<String, WorkspaceChecklistEntry> existingItems;

  @override
  ConsumerState<_ChecklistBody> createState() => _ChecklistBodyState();
}

class _ChecklistBodyState extends ConsumerState<_ChecklistBody> {
  late Map<String, WorkspaceChecklistEntry> _entries;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _entries = {
      for (final item in kWorkspaceChecklistItems)
        item.id:
            widget.existingItems[item.id] ?? const WorkspaceChecklistEntry(),
    };
  }

  int get _verifiedCount => kWorkspaceChecklistItems
      .where((item) => _entries[item.id]?.state == ChecklistState.verified)
      .length;

  int get _needsVerificationCount => kWorkspaceChecklistItems
      .where(
        (item) => _entries[item.id]?.state == ChecklistState.needsVerification,
      )
      .length;

  Future<void> _refresh() => Future.wait([
    ref.read(workspaceChecklistsProvider.notifier).refresh(),
    ref.read(listingsProvider.notifier).refresh(),
  ]);

  Future<void> _commit(
    Map<String, WorkspaceChecklistEntry> next, {
    required String toast,
    required Map<String, WorkspaceChecklistEntry> previous,
  }) async {
    setState(() {
      _entries = next;
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(workspaceChecklistsProvider.notifier)
          .save(listingId: widget.listing.id, items: next);
      if (!mounted) return;
      setState(() => _saving = false);
      showKsnToast(context, toast);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _entries = previous;
        _saving = false;
        _error = error is KsnActionException
            ? error.message
            : repositoryErrorMessage(
                error,
                'Unable to save this checklist. Please try again.',
              );
      });
    }
  }

  Future<void> _setState(String itemId, ChecklistState state) async {
    if (_saving) return;
    final previous = _entries;
    final entry = previous[itemId] ?? const WorkspaceChecklistEntry();
    await _commit(
      {
        ...previous,
        itemId: WorkspaceChecklistEntry(state: state, note: entry.note),
      },
      toast: 'Checklist saved.',
      previous: previous,
    );
  }

  Future<void> _editNote(String itemId) async {
    if (_saving) return;
    final item = _checklistItemById(itemId);
    if (item == null) return;
    final current = _entries[itemId] ?? const WorkspaceChecklistEntry();
    final result = await showKsnSheet<String>(
      context,
      (sheetContext) =>
          _ChecklistNoteSheet(itemLabel: item.label, initialNote: current.note),
    );
    if (result == null || !mounted) return;
    final previous = _entries;
    await _commit(
      {
        ...previous,
        itemId: WorkspaceChecklistEntry(state: current.state, note: result),
      },
      toast: result.trim().isEmpty
          ? 'Checklist note removed.'
          : 'Checklist note saved.',
      previous: previous,
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = kWorkspaceChecklistItems.length;
    final verified = _verifiedCount;
    final needsVerification = _needsVerificationCount;
    return KsnPage(
      title: _checklistTitle,
      subtitle: _checklistSubtitle,
      onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
      onRefresh: _refresh,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WorkspaceListingSummaryCard(listing: widget.listing),
          const SizedBox(height: KsnSpace.md),
          KsnCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Verification Progress',
                        style: KsnText.titleMd,
                      ),
                    ),
                    KsnPill(
                      '$verified / $total Verified',
                      key: const ValueKey('checklist-progress-label'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(KsnRadius.full),
                  child: LinearProgressIndicator(
                    value: total == 0 ? 0 : verified / total,
                    minHeight: 8,
                    backgroundColor: KsnColors.surfaceContainer,
                    color: KsnColors.primary,
                  ),
                ),
                if (needsVerification > 0) ...[
                  const SizedBox(height: 8),
                  Text(
                    '$needsVerification ${needsVerification == 1 ? 'item needs' : 'items need'} verification',
                    style: KsnText.labelSm.colored(KsnColors.secondary),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: KsnSpace.md),
          const KsnNotice(message: _checklistDisclaimer),
          if (_error != null) ...[
            const SizedBox(height: KsnSpace.md),
            KsnNotice(message: _error!, tone: KsnNoticeTone.error),
          ],
          const SizedBox(height: KsnSpace.lg),
          for (var c = 0; c < kWorkspaceChecklistCategories.length; c++) ...[
            if (c > 0) const SizedBox(height: KsnSpace.md),
            _ChecklistCategoryCard(
              category: kWorkspaceChecklistCategories[c],
              entries: _entries,
              saving: _saving,
              onStateChanged: _setState,
              onEditNote: _editNote,
            ),
          ],
          const SizedBox(height: KsnSpace.xl),
          KsnCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Need clarification from the agent?',
                  style: KsnText.titleMd,
                ),
                const SizedBox(height: 4),
                Text(
                  'Turn unverified checklist items into questions you can track or copy into chat.',
                  style: KsnText.bodyMd.variant,
                ),
                const SizedBox(height: KsnSpace.md),
                KsnButton(
                  key: const ValueKey('checklist-open-questions'),
                  label: 'Open Questions for Agent',
                  style: KsnButtonStyle.outlined,
                  icon: Icons.help_outline,
                  onPressed: () => context.push(
                    workspaceListingToolRoute(
                      kWorkspaceQuestions,
                      widget.listing.id,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChecklistCategoryCard extends StatelessWidget {
  const _ChecklistCategoryCard({
    required this.category,
    required this.entries,
    required this.saving,
    required this.onStateChanged,
    required this.onEditNote,
  });

  final WorkspaceChecklistCategory category;
  final Map<String, WorkspaceChecklistEntry> entries;
  final bool saving;
  final void Function(String itemId, ChecklistState state) onStateChanged;
  final void Function(String itemId) onEditNote;

  @override
  Widget build(BuildContext context) => KsnCard(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(category.title, style: KsnText.titleMd),
        const SizedBox(height: 4),
        for (var i = 0; i < category.items.length; i++) ...[
          if (i > 0) const KsnDivider(),
          _ChecklistItemRow(
            item: category.items[i],
            entry:
                entries[category.items[i].id] ??
                const WorkspaceChecklistEntry(),
            saving: saving,
            onStateChanged: onStateChanged,
            onEditNote: onEditNote,
          ),
        ],
      ],
    ),
  );
}

class _ChecklistItemRow extends StatelessWidget {
  const _ChecklistItemRow({
    required this.item,
    required this.entry,
    required this.saving,
    required this.onStateChanged,
    required this.onEditNote,
  });

  final WorkspaceChecklistItemDef item;
  final WorkspaceChecklistEntry entry;
  final bool saving;
  final void Function(String itemId, ChecklistState state) onStateChanged;
  final void Function(String itemId) onEditNote;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(item.label, style: KsnText.bodyLg),
              ),
            ),
            KsnIconButton(
              Icons.edit_note_outlined,
              key: ValueKey('checklist-note-${item.id}'),
              size: 32,
              color: KsnColors.onSurfaceVariant,
              onTap: saving ? null : () => onEditNote(item.id),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final state in ChecklistState.values)
              KsnChip(
                state.label,
                key: ValueKey('checklist-state-${item.id}-${state.value}'),
                compact: true,
                selected: entry.state == state,
                onTap: saving ? null : () => onStateChanged(item.id, state),
              ),
          ],
        ),
        if (entry.note.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('Note: ${entry.note.trim()}', style: KsnText.labelSm.variant),
        ],
      ],
    ),
  );
}

class _ChecklistNoteSheet extends StatefulWidget {
  const _ChecklistNoteSheet({
    required this.itemLabel,
    required this.initialNote,
  });

  final String itemLabel, initialNote;

  @override
  State<_ChecklistNoteSheet> createState() => _ChecklistNoteSheetState();
}

class _ChecklistNoteSheetState extends State<_ChecklistNoteSheet> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialNote);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      0,
      20,
      20 + MediaQuery.of(context).viewInsets.bottom,
    ),
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const KsnSheetHandle(),
          Text('Checklist Note', style: KsnText.headlineSm),
          const SizedBox(height: 4),
          Text(widget.itemLabel, style: KsnText.bodyMd.variant),
          const SizedBox(height: 12),
          KsnTextField(
            key: const ValueKey('checklist-note-input'),
            hint: 'Add a note about what to check or ask.',
            controller: _controller,
            maxLines: 4,
          ),
          const SizedBox(height: KsnSpace.md),
          KsnButton(
            key: const ValueKey('checklist-note-save'),
            label: 'Save Note',
            icon: Icons.save_outlined,
            onPressed: () => Navigator.pop(context, _controller.text.trim()),
          ),
          const SizedBox(height: KsnSpace.sm),
          KsnButton(
            label: 'Cancel',
            style: KsnButtonStyle.outlined,
            height: 44,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    ),
  );
}
