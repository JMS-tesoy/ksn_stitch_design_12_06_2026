import 'package:supabase/supabase.dart';

import '../../models/listing.dart';

class AgentListingInput {
  const AgentListingInput({
    required this.title,
    required this.city,
    required this.barangay,
    required this.propertyType,
    required this.price,
    required this.areaSqm,
    required this.description,
    required this.titleStatus,
    required this.image,
  });

  final String title, city, barangay, propertyType;
  final int price;
  final double areaSqm;
  final String description, titleStatus, image;
}

class AgentListingsRepository {
  AgentListingsRepository(this.client);
  final SupabaseClient? client;

  Future<List<Listing>> fetchMine(String userId) async {
    final c = client;
    if (c == null) return const [];
    final rows = await c
        .from('listings')
        .select('*')
        .eq('agent_id', userId)
        .order('listed_at', ascending: false);
    return (rows as List)
        .map((row) => Listing.fromRow(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  Future<String> latestListingId(String userId) async {
    final c = client;
    if (c == null) return '';
    final rows = await c
        .from('listings')
        .select('id')
        .eq('agent_id', userId)
        .order('listed_at', ascending: false)
        .limit(1);
    for (final row in (rows as List)) {
      final id = Map<String, dynamic>.from(row as Map)['id'];
      if (id is String && id.isNotEmpty) return id;
    }
    return '';
  }

  Future<Listing> create(AgentListingInput input, {required String status}) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'upsert_my_listing',
      params: {
        'p_listing_id': '',
        'p_title': input.title,
        'p_city': input.city,
        'p_barangay': input.barangay,
        'p_property_type': input.propertyType,
        'p_price': input.price,
        'p_area_sqm': input.areaSqm,
        'p_description': input.description,
        'p_title_status': input.titleStatus,
        'p_image': input.image,
        'p_status': status,
      },
    );
    return Listing.fromRow(Map<String, dynamic>.from(data as Map));
  }

  Future<Listing> update(String id, AgentListingInput input) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'upsert_my_listing',
      params: {
        'p_listing_id': id,
        'p_title': input.title,
        'p_city': input.city,
        'p_barangay': input.barangay,
        'p_property_type': input.propertyType,
        'p_price': input.price,
        'p_area_sqm': input.areaSqm,
        'p_description': input.description,
        'p_title_status': input.titleStatus,
        'p_image': input.image,
        'p_status': '',
      },
    );
    return Listing.fromRow(Map<String, dynamic>.from(data as Map));
  }

  Future<Listing> setStatus(String id, String status) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'set_my_listing_status',
      params: {'p_listing_id': id, 'p_status': status},
    );
    return Listing.fromRow(Map<String, dynamic>.from(data as Map));
  }

  Future<void> remove(String id) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    await c.rpc('delete_my_listing', params: {'p_listing_id': id});
  }

  RealtimeChannel? watchChanges(String userId, void Function() onChange) {
    final c = client;
    if (c == null) return null;
    final channel = c.channel(
      'agent-listings-$userId-${DateTime.now().microsecondsSinceEpoch}',
    );
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'listings',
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
