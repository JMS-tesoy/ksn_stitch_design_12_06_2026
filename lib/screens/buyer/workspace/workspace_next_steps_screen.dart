import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/repo_errors.dart';
import '../../../models/listing.dart';
import '../../../models/workspace.dart';
import '../../../router/navigation.dart';
import '../../../state/listings_providers.dart';
import '../../../state/workspace_providers.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/ksn_widgets.dart';
import 'workspace_routes.dart';

const _nextStepsTitle = 'My Next Steps';

class WorkspaceNextStepsScreen extends ConsumerWidget {
  const WorkspaceNextStepsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(workspaceTasksProvider);
    if (async.isLoading && !async.hasValue) {
      return KsnPage(
        title: _nextStepsTitle,
        subtitle: 'Keep track of what to do next',
        onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
        child: const SizedBox(
          height: 320,
          child: KsnLoading(label: 'Loading next steps…'),
        ),
      );
    }
    if (async.hasError && !async.hasValue) {
      return KsnPage(
        title: _nextStepsTitle,
        subtitle: 'Keep track of what to do next',
        onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
        child: SizedBox(
          height: 320,
          child: KsnErrorView(
            message: repositoryErrorMessage(
              async.error,
              'Unable to load your next steps. Check your connection and try again.',
            ),
            onRetry: () => ref.read(workspaceTasksProvider.notifier).refresh(),
          ),
        ),
      );
    }
    return const _NextStepsBody();
  }
}

class _NextStepsBody extends ConsumerStatefulWidget {
  const _NextStepsBody();

  @override
  ConsumerState<_NextStepsBody> createState() => _NextStepsBodyState();
}

class _NextStepsBodyState extends ConsumerState<_NextStepsBody> {
  final _title = TextEditingController();
  final _due = TextEditingController();
  bool _showAdd = false;
  bool _saving = false;
  String? _selectedListingId;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _due.dispose();
    super.dispose();
  }

  Future<void> _refresh() => Future.wait([
    ref.read(workspaceTasksProvider.notifier).refresh(),
    ref.read(listingsProvider.notifier).refresh(),
  ]);

  void _togglePanel() {
    setState(() {
      _showAdd = !_showAdd;
      _error = null;
    });
  }

  void _changed(String _) {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  Future<void> _pickListing() async {
    final listings =
        ref.read(listingsProvider).valueOrNull ?? const <Listing>[];
    final picked = await showKsnSheet<String>(
      context,
      (sheetContext) => _TaskListingSheet(
        listings: listings,
        selectedId: _selectedListingId,
        onPick: (value) => Navigator.pop(sheetContext, value),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedListingId = picked.isEmpty ? null : picked;
      _error = null;
    });
  }

  Future<void> _saveTask() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Enter a task title before saving.');
      return;
    }
    final dueRaw = _due.text.trim();
    DateTime? dueDate;
    if (dueRaw.isNotEmpty) {
      if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(dueRaw)) {
        setState(() => _error = 'Use YYYY-MM-DD for the due date.');
        return;
      }
      dueDate = DateTime.tryParse(dueRaw);
      if (dueDate == null) {
        setState(() => _error = 'Use YYYY-MM-DD for the due date.');
        return;
      }
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(workspaceTasksProvider.notifier)
          .add(title: title, listingId: _selectedListingId, dueDate: dueDate);
      if (!mounted) return;
      _title.clear();
      _due.clear();
      setState(() {
        _saving = false;
        _showAdd = false;
        _selectedListingId = null;
      });
      showKsnToast(context, 'Task added');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error is KsnActionException
            ? error.message
            : repositoryErrorMessage(
                error,
                'Unable to add this task. Please try again.',
              );
      });
    }
  }

  Future<void> _toggleDone(WorkspaceTask task) async {
    try {
      final updated = await ref
          .read(workspaceTasksProvider.notifier)
          .setDone(task.id, !task.done);
      if (!mounted) return;
      showKsnToast(
        context,
        updated.done ? 'Task completed' : 'Task marked as not done',
      );
    } catch (error) {
      if (!mounted) return;
      showKsnToast(
        context,
        error is KsnActionException
            ? error.message
            : repositoryErrorMessage(error, 'Unable to update this task.'),
      );
    }
  }

  Future<void> _delete(WorkspaceTask task) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove this task?'),
        content: const Text('This task will be removed from your next steps.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const ValueKey('task-delete-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove Task'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(workspaceTasksProvider.notifier).delete(task.id);
      if (!mounted) return;
      showKsnToast(context, 'Task removed.');
    } catch (error) {
      if (!mounted) return;
      showKsnToast(
        context,
        error is KsnActionException
            ? error.message
            : repositoryErrorMessage(error, 'Unable to remove this task.'),
      );
    }
  }

  String _listingLabel(Listing listing) => listing.title.trim().isEmpty
      ? 'Property ${listing.id}'
      : listing.title.trim();

  String _groupLabel(WorkspaceTask task, List<Listing> catalog) {
    final saved = task.listingTitle.trim();
    if (saved.isNotEmpty) return saved;
    final listingId = task.listingId;
    if (listingId != null && listingId.isNotEmpty) {
      for (final listing in catalog) {
        if (listing.id == listingId) return _listingLabel(listing);
      }
      return 'Property';
    }
    return 'General';
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(workspaceTasksProvider);
    final tasks = async.valueOrNull ?? const <WorkspaceTask>[];
    final catalog =
        ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];
    Listing? selectedListing;
    for (final listing in catalog) {
      if (listing.id == _selectedListingId) {
        selectedListing = listing;
        break;
      }
    }
    final selectedLabel = selectedListing == null
        ? 'General (no property)'
        : _listingLabel(selectedListing);

    final total = tasks.length;
    final done = tasks.where((task) => task.done).length;
    final pct = total == 0 ? 0 : ((done * 100) / total).round();

    final groups = <String, List<WorkspaceTask>>{};
    for (final task in tasks) {
      final label = _groupLabel(task, catalog);
      groups.putIfAbsent(label, () => []).add(task);
    }

    return KsnPage(
      title: _nextStepsTitle,
      subtitle: 'Keep track of what to do next',
      onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
      onRefresh: _refresh,
      trailing: KsnChip(
        'Add Task',
        key: const ValueKey('tasks-add-toggle'),
        icon: _showAdd ? Icons.close : Icons.add,
        compact: true,
        onTap: _togglePanel,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KsnCard(
            padding: const EdgeInsets.all(KsnSpace.lg),
            color: KsnColors.primaryContainer.withValues(alpha: .30),
            borderColor: KsnColors.primary.withValues(alpha: .4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$done of $total tasks completed',
                        key: const ValueKey('tasks-progress-label'),
                        style: KsnText.titleMd.tabular,
                      ),
                    ),
                    const SizedBox(width: 8),
                    KsnPill(
                      '$pct%',
                      key: const ValueKey('tasks-progress-percent'),
                      bg: KsnColors.primary,
                      fg: KsnColors.onPrimary,
                    ),
                  ],
                ),
                const SizedBox(height: KsnSpace.sm),
                ClipRRect(
                  borderRadius: BorderRadius.circular(KsnRadius.full),
                  child: LinearProgressIndicator(
                    value: total == 0 ? 0 : done / total,
                    minHeight: 8,
                    backgroundColor: KsnColors.surfaceContainer,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      KsnColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_showAdd) ...[
            const SizedBox(height: KsnSpace.lg),
            KsnCard(
              padding: const EdgeInsets.all(KsnSpace.md),
              color: KsnColors.surfaceLow,
              borderColor: KsnColors.outlineVariant,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KsnTextField(
                    key: const ValueKey('task-title-input'),
                    hint: 'Task title (e.g., Confirm boundary pins)',
                    controller: _title,
                    onChanged: _changed,
                  ),
                  const SizedBox(height: KsnSpace.sm),
                  KsnTextField(
                    key: const ValueKey('task-due-input'),
                    hint: 'Due date (YYYY-MM-DD, optional)',
                    controller: _due,
                    onChanged: _changed,
                  ),
                  const SizedBox(height: KsnSpace.sm),
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          key: const ValueKey('task-listing-select'),
                          borderRadius: BorderRadius.circular(KsnRadius.md),
                          onTap: _pickListing,
                          child: Container(
                            height: 48,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: KsnColors.surface,
                              borderRadius: BorderRadius.circular(KsnRadius.md),
                              border: Border.all(
                                color: KsnColors.outlineVariant,
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    selectedLabel,
                                    style: KsnText.bodyMd,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.expand_more,
                                  size: 20,
                                  color: KsnColors.onSurfaceVariant,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: KsnSpace.sm),
                      KsnButton(
                        key: const ValueKey('task-save'),
                        label: _saving ? 'Saving…' : 'Save Task',
                        height: 48,
                        expand: false,
                        onPressed: _saving ? null : _saveTask,
                      ),
                    ],
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: KsnSpace.sm),
                    KsnNotice(message: _error!, tone: KsnNoticeTone.error),
                  ],
                  const SizedBox(height: KsnSpace.sm),
                  Align(
                    alignment: Alignment.centerRight,
                    child: KsnButton(
                      key: const ValueKey('task-cancel'),
                      label: 'Cancel',
                      style: KsnButtonStyle.text,
                      height: 40,
                      expand: false,
                      onPressed: _saving ? null : _togglePanel,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: KsnSpace.xl),
          if (tasks.isEmpty)
            KsnCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Icon(
                    Icons.checklist_outlined,
                    size: 36,
                    color: KsnColors.outline,
                  ),
                  const SizedBox(height: KsnSpace.md),
                  Text('No next steps yet', style: KsnText.titleMd),
                  const SizedBox(height: KsnSpace.xs),
                  Text(
                    'Add a task to keep track of calls, documents, and follow-ups.',
                    style: KsnText.bodyMd.variant,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: KsnSpace.md),
                  KsnButton(
                    key: const ValueKey('tasks-add-empty'),
                    label: 'Add Task',
                    icon: Icons.add,
                    expand: false,
                    height: 44,
                    onPressed: _togglePanel,
                  ),
                ],
              ),
            )
          else
            for (var g = 0; g < groups.length; g++) ...[
              if (g > 0) const SizedBox(height: KsnSpace.xl),
              Text(groups.keys.elementAt(g), style: KsnText.titleMd),
              const SizedBox(height: KsnSpace.sm),
              KsnCard(
                padding: EdgeInsets.zero,
                color: KsnColors.surfaceLow,
                borderColor: KsnColors.outlineVariant,
                child: Column(
                  children: [
                    for (
                      var i = 0;
                      i < groups[groups.keys.elementAt(g)]!.length;
                      i++
                    ) ...[
                      if (i > 0) const KsnDivider(),
                      _TaskRow(
                        task: groups[groups.keys.elementAt(g)]![i],
                        onToggle: () =>
                            _toggleDone(groups[groups.keys.elementAt(g)]![i]),
                        onDelete: () =>
                            _delete(groups[groups.keys.elementAt(g)]![i]),
                      ),
                    ],
                  ],
                ),
              ),
            ],
        ],
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({
    required this.task,
    required this.onToggle,
    required this.onDelete,
  });

  final WorkspaceTask task;
  final VoidCallback onToggle, onDelete;

  String get _dateLabel {
    if (task.done) {
      final completed = task.updatedAt;
      return completed != null
          ? 'Completed ${formatWorkspaceDate(completed)}'
          : 'Completed';
    }
    if (task.dueDate != null) return 'Due ${formatWorkspaceDate(task.dueDate)}';
    return 'No due date';
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: InkWell(
          key: ValueKey('task-toggle-${task.id}'),
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.all(KsnSpace.md),
            child: Row(
              children: [
                Icon(
                  task.done ? Icons.check_circle : Icons.radio_button_unchecked,
                  size: 22,
                  color: task.done ? KsnColors.primary : KsnColors.outline,
                ),
                const SizedBox(width: KsnSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title.trim(),
                        style: task.done
                            ? KsnText.bodyMd.variant.copyWith(
                                decoration: TextDecoration.lineThrough,
                              )
                            : KsnText.bodyMd,
                      ),
                      const SizedBox(height: 2),
                      Text(_dateLabel, style: KsnText.labelSm.variant),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(right: 8),
        child: KsnIconButton(
          Icons.delete_outline,
          key: ValueKey('task-delete-${task.id}'),
          size: 32,
          color: KsnColors.onSurfaceVariant,
          onTap: onDelete,
        ),
      ),
    ],
  );
}

class _TaskListingSheet extends StatelessWidget {
  const _TaskListingSheet({
    required this.listings,
    required this.selectedId,
    required this.onPick,
  });

  final List<Listing> listings;
  final String? selectedId;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const KsnSheetHandle(),
          Text('Choose a property', style: KsnText.headlineSm),
          const SizedBox(height: 4),
          Text(
            'Attach this task to a property or keep it general.',
            style: KsnText.bodyMd.variant,
          ),
          const SizedBox(height: KsnSpace.md),
          _TaskListingOption(
            key: const ValueKey('task-listing-option-general'),
            label: 'General (no property)',
            selected: selectedId == null || selectedId!.isEmpty,
            onTap: () => onPick(''),
          ),
          const SizedBox(height: KsnSpace.sm),
          for (final listing in listings) ...[
            _TaskListingOption(
              key: ValueKey('task-listing-option-${listing.id}'),
              label: listing.title.trim().isEmpty
                  ? 'Property ${listing.id}'
                  : listing.title.trim(),
              selected: selectedId == listing.id,
              onTap: () => onPick(listing.id),
            ),
            const SizedBox(height: KsnSpace.sm),
          ],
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

class _TaskListingOption extends StatelessWidget {
  const _TaskListingOption({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => KsnCard(
    padding: const EdgeInsets.all(12),
    borderColor: selected ? KsnColors.primary : KsnColors.outlineVariant,
    onTap: onTap,
    child: Row(
      children: [
        Expanded(child: Text(label, style: KsnText.titleMd)),
        if (selected)
          const Icon(Icons.check_circle, size: 20, color: KsnColors.primary),
      ],
    ),
  );
}
