import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/handover_docs.dart';
import '../data/handover_share.dart';
import '../data/repositories/repo_errors.dart';
import '../models/handover.dart';
import '../models/negotiation.dart';
import 'providers.dart';
import 'reservations_providers.dart';

final handoverSharerProvider = Provider<HandoverFileSharer>(
  (ref) => shareHandoverFiles,
);

class HandoverPacketNotifier
    extends FamilyAsyncNotifier<HandoverPacket?, String> {
  @override
  Future<HandoverPacket?> build(String reference) async {
    final userId = ref.watch(authUserIdProvider);
    if (userId == null) return null;
    final reservations = await ref.watch(reservationsProvider.future);
    Reservation? reservation;
    for (final item in reservations) {
      if (item.reference == reference) {
        reservation = item;
        break;
      }
    }
    if (reservation == null ||
        reservation.buyerId != userId ||
        reservation.isCancelled) {
      return null;
    }
    final repo = ref.watch(handoverRepositoryProvider);
    final packet = await repo.fetchPacket(
      userId: userId,
      reservationId: reservation.id,
    );
    return packet ?? HandoverPacket.pendingFor(reservation);
  }

  Future<void> refresh() async {
    final reference = arg;
    final userId = ref.read(authUserIdProvider);
    if (userId == null) {
      state = const AsyncData(null);
      return;
    }
    final repo = ref.read(handoverRepositoryProvider);
    state = await AsyncValue.guard(() async {
      final reservations = await ref.read(reservationsProvider.future);
      Reservation? reservation;
      for (final item in reservations) {
        if (item.reference == reference) {
          reservation = item;
          break;
        }
      }
      if (reservation == null ||
          reservation.buyerId != userId ||
          reservation.isCancelled) {
        return null;
      }
      final packet = await repo.fetchPacket(
        userId: userId,
        reservationId: reservation.id,
      );
      return packet ?? HandoverPacket.pendingFor(reservation);
    });
  }

  Future<HandoverPacket> toggleTask({
    required Reservation reservation,
    required HandoverPacket packet,
    required String taskId,
    required bool done,
  }) async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null || reservation.buyerId != userId) {
      throw const KsnActionException(
        'Please sign in to update your handover packet.',
      );
    }
    final next = {
      for (final id in kHandoverChecklistIds)
        id: id == taskId ? done : packet.taskDone(id),
    };
    final previous = state.valueOrNull;
    state = AsyncData(packet.copyWithChecklist(next));
    final repo = ref.read(handoverRepositoryProvider);
    try {
      final saved = await repo.saveChecklist(
        userId: userId,
        reservation: reservation,
        checklist: next,
      );
      state = AsyncData(saved);
      return saved;
    } catch (error) {
      if (previous != null) state = AsyncData(previous);
      throw KsnActionException(handoverErrorMessage(error));
    }
  }
}

final handoverPacketProvider =
    AsyncNotifierProvider.family<
      HandoverPacketNotifier,
      HandoverPacket?,
      String
    >(HandoverPacketNotifier.new);

class AgentHandoverPacketNotifier
    extends FamilyAsyncNotifier<HandoverPacket?, String> {
  @override
  Future<HandoverPacket?> build(String reference) async {
    final userId = ref.watch(authUserIdProvider);
    final isAgent = ref.watch(isActiveAgentProvider);
    if (userId == null || !isAgent) return null;
    final reservations = await ref.watch(agentReservationsProvider.future);
    Reservation? reservation;
    for (final item in reservations) {
      if (item.reference == reference) {
        reservation = item;
        break;
      }
    }
    if (reservation == null ||
        reservation.agentId != userId ||
        reservation.isCancelled) {
      return null;
    }
    final repo = ref.watch(handoverRepositoryProvider);
    final packet = await repo.fetchAgentPacket(
      userId: userId,
      reservationId: reservation.id,
    );
    return packet ?? HandoverPacket.pendingFor(reservation);
  }

  Future<void> refresh() async {
    final reference = arg;
    final userId = ref.read(authUserIdProvider);
    if (userId == null || !ref.read(isActiveAgentProvider)) {
      state = const AsyncData(null);
      return;
    }
    final repo = ref.read(handoverRepositoryProvider);
    state = await AsyncValue.guard(() async {
      final reservations = await ref.read(agentReservationsProvider.future);
      Reservation? reservation;
      for (final item in reservations) {
        if (item.reference == reference) {
          reservation = item;
          break;
        }
      }
      if (reservation == null ||
          reservation.agentId != userId ||
          reservation.isCancelled) {
        return null;
      }
      final packet = await repo.fetchAgentPacket(
        userId: userId,
        reservationId: reservation.id,
      );
      return packet ?? HandoverPacket.pendingFor(reservation);
    });
  }

  void _requireAdvisor(Reservation reservation) {
    final userId = ref.read(authUserIdProvider);
    if (userId == null ||
        !ref.read(isActiveAgentProvider) ||
        reservation.agentId != userId) {
      throw const KsnActionException(
        'Only the listing’s advisor can update handover documents.',
      );
    }
  }

  Future<HandoverPacket> uploadDocument({
    required Reservation reservation,
    required String docId,
    required HandoverDocPick pick,
    required String detail,
  }) async {
    _requireAdvisor(reservation);
    if (!kHandoverDocumentDefs.any((def) => def.id == docId)) {
      throw const KsnActionException('That handover document is not recognised.');
    }
    final pickError = handoverDocPickError(pick);
    if (pickError != null) throw KsnActionException(pickError);
    final detected = detectHandoverDocMime(pick.bytes);
    if (detected == null) {
      throw const KsnActionException(
        'Choose a JPEG, PNG, WebP, or PDF document.',
      );
    }
    final trimmedDetail = detail.trim();
    if (trimmedDetail.length > 200) {
      throw const KsnActionException(
        'Keep the document detail under 200 characters.',
      );
    }
    final current = state.valueOrNull ?? HandoverPacket.pendingFor(reservation);
    HandoverDocument? previous;
    for (final doc in current.documents) {
      if (doc.id == docId) previous = doc;
    }
    final repo = ref.read(handoverRepositoryProvider);
    final HandoverPacket saved;
    try {
      saved = await repo.uploadAgentDocument(
        reservation: reservation,
        docId: docId,
        bytes: pick.bytes,
        fileName: pick.name,
        mime: detected.mime,
        extension: detected.extension,
        detail: trimmedDetail,
        previousPath: previous != null && previous.isReady
            ? previous.storagePath
            : null,
      );
    } catch (error) {
      throw KsnActionException(handoverErrorMessage(error));
    }
    state = AsyncData(saved);
    return saved;
  }

  Future<HandoverPacket> setCheckIn({
    required Reservation reservation,
    required bool scheduled,
  }) async {
    _requireAdvisor(reservation);
    final current = state.valueOrNull;
    if (current == null) {
      throw const KsnActionException('We could not find that handover packet.');
    }
    state = AsyncData(current.copyWithCheckIn(scheduled));
    final repo = ref.read(handoverRepositoryProvider);
    final HandoverPacket saved;
    try {
      saved = await repo.scheduleCheckIn(
        reservationId: reservation.id,
        scheduled: scheduled,
      );
    } catch (error) {
      state = AsyncData(current);
      throw KsnActionException(handoverErrorMessage(error));
    }
    state = AsyncData(saved);
    return saved;
  }

  Future<HandoverPacket> sendPacket({required Reservation reservation}) async {
    _requireAdvisor(reservation);
    final current = state.valueOrNull ?? HandoverPacket.pendingFor(reservation);
    if (!current.allReady) {
      throw const KsnActionException(
        'Upload all five closing documents before sending the handover packet.',
      );
    }
    final repo = ref.read(handoverRepositoryProvider);
    final HandoverPacket saved;
    try {
      saved = await repo.sendPacket(reservationId: reservation.id);
    } catch (error) {
      throw KsnActionException(handoverErrorMessage(error));
    }
    state = AsyncData(saved);
    return saved;
  }
}

final agentHandoverPacketProvider =
    AsyncNotifierProvider.family<
      AgentHandoverPacketNotifier,
      HandoverPacket?,
      String
    >(AgentHandoverPacketNotifier.new);
