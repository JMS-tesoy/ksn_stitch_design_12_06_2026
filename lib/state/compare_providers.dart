import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/listing.dart';
import 'listings_providers.dart';

const int kMaxCompare = 4;

enum CompareToggleResult { added, removed, full }

class CompareNotifier extends Notifier<List<String>> {
  @override
  List<String> build() => const <String>[];

  CompareToggleResult toggle(String id) {
    final current = state;
    if (current.contains(id)) {
      state = current.where((item) => item != id).toList();
      return CompareToggleResult.removed;
    }
    if (current.length >= kMaxCompare) return CompareToggleResult.full;
    state = [...current, id];
    return CompareToggleResult.added;
  }

  void remove(String id) =>
      state = state.where((item) => item != id).toList();

  void clear() => state = const <String>[];
}

final compareIdsProvider = NotifierProvider<CompareNotifier, List<String>>(
  CompareNotifier.new,
);

final compareCountProvider = Provider<int>(
  (ref) => ref.watch(compareIdsProvider).length,
);

final compareListingsProvider = Provider<List<Listing>>((ref) {
  final ids = ref.watch(compareIdsProvider);
  final catalog = ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];
  return [
    for (final id in ids) ...catalog.where((listing) => listing.id == id),
  ];
});
