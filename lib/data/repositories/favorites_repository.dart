import 'package:supabase/supabase.dart';

class FavoritesRepository {
  FavoritesRepository(this.client);
  final SupabaseClient? client;

  Future<Set<String>> fetchIds(String userId) async {
    final c = client;
    if (c == null) return <String>{};
    final rows = await c
        .from('favorites')
        .select('listing_id')
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    return (rows as List)
        .map((row) => (row as Map)['listing_id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet();
  }

  Future<void> add(String userId, String listingId) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    await c.from('favorites').insert({
      'user_id': userId,
      'listing_id': listingId,
    });
  }

  Future<void> remove(String userId, String listingId) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    await c
        .from('favorites')
        .delete()
        .eq('user_id', userId)
        .eq('listing_id', listingId);
  }

  Future<void> clear(String userId) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    await c.from('favorites').delete().eq('user_id', userId);
  }
}
