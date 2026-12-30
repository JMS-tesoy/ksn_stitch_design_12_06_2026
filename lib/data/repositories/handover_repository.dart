import 'dart:typed_data';

import 'package:supabase/supabase.dart';

import '../../models/handover.dart';
import '../../models/negotiation.dart';
import '../handover_docs.dart';

class HandoverRepository {
  HandoverRepository(this.client);
  final SupabaseClient? client;

  SupabaseClient _requireClient() {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    return c;
  }

  Map<String, dynamic> _row(Object? raw) =>
      Map<String, dynamic>.from(raw as Map);

  Future<HandoverPacket?> fetchPacket({
    required String userId,
    required String reservationId,
  }) async {
    final c = client;
    if (c == null) return null;
    final row = await c
        .from('handover_packets')
        .select('*')
        .eq('reservation_id', reservationId)
        .eq('buyer_id', userId)
        .maybeSingle();
    if (row == null) return null;
    return HandoverPacket.fromRow(_row(row));
  }

  Future<HandoverPacket?> fetchAgentPacket({
    required String userId,
    required String reservationId,
  }) async {
    final c = client;
    if (c == null) return null;
    final row = await c
        .from('handover_packets')
        .select('*')
        .eq('reservation_id', reservationId)
        .eq('agent_id', userId)
        .maybeSingle();
    if (row == null) return null;
    return HandoverPacket.fromRow(_row(row));
  }

  Future<void> _removeHandoverObject(
    String reservationId,
    String path,
  ) async {
    final c = client;
    if (c == null) return;
    if (!isValidHandoverDocPath(path, reservationId)) return;
    try {
      await c.storage.from(kHandoverBucket).remove([path]);
    } catch (_) {}
  }

  Future<HandoverPacket> uploadAgentDocument({
    required Reservation reservation,
    required String docId,
    required Uint8List bytes,
    required String fileName,
    required String mime,
    required String extension,
    required String detail,
    String? previousPath,
  }) async {
    final c = _requireClient();
    final trimmedDetail = detail.trim();
    if (trimmedDetail.length > 200) {
      throw StateError('INVALID_DETAIL');
    }
    final trimmedName = fileName.trim();
    final name = trimmedName.length > 160
        ? trimmedName.substring(0, 160)
        : trimmedName;
    final path = newHandoverDocPath(reservation.id, extension);
    try {
      await c.storage
          .from(kHandoverBucket)
          .uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              cacheControl: '300',
              contentType: mime,
              upsert: false,
            ),
          );
    } catch (error) {
      final text = error.toString().toLowerCase();
      if (text.contains('413') ||
          text.contains('too large') ||
          text.contains('maximum allowed size')) {
        throw StateError('HANDOVER_UPLOAD_TOO_LARGE');
      }
      throw StateError('HANDOVER_UPLOAD_FAILED');
    }
    final HandoverPacket saved;
    try {
      final data = await c.rpc(
        'save_handover_document',
        params: {
          'p_reservation_id': reservation.id,
          'p_doc_id': docId,
          'p_path': path,
          'p_name': name,
          'p_detail': trimmedDetail,
        },
      );
      saved = HandoverPacket.fromRow(_row(data));
    } catch (_) {
      await _removeHandoverObject(reservation.id, path);
      rethrow;
    }
    if (previousPath != null && previousPath != path) {
      await _removeHandoverObject(reservation.id, previousPath);
    }
    return saved;
  }

  Future<HandoverPacket> scheduleCheckIn({
    required String reservationId,
    required bool scheduled,
  }) async {
    final c = _requireClient();
    final data = await c.rpc(
      'schedule_handover_checkin',
      params: {
        'p_reservation_id': reservationId,
        'p_scheduled': scheduled,
      },
    );
    return HandoverPacket.fromRow(_row(data));
  }

  Future<HandoverPacket> sendPacket({required String reservationId}) async {
    final c = _requireClient();
    final data = await c.rpc(
      'send_handover_packet',
      params: {'p_reservation_id': reservationId},
    );
    return HandoverPacket.fromRow(_row(data));
  }

  Future<HandoverPacket> saveChecklist({
    required String userId,
    required Reservation reservation,
    required Map<String, bool> checklist,
  }) async {
    final c = _requireClient();
    final data = await c.rpc(
      'save_handover_checklist',
      params: {
        'p_reservation_id': reservation.id,
        'p_checklist': {
          for (final id in kHandoverChecklistIds) id: checklist[id] == true,
        },
      },
    );
    return HandoverPacket.fromRow(_row(data));
  }

  Future<List<HandoverFile>> downloadDocuments({
    required String userId,
    required String reservationId,
    required List<String> documentIds,
  }) async {
    final c = _requireClient();
    final packet = await fetchPacket(
      userId: userId,
      reservationId: reservationId,
    );
    if (packet == null) throw StateError('HANDOVER_NOT_FOUND');
    final wanted = documentIds.toSet();
    final selected = packet.documents
        .where(
          (doc) =>
              wanted.contains(doc.id) &&
              doc.isReady &&
              isValidHandoverDocPath(doc.storagePath, reservationId),
        )
        .toList();
    if (selected.isEmpty) {
      throw StateError('HANDOVER_DOCUMENT_UNAVAILABLE');
    }
    final files = <HandoverFile>[];
    for (final doc in selected) {
      final bytes = await c.storage
          .from(kHandoverBucket)
          .download(doc.storagePath);
      files.add(
        HandoverFile(name: doc.downloadName, mime: doc.mime, bytes: bytes),
      );
    }
    return files;
  }
}
