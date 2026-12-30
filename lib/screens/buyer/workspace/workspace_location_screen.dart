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

const _locationTitle = 'Location & Surroundings';

class WorkspaceLocationScreen extends ConsumerWidget {
  const WorkspaceLocationScreen({super.key, this.listingId});

  final String? listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = listingId?.trim() ?? '';
    if (id.isEmpty) {
      return const WorkspaceToolListingPicker(
        title: _locationTitle,
        subtitle: 'Assess the surroundings and record private location notes',
        routeBase: kWorkspaceLocation,
        message: 'Choose a property to assess its location and surroundings.',
      );
    }

    final async = ref.watch(workspaceLocationNotesProvider);
    if (async.isLoading && !async.hasValue) {
      return KsnPage(
        title: _locationTitle,
        subtitle: 'Personal surroundings assessment',
        onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
        child: const SizedBox(
          height: 320,
          child: KsnLoading(label: 'Loading location notes…'),
        ),
      );
    }
    if (async.hasError && !async.hasValue) {
      return KsnPage(
        title: _locationTitle,
        subtitle: 'Personal surroundings assessment',
        onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
        child: SizedBox(
          height: 320,
          child: KsnErrorView(
            message: repositoryErrorMessage(
              async.error,
              'Unable to load your location notes. Check your connection and try again.',
            ),
            onRetry: () =>
                ref.read(workspaceLocationNotesProvider.notifier).refresh(),
          ),
        ),
      );
    }

    final notes = async.valueOrNull ?? const <WorkspaceLocationNote>[];
    WorkspaceLocationNote? existing;
    for (final note in notes) {
      if (note.listing.id == id) {
        existing = note;
        break;
      }
    }
    final listingsAsync = ref.watch(listingsProvider);
    final listing = workspaceResolveListing(ref, id, saved: existing?.listing);
    if (listing == null) {
      if (listingsAsync.isLoading && !listingsAsync.hasValue) {
        return KsnPage(
          title: _locationTitle,
          subtitle: 'Personal surroundings assessment',
          onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
          child: const SizedBox(
            height: 320,
            child: KsnLoading(label: 'Loading property…'),
          ),
        );
      }
      if (listingsAsync.hasError && !listingsAsync.hasValue) {
        return KsnPage(
          title: _locationTitle,
          subtitle: 'Personal surroundings assessment',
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
        title: _locationTitle,
        message:
            'This property is not available in your active catalog right now.',
        backLabel: 'Open Property Workspace',
        backIcon: Icons.workspace_premium_outlined,
        onBack: () => context.go(kWorkspaceRoot),
      );
    }

    return _LocationBody(
      key: ValueKey('location-$id'),
      listing: listing,
      existing: existing,
    );
  }
}

class _LocationBody extends ConsumerStatefulWidget {
  const _LocationBody({
    super.key,
    required this.listing,
    required this.existing,
  });

  final WorkspaceListingRef listing;
  final WorkspaceLocationNote? existing;

  @override
  ConsumerState<_LocationBody> createState() => _LocationBodyState();
}

class _LocationBodyState extends ConsumerState<_LocationBody> {
  final Map<String, TextEditingController> _ratings = {};
  final Map<String, TextEditingController> _notes = {};
  late final TextEditingController _privateNote;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    for (final category in kWorkspaceLocationCategories) {
      final entry =
          existing?.entryFor(category.id) ?? const LocationAssessmentEntry();
      _ratings[category.id] = TextEditingController(text: entry.rating);
      _notes[category.id] = TextEditingController(text: entry.note);
    }
    _privateNote = TextEditingController(text: existing?.privateNote ?? '');
  }

  @override
  void dispose() {
    for (final controller in _ratings.values) {
      controller.dispose();
    }
    for (final controller in _notes.values) {
      controller.dispose();
    }
    _privateNote.dispose();
    super.dispose();
  }

  Future<void> _refresh() => Future.wait([
    ref.read(workspaceLocationNotesProvider.notifier).refresh(),
    ref.read(listingsProvider.notifier).refresh(),
  ]);

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final assessments = <String, LocationAssessmentEntry>{};
    for (final category in kWorkspaceLocationCategories) {
      final rating = _ratings[category.id]!.text.trim();
      final note = _notes[category.id]!.text.trim();
      if (rating.isNotEmpty || note.isNotEmpty) {
        assessments[category.id] = LocationAssessmentEntry(
          rating: rating,
          note: note,
        );
      }
    }
    try {
      await ref
          .read(workspaceLocationNotesProvider.notifier)
          .save(
            WorkspaceLocationNote(
              listing: widget.listing,
              assessments: assessments,
              privateNote: _privateNote.text.trim(),
            ),
          );
      if (!mounted) return;
      setState(() => _saving = false);
      showKsnToast(context, 'Observation saved');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error is KsnActionException
            ? error.message
            : repositoryErrorMessage(
                error,
                'Unable to save your location notes. Please try again.',
              );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return KsnPage(
      title: _locationTitle,
      subtitle: widget.listing.locationLine.isEmpty
          ? 'Location not recorded'
          : widget.listing.locationLine,
      onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
      onRefresh: _refresh,
      bottom: KsnButton(
        key: const ValueKey('location-save'),
        label: _saving ? 'Saving…' : 'Save Observation',
        icon: Icons.save_outlined,
        onPressed: _saving ? null : _save,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WorkspaceListingSummaryCard(listing: widget.listing),
          const SizedBox(height: KsnSpace.md),
          KsnCard(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(KsnRadius.lg),
                  ),
                  child: Container(
                    height: 128,
                    color: KsnColors.primaryContainer.withValues(alpha: .4),
                    child: Stack(
                      children: [
                        Center(
                          child: Icon(
                            Icons.map_outlined,
                            size: 48,
                            color: KsnColors.primary.withValues(alpha: .6),
                          ),
                        ),
                        Positioned(
                          left: 12,
                          top: 12,
                          right: 12,
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: KsnPill.sand(widget.listing.titleOrFallback),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Open the live listings map to review roads and nearby towns.',
                          style: KsnText.bodyMd.variant,
                        ),
                      ),
                      const SizedBox(width: 8),
                      KsnChip(
                        'Open Map',
                        key: const ValueKey('location-open-map'),
                        icon: Icons.map_outlined,
                        compact: true,
                        onTap: () => context.push('/buyer/map'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: KsnSpace.xl),
          Text('Personal Surroundings Assessment', style: KsnText.headlineSm),
          const SizedBox(height: KsnSpace.xs),
          Text(
            'Rate each aspect in your own words and note what you observed.',
            style: KsnText.bodyMd.variant,
          ),
          const SizedBox(height: KsnSpace.md),
          for (var i = 0; i < kWorkspaceLocationCategories.length; i++) ...[
            if (i > 0) const SizedBox(height: KsnSpace.md),
            _LocationAssessmentCard(
              category: kWorkspaceLocationCategories[i],
              ratingController: _ratings[kWorkspaceLocationCategories[i].id]!,
              noteController: _notes[kWorkspaceLocationCategories[i].id]!,
            ),
          ],
          const SizedBox(height: KsnSpace.xl),
          Text('Private Location Notes', style: KsnText.headlineSm),
          const SizedBox(height: KsnSpace.xs),
          Text('Only you can see these notes.', style: KsnText.labelSm.variant),
          const SizedBox(height: KsnSpace.md),
          KsnTextField(
            key: const ValueKey('location-private-note'),
            hint:
                'Record your own observations about the street, neighbors, or commute...',
            controller: _privateNote,
            maxLines: 5,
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

class _LocationAssessmentCard extends StatelessWidget {
  const _LocationAssessmentCard({
    required this.category,
    required this.ratingController,
    required this.noteController,
  });

  final WorkspaceChecklistItemDef category;
  final TextEditingController ratingController, noteController;

  @override
  Widget build(BuildContext context) => KsnCard(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(category.label, style: KsnText.titleMd),
        const SizedBox(height: 10),
        KsnTextField(
          key: ValueKey('location-rating-${category.id}'),
          label: 'Rating',
          hint: 'e.g., Good, Accessible, Needs checking',
          controller: ratingController,
        ),
        const SizedBox(height: 10),
        KsnTextField(
          key: ValueKey('location-note-${category.id}'),
          label: 'Notes',
          hint: 'What did you notice?',
          controller: noteController,
          maxLines: 2,
        ),
      ],
    ),
  );
}
