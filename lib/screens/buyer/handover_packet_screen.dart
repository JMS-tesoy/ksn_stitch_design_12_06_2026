import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/repositories/repo_errors.dart';
import '../../models/handover.dart';
import '../../models/listing.dart';
import '../../models/negotiation.dart';
import '../../router/navigation.dart';
import '../../state/handover_providers.dart';
import '../../state/listings_providers.dart';
import '../../state/providers.dart';
import '../../state/reservations_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';
import 'negotiation_common.dart';

class HandoverPacketScreen extends ConsumerStatefulWidget {
  const HandoverPacketScreen({super.key, required this.reference});

  final String reference;

  @override
  ConsumerState<HandoverPacketScreen> createState() =>
      _HandoverPacketScreenState();
}

class _HandoverPacketScreenState extends ConsumerState<HandoverPacketScreen> {
  String? _downloadingDocId;
  bool _sharingBundle = false;
  final Set<String> _savingTasks = {};

  String _errorText(Object error, String fallback) =>
      error is StateError ? handoverErrorMessage(error) : fallback;

  Future<void> _toggleTask(
    Reservation reservation,
    HandoverPacket packet,
    String taskId,
    bool done,
  ) async {
    if (_savingTasks.contains(taskId)) return;
    setState(() => _savingTasks.add(taskId));
    try {
      await ref
          .read(handoverPacketProvider(widget.reference).notifier)
          .toggleTask(
            reservation: reservation,
            packet: packet,
            taskId: taskId,
            done: done,
          );
    } on KsnActionException catch (error) {
      if (mounted) showKsnToast(context, error.message);
    } catch (_) {
      if (mounted) {
        showKsnToast(
          context,
          'Unable to save that task. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _savingTasks.remove(taskId));
    }
  }

  Future<void> _downloadDocument(
    Reservation reservation,
    HandoverDocument doc,
  ) async {
    if (_downloadingDocId != null || _sharingBundle) return;
    final userId = ref.read(authUserIdProvider);
    if (userId == null) {
      showKsnToast(context, 'Please sign in to save handover documents.');
      return;
    }
    setState(() => _downloadingDocId = doc.id);
    try {
      final files = await ref
          .read(handoverRepositoryProvider)
          .downloadDocuments(
            userId: userId,
            reservationId: reservation.id,
            documentIds: [doc.id],
          );
      await ref.read(handoverSharerProvider)(
        files,
        subject: 'Handover document — ${reservation.reference}',
      );
      if (mounted) {
        showKsnToast(context, '${doc.downloadName} ready to save.');
      }
    } on KsnActionException catch (error) {
      if (mounted) showKsnToast(context, error.message);
    } catch (error) {
      if (mounted) {
        showKsnToast(
          context,
          _errorText(
            error,
            'Unable to prepare that document. Check your connection and try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _downloadingDocId = null);
    }
  }

  Future<void> _shareBundle(
    Reservation reservation,
    HandoverPacket packet,
  ) async {
    if (_sharingBundle || !packet.allReady) return;
    final userId = ref.read(authUserIdProvider);
    if (userId == null) {
      showKsnToast(context, 'Please sign in to save handover documents.');
      return;
    }
    setState(() => _sharingBundle = true);
    try {
      final files = await ref
          .read(handoverRepositoryProvider)
          .downloadDocuments(
            userId: userId,
            reservationId: reservation.id,
            documentIds: [for (final doc in packet.documents) doc.id],
          );
      await ref.read(handoverSharerProvider)(
        files,
        subject: 'KSN handover bundle — #${reservation.reference}',
      );
      if (mounted) {
        showKsnToast(
          context,
          'Saved all ${files.length} verified handover documents (#${reservation.reference})',
        );
      }
    } on KsnActionException catch (error) {
      if (mounted) showKsnToast(context, error.message);
    } catch (error) {
      if (mounted) {
        showKsnToast(
          context,
          _errorText(
            error,
            'Unable to prepare the handover bundle. Check your connection and try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sharingBundle = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = ref.watch(authUserIdProvider);
    final reservationsAsync = ref.watch(reservationsProvider);
    final catalog =
        ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];
    final reservations = reservationsAsync.valueOrNull ?? const <Reservation>[];
    Reservation? reservation;
    for (final item in reservations) {
      if (item.reference == widget.reference) {
        reservation = item;
        break;
      }
    }

    if (reservation == null) {
      if (reservationsAsync.isLoading && reservations.isEmpty) {
        return _shell(
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: KsnLoading(label: 'Loading your handover packet…'),
          ),
        );
      }
      if (reservationsAsync.hasError && reservations.isEmpty) {
        return _shell(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: KsnErrorView(
              message: repositoryErrorMessage(
                reservationsAsync.error,
                'Unable to load your handover packet. Check your connection and try again.',
              ),
              onRetry: () => ref.read(reservationsProvider.notifier).refresh(),
            ),
          ),
        );
      }
      return _notFound();
    }

    if (userId == null || reservation.buyerId != userId) {
      return _notFound();
    }
    if (reservation.isCancelled) {
      return _shell(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 24),
            const KsnEmptyView(
              message:
                  'This reservation was released. Handover documents are not available for a released reservation.',
              icon: Icons.folder_off_outlined,
            ),
            const SizedBox(height: 8),
            KsnButton(
              label: 'View your reservations',
              onPressed: () => context.go('/buyer/reservations'),
            ),
          ],
        ),
      );
    }

    final current = reservation;
    final listing = findNegotiationListing(catalog, current.listingId);
    final packetAsync = ref.watch(handoverPacketProvider(current.reference));
    if (packetAsync.isLoading && !packetAsync.hasValue) {
      return _shell(
        subtitle: _subtitle(current),
        child: const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: KsnLoading(label: 'Loading your handover packet…'),
        ),
      );
    }
    if (packetAsync.hasError && !packetAsync.hasValue) {
      return _shell(
        subtitle: _subtitle(current),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 32),
          child: KsnErrorView(
            message: repositoryErrorMessage(
              packetAsync.error,
              'Unable to load your handover packet. Check your connection and try again.',
            ),
            onRetry: () => ref
                .read(handoverPacketProvider(current.reference).notifier)
                .refresh(),
          ),
        ),
      );
    }
    final packet = packetAsync.valueOrNull;
    if (packet == null) return _notFound();

    final checklistItems = handoverChecklistItems(city: listing?.city ?? '');
    final doneCount = packet.checklistDoneFor(checklistItems);

    return KsnPage(
      title: 'My Handover Packet',
      subtitle: _subtitle(current),
      trailing: KsnPill(
        '${packet.readyCount}/${packet.total} Verified',
        key: const ValueKey('handover-verified-pill'),
        bg: packet.allReady
            ? KsnColors.primaryContainer
            : KsnColors.surfaceContainer,
        fg: packet.allReady
            ? KsnColors.onPrimaryContainer
            : KsnColors.onSurfaceVariant,
      ),
      onBack: () => ksnPop(context, fallback: '/buyer/reservations'),
      onRefresh: () async {
        await ref.read(reservationsProvider.notifier).refresh();
        await ref
            .read(handoverPacketProvider(current.reference).notifier)
            .refresh();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KsnCard(
            key: const ValueKey('handover-summary'),
            color: KsnColors.surfaceLow,
            onTap: listing == null
                ? null
                : () => context.push('/property/${listing.id}'),
            child: Row(
              children: [
                KsnImage(
                  listing?.cover ?? '',
                  width: 64,
                  height: 64,
                  radius: KsnRadius.md,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        listing == null
                            ? 'Listing no longer public'
                            : '${listingPrice(listing)} · ${sqm(listing.areaSqm.round())}',
                        style: KsnText.titleMd
                            .colored(KsnColors.primary)
                            .tabular,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        listing?.locationLine ??
                            'Reference ${current.listingId}',
                        style: KsnText.bodyMd,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Agent: KSN Property Finder advisor',
                        style: KsnText.labelSm.variant,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Text('Title & deed vault', style: KsnText.titleMd),
              ),
              const SizedBox(width: 8),
              Text(
                packet.allReady
                    ? 'ROD & BIR verified'
                    : '${packet.readyCount}/${packet.total} verified',
                key: const ValueKey('handover-vault-status'),
                style: KsnText.labelSm.colored(KsnColors.primary),
              ),
            ],
          ),
          const SizedBox(height: 10),
          KsnCard(
            color: KsnColors.surfaceLow,
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < packet.documents.length; i++) ...[
                  if (i > 0) const KsnDivider(),
                  _documentRow(current, packet.documents[i]),
                ],
              ],
            ),
          ),
          if (!packet.allReady) ...[
            const SizedBox(height: 12),
            KsnNotice(
              key: const ValueKey('handover-pending-notice'),
              message:
                  '${packet.pendingCount} of ${packet.total} documents are still pending. Your advisor updates each item as verification completes.',
            ),
          ],
          const SizedBox(height: 20),
          KsnCard(
            key: const ValueKey('handover-checklist'),
            color: KsnColors.secondaryContainer.withValues(alpha: .5),
            borderColor: KsnColors.warmSand,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Your post-closing tasks',
                        style: KsnText.titleMd,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$doneCount/${checklistItems.length} done',
                      key: const ValueKey('handover-task-count'),
                      style: KsnText.labelSm.colored(KsnColors.primary).tabular,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                for (var i = 0; i < checklistItems.length; i++)
                  _taskRow(current, packet, checklistItems[i], i + 1),
              ],
            ),
          ),
          const SizedBox(height: 20),
          KsnButton(
            key: const ValueKey('handover-save-bundle'),
            label: _sharingBundle
                ? 'Preparing bundle…'
                : 'Save complete handover bundle',
            icon: Icons.folder_zip_outlined,
            onPressed: packet.allReady && !_sharingBundle
                ? () => _shareBundle(current, packet)
                : null,
          ),
          if (!packet.allReady) ...[
            const SizedBox(height: 8),
            Text(
              'All five documents need to be verified before the complete bundle can be saved.',
              textAlign: TextAlign.center,
              style: KsnText.labelSm.variant,
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: KsnButton(
                  key: const ValueKey('handover-message-agent'),
                  label: 'Message agent',
                  style: KsnButtonStyle.tonal,
                  height: 46,
                  onPressed: () => context.push('/messages'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: KsnButton(
                  key: const ValueKey('handover-buying-guide'),
                  label: 'Buying guide',
                  style: KsnButtonStyle.outlined,
                  height: 46,
                  onPressed: () => context.push('/buying-guide'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _subtitle(Reservation reservation) =>
      'Ref #${reservation.reference} · '
      '${reservation.isCompleted ? 'Closed Lot' : 'Reservation'}';

  Widget _shell({String? subtitle, required Widget child}) => KsnPage(
    title: 'My Handover Packet',
    subtitle: subtitle ?? 'Ref #${widget.reference}',
    onBack: () => ksnPop(context, fallback: '/buyer/reservations'),
    child: child,
  );

  Widget _notFound() => _shell(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        const KsnEmptyView(
          message:
              'We could not find that handover packet. It may belong to another account, or the reservation may have been removed.',
          icon: Icons.folder_off_outlined,
        ),
        const SizedBox(height: 8),
        KsnButton(
          label: 'View your reservations',
          onPressed: () => context.go('/buyer/reservations'),
        ),
      ],
    ),
  );

  Widget _documentRow(Reservation reservation, HandoverDocument doc) {
    final busy = _downloadingDocId == doc.id;
    return Padding(
      key: ValueKey('handover-doc-${doc.id}'),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  doc.title,
                  style: KsnText.labelMd.weight(FontWeight.w600),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  doc.displayDetail,
                  style: KsnText.labelSm.variant,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (doc.isReady)
            InkWell(
              key: ValueKey('handover-doc-save-${doc.id}'),
              borderRadius: BorderRadius.circular(KsnRadius.md),
              onTap: busy || _sharingBundle
                  ? null
                  : () => _downloadDocument(reservation, doc),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: KsnColors.surface,
                  borderRadius: BorderRadius.circular(KsnRadius.md),
                  border: Border.all(color: KsnColors.outlineVariant),
                ),
                child: Text(
                  busy ? 'Preparing…' : (doc.isPdf ? 'Save PDF' : 'Download'),
                  style: KsnText.labelSm.colored(KsnColors.primary),
                ),
              ),
            )
          else
            KsnPill.sand(
              'Pending',
              key: ValueKey('handover-doc-pending-${doc.id}'),
            ),
        ],
      ),
    );
  }

  Widget _taskRow(
    Reservation reservation,
    HandoverPacket packet,
    ({String id, String label}) item,
    int index,
  ) {
    final done = packet.taskDone(item.id);
    final saving = _savingTasks.contains(item.id);
    return InkWell(
      key: ValueKey('handover-task-${item.id}'),
      borderRadius: BorderRadius.circular(KsnRadius.md),
      onTap: saving
          ? null
          : () => _toggleTask(reservation, packet, item.id, !done),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Text('$index. ${item.label}', style: KsnText.bodyMd),
            ),
            const SizedBox(width: 8),
            Icon(
              done ? Icons.check_box : Icons.check_box_outline_blank,
              key: ValueKey('handover-task-check-${item.id}'),
              size: 22,
              color: done ? KsnColors.primary : KsnColors.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
