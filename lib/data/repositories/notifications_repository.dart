import 'package:supabase/supabase.dart';

import '../../models/listing.dart';

class NotificationsRepository {
  NotificationsRepository(this.client);
  final SupabaseClient? client;

  Future<List<AppNotification>> fetch() async {
    final c = client;
    if (c == null) return const [];
    final rows = await c
        .from('notifications')
        .select('*')
        .order('created_at', ascending: false)
        .limit(100);
    return (rows as List)
        .map(
          (row) =>
              AppNotification.fromRow(Map<String, dynamic>.from(row as Map)),
        )
        .toList();
  }

  Future<void> markRead(String id, String userId) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    await c
        .from('notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', id)
        .eq('user_id', userId)
        .isFilter('read_at', null);
  }

  Future<void> markAllRead(String userId) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    await c
        .from('notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('user_id', userId)
        .isFilter('read_at', null);
  }

  Future<void> dismiss(String id, String userId) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    await c.from('notifications').delete().eq('id', id).eq('user_id', userId);
  }

  RealtimeChannel? watchChanges(String userId, void Function() onChange) {
    final c = client;
    if (c == null) return null;
    final channel =
        c.channel('notifications-$userId-${DateTime.now().microsecondsSinceEpoch}');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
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
