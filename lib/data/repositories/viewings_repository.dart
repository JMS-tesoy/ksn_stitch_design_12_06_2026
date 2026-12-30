import 'package:supabase/supabase.dart';

import '../../models/listing.dart';

class ViewingRequest {
  const ViewingRequest({
    required this.dateKey,
    required this.time,
    required this.contactName,
    required this.contactEmail,
    required this.contactPhone,
    this.note = '',
    this.visitFormat = kVisitFormatInPerson,
    this.localRepresentative = '',
  });

  final String dateKey, time, contactName, contactEmail, contactPhone, note;
  final String visitFormat, localRepresentative;
}

class ViewingsRepository {
  ViewingsRepository(this.client);
  final SupabaseClient? client;

  Future<List<Viewing>> fetchMine() async {
    final c = client;
    if (c == null) return const [];
    final rows = await c
        .from('viewings')
        .select('*')
        .order('date_key', ascending: true);
    return (rows as List)
        .map((row) => Viewing.fromRow(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  /// Available slots keyed by `date_key`, limited to the `[from, to]` window.
  Future<Map<String, List<String>>> availableSlots({
    required String listingId,
    required String from,
    required String to,
  }) async {
    final c = client;
    if (c == null) return const {};
    final rows = await c.rpc(
      'available_slots',
      params: {'p_listing_id': listingId, 'p_from': from, 'p_to': to},
    );
    final grouped = <String, List<String>>{};
    for (final row in (rows as List)) {
      final map = Map<String, dynamic>.from(row as Map);
      final dateKey = map['date_key']?.toString() ?? '';
      final slot = map['time_slot']?.toString() ?? '';
      if (dateKey.isEmpty || slot.isEmpty) continue;
      (grouped[dateKey] ??= []).add(slot);
    }
    return grouped;
  }

  Future<Viewing> request({
    required String listingId,
    required ViewingRequest request,
  }) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'request_viewing',
      params: {
        'p_listing_id': listingId,
        'p_date': request.dateKey,
        'p_time': request.time,
        'p_name': request.contactName,
        'p_email': request.contactEmail,
        'p_phone': request.contactPhone,
        'p_note': request.note,
        'p_visit_format': request.visitFormat,
        'p_local_representative': request.localRepresentative,
      },
    );
    return Viewing.fromRow(Map<String, dynamic>.from(data as Map));
  }

  Future<Viewing> reschedule({
    required String reference,
    required ViewingRequest request,
  }) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'reschedule_viewing',
      params: {
        'p_reference': reference,
        'p_date': request.dateKey,
        'p_time': request.time,
        'p_name': request.contactName,
        'p_email': request.contactEmail,
        'p_phone': request.contactPhone,
        'p_note': request.note,
        'p_visit_format': request.visitFormat,
        'p_local_representative': request.localRepresentative,
      },
    );
    return Viewing.fromRow(Map<String, dynamic>.from(data as Map));
  }

  Future<Viewing> cancel(String reference) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'cancel_viewing',
      params: {'p_reference': reference},
    );
    return Viewing.fromRow(Map<String, dynamic>.from(data as Map));
  }

  Future<Viewing> updateStatus({
    required String reference,
    required String status,
  }) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'update_viewing_status',
      params: {'p_reference': reference, 'p_status': status},
    );
    return Viewing.fromRow(Map<String, dynamic>.from(data as Map));
  }
}
