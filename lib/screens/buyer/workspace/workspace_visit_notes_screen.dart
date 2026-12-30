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

const _visitTitle = 'My Visit Notes';
const _visitSubtitle =
    'Capture what stood out, what concerns you, and what to ask next.';

class WorkspaceVisitNotesScreen extends ConsumerWidget {
  const WorkspaceVisitNotesScreen({super.key, this.listingId});

  final String? listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = listingId?.trim() ?? '';
    if (id.isEmpty) {
      return const WorkspaceToolListingPicker(
        title: _visitTitle,
        subtitle: _visitSubtitle,
        routeBase: kWorkspaceVisitNotes,
        message: 'Choose a property to review or add visit notes.',
      );
    }

    final async = ref.watch(workspaceVisitNotesProvider);
    if (async.isLoading && !async.hasValue) {
      return KsnPage(
        title: _visitTitle,
        subtitle: _visitSubtitle,
        onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
        child: const SizedBox(
          height: 320,
          child: KsnLoading(label: 'Loading visit notes…'),
        ),
      );
    }
    if (async.hasError && !async.hasValue) {
      return KsnPage(
        title: _visitTitle,
        subtitle: _visitSubtitle,
        onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
        child: SizedBox(
          height: 320,
          child: KsnErrorView(
            message: repositoryErrorMessage(
              async.error,
              'Unable to load your visit notes. Check your connection and try again.',
            ),
            onRetry: () =>
                ref.read(workspaceVisitNotesProvider.notifier).refresh(),
          ),
        ),
      );
    }

    final notes = async.valueOrNull ?? const <WorkspaceVisitNote>[];
    WorkspaceListingRef? saved;
    for (final note in notes) {
      if (note.listing.id == id) {
        saved = note.listing;
        break;
      }
    }
    final listingsAsync = ref.watch(listingsProvider);
    final listing = workspaceResolveListing(ref, id, saved: saved);
    if (listing == null) {
      if (listingsAsync.isLoading && !listingsAsync.hasValue) {
        return KsnPage(
          title: _visitTitle,
          subtitle: _visitSubtitle,
          onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
          child: const SizedBox(
            height: 320,
            child: KsnLoading(label: 'Loading property…'),
          ),
        );
      }
      if (listingsAsync.hasError && !listingsAsync.hasValue) {
        return KsnPage(
          title: _visitTitle,
          subtitle: _visitSubtitle,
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
        title: _visitTitle,
        message:
            'This property is not available in your active catalog right now.',
        backLabel: 'Open Property Workspace',
        backIcon: Icons.workspace_premium_outlined,
        onBack: () => context.go(kWorkspaceRoot),
      );
    }

    return _VisitNotesBody(key: ValueKey('visit-notes-$id'), listing: listing);
  }
}

class _VisitNotesBody extends ConsumerStatefulWidget {
  const _VisitNotesBody({super.key, required this.listing});

  final WorkspaceListingRef listing;

  @override
  ConsumerState<_VisitNotesBody> createState() => _VisitNotesBodyState();
}

class _VisitNotesBodyState extends ConsumerState<_VisitNotesBody> {
  String? _selectedId;

  Future<void> _refresh() => Future.wait([
    ref.read(workspaceVisitNotesProvider.notifier).refresh(),
    ref.read(listingsProvider.notifier).refresh(),
  ]);

  Future<void> _openEditor([WorkspaceVisitNote? existing]) async {
    final saved = await showKsnSheet<WorkspaceVisitNote>(
      context,
      (sheetContext) => _VisitNoteEditorSheet(
        listing: widget.listing,
        existing: existing,
        onSave: (draft) =>
            ref.read(workspaceVisitNotesProvider.notifier).save(draft),
      ),
    );
    if (saved == null || !mounted) return;
    setState(() => _selectedId = saved.id);
    showKsnToast(
      context,
      existing == null ? 'Visit note added' : 'Visit notes updated',
    );
  }

  Future<void> _deleteNote(WorkspaceVisitNote note) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove these visit notes?'),
        content: const Text(
          'This visit note will be removed from your workspace.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const ValueKey('visit-delete-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove Note'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(workspaceVisitNotesProvider.notifier).delete(note.id);
      if (!mounted) return;
      setState(() => _selectedId = null);
      showKsnToast(context, 'Visit note removed.');
    } catch (error) {
      if (!mounted) return;
      showKsnToast(
        context,
        error is KsnActionException
            ? error.message
            : repositoryErrorMessage(
                error,
                'Unable to remove these visit notes.',
              ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(workspaceVisitNotesProvider);
    final all = async.valueOrNull ?? const <WorkspaceVisitNote>[];
    final notes = [
      for (final note in all)
        if (note.listing.id == widget.listing.id) note,
    ];
    WorkspaceVisitNote? selected;
    for (final note in notes) {
      if (note.id == _selectedId) {
        selected = note;
        break;
      }
    }
    selected ??= notes.isEmpty ? null : notes.first;

    return KsnPage(
      title: _visitTitle,
      subtitle: _visitSubtitle,
      onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
      onRefresh: _refresh,
      trailing: KsnChip(
        'Add Note',
        key: const ValueKey('visit-add-note'),
        icon: Icons.add,
        compact: true,
        onTap: () => _openEditor(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WorkspaceListingSummaryCard(listing: widget.listing),
          const SizedBox(height: KsnSpace.md),
          if (selected == null)
            KsnCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Icon(
                    Icons.edit_note_outlined,
                    size: 36,
                    color: KsnColors.outline,
                  ),
                  const SizedBox(height: KsnSpace.md),
                  Text('No visit notes yet', style: KsnText.titleMd),
                  const SizedBox(height: KsnSpace.xs),
                  Text(
                    'Add notes after a site tour or drive-by so you can compare your impressions later.',
                    style: KsnText.bodyMd.variant,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: KsnSpace.lg),
                  KsnButton(
                    key: const ValueKey('visit-add-empty'),
                    label: 'Add Visit Note',
                    icon: Icons.add,
                    onPressed: () => _openEditor(),
                  ),
                ],
              ),
            )
          else ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 0; i < notes.length; i++) ...[
                    if (i > 0) const SizedBox(width: KsnSpace.sm),
                    KsnChip(
                      notes[i].visitDate == null
                          ? 'Undated visit'
                          : formatWorkspaceDate(notes[i].visitDate),
                      key: ValueKey('visit-tab-${notes[i].id}'),
                      compact: true,
                      selected: notes[i].id == selected.id,
                      onTap: () => setState(() => _selectedId = notes[i].id),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: KsnSpace.md),
            KsnCard(
              key: ValueKey('visit-banner-${selected.id}'),
              padding: const EdgeInsets.all(14),
              color: KsnColors.secondaryContainer.withValues(alpha: .45),
              borderColor: KsnColors.secondaryContainer,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 20,
                    color: KsnColors.secondary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Visit Date: ${formatWorkspaceDate(selected.visitDate)}',
                          style: KsnText.titleMd,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          selected.summary.trim().isEmpty
                              ? 'No visit summary added.'
                              : selected.summary.trim(),
                          style: KsnText.bodyMd.variant,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: KsnSpace.md),
            _NoteSectionCard(
              key: ValueKey('visit-section-liked-${selected.id}'),
              icon: Icons.thumb_up_alt_outlined,
              title: 'What I Liked',
              body: selected.liked,
            ),
            const SizedBox(height: KsnSpace.md),
            _NoteSectionCard(
              key: ValueKey('visit-section-concerns-${selected.id}'),
              icon: Icons.warning_amber_outlined,
              title: 'What Concerns Me',
              body: selected.concerns,
            ),
            const SizedBox(height: KsnSpace.md),
            _NoteSectionCard(
              key: ValueKey('visit-section-questions-${selected.id}'),
              icon: Icons.help_outline,
              title: 'Questions to Ask',
              body: selected.questions,
              action: GestureDetector(
                key: const ValueKey('visit-open-questions'),
                onTap: () => context.push(
                  workspaceListingToolRoute(
                    kWorkspaceQuestions,
                    widget.listing.id,
                  ),
                ),
                child: Text(
                  'Open list',
                  style: KsnText.labelMd.colored(KsnColors.primary),
                ),
              ),
            ),
            const SizedBox(height: KsnSpace.md),
            _NoteSectionCard(
              key: ValueKey('visit-section-notes-${selected.id}'),
              icon: Icons.notes_outlined,
              title: 'Additional Notes',
              body: selected.notes,
            ),
            const SizedBox(height: KsnSpace.lg),
            KsnButton(
              key: const ValueKey('visit-edit-notes'),
              label: 'Edit Notes',
              icon: Icons.edit_outlined,
              onPressed: () => _openEditor(selected),
            ),
            const SizedBox(height: KsnSpace.sm),
            KsnButton(
              key: const ValueKey('visit-delete-note'),
              label: 'Delete Note',
              style: KsnButtonStyle.outlined,
              height: 44,
              icon: Icons.delete_outline,
              onPressed: () => _deleteNote(selected!),
            ),
          ],
        ],
      ),
    );
  }
}

class _NoteSectionCard extends StatelessWidget {
  const _NoteSectionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });

  final IconData icon;
  final String title, body;
  final Widget? action;

  @override
  Widget build(BuildContext context) => KsnCard(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 20, color: KsnColors.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: KsnText.titleMd)),
            ?action,
          ],
        ),
        const SizedBox(height: 8),
        Text(
          body.trim().isEmpty ? 'Nothing recorded yet.' : body.trim(),
          style: body.trim().isEmpty ? KsnText.bodyMd.variant : KsnText.bodyMd,
        ),
      ],
    ),
  );
}

class _VisitNoteEditorSheet extends StatefulWidget {
  const _VisitNoteEditorSheet({
    required this.listing,
    required this.existing,
    required this.onSave,
  });

  final WorkspaceListingRef listing;
  final WorkspaceVisitNote? existing;
  final Future<WorkspaceVisitNote> Function(WorkspaceVisitNote note) onSave;

  @override
  State<_VisitNoteEditorSheet> createState() => _VisitNoteEditorSheetState();
}

class _VisitNoteEditorSheetState extends State<_VisitNoteEditorSheet> {
  late final TextEditingController _date,
      _summary,
      _liked,
      _concerns,
      _questions,
      _notes;
  bool _saving = false;
  String? _dateError, _formError;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _date = TextEditingController(text: workspaceDateKey(existing?.visitDate));
    _summary = TextEditingController(text: existing?.summary ?? '');
    _liked = TextEditingController(text: existing?.liked ?? '');
    _concerns = TextEditingController(text: existing?.concerns ?? '');
    _questions = TextEditingController(text: existing?.questions ?? '');
    _notes = TextEditingController(text: existing?.notes ?? '');
  }

  @override
  void dispose() {
    _date.dispose();
    _summary.dispose();
    _liked.dispose();
    _concerns.dispose();
    _questions.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final rawDate = _date.text.trim();
    DateTime? visitDate;
    String? dateError;
    if (rawDate.isNotEmpty) {
      final pattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');
      visitDate = pattern.hasMatch(rawDate) ? DateTime.tryParse(rawDate) : null;
      if (visitDate == null) {
        dateError = 'Use YYYY-MM-DD for the visit date.';
      }
    }
    if (dateError != null) {
      setState(() {
        _dateError = dateError;
        _formError = null;
      });
      return;
    }
    final hasContent = [
      _summary.text,
      _liked.text,
      _concerns.text,
      _questions.text,
      _notes.text,
    ].any((value) => value.trim().isNotEmpty);
    if (!hasContent) {
      setState(() {
        _dateError = null;
        _formError = 'Add a summary or note before saving this visit.';
      });
      return;
    }
    setState(() {
      _saving = true;
      _dateError = null;
      _formError = null;
    });
    try {
      final saved = await widget.onSave(
        WorkspaceVisitNote(
          id: widget.existing?.id ?? '',
          listing: widget.listing,
          visitDate: visitDate,
          summary: _summary.text.trim(),
          liked: _liked.text.trim(),
          concerns: _concerns.text.trim(),
          questions: _questions.text.trim(),
          notes: _notes.text.trim(),
        ),
      );
      if (!mounted) return;
      Navigator.pop(context, saved);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _formError = error is KsnActionException
            ? error.message
            : repositoryErrorMessage(
                error,
                'Unable to save your visit notes. Please try again.',
              );
      });
    }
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
          Text(
            widget.existing == null ? 'Add Visit Note' : 'Edit Visit Notes',
            style: KsnText.headlineSm,
          ),
          const SizedBox(height: 4),
          Text(widget.listing.titleOrFallback, style: KsnText.bodyMd.variant),
          const SizedBox(height: KsnSpace.md),
          KsnTextField(
            key: const ValueKey('visit-date-input'),
            label: 'Visit Date',
            hint: 'YYYY-MM-DD',
            icon: Icons.calendar_today_outlined,
            controller: _date,
            keyboardType: TextInputType.datetime,
            errorText: _dateError,
          ),
          const SizedBox(height: KsnSpace.md),
          KsnTextField(
            key: const ValueKey('visit-summary-input'),
            label: 'Visit Summary',
            hint: 'Short summary of the visit',
            controller: _summary,
            maxLines: 2,
          ),
          const SizedBox(height: KsnSpace.md),
          KsnTextField(
            key: const ValueKey('visit-liked-input'),
            label: 'What I Liked',
            hint: 'Highlights, views, or features that stood out',
            controller: _liked,
            maxLines: 3,
          ),
          const SizedBox(height: KsnSpace.md),
          KsnTextField(
            key: const ValueKey('visit-concerns-input'),
            label: 'What Concerns Me',
            hint: 'Anything that needs checking or could be a dealbreaker',
            controller: _concerns,
            maxLines: 3,
          ),
          const SizedBox(height: KsnSpace.md),
          KsnTextField(
            key: const ValueKey('visit-questions-input'),
            label: 'Questions to Ask',
            hint: 'Follow-up questions for the agent',
            controller: _questions,
            maxLines: 3,
          ),
          const SizedBox(height: KsnSpace.md),
          KsnTextField(
            key: const ValueKey('visit-notes-input'),
            label: 'Additional Notes',
            hint: 'Other observations from the visit',
            controller: _notes,
            maxLines: 3,
          ),
          if (_formError != null) ...[
            const SizedBox(height: KsnSpace.md),
            KsnNotice(message: _formError!, tone: KsnNoticeTone.error),
          ],
          const SizedBox(height: KsnSpace.md),
          KsnButton(
            key: const ValueKey('visit-save-note'),
            label: widget.existing == null ? 'Save Visit Note' : 'Save Notes',
            icon: Icons.save_outlined,
            onPressed: _saving ? null : _save,
          ),
          const SizedBox(height: KsnSpace.sm),
          KsnButton(
            label: 'Cancel',
            style: KsnButtonStyle.outlined,
            height: 44,
            onPressed: _saving ? null : () => Navigator.pop(context),
          ),
        ],
      ),
    ),
  );
}
