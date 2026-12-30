import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/handover_docs.dart';
import '../../data/repositories/repo_errors.dart';
import '../../models/handover.dart';
import '../../models/listing.dart';
import '../../models/negotiation.dart';
import '../../router/navigation.dart';
import '../../state/agent_listings_providers.dart';
import '../../state/handover_providers.dart';
import '../../state/listings_providers.dart';
import '../../state/providers.dart';
import '../../state/reservations_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';
import '../buyer/negotiation_common.dart';

class AgentHandoverScreen extends ConsumerStatefulWidget {
  const AgentHandoverScreen({
    super.key,
    required this.reference,
    this.pickDocument,
  });

  final String reference;
  final Future<HandoverDocPick?> Function()? pickDocument;

  @override
  ConsumerState<AgentHandoverScreen> createState() =>
      _AgentHandoverScreenState();
}

class _AgentHandoverScreenState extends ConsumerState<AgentHandoverScreen> {
  String? _uploadingDocId;
  bool _savingCheckIn = false;
  bool _sending = false;

  Listing? _findListing(List<Listing> agentListings, List<Listing> catalog, String id) {
    if (id.isEmpty) return null;
    for (final listing in agentListings) {
      if (listing.id == id) return listing;
    }
    return findNegotiationListing(catalog, id);
  }

  Future<void> _upload(
    Reservation reservation,
    HandoverDocument doc,
  ) async {
    if (_uploadingDocId != null) return;
    final pick = await (widget.pickDocument ?? pickHandoverDocument)();
    if (pick == null || !mounted) return;
    final pickError = handoverDocPickError(pick);
    if (pickError != null) {
      showKsnToast(context, pickError);
      return;
    }
    final detail = await showKsnSheet<String>(
      context,
      (_) => _HandoverDetailSheet(
        docTitle: doc.title,
        fileName: pick.name,
        initialDetail: doc.detail,
      ),
    );
    if (detail == null || !mounted) return;
    setState(() => _uploadingDocId = doc.id);
    try {
      await ref
          .read(agentHandoverPacketProvider(reservation.reference).notifier)
          .uploadDocument(
            reservation: reservation,
            docId: doc.id,
            pick: pick,
            detail: detail,
          );
      if (mounted) {
        showKsnToast(
          context,
          '${doc.title} saved to packet #${reservation.reference}.',
        );
      }
    } on KsnActionException catch (error) {
      if (mounted) showKsnToast(context, error.message);
    } catch (_) {
      if (mounted) {
        showKsnToast(
          context,
          'Unable to upload that document. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingDocId = null);
    }
  }

  Future<void> _setCheckIn(
    Reservation reservation,
    HandoverPacket packet,
    bool scheduled,
  ) async {
    if (_savingCheckIn) return;
    setState(() => _savingCheckIn = true);
    try {
      await ref
          .read(agentHandoverPacketProvider(reservation.reference).notifier)
          .setCheckIn(reservation: reservation, scheduled: scheduled);
      if (mounted) {
        showKsnToast(
          context,
          scheduled
              ? '30-day courtesy check-in scheduled. The buyer checklist now includes it.'
              : '30-day courtesy check-in turned off.',
        );
      }
    } on KsnActionException catch (error) {
      if (mounted) showKsnToast(context, error.message);
    } catch (_) {
      if (mounted) {
        showKsnToast(
          context,
          'Unable to save that check-in. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _savingCheckIn = false);
    }
  }

  Future<void> _send(Reservation reservation, HandoverPacket packet) async {
    if (_sending || !packet.allReady) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(agentHandoverPacketProvider(reservation.reference).notifier)
          .sendPacket(reservation: reservation);
      if (mounted) {
        showKsnToast(
          context,
          'Handover packet sent. The buyer has been notified in KSN.',
        );
      }
    } on KsnActionException catch (error) {
      if (mounted) showKsnToast(context, error.message);
    } catch (_) {
      if (mounted) {
        showKsnToast(
          context,
          'Unable to send the handover packet. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _copyLink(String reference) {
    final link = handoverPacketLink(reference);
    Clipboard.setData(ClipboardData(text: link));
    showKsnToast(context, 'Packet link copied: $link');
  }

  @override
  Widget build(BuildContext context) {
    final userId = ref.watch(authUserIdProvider);
    final isAgent = ref.watch(isActiveAgentProvider);
    final reservationsAsync = ref.watch(agentReservationsProvider);
    final reservations =
        reservationsAsync.valueOrNull ?? const <Reservation>[];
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
            child: KsnLoading(label: 'Loading handover packet…'),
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
                'Unable to load the handover packet. Check your connection and try again.',
              ),
              onRetry: () =>
                  ref.read(agentReservationsProvider.notifier).refresh(),
            ),
          ),
        );
      }
      return _notFound();
    }
    if (userId == null || !isAgent || reservation.agentId != userId) {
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
              label: 'View reservations',
              onPressed: () => context.go('/agent/reservations'),
            ),
          ],
        ),
      );
    }
    final current = reservation;
    final agentListings =
        ref.watch(agentListingsProvider).valueOrNull ?? const <Listing>[];
    final catalog =
        ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];
    final listing = _findListing(agentListings, catalog, current.listingId);
    final packetAsync = ref.watch(
      agentHandoverPacketProvider(current.reference),
    );
    if (packetAsync.isLoading && !packetAsync.hasValue) {
      return _shell(
        subtitle: _subtitle(current),
        child: const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: KsnLoading(label: 'Loading handover packet…'),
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
              'Unable to load the handover packet. Check your connection and try again.',
            ),
            onRetry: () => ref
                .read(agentHandoverPacketProvider(current.reference).notifier)
                .refresh(),
          ),
        ),
      );
    }
    final packet = packetAsync.valueOrNull;
    if (packet == null) return _notFound();

    HandoverDocument? tct;
    for (final doc in packet.documents) {
      if (doc.id == 'tct') tct = doc;
    }
    final tctReady = tct?.isReady == true;
    final city = listing?.city ?? '';
    final place = city.trim().isEmpty ? 'Water District' : '$city Water District';
    final buyerName = current.contactName.trim().isEmpty
        ? 'Buyer'
        : current.contactName.trim();

    return KsnPage(
      title: 'Client Handover Packet',
      subtitle: _subtitle(current),
      trailing: KsnPill(
        tctReady ? 'TCT Ready' : 'TCT pending',
        key: const ValueKey('agent-handover-tct-pill'),
        bg: tctReady
            ? KsnColors.primaryContainer
            : KsnColors.surfaceContainer,
        fg: tctReady
            ? KsnColors.onPrimaryContainer
            : KsnColors.onSurfaceVariant,
      ),
      onBack: () => ksnPop(context, fallback: '/agent/reservations'),
      onRefresh: () async {
        await ref.read(agentReservationsProvider.notifier).refresh();
        await ref
            .read(agentHandoverPacketProvider(current.reference).notifier)
            .refresh();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KsnCard(
            key: const ValueKey('agent-handover-summary'),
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
                        'Buyer: $buyerName · ${reservationMethodLabel(current.method)}',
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
                child: Text(
                  'Verified handover documents',
                  style: KsnText.titleMd,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${packet.readyCount}/${packet.total} ready',
                key: const ValueKey('agent-handover-ready-count'),
                style: KsnText.labelSm.colored(KsnColors.primary).tabular,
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
              key: const ValueKey('agent-handover-pending-notice'),
              message:
                  '${packet.pendingCount} of ${packet.total} closing documents still need an upload before you can send the packet.',
            ),
          ],
          const SizedBox(height: 20),
          KsnCard(
            key: const ValueKey('agent-handover-checklist'),
            color: KsnColors.secondaryContainer.withValues(alpha: .5),
            borderColor: KsnColors.warmSand,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Post-closing buyer checklist', style: KsnText.titleMd),
                const SizedBox(height: 6),
                Text(
                  'Includes NORECO II meter transfer guide, $place application, and 12-month property check-in.',
                  style: KsnText.labelMd.variant,
                ),
                const SizedBox(height: 12),
                InkWell(
                  key: const ValueKey('agent-handover-checkin'),
                  borderRadius: BorderRadius.circular(KsnRadius.md),
                  onTap: _savingCheckIn
                      ? null
                      : () => _setCheckIn(
                          current,
                          packet,
                          !packet.checkInScheduled,
                        ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Schedule 30-day courtesy check-in',
                                style: KsnText.labelMd.weight(FontWeight.w600),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                packet.checkInScheduled
                                    ? 'Scheduled for 30 days after closing'
                                    : 'Not scheduled yet',
                                style: KsnText.labelSm.variant,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          packet.checkInScheduled
                              ? Icons.check_box
                              : Icons.check_box_outline_blank,
                          key: const ValueKey(
                            'agent-handover-checkin-check',
                          ),
                          size: 22,
                          color: packet.checkInScheduled
                              ? KsnColors.primary
                              : KsnColors.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (packet.isSent) ...[
            const SizedBox(height: 16),
            KsnNotice(
              key: const ValueKey('agent-handover-sent-notice'),
              tone: KsnNoticeTone.success,
              icon: Icons.mark_email_read_outlined,
              message:
                  'Handover packet sent to buyer on ${negotiationDateLabel(packet.handoverSentAt ?? '')}.',
            ),
          ],
          const SizedBox(height: 20),
          KsnButton(
            key: const ValueKey('agent-handover-send'),
            label: _sending
                ? 'Sending packet…'
                : 'Send handover packet to buyer',
            icon: Icons.send_outlined,
            onPressed: packet.allReady && !_sending
                ? () => _send(current, packet)
                : null,
          ),
          if (!packet.allReady) ...[
            const SizedBox(height: 8),
            Text(
              'Upload all five closing documents before sending the handover packet.',
              key: const ValueKey('agent-handover-send-hint'),
              textAlign: TextAlign.center,
              style: KsnText.labelSm.variant,
            ),
          ],
          const SizedBox(height: 10),
          OutlinedButton.icon(
            key: const ValueKey('agent-handover-message-buyer'),
            onPressed: () => context.push('/agent/inbox'),
            icon: const Icon(Icons.chat_bubble_outline, size: 20),
            label: const Text('Message buyer'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(KsnRadius.md),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            key: const ValueKey('agent-handover-copy-link'),
            onPressed: () => _copyLink(current.reference),
            icon: const Icon(Icons.link, size: 20),
            label: const Text('Copy packet link'),
            style: TextButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              foregroundColor: KsnColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  String _subtitle(Reservation reservation) =>
      'Ref #${reservation.reference} · '
      '${reservation.isCompleted ? 'Closed Deal' : 'Closing'}';

  Widget _shell({String? subtitle, required Widget child}) => KsnPage(
    title: 'Client Handover Packet',
    subtitle: subtitle ?? 'Ref #${widget.reference}',
    onBack: () => ksnPop(context, fallback: '/agent/reservations'),
    child: child,
  );

  Widget _notFound() => _shell(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        const KsnEmptyView(
          message:
              'We could not find that handover packet. It may belong to another advisor, or the reservation may have been removed.',
          icon: Icons.folder_off_outlined,
        ),
        const SizedBox(height: 8),
        KsnButton(
          label: 'View reservations',
          onPressed: () => context.go('/agent/reservations'),
        ),
      ],
    ),
  );

  Widget _documentRow(Reservation reservation, HandoverDocument doc) {
    final busy = _uploadingDocId == doc.id;
    final locked = _uploadingDocId != null && !busy;
    return Padding(
      key: ValueKey('agent-handover-doc-${doc.id}'),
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
                  doc.isReady
                      ? doc.displayDetail
                      : 'Pending upload — PDF, JPG, PNG, or WebP up to 5 MB',
                  style: KsnText.labelSm.variant,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                KsnPill(
                  doc.isReady
                      ? (doc.isPdf ? 'Ready · PDF' : 'Ready · Image')
                      : 'Pending',
                  key: ValueKey('agent-handover-doc-status-${doc.id}'),
                  bg: doc.isReady
                      ? KsnColors.primaryContainer
                      : KsnColors.secondaryContainer,
                  fg: doc.isReady
                      ? KsnColors.onPrimaryContainer
                      : KsnColors.onSecondaryContainer,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          KsnButton(
            key: ValueKey('agent-handover-upload-${doc.id}'),
            label: busy ? 'Uploading…' : (doc.isReady ? 'Replace' : 'Upload'),
            style: doc.isReady
                ? KsnButtonStyle.outlined
                : KsnButtonStyle.primary,
            height: 36,
            expand: false,
            onPressed: locked || busy ? null : () => _upload(reservation, doc),
          ),
        ],
      ),
    );
  }
}

class _HandoverDetailSheet extends StatefulWidget {
  const _HandoverDetailSheet({
    required this.docTitle,
    required this.fileName,
    required this.initialDetail,
  });

  final String docTitle, fileName, initialDetail;

  @override
  State<_HandoverDetailSheet> createState() => _HandoverDetailSheetState();
}

class _HandoverDetailSheetState extends State<_HandoverDetailSheet> {
  late final TextEditingController _detail = TextEditingController(
    text: widget.initialDetail,
  );
  String _error = '';

  @override
  void dispose() {
    _detail.dispose();
    super.dispose();
  }

  void _confirm() {
    final text = _detail.text.trim();
    if (text.length > 200) {
      setState(
        () => _error = 'Keep the document detail under 200 characters.',
      );
      return;
    }
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const KsnSheetHandle(),
              Text(
                'UPLOAD CLOSING DOCUMENT',
                style: KsnText.labelSm.variant.weight(FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(widget.docTitle, style: KsnText.headlineSm),
              const SizedBox(height: 8),
              Text(
                'Selected file: ${widget.fileName}',
                style: KsnText.labelMd.variant,
              ),
              const SizedBox(height: 12),
              KsnTextField(
                key: const ValueKey('handover-detail-input'),
                label: 'Document detail (optional)',
                hint: 'e.g. TCT No. 12345, issued by the Registry of Deeds',
                controller: _detail,
                maxLines: 2,
                errorText: _error.isEmpty ? null : _error,
                onChanged: (_) {
                  if (_error.isNotEmpty) setState(() => _error = '');
                },
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: KsnButton(
                      key: const ValueKey('handover-detail-cancel'),
                      label: 'Cancel',
                      style: KsnButtonStyle.outlined,
                      height: 44,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: KsnButton(
                      key: const ValueKey('handover-detail-confirm'),
                      label: 'Save document',
                      height: 44,
                      onPressed: _confirm,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
