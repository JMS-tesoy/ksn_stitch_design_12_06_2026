import 'package:supabase/supabase.dart';

import '../../models/listing.dart';

class ListingsRepository {
  ListingsRepository(this.client);
  final SupabaseClient? client;

  Future<List<Listing>> fetchActive() async {
    final c = client;
    if (c == null) return const [];
    final rows = await c
        .from('listings')
        .select('*')
        .eq('status', 'active')
        .order('id', ascending: true);
    return (rows as List)
        .map(
          (row) => Listing.fromRow(Map<String, dynamic>.from(row as Map)),
        )
        .toList();
  }

  RealtimeChannel? watchChanges(void Function() onChange) {
    final c = client;
    if (c == null) return null;
    final channel = c.channel('listings-changes-${DateTime.now().microsecondsSinceEpoch}');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'listings',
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
