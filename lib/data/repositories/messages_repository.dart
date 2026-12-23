import 'package:supabase/supabase.dart';

import '../../models/listing.dart';

class MessagesRepository {
  MessagesRepository(this.client);
  final SupabaseClient? client;

  Future<List<InquiryThread>> fetchThreads() async {
    final c = client;
    if (c == null) return const [];
    final rows = await c
        .from('inquiry_threads')
        .select('*, inquiry_messages(*)')
        .order('last_message_at', ascending: false);
    return (rows as List).map((raw) {
      final map = Map<String, dynamic>.from(raw as Map);
      final messagesRaw = map['inquiry_messages'];
      final messages = messagesRaw is List
          ? messagesRaw
                .map((m) => Map<String, dynamic>.from(m as Map))
                .toList()
          : <Map<String, dynamic>>[];
      return InquiryThread.fromRows(map, messages);
    }).toList();
  }

  Future<void> sendInquiry({
    required String listingId,
    required String body,
  }) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    await c.rpc(
      'send_inquiry',
      params: {'p_listing_id': listingId, 'p_body': body},
    );
  }

  Future<void> sendMessage({
    required String threadId,
    required String body,
  }) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    await c.rpc(
      'send_message',
      params: {'p_thread_id': threadId, 'p_body': body},
    );
  }

  Future<void> markThreadRead(String threadId) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    await c.rpc('mark_thread_read', params: {'p_thread_id': threadId});
  }

  RealtimeChannel? watchChanges(void Function() onChange) {
    final c = client;
    if (c == null) return null;
    final channel =
        c.channel('inquiry-messages-${DateTime.now().microsecondsSinceEpoch}');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'inquiry_messages',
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
