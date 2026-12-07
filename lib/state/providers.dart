import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/mock_data.dart';
import '../models/models.dart';

class RoleNotifier extends Notifier<UserRole> {
  @override
  UserRole build() => UserRole.buyer;
  void set(UserRole role) => state = role;
}

final roleProvider = NotifierProvider<RoleNotifier, UserRole>(RoleNotifier.new);

class SavedLotsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => {'silay-500', 'bacolod-1200', 'valencia-750', 'dauin-900'};

  void toggle(String id) {
    final next = {...state};
    if (!next.remove(id)) next.add(id);
    state = next;
  }
}

final savedLotsProvider = NotifierProvider<SavedLotsNotifier, Set<String>>(SavedLotsNotifier.new);

class MapFilterNotifier extends Notifier<MapFilterState> {
  @override
  MapFilterState build() => const MapFilterState();
  void apply(MapFilterState next) => state = next;
}

final mapFilterProvider = NotifierProvider<MapFilterNotifier, MapFilterState>(MapFilterNotifier.new);

/// Lot-list filters shared by the filter sheet, search and results list.
class ListingFilter {
  const ListingFilter({
    this.maxPrice = 8500000,
    this.landTypes = const {},
    this.titleTypes = const {},
    this.query = '',
  });
  final int maxPrice;
  final Set<String> landTypes, titleTypes;
  final String query;

  ListingFilter copyWith({int? maxPrice, Set<String>? landTypes, Set<String>? titleTypes, String? query}) =>
      ListingFilter(
        maxPrice: maxPrice ?? this.maxPrice,
        landTypes: landTypes ?? this.landTypes,
        titleTypes: titleTypes ?? this.titleTypes,
        query: query ?? this.query,
      );
}

class ListingFilterNotifier extends Notifier<ListingFilter> {
  @override
  ListingFilter build() => const ListingFilter();
  void set(ListingFilter f) => state = f;
}

final listingFilterProvider =
    NotifierProvider<ListingFilterNotifier, ListingFilter>(ListingFilterNotifier.new);

/// Lot currently previewed on the map.
class SelectedMapLotNotifier extends Notifier<String> {
  @override
  String build() => 'silay-500';
  void select(String id) => state = id;
}

final selectedMapLotProvider =
    NotifierProvider<SelectedMapLotNotifier, String>(SelectedMapLotNotifier.new);

final unreadMessagesProvider = Provider<int>(
  (ref) => threads.fold(0, (sum, t) => sum + t.unreadCount),
);

final messageThreadVisibleProvider = StateProvider.family<bool, bool>(
  (ref, isAgent) => true,
);

/// Applies the shared listing filter to the mock inventory.
List<LotListing> applyListingFilter(ListingFilter f) {
  bool landMatch(LotListing l) =>
      f.landTypes.isEmpty ||
      f.landTypes.any((t) => switch (t) {
            'Residential' => l.zoning == Zoning.residential,
            'Agricultural' || 'Farm' => l.zoning == Zoning.agricultural,
            'Commercial' => l.zoning == Zoning.commercial,
            'Beachfront' => l.zoning == Zoning.coastal,
            _ => false,
          });
  bool titleMatch(LotListing l) =>
      f.titleTypes.isEmpty ||
      f.titleTypes.any((t) => switch (t) {
            'TCT' => l.titleLabel.contains('TCT'),
            'OCT' => l.titleLabel.contains('OCT'),
            'Tax Declaration' => l.titleStatus == TitleStatus.taxDec,
            _ => false,
          });
  final q = f.query.trim().toLowerCase();
  return lots
      .where((l) =>
          l.pricePhp <= f.maxPrice &&
          landMatch(l) &&
          titleMatch(l) &&
          (q.isEmpty || '${l.barangay} ${l.municipality} ${l.title}'.toLowerCase().contains(q)))
      .toList();
}
