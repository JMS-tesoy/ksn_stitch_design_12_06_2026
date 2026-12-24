import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/auth_controller.dart';
import '../../data/repositories/repo_errors.dart';
import '../../data/repositories/viewings_repository.dart';
import '../../data/schedule.dart';
import '../../data/visits.dart';
import '../../models/listing.dart';
import '../../router/navigation.dart';
import '../../state/agent_listings_providers.dart';
import '../../state/listings_providers.dart';
import '../../state/visits_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';
import 'agent_common.dart';

const List<({String value, String label})> _statusFilters = [
  (value: 'all', label: 'All'),
  (value: 'requested', label: 'Requested'),
  (value: 'confirmed', label: 'Confirmed'),
  (value: 'completed', label: 'Completed'),
  (value: 'cancelled', label: 'Cancelled'),
];

class VisitStatusBadge extends StatelessWidget {
  const VisitStatusBadge({super.key, required this.viewing});
  final Viewing viewing;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, dot) = switch (viewing.status) {
      'requested' => (
        KsnColors.secondaryContainer,
        KsnColors.onSecondaryContainer,
        KsnColors.secondary,
      ),
      'confirmed' => (
        KsnColors.primaryContainer,
        KsnColors.onPrimaryContainer,
        KsnColors.primary,
      ),
      'completed' => (
        KsnColors.surfaceContainer,
        KsnColors.onSurfaceVariant,
        KsnColors.outline,
      ),
      'cancelled' => (
        KsnColors.errorContainer,
        KsnColors.onErrorContainer,
        KsnColors.error,
      ),
      _ => (
        KsnColors.surfaceContainer,
        KsnColors.onSurfaceVariant,
        KsnColors.outline,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(KsnRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              viewingStatusLabel(viewing).toUpperCase(),
              softWrap: true,
              style: KsnText.labelSm.colored(fg).weight(FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class AgentVisitsScreen extends ConsumerStatefulWidget {
  const AgentVisitsScreen({super.key});

  @override
  ConsumerState<AgentVisitsScreen> createState() => _AgentVisitsScreenState();
}

class _AgentVisitsScreenState extends ConsumerState<AgentVisitsScreen> {
  String _filter = 'all';
  String? _busy;

  Listing? _findListing(
    String id,
    List<Listing> agentListings,
    List<Listing> catalog,
  ) {
    if (id.isEmpty) return null;
    for (final listing in agentListings) {
      if (listing.id == id) return listing;
    }
    for (final listing in catalog) {
      if (listing.id == id) return listing;
    }
    return null;
  }

  String _listingLocation(Listing listing) {
    final parts = <String>[
      if ((listing.barangay ?? '').trim().isNotEmpty) listing.barangay!.trim(),
      if (listing.city.trim().isNotEmpty) listing.city.trim(),
    ];
    return parts.isEmpty ? listing.locationLine : parts.join(', ');
  }

  Future<void> _confirm(Viewing viewing) async {
    if (_busy != null) return;
    setState(() => _busy = viewing.id);
    try {
      await ref.read(visitsProvider.notifier).confirm(viewing.reference);
      if (!mounted) return;
      showKsnToast(
        context,
        'Visit confirmed. The buyer has been notified in KSN.',
      );
    } catch (error) {
      if (mounted) {
        showKsnToast(
          context,
          error is KsnActionException
              ? error.message
              : 'Unable to confirm this visit.',
        );
      }
    } finally {
      if (mounted && _busy == viewing.id) setState(() => _busy = null);
    }
  }

  Future<void> _complete(Viewing viewing, Listing? listing) async {
    final title = listing?.title ?? 'Listing unavailable';
    await showAgentActionDialog(
      context,
      eyebrow: 'Complete visit',
      title: 'Mark this walk as done?',
      body:
          '$title · ${formatViewingDate(viewing.dateKey)} at ${formatViewingTime(viewing.time)}. The buyer will see it under Past visits.',
      cancelLabel: 'Keep as is',
      confirmLabel: 'Mark completed',
      busyLabel: 'Saving...',
      confirmIcon: Icons.task_alt,
      onConfirm: () async {
        await ref.read(visitsProvider.notifier).complete(viewing.reference);
        if (mounted) {
          showKsnToast(
            context,
            'Visit marked completed. The buyer has been notified in KSN.',
          );
        }
      },
    );
  }

  Future<void> _cancel(Viewing viewing, Listing? listing) async {
    final title = listing?.title ?? 'Listing unavailable';
    await showAgentActionDialog(
      context,
      eyebrow: 'Cancel visit',
      title: 'Cancel this visit?',
      body:
          '$title · ${formatViewingDate(viewing.dateKey)} at ${formatViewingTime(viewing.time)}. The buyer will see it under Cancelled and can request another time.',
      cancelLabel: 'Keep as is',
      confirmLabel: 'Cancel visit',
      busyLabel: 'Saving...',
      confirmIcon: Icons.cancel_outlined,
      onConfirm: () async {
        await ref.read(visitsProvider.notifier).cancel(viewing.reference);
        if (mounted) {
          showKsnToast(
            context,
            'Visit cancelled. The buyer has been notified in KSN.',
          );
        }
      },
    );
  }

  Future<void> _reschedule(Viewing viewing, Listing? listing) async {
    await showKsnSheet<void>(
      context,
      (_) => _AgentRescheduleSheet(viewing: viewing, listing: listing),
    );
  }

  void _copy(String value, String label) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    Clipboard.setData(ClipboardData(text: trimmed));
    showKsnToast(context, '$label copied: $trimmed');
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(authProvider).profile;
    final userId = profile?.id ?? '';
    final visitsAsync = ref.watch(visitsProvider);
    final allVisits = visitsAsync.valueOrNull ?? const <Viewing>[];
    final agentVisits = agentViewingsFor(allVisits, userId);
    final sorted = sortViewingsForAgent(agentVisits);
    final counts = <String, int>{
      'all': agentVisits.length,
      'requested': agentVisits.where((v) => v.status == 'requested').length,
      'confirmed': agentVisits.where((v) => v.status == 'confirmed').length,
      'completed': agentVisits.where((v) => v.status == 'completed').length,
      'cancelled': agentVisits.where((v) => v.status == 'cancelled').length,
    };
    final requestedCount = counts['requested'] ?? 0;
    final visible = _filter == 'all'
        ? sorted
        : [
            for (final viewing in sorted)
              if (viewing.status == _filter) viewing,
          ];
    final agentListings =
        ref.watch(agentListingsProvider).valueOrNull ?? const <Listing>[];
    final catalog =
        ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];
    final filterLabel = _statusFilters
        .firstWhere(
          (option) => option.value == _filter,
          orElse: () => _statusFilters.first,
        )
        .label;

    return KsnPage(
      title: 'Visits',
      subtitle: 'Agent workspace',
      onBack: () => ksnPop(context, fallback: '/agent/dashboard'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'AGENT WORKSPACE · VISIT REQUESTS',
            style: KsnText.labelSm.variant.weight(FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              children: const [
                TextSpan(text: 'Visits, '),
                TextSpan(
                  text: 'managed.',
                  style: TextStyle(
                    fontStyle: FontStyle.italic,
                    color: KsnColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            style: KsnText.headlineLg,
          ),
          const SizedBox(height: 8),
          Text(
            "Confirm buyer visit requests, propose another time, or close the loop once the walk is done. Changes appear in the buyer's My visits page and notify them in KSN.",
            style: KsnText.bodyMd.variant,
          ),
          const SizedBox(height: 12),
          KsnPill(
            '$requestedCount awaiting confirmation',
            icon: Icons.calendar_month_outlined,
            wrapLabel: true,
          ),
          const SizedBox(height: 16),
          _statsRow(
            requested: requestedCount,
            confirmed: counts['confirmed'] ?? 0,
            completed: counts['completed'] ?? 0,
          ),
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final option in _statusFilters)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: KsnChip(
                      '${option.label} (${counts[option.value] ?? 0})',
                      compact: true,
                      selected: _filter == option.value,
                      onTap: () => setState(() => _filter = option.value),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Requests', style: KsnText.headlineSm),
                    const SizedBox(height: 2),
                    Text(
                      '${visible.length} ${visible.length == 1 ? 'visit' : 'visits'} · $filterLabel',
                      style: KsnText.labelMd.variant,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (visitsAsync.isLoading && allVisits.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: KsnLoading(label: 'Loading visit requests…'),
            )
          else if (visitsAsync.hasError && allVisits.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: KsnErrorView(
                message: repositoryErrorMessage(
                  visitsAsync.error,
                  'Unable to load visit requests. Check your connection and try again.',
                ),
                onRetry: () => ref.invalidate(visitsProvider),
              ),
            )
          else if (visible.isEmpty)
            _emptyState(filtered: _filter != 'all')
          else
            ...visible.map((viewing) {
              final listing = _findListing(
                viewing.listingId,
                agentListings,
                catalog,
              );
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _VisitCard(
                  viewing: viewing,
                  listing: listing,
                  locationLabel: _listingLocation,
                  busy: _busy == viewing.id,
                  actionsDisabled: _busy != null,
                  onConfirm: () => _confirm(viewing),
                  onComplete: () => _complete(viewing, listing),
                  onCancel: () => _cancel(viewing, listing),
                  onReschedule: () => _reschedule(viewing, listing),
                  onCopyEmail: () => _copy(
                    viewing.contactEmail,
                    'Email for ${viewing.contactName}',
                  ),
                  onCopyPhone: () => _copy(
                    viewing.contactPhone,
                    'Phone for ${viewing.contactName}',
                  ),
                  onOpenListing: listing != null
                      ? () => context.push('/property/${listing.id}')
                      : null,
                ),
              );
            }),
          const SizedBox(height: 8),
          KsnNotice(
            message:
                'Only visit requests for your listings appear here. Confirmations, reschedules, and status changes are saved and trigger a KSN notification for the buyer.',
            icon: Icons.notifications_active_outlined,
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _statsRow({
    required int requested,
    required int confirmed,
    required int completed,
  }) => KsnCard(
    color: KsnColors.surfaceLow,
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _VisitStat(
            icon: Icons.schedule,
            value: requested,
            label: 'Requested',
            color: KsnColors.secondary,
          ),
        ),
        Container(width: 1, height: 56, color: KsnColors.outlineVariant),
        Expanded(
          child: _VisitStat(
            icon: Icons.event_available_outlined,
            value: confirmed,
            label: 'Confirmed',
            color: KsnColors.primary,
          ),
        ),
        Container(width: 1, height: 56, color: KsnColors.outlineVariant),
        Expanded(
          child: _VisitStat(
            icon: Icons.task_alt,
            value: completed,
            label: 'Completed',
            color: KsnColors.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );

  Widget _emptyState({required bool filtered}) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 24),
    child: Center(
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: KsnColors.surfaceContainer,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.event_available_outlined,
              color: KsnColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'No visit requests here.',
            textAlign: TextAlign.center,
            style: KsnText.titleMd,
          ),
          const SizedBox(height: 6),
          Text(
            filtered
                ? 'No visits match this status. Show all visits to see the rest.'
                : 'Visit requests for your listings will appear here.',
            textAlign: TextAlign.center,
            style: KsnText.bodyMd.variant,
          ),
          if (filtered) ...[
            const SizedBox(height: 16),
            KsnButton(
              label: 'Show all visits',
              style: KsnButtonStyle.outlined,
              height: 44,
              expand: false,
              onPressed: () => setState(() => _filter = 'all'),
            ),
          ],
        ],
      ),
    ),
  );
}

class _VisitStat extends StatelessWidget {
  const _VisitStat({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });
  final IconData icon;
  final int value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(height: 6),
        Text('$value', style: KsnText.headlineMd.tabular),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            label.toUpperCase(),
            style: KsnText.labelSm.variant.weight(FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

class _VisitCard extends StatelessWidget {
  const _VisitCard({
    required this.viewing,
    required this.listing,
    required this.locationLabel,
    required this.busy,
    required this.actionsDisabled,
    required this.onConfirm,
    required this.onComplete,
    required this.onCancel,
    required this.onReschedule,
    required this.onCopyEmail,
    required this.onCopyPhone,
    required this.onOpenListing,
  });

  final Viewing viewing;
  final Listing? listing;
  final String Function(Listing listing) locationLabel;
  final bool busy, actionsDisabled;
  final VoidCallback onConfirm, onComplete, onCancel, onReschedule;
  final VoidCallback onCopyEmail, onCopyPhone;
  final VoidCallback? onOpenListing;

  Widget _meta(IconData icon, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 15, color: KsnColors.onSurfaceVariant),
      const SizedBox(width: 5),
      Flexible(
        child: Text(text, softWrap: true, style: KsnText.labelMd.tabular),
      ),
    ],
  );

  Widget _contactLine({
    required IconData icon,
    required String value,
    required VoidCallback onCopy,
  }) => InkWell(
    onTap: onCopy,
    borderRadius: BorderRadius.circular(KsnRadius.sm),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(icon, size: 16, color: KsnColors.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: KsnText.labelMd,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const Icon(Icons.copy_rounded, size: 14, color: KsnColors.outline),
        ],
      ),
    ),
  );

  Widget _iconAction({
    required String tooltip,
    required IconData icon,
    required VoidCallback? onTap,
    Color? color,
  }) => Tooltip(
    message: tooltip,
    child: KsnIconButton(
      icon,
      onTap: actionsDisabled ? null : onTap,
      filled: true,
      size: 40,
      color: color ?? KsnColors.onSurfaceVariant,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final lot = listing;
    final note = viewing.note.trim();
    final email = viewing.contactEmail.trim();
    final phone = viewing.contactPhone.trim();
    final contactName = viewing.contactName.trim().isEmpty
        ? 'Buyer'
        : viewing.contactName.trim();

    return KsnCard(
      color: KsnColors.surfaceLow,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (lot != null) ...[
                KsnImage(
                  lot.cover,
                  radius: KsnRadius.md,
                  width: 76,
                  height: 76,
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        VisitStatusBadge(viewing: viewing),
                        Text(
                          viewing.reference.toUpperCase(),
                          style: KsnText.labelSm.variant.weight(
                            FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      lot?.title ?? 'Listing unavailable',
                      style: KsnText.titleMd,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    if (lot != null)
                      GestureDetector(
                        onTap: onOpenListing,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 2),
                              child: Icon(
                                Icons.place_outlined,
                                size: 14,
                                color: KsnColors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                '${locationLabel(lot)} · ${lot.id}',
                                style: KsnText.labelSm.variant,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Text(
                        viewing.listingId.isEmpty
                            ? 'Listing unavailable'
                            : 'Listing ${viewing.listingId}',
                        style: KsnText.labelSm.variant,
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: KsnColors.surfaceContainer.withValues(alpha: .65),
              borderRadius: BorderRadius.circular(KsnRadius.md),
              border: Border.all(color: KsnColors.outlineVariant),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 5,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _meta(
                  Icons.calendar_today_outlined,
                  formatViewingDate(viewing.dateKey),
                ),
                _meta(Icons.schedule, formatViewingTime(viewing.time)),
                Text(
                  relativeDayLabel(viewing.dateKey),
                  style: KsnText.labelSm
                      .colored(KsnColors.primary)
                      .weight(FontWeight.w700),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.person_outline,
                size: 16,
                color: KsnColors.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  contactName,
                  style: KsnText.labelLg,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (email.isNotEmpty)
            _contactLine(
              icon: Icons.mail_outline,
              value: email,
              onCopy: onCopyEmail,
            ),
          if (phone.isNotEmpty)
            _contactLine(
              icon: Icons.phone_outlined,
              value: phone,
              onCopy: onCopyPhone,
            ),
          if (note.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: KsnColors.surface,
                borderRadius: BorderRadius.circular(KsnRadius.md),
                border: Border.all(color: KsnColors.outlineVariant),
              ),
              child: Text(note, style: KsnText.bodyMd.variant),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (canConfirmViewing(viewing))
                KsnButton(
                  label: busy ? 'Confirming...' : 'Confirm',
                  icon: Icons.check,
                  height: 40,
                  expand: false,
                  onPressed: actionsDisabled ? null : onConfirm,
                ),
              if (canCompleteViewing(viewing))
                KsnButton(
                  label: 'Mark completed',
                  icon: Icons.task_alt,
                  height: 40,
                  expand: false,
                  onPressed: actionsDisabled ? null : onComplete,
                ),
              if (canRescheduleViewing(viewing))
                KsnButton(
                  label: 'Reschedule',
                  icon: Icons.edit_calendar_outlined,
                  style: KsnButtonStyle.outlined,
                  height: 40,
                  expand: false,
                  onPressed: actionsDisabled || lot == null
                      ? null
                      : onReschedule,
                ),
              if (canCancelViewing(viewing))
                _iconAction(
                  tooltip: 'Cancel visit ${viewing.reference}',
                  icon: Icons.cancel_outlined,
                  color: KsnColors.error,
                  onTap: onCancel,
                ),
              if (email.isNotEmpty)
                _iconAction(
                  tooltip: 'Copy email for $contactName',
                  icon: Icons.mail_outline,
                  onTap: onCopyEmail,
                ),
              if (phone.isNotEmpty)
                _iconAction(
                  tooltip: 'Copy phone for $contactName',
                  icon: Icons.phone_outlined,
                  onTap: onCopyPhone,
                ),
              if (lot != null)
                _iconAction(
                  tooltip: 'View ${lot.title}',
                  icon: Icons.arrow_outward,
                  color: KsnColors.primary,
                  onTap: onOpenListing,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AgentRescheduleSheet extends ConsumerStatefulWidget {
  const _AgentRescheduleSheet({required this.viewing, required this.listing});
  final Viewing viewing;
  final Listing? listing;

  @override
  ConsumerState<_AgentRescheduleSheet> createState() =>
      _AgentRescheduleSheetState();
}

class _AgentRescheduleSheetState extends ConsumerState<_AgentRescheduleSheet> {
  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  late DateTime _month;
  DateTime? _selected;
  String? _slot;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final first = DateTime(now.year, now.month);
    final last = maxBookableDate(now);
    final lastMonth = DateTime(last.year, last.month);
    var initial = first;
    final parsed = parseDateKey(widget.viewing.dateKey);
    if (parsed != null) {
      _selected = parsed;
      _slot = widget.viewing.time;
      final m = DateTime(parsed.year, parsed.month);
      if (!m.isBefore(first) && !m.isAfter(lastMonth)) initial = m;
    } else {
      _slot = widget.viewing.time;
    }
    _month = initial;
  }

  void _changeMonth(int delta) {
    final next = DateTime(_month.year, _month.month + delta);
    setState(() {
      _month = next;
      if (_selected != null &&
          (_selected!.year != next.year || _selected!.month != next.month)) {
        _selected = null;
        _slot = null;
      }
    });
  }

  Future<void> _submit() async {
    if (_saving || _selected == null || _slot == null) return;
    setState(() => _saving = true);
    final v = widget.viewing;
    try {
      await ref
          .read(visitsProvider.notifier)
          .reschedule(
            reference: v.reference,
            request: ViewingRequest(
              dateKey: toDateKey(_selected!),
              time: _slot!,
              contactName: v.contactName,
              contactEmail: v.contactEmail,
              contactPhone: v.contactPhone,
              note: v.note,
            ),
          );
      ref.invalidate(availableSlotsProvider(v.listingId));
      if (!mounted) return;
      Navigator.pop(context);
      showKsnToast(
        context,
        'New time saved. The buyer has been notified in KSN.',
      );
    } on KsnActionException catch (e) {
      if (mounted) {
        showKsnToast(context, e.message);
        ref.invalidate(availableSlotsProvider(v.listingId));
        setState(() => _saving = false);
      }
    } catch (_) {
      if (mounted) {
        showKsnToast(context, 'Unable to reschedule this visit.');
        ref.invalidate(availableSlotsProvider(v.listingId));
        setState(() => _saving = false);
      }
    }
  }

  String _slotStatus({
    required bool isCurrent,
    required bool isSelected,
    required bool available,
  }) {
    if (isCurrent) return isSelected ? 'Current · Selected' : 'Current';
    if (isSelected) return 'Selected';
    return available ? 'Available' : 'Taken';
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.viewing;
    final lot = widget.listing;
    final slotsAsync = ref.watch(availableSlotsProvider(v.listingId));
    final slotMap = slotsAsync.valueOrNull ?? const <String, List<String>>{};
    final now = DateTime.now();
    final firstMonth = DateTime(now.year, now.month);
    final lastMonth = maxBookableDate(now);
    final last = DateTime(lastMonth.year, lastMonth.month);
    final first = DateTime(_month.year, _month.month, 1);
    final days = DateUtils.getDaysInMonth(_month.year, _month.month);
    final lead = first.weekday % 7;
    final selectedKey = _selected == null ? null : toDateKey(_selected!);
    final daySlots = selectedKey == null
        ? const <String>[]
        : slotMap[selectedKey] ?? const <String>[];
    final unchanged = selectedKey == v.dateKey && _slot == v.time;
    final canSave =
        !_saving &&
        selectedKey != null &&
        _slot != null &&
        daySlots.contains(_slot) &&
        !unchanged;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * .9,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const KsnSheetHandle(),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'AGENT WORKSPACE · VISIT REQUEST',
                            style: KsnText.labelSm
                                .colored(KsnColors.tertiary)
                                .weight(FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Propose a new time.',
                            style: KsnText.headlineSm,
                          ),
                        ],
                      ),
                    ),
                    KsnIconButton(
                      Icons.close,
                      onTap: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                KsnCard(
                  color: KsnColors.surfaceLow,
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (lot != null) ...[
                        KsnImage(
                          lot.cover,
                          radius: KsnRadius.sm,
                          width: 76,
                          height: 62,
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              lot?.title ?? 'Listing unavailable',
                              style: KsnText.titleMd,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              lot != null
                                  ? '${lot.locationLine} · ${v.reference}'
                                  : v.reference,
                              style: KsnText.labelSm.variant,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Current: ${formatViewingDate(v.dateKey)} at ${formatViewingTime(v.time)}',
                              style: KsnText.labelSm
                                  .colored(KsnColors.primary)
                                  .weight(FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_months[_month.month - 1]} ${_month.year}',
                        style: KsnText.titleMd,
                      ),
                    ),
                    KsnIconButton(
                      Icons.chevron_left,
                      filled: true,
                      size: 36,
                      color: _month.isAfter(firstMonth)
                          ? null
                          : KsnColors.outline,
                      onTap: _month.isAfter(firstMonth)
                          ? () => _changeMonth(-1)
                          : null,
                    ),
                    const SizedBox(width: 8),
                    KsnIconButton(
                      Icons.chevron_right,
                      filled: true,
                      size: 36,
                      color: _month.isBefore(last) ? null : KsnColors.outline,
                      onTap: _month.isBefore(last)
                          ? () => _changeMonth(1)
                          : null,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final d in const [
                      'Sun',
                      'Mon',
                      'Tue',
                      'Wed',
                      'Thu',
                      'Fri',
                      'Sat',
                    ])
                      Expanded(
                        child: Center(
                          child: Text(d, style: KsnText.labelSm.variant),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                GridView.count(
                  crossAxisCount: 7,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 4,
                  children: [
                    for (var i = 0; i < lead; i++) const SizedBox.shrink(),
                    for (var d = 1; d <= days; d++)
                      Builder(
                        builder: (_) {
                          final day = DateTime(_month.year, _month.month, d);
                          final key = toDateKey(day);
                          final dayList = slotMap[key] ?? const <String>[];
                          final isEnabled =
                              isBookableDay(day, now: now) &&
                              dayList.isNotEmpty;
                          final isSelected =
                              _selected != null &&
                              DateUtils.isSameDay(day, _selected);
                          return GestureDetector(
                            key: Key('agent-reschedule-day-$d'),
                            onTap: isEnabled
                                ? () => setState(() {
                                    _selected = day;
                                    if (_slot == null ||
                                        !dayList.contains(_slot)) {
                                      _slot = null;
                                    }
                                  })
                                : null,
                            child: Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? KsnColors.primary
                                    : isEnabled
                                    ? KsnColors.primaryContainer.withValues(
                                        alpha: .35,
                                      )
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(
                                  KsnRadius.md,
                                ),
                              ),
                              child: Text(
                                '$d',
                                style: KsnText.labelLg.tabular.colored(
                                  isSelected
                                      ? Colors.white
                                      : isEnabled
                                      ? KsnColors.onSurface
                                      : KsnColors.outlineVariant,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                if (slotsAsync.isLoading)
                  Row(
                    children: [
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: KsnColors.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Checking live availability…',
                          style: KsnText.bodyMd.variant,
                        ),
                      ),
                    ],
                  )
                else if (slotsAsync.hasError)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      KsnNotice(
                        message: repositoryErrorMessage(
                          slotsAsync.error,
                          'Unable to load open times. Please try again.',
                        ),
                        tone: KsnNoticeTone.error,
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: () =>
                            ref.invalidate(availableSlotsProvider(v.listingId)),
                        child: Text(
                          'Try again',
                          style: KsnText.labelMd.colored(KsnColors.primary),
                        ),
                      ),
                    ],
                  )
                else if (selectedKey == null)
                  Text(
                    'Pick a day to see times.',
                    style: KsnText.bodyMd.variant,
                  )
                else ...[
                  Text(
                    'Times for ${formatViewingDate(selectedKey)}',
                    style: KsnText.labelMd.variant.weight(FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final width = (constraints.maxWidth - 8) / 2;
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final option in kTimeSlots)
                            SizedBox(
                              width: width,
                              child: Builder(
                                builder: (_) {
                                  final available = daySlots.contains(
                                    option.value,
                                  );
                                  final isCurrent =
                                      selectedKey == v.dateKey &&
                                      option.value == v.time;
                                  final isSelected = _slot == option.value;
                                  final status = _slotStatus(
                                    isCurrent: isCurrent,
                                    isSelected: isSelected,
                                    available: available,
                                  );
                                  final enabled = available && !_saving;
                                  final bg = isSelected
                                      ? KsnColors.primary
                                      : isCurrent
                                      ? KsnColors.secondaryContainer
                                      : available
                                      ? KsnColors.surface
                                      : KsnColors.surfaceContainer.withValues(
                                          alpha: .5,
                                        );
                                  final fg = isSelected
                                      ? KsnColors.onPrimary
                                      : isCurrent
                                      ? KsnColors.onSecondaryContainer
                                      : available
                                      ? KsnColors.onSurface
                                      : KsnColors.outline;
                                  final border = isSelected
                                      ? KsnColors.primary
                                      : available
                                      ? KsnColors.primary.withValues(alpha: .5)
                                      : KsnColors.outlineVariant;
                                  return GestureDetector(
                                    key: Key(
                                      'agent-reschedule-slot-${option.value}',
                                    ),
                                    onTap: enabled
                                        ? () => setState(
                                            () => _slot = option.value,
                                          )
                                        : null,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 9,
                                      ),
                                      decoration: BoxDecoration(
                                        color: bg,
                                        borderRadius: BorderRadius.circular(
                                          KsnRadius.md,
                                        ),
                                        border: Border.all(color: border),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            option.label,
                                            style: KsnText.labelLg.colored(fg),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            status,
                                            style: KsnText.labelSm.colored(
                                              isSelected
                                                  ? KsnColors.onPrimary
                                                        .withValues(alpha: .8)
                                                  : fg.withValues(alpha: .8),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
                const SizedBox(height: 16),
                KsnButton(
                  label: 'Keep current time',
                  style: KsnButtonStyle.outlined,
                  height: 46,
                  onPressed: _saving ? null : () => Navigator.pop(context),
                ),
                const SizedBox(height: 8),
                KsnButton(
                  label: _saving ? 'Saving…' : 'Save new time',
                  icon: Icons.event_available_outlined,
                  height: 46,
                  onPressed: canSave ? _submit : null,
                ),
                const SizedBox(height: 10),
                Text(
                  'The buyer gets a KSN notification with the updated time.',
                  style: KsnText.labelSm.variant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
