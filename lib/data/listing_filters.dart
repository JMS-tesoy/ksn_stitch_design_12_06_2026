import '../models/listing.dart';

const int kMaxPrice = 20000000;
const int kMinPrice = 1000000;

/// All property types accepted by the `listings.property_type` column.
const List<String> kPropertyTypeValues = [
  'Residential Lot',
  'Farm Lot',
  'Beachfront',
  'Commercial Lot',
  'Hillside Lot',
  'Agricultural Land',
  'Vacant Land',
  'Coastal Land',
];

/// Cities present in the shared catalog (mirrors web `locations.json`).
const List<String> kCityList = ['Dauin', 'Bacong'];

const List<String> kProvinceList = ['Negros Oriental', 'Negros Occidental'];

class AreaOption {
  const AreaOption(this.label, this.value);
  final String label;
  final int value;
}

const List<AreaOption> kAreaOptions = [
  AreaOption('Any', 0),
  AreaOption('500+ m²', 500),
  AreaOption('1,000+ m²', 1000),
  AreaOption('2,500+ m²', 2500),
  AreaOption('5,000+ m²', 5000),
];

enum ListingSort {
  newest('newest', 'Newest first'),
  priceAsc('price-asc', 'Price: low to high'),
  priceDesc('price-desc', 'Price: high to low'),
  areaDesc('area-desc', 'Largest land area');

  const ListingSort(this.value, this.label);
  final String value, label;

  static ListingSort parse(String? raw) => ListingSort.values.firstWhere(
    (s) => s.value == raw,
    orElse: () => ListingSort.newest,
  );
}

class ListingFilters {
  const ListingFilters({
    this.query = '',
    this.cities = const {},
    this.types = const {},
    this.maxPrice = kMaxPrice,
    this.minArea = 0,
  });

  final String query;
  final Set<String> cities, types;
  final int maxPrice, minArea;

  bool get isEmpty =>
      query.trim().isEmpty &&
      cities.isEmpty &&
      types.isEmpty &&
      maxPrice >= kMaxPrice &&
      minArea <= 0;

  int get activeCount =>
      (query.trim().isNotEmpty ? 1 : 0) +
      cities.length +
      types.length +
      (maxPrice < kMaxPrice ? 1 : 0) +
      (minArea > 0 ? 1 : 0);

  ListingFilters copyWith({
    String? query,
    Set<String>? cities,
    Set<String>? types,
    int? maxPrice,
    int? minArea,
  }) => ListingFilters(
    query: query ?? this.query,
    cities: cities ?? this.cities,
    types: types ?? this.types,
    maxPrice: maxPrice ?? this.maxPrice,
    minArea: minArea ?? this.minArea,
  );

  ListingFilters get cleared => const ListingFilters();
}

/// Port of the web `applyFilters` (`src/lib/filters.ts`).
List<Listing> applyListingFilters(
  List<Listing> items,
  ListingFilters filters,
  ListingSort sort,
) {
  final query = filters.query.trim().toLowerCase();
  final result = items.where((listing) {
    if (query.isNotEmpty) {
      final haystack =
          '${listing.title} ${listing.city} ${listing.barangay ?? ''} ${listing.propertyType} ${listing.description}'
              .toLowerCase();
      if (!haystack.contains(query)) return false;
    }
    if (filters.cities.isNotEmpty && !filters.cities.contains(listing.city)) {
      return false;
    }
    if (filters.types.isNotEmpty &&
        !filters.types.contains(listing.propertyType)) {
      return false;
    }
    final price = listing.price;
    if (price != null && price > filters.maxPrice) return false;
    if (listing.areaSqm < filters.minArea) return false;
    return true;
  }).toList();

  DateTime? listed(Listing l) =>
      l.listedAt == null ? null : DateTime.tryParse(l.listedAt!);

  result.sort((a, b) {
    switch (sort) {
      case ListingSort.priceAsc:
        return _comparePrices(
          a.price ?? double.infinity,
          b.price ?? double.infinity,
        );
      case ListingSort.priceDesc:
        return _comparePrices(
          b.price ?? double.negativeInfinity,
          a.price ?? double.negativeInfinity,
        );
      case ListingSort.areaDesc:
        return b.areaSqm.compareTo(a.areaSqm);
      case ListingSort.newest:
        final ea = listed(a)?.millisecondsSinceEpoch ?? 0;
        final eb = listed(b)?.millisecondsSinceEpoch ?? 0;
        return eb.compareTo(ea);
    }
  });
  return result;
}

int _comparePrices(num a, num b) {
  if (a == b) return 0;
  return a < b ? -1 : 1;
}

int cityCount(String city, List<Listing> listings) =>
    listings.where((l) => l.city == city).length;

int typeCount(String type, List<Listing> listings) =>
    listings.where((l) => l.propertyType == type).length;
