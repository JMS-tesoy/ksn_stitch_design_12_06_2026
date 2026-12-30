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
import 'workspace_suitability.dart';

const _preferencesTitle = 'My Property Preferences';
const _preferencesSubtitle = 'Define what matters most for your purchase';
const _areaOptions = [200, 400, 1000];

class WorkspacePreferencesScreen extends ConsumerWidget {
  const WorkspacePreferencesScreen({super.key, this.listingId});

  final String? listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(workspacePreferencesProvider);
    if (async.isLoading && !async.hasValue) {
      return KsnPage(
        title: _preferencesTitle,
        subtitle: _preferencesSubtitle,
        onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
        child: const SizedBox(
          height: 320,
          child: KsnLoading(label: 'Loading preferences…'),
        ),
      );
    }
    if (async.hasError && !async.hasValue) {
      return KsnPage(
        title: _preferencesTitle,
        subtitle: _preferencesSubtitle,
        onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
        child: SizedBox(
          height: 320,
          child: KsnErrorView(
            message: repositoryErrorMessage(
              async.error,
              'Unable to load your preferences. Check your connection and try again.',
            ),
            onRetry: () =>
                ref.read(workspacePreferencesProvider.notifier).refresh(),
          ),
        ),
      );
    }
    return _PreferencesBody(
      key: const ValueKey('preferences-form'),
      initial: async.valueOrNull ?? const WorkspacePreferences(),
      initialListingId: listingId?.trim() ?? '',
    );
  }
}

class _PreferencesBody extends ConsumerStatefulWidget {
  const _PreferencesBody({
    super.key,
    required this.initial,
    required this.initialListingId,
  });

  final WorkspacePreferences initial;
  final String initialListingId;

  @override
  ConsumerState<_PreferencesBody> createState() => _PreferencesBodyState();
}

class _PreferencesBodyState extends ConsumerState<_PreferencesBody> {
  late WorkspacePreferences _draft;
  late final TextEditingController _location;
  String? _selectedListingId;
  bool _dirty = false, _saved = false, _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _draft = widget.initial;
    _location = TextEditingController(text: widget.initial.location);
    _selectedListingId = widget.initialListingId.isEmpty
        ? null
        : widget.initialListingId;
  }

  @override
  void dispose() {
    _location.dispose();
    super.dispose();
  }

  Future<void> _refresh() => Future.wait([
    ref.read(workspacePreferencesProvider.notifier).refresh(),
    ref.read(listingsProvider.notifier).refresh(),
    ref.read(workspaceEvaluationsProvider.notifier).refresh(),
  ]);

  void _update(WorkspacePreferences next) {
    setState(() {
      _draft = next;
      _dirty = true;
      _saved = false;
      _error = null;
    });
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await ref
          .read(workspacePreferencesProvider.notifier)
          .save(_draft.copyWith(location: _location.text.trim()));
      if (!mounted) return;
      setState(() {
        _draft = saved;
        _saving = false;
        _saved = true;
        _dirty = false;
      });
      showKsnToast(context, 'Preferences updated.');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error is KsnActionException
            ? error.message
            : repositoryErrorMessage(
                error,
                'Unable to save your preferences. Please try again.',
              );
      });
    }
  }

  Future<void> _pickListing(List<Listing> catalog) async {
    final id = await showKsnSheet<String>(
      context,
      (sheetContext) => _SuitabilityPickerSheet(
        listings: catalog,
        onPick: (value) => Navigator.pop(sheetContext, value),
        onClose: () => Navigator.pop(sheetContext),
      ),
    );
    if (id == null || !mounted) return;
    setState(() => _selectedListingId = id);
  }

  Listing? _suitabilityListing(
    List<Listing> catalog,
    List<WorkspaceEvaluation> evaluations,
  ) {
    Listing? find(String? id) {
      if (id == null || id.isEmpty) return null;
      for (final listing in catalog) {
        if (listing.id == id) return listing;
      }
      return null;
    }

    var chosen = find(_selectedListingId);
    if (chosen != null) return chosen;
    for (final evaluation in evaluations) {
      chosen = find(evaluation.listing.id);
      if (chosen != null) return chosen;
    }
    return catalog.isEmpty ? null : catalog.first;
  }

  Widget _chips<T>({
    required List<T> values,
    required T selected,
    required String keyPrefix,
    required String Function(T value) valueKey,
    required String Function(T value) label,
    required ValueChanged<T> onSelected,
  }) => Wrap(
    spacing: KsnSpace.sm,
    runSpacing: KsnSpace.sm,
    children: [
      for (final value in values)
        KsnChip(
          label(value),
          key: ValueKey('$keyPrefix-${valueKey(value)}'),
          compact: true,
          selected: selected == value,
          onTap: () => onSelected(value),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final listingsAsync = ref.watch(listingsProvider);
    final catalog = listingsAsync.valueOrNull ?? const <Listing>[];
    final evaluations =
        ref.watch(workspaceEvaluationsProvider).valueOrNull ??
        const <WorkspaceEvaluation>[];
    final chosen = _suitabilityListing(catalog, evaluations);
    final effective = _draft.copyWith(location: _location.text.trim());
    final showUpdated = (_saved || widget.initial.updatedAt != null) && !_dirty;

    return KsnPage(
      title: _preferencesTitle,
      subtitle: _preferencesSubtitle,
      onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
      onRefresh: _refresh,
      bottom: KsnButton(
        key: const ValueKey('pref-save'),
        label: _saving ? 'Saving…' : 'Save Preferences',
        icon: Icons.save_outlined,
        onPressed: _saving ? null : _save,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Target Criteria', style: KsnText.headlineSm),
              ),
              if (showUpdated)
                const KsnPill('Updated', key: ValueKey('pref-updated')),
            ],
          ),
          const SizedBox(height: KsnSpace.md),
          KsnCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _FieldGroup(
                  label: 'Property Purpose',
                  child: _chips<PropertyPurpose>(
                    values: PropertyPurpose.values,
                    selected: _draft.purpose,
                    keyPrefix: 'pref-purpose',
                    valueKey: (value) => value.value,
                    label: (value) => value.label,
                    onSelected: (value) =>
                        _update(_draft.copyWith(purpose: value)),
                  ),
                ),
                const SizedBox(height: KsnSpace.lg),
                KsnTextField(
                  key: const ValueKey('pref-location'),
                  label: 'Preferred Location',
                  hint: 'e.g., Bacolod City, Dauin',
                  icon: Icons.location_on_outlined,
                  controller: _location,
                  onChanged: (value) =>
                      _update(_draft.copyWith(location: value)),
                ),
                const SizedBox(height: KsnSpace.lg),
                _FieldGroup(
                  label: 'Budget Range',
                  child: _chips<BudgetRangePreference>(
                    values: BudgetRangePreference.values,
                    selected: _draft.budgetRange,
                    keyPrefix: 'pref-budget',
                    valueKey: (value) => value.value,
                    label: (value) => value.label,
                    onSelected: (value) =>
                        _update(_draft.copyWith(budgetRange: value)),
                  ),
                ),
                const SizedBox(height: KsnSpace.lg),
                _FieldGroup(
                  label: 'Minimum Lot Area',
                  child: Wrap(
                    spacing: KsnSpace.sm,
                    runSpacing: KsnSpace.sm,
                    children: [
                      for (final area in _areaOptions)
                        KsnChip(
                          sqm(area),
                          key: ValueKey('pref-area-$area'),
                          compact: true,
                          selected: _draft.minAreaSqm == area,
                          onTap: () =>
                              _update(_draft.copyWith(minAreaSqm: area)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: KsnSpace.lg),
                _FieldGroup(
                  label: 'Road Access',
                  child: _chips<RoadAccessPreference>(
                    values: RoadAccessPreference.values,
                    selected: _draft.roadAccess,
                    keyPrefix: 'pref-road',
                    valueKey: (value) => value.value,
                    label: (value) => value.label,
                    onSelected: (value) =>
                        _update(_draft.copyWith(roadAccess: value)),
                  ),
                ),
                const SizedBox(height: KsnSpace.lg),
                _FieldGroup(
                  label: 'Terrain',
                  child: _chips<TerrainPreference>(
                    values: TerrainPreference.values,
                    selected: _draft.terrain,
                    keyPrefix: 'pref-terrain',
                    valueKey: (value) => value.value,
                    label: (value) => value.label,
                    onSelected: (value) =>
                        _update(_draft.copyWith(terrain: value)),
                  ),
                ),
                const SizedBox(height: KsnSpace.lg),
                _FieldGroup(
                  label: 'Utility Requirements',
                  child: _chips<UtilityRequirement>(
                    values: UtilityRequirement.values,
                    selected: _draft.utilities,
                    keyPrefix: 'pref-utilities',
                    valueKey: (value) => value.value,
                    label: (value) => value.label,
                    onSelected: (value) =>
                        _update(_draft.copyWith(utilities: value)),
                  ),
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: KsnSpace.md),
            KsnNotice(message: _error!, tone: KsnNoticeTone.error),
          ],
          const SizedBox(height: KsnSpace.xl),
          if (listingsAsync.isLoading &&
              !listingsAsync.hasValue &&
              chosen == null)
            const KsnCard(
              padding: EdgeInsets.all(24),
              child: KsnLoading(label: 'Loading suitability…'),
            )
          else if (chosen == null)
            KsnCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Suitability Summary', style: KsnText.headlineSm),
                  const SizedBox(height: KsnSpace.sm),
                  Text(
                    'Add an active listing to compare your criteria against listing details.',
                    style: KsnText.bodyMd.variant,
                  ),
                ],
              ),
            )
          else
            _SuitabilityCard(
              listing: chosen,
              preferences: effective,
              onPick: catalog.length > 1 ? () => _pickListing(catalog) : null,
            ),
        ],
      ),
    );
  }
}

class _FieldGroup extends StatelessWidget {
  const _FieldGroup({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: KsnText.labelMd.variant),
      const SizedBox(height: 8),
      child,
    ],
  );
}

class _SuitabilityCard extends StatelessWidget {
  const _SuitabilityCard({
    required this.listing,
    required this.preferences,
    required this.onPick,
  });

  final Listing listing;
  final WorkspacePreferences preferences;
  final VoidCallback? onPick;

  @override
  Widget build(BuildContext context) {
    final result = evaluateWorkspaceSuitability(
      preferences: preferences,
      listing: listing,
    );
    final location = [
      if ((listing.barangay ?? '').trim().isNotEmpty)
        'Brgy. ${listing.barangay}',
      if (listing.city.trim().isNotEmpty) listing.city,
      if (listing.province.trim().isNotEmpty) listing.province,
    ].join(', ');
    return KsnCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text('Suitability Summary', style: KsnText.headlineSm),
              ),
              if (onPick != null)
                GestureDetector(
                  key: const ValueKey('pref-change-listing'),
                  onTap: onPick,
                  child: Text(
                    'Change',
                    style: KsnText.labelMd.colored(KsnColors.primary),
                  ),
                ),
            ],
          ),
          const SizedBox(height: KsnSpace.md),
          Text(listing.title, style: KsnText.titleMd),
          if (location.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(location, style: KsnText.labelSm.variant),
          ],
          const SizedBox(height: KsnSpace.md),
          Text(
            'Matches ${result.matchCount} of your ${result.total} preferences',
            key: const ValueKey('pref-match-count'),
            style: KsnText.titleMd.colored(KsnColors.primary),
          ),
          const SizedBox(height: 2),
          Text(
            'Based on your current criteria & listing info',
            style: KsnText.labelSm.variant,
          ),
          const SizedBox(height: KsnSpace.lg),
          _SuitabilityGroup(
            title: 'Matching Requirements',
            items: result.matched,
            outcome: 'match',
            icon: Icons.check_circle_outline,
            iconColor: KsnColors.primary,
          ),
          const SizedBox(height: KsnSpace.md),
          _SuitabilityGroup(
            title: 'Unmatched Requirements',
            items: result.unmatched,
            outcome: 'unmatched',
            icon: Icons.error_outline,
            iconColor: KsnColors.error,
          ),
          const SizedBox(height: KsnSpace.md),
          _SuitabilityGroup(
            title: 'Information Not Yet Available',
            items: result.unknown,
            outcome: 'unknown',
            icon: Icons.help_outline,
            iconColor: KsnColors.outline,
          ),
        ],
      ),
    );
  }
}

class _SuitabilityGroup extends StatelessWidget {
  const _SuitabilityGroup({
    required this.title,
    required this.items,
    required this.outcome,
    required this.icon,
    required this.iconColor,
  });

  final String title, outcome;
  final List<WorkspaceSuitabilityItem> items;
  final IconData icon;
  final Color iconColor;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: KsnText.labelMd),
      const SizedBox(height: 6),
      if (items.isEmpty)
        Text('None', style: KsnText.labelSm.variant)
      else
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                icon,
                key: ValueKey('pref-$outcome-${items[i].id}'),
                size: 18,
                color: iconColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(items[i].label, style: KsnText.labelMd),
                    const SizedBox(height: 2),
                    Text(items[i].detail, style: KsnText.labelSm.variant),
                  ],
                ),
              ),
            ],
          ),
        ],
    ],
  );
}

class _SuitabilityPickerSheet extends StatelessWidget {
  const _SuitabilityPickerSheet({
    required this.listings,
    required this.onPick,
    required this.onClose,
  });

  final List<Listing> listings;
  final ValueChanged<String> onPick;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const KsnSheetHandle(),
          Row(
            children: [
              Expanded(
                child: Text('Choose a property', style: KsnText.headlineSm),
              ),
              GestureDetector(
                onTap: onClose,
                child: const Icon(
                  Icons.close,
                  color: KsnColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: KsnSpace.md),
          for (var i = 0; i < listings.length; i++) ...[
            if (i > 0) const SizedBox(height: KsnSpace.sm),
            KsnCard(
              key: ValueKey('pref-suitability-pick-${listings[i].id}'),
              padding: const EdgeInsets.all(12),
              onTap: () => onPick(listings[i].id),
              child: Row(
                children: [
                  KsnImage(
                    listings[i].cover,
                    width: 52,
                    height: 52,
                    radius: KsnRadius.md,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          listings[i].title,
                          style: KsnText.titleMd,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          listingPrice(listings[i]),
                          style: KsnText.labelMd
                              .colored(KsnColors.primary)
                              .tabular,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    ),
  );
}
