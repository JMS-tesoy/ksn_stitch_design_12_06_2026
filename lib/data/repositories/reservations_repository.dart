import 'package:supabase/supabase.dart';

import '../../models/negotiation.dart';

class ReservationsRepository {
  ReservationsRepository(this.client);
  final SupabaseClient? client;

  Future<List<Reservation>> fetchMine(String userId) async {
    final c = client;
    if (c == null) return const [];
    final rows = await c
        .from('reservations')
        .select('*')
        .eq('buyer_id', userId)
        .order('reserved_at', ascending: false);
    return (rows as List)
        .map(
          (row) => Reservation.fromRow(Map<String, dynamic>.from(row as Map)),
        )
        .toList();
  }

  Future<List<Reservation>> fetchForAgent(String userId) async {
    final c = client;
    if (c == null) return const [];
    final rows = await c
        .from('reservations')
        .select('*')
        .eq('agent_id', userId)
        .order('reserved_at', ascending: false);
    return (rows as List)
        .map(
          (row) => Reservation.fromRow(Map<String, dynamic>.from(row as Map)),
        )
        .toList();
  }

  /// Releases expired reservation holds before reservations are read.
  /// Failures are ignored so reads never fail because expiry did not run.
  Future<void> expireStale() async {
    final c = client;
    if (c == null) return;
    try {
      await c.rpc('expire_stale_reservations');
    } catch (_) {}
  }

  Future<Reservation> create({
    required String listingId,
    required String method,
    required String name,
    required String email,
    required String phone,
  }) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'create_reservation',
      params: {
        'p_listing_id': listingId,
        'p_method': method,
        'p_name': name,
        'p_email': email,
        'p_phone': phone,
      },
    );
    return Reservation.fromRow(Map<String, dynamic>.from(data as Map));
  }

  Future<Reservation> advance(String reference) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'advance_reservation',
      params: {'p_reference': reference},
    );
    return Reservation.fromRow(Map<String, dynamic>.from(data as Map));
  }

  Future<Reservation> cancel(String reference) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'cancel_reservation',
      params: {'p_reference': reference},
    );
    return Reservation.fromRow(Map<String, dynamic>.from(data as Map));
  }

  RealtimeChannel? watchChanges(String userId, void Function() onChange) {
    final c = client;
    if (c == null) return null;
    final channel = c.channel(
      'reservations-$userId-${DateTime.now().microsecondsSinceEpoch}',
    );
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'reservations',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'buyer_id',
            value: userId,
          ),
          callback: (_) => onChange(),
        )
        .subscribe();
    return channel;
  }

  RealtimeChannel? watchAgentChanges(String userId, void Function() onChange) {
    final c = client;
    if (c == null) return null;
    final channel = c.channel(
      'agent-reservations-$userId-${DateTime.now().microsecondsSinceEpoch}',
    );
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'reservations',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'agent_id',
            value: userId,
          ),
          callback: (_) => onChange(),
        )
        .subscribe();
    return channel;
  }

  Future<void> unwatch(RealtimeChannel? channel) async {
    final c = client;
    if (c == null || channel == null) return;
    await c.removeChannel(channel);
  }
}
