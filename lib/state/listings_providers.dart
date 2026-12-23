import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/listing.dart';
import 'providers.dart';

class ListingsNotifier extends AsyncNotifier<List<Listing>> {
  bool _disposed = false;

  @override
  Future<List<Listing>> build() async {
    _disposed = false;
    final repo = ref.watch(listingsRepositoryProvider);
    final channel = repo.watchChanges(() {
      if (!_disposed) ref.invalidateSelf();
    });
    ref.onDispose(() {
      _disposed = true;
      repo.unwatch(channel);
    });
    return repo.fetchActive();
  }

  Future<void> refresh() async {
    final repo = ref.read(listingsRepositoryProvider);
    state = await AsyncValue.guard(repo.fetchActive);
  }
}

final listingsProvider =
    AsyncNotifierProvider<ListingsNotifier, List<Listing>>(
      ListingsNotifier.new,
    );

/// Finds a listing by id from the catalog, or null when not found.
final listingByIdProvider = Provider.family<Listing?, String>((ref, id) {
  final items = ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];
  for (final item in items) {
    if (item.id == id) return item;
  }
  return null;
});

final featuredListingsProvider = Provider<List<Listing>>((ref) {
  final items = ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];
  return items.where((l) => l.featured).toList();
});

final newListingsProvider = Provider<List<Listing>>((ref) {
  final items = ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];
  final marked = items.where((l) => l.isNew).toList();
  if (marked.isNotEmpty) return marked;
  // Catalog rows seeded without the is_new flag: fall back to the non-featured
  // listings so Home's "Newly listed" rail stays truthful.
  return items.where((l) => !l.featured).toList();
});

final listingCountProvider = Provider<int>(
  (ref) => ref.watch(listingsProvider).valueOrNull?.length ?? 0,
);

/// Provinces actually present in the catalog, in a stable order.
final listingProvincesProvider = Provider<List<String>>((ref) {
  final items = ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];
  final seen = <String>[];
  for (final l in items) {
    if (l.province.trim().isNotEmpty && !seen.contains(l.province)) {
      seen.add(l.province);
    }
  }
  return seen;
});
