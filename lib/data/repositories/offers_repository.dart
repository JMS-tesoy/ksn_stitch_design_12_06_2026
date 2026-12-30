import 'package:supabase/supabase.dart';

import '../../models/negotiation.dart';

class OffersRepository {
  OffersRepository(this.client);
  final SupabaseClient? client;

  Future<List<Offer>> fetchMine(String userId) async {
    final c = client;
    if (c == null) return const [];
    final rows = await c
        .from('offers')
        .select('*, offer_events(*)')
        .eq('buyer_id', userId)
        .order('created_at', ascending: false);
    return (rows as List)
        .map((row) => Offer.fromRow(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  Future<List<Offer>> fetchForAgent(String userId) async {
    final c = client;
    if (c == null) return const [];
    final rows = await c
        .from('offers')
        .select('*, offer_events(*)')
        .eq('agent_id', userId)
        .order('created_at', ascending: false);
    return (rows as List)
        .map((row) => Offer.fromRow(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  Future<Offer?> fetchByReference(String reference) async {
    final c = client;
    if (c == null) return null;
    final row = await c
        .from('offers')
        .select('*, offer_events(*)')
        .eq('reference', reference)
        .maybeSingle();
    if (row == null) return null;
    return Offer.fromRow(Map<String, dynamic>.from(row));
  }

  Future<Offer> _withEvents(Map<String, dynamic> row) async {
    final reference = row['reference']?.toString() ?? '';
    try {
      final fresh = await fetchByReference(reference);
      if (fresh != null) return fresh;
    } catch (_) {}
    return Offer.fromRow(row);
  }

  Future<Offer> submit({
    required String listingId,
    required int amount,
    required String terms,
    required String message,
    required String name,
    required String email,
    required String phone,
  }) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'submit_offer',
      params: {
        'p_listing_id': listingId,
        'p_amount': amount,
        'p_terms': terms,
        'p_message': message,
        'p_name': name,
        'p_email': email,
        'p_phone': phone,
      },
    );
    return _withEvents(Map<String, dynamic>.from(data as Map));
  }

  Future<Offer> withdraw(String reference) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'withdraw_offer',
      params: {'p_reference': reference},
    );
    return _withEvents(Map<String, dynamic>.from(data as Map));
  }

  Future<Offer> agentRespondToOffer(
    String reference,
    String action, {
    int? counterAmount,
    String? note,
  }) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'agent_respond_to_offer',
      params: {
        'p_reference': reference,
        'p_action': action,
        'p_counter_amount': counterAmount,
        'p_note': note,
      },
    );
    return _withEvents(Map<String, dynamic>.from(data as Map));
  }

  Future<Offer> buyerCounter(String reference, {required int amount}) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'buyer_counter_offer',
      params: {'p_reference': reference, 'p_amount': amount},
    );
    return _withEvents(Map<String, dynamic>.from(data as Map));
  }

  /// Releases expired reservation holds and offer counters before offers are
  /// read. Failures are ignored so reads never fail because expiry did not run.
  Future<void> expireStale() async {
    final c = client;
    if (c == null) return;
    try {
      await c.rpc('expire_stale_offers');
    } catch (_) {}
    try {
      await c.rpc('expire_stale_reservations');
    } catch (_) {}
  }

  Future<Offer> respond(String reference, {required bool accept}) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'respond_to_offer',
      params: {'p_reference': reference, 'p_accept': accept},
    );
    return _withEvents(Map<String, dynamic>.from(data as Map));
  }

  RealtimeChannel? watchChanges(String userId, void Function() onChange) {
    final c = client;
    if (c == null) return null;
    final channel = c.channel(
      'offers-$userId-${DateTime.now().microsecondsSinceEpoch}',
    );
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'offers',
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
      'agent-offers-$userId-${DateTime.now().microsecondsSinceEpoch}',
    );
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'offers',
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
