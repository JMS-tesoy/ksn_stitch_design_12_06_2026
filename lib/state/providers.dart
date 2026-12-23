import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/auth_controller.dart';
import '../config/supabase_config.dart';
import '../data/listing_filters.dart';
import '../data/repositories/favorites_repository.dart';
import '../data/repositories/listings_repository.dart';
import '../data/repositories/messages_repository.dart';
import '../data/repositories/notifications_repository.dart';
import '../data/repositories/viewings_repository.dart';
import '../models/models.dart';

final roleProvider = Provider<UserRole>((ref) => ref.watch(authProvider).role);

/// The signed-in user's id, or null when signed out / still loading. Each
/// catalog provider watches this so sign-out clears account-scoped state.
final authUserIdProvider = Provider<String?>(
  (ref) => ref.watch(
    authProvider.select((s) => s.isSignedIn ? s.profile?.id : null),
  ),
);

final supabaseClientProvider = Provider<SupabaseClient?>((ref) {
  if (!SupabaseConfig.isConfigured) return null;
  try {
    if (!Supabase.instance.isInitialized) return null;
    return Supabase.instance.client;
  } catch (_) {
    return null;
  }
});

final listingsRepositoryProvider = Provider<ListingsRepository>(
  (ref) => ListingsRepository(ref.watch(supabaseClientProvider)),
);

final favoritesRepositoryProvider = Provider<FavoritesRepository>(
  (ref) => FavoritesRepository(ref.watch(supabaseClientProvider)),
);

final viewingsRepositoryProvider = Provider<ViewingsRepository>(
  (ref) => ViewingsRepository(ref.watch(supabaseClientProvider)),
);

final messagesRepositoryProvider = Provider<MessagesRepository>(
  (ref) => MessagesRepository(ref.watch(supabaseClientProvider)),
);

final notificationsRepositoryProvider = Provider<NotificationsRepository>(
  (ref) => NotificationsRepository(ref.watch(supabaseClientProvider)),
);

class MapFilterNotifier extends Notifier<MapFilterState> {
  @override
  MapFilterState build() => const MapFilterState();
  void apply(MapFilterState next) => state = next;
}

final mapFilterProvider =
    NotifierProvider<MapFilterNotifier, MapFilterState>(MapFilterNotifier.new);

/// Filters shared by the filter sheet, search and results list (parity with
/// the web `ListingFilters`).
class ListingFiltersNotifier extends Notifier<ListingFilters> {
  @override
  ListingFilters build() => const ListingFilters();
  void set(ListingFilters next) => state = next;
  void clear() => state = const ListingFilters();
}

final listingFiltersProvider =
    NotifierProvider<ListingFiltersNotifier, ListingFilters>(
      ListingFiltersNotifier.new,
    );

/// Lot currently previewed on the map.
class SelectedMapLotNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void select(String? id) => state = id;
}

final selectedMapLotProvider =
    NotifierProvider<SelectedMapLotNotifier, String?>(
      SelectedMapLotNotifier.new,
    );
