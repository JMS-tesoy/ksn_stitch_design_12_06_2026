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

/// Title types offered by the filter sheet and map quick chips.
const List<String> kTitleTypeOptions = ['TCT', 'OCT', 'Tax Declaration'];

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
    this.minPrice = 0,
    this.maxArea = 0,
    this.titleTypes = const {},
    this.roadAccess = false,
    this.water = false,
    this.electricity = false,
  });

  final String query;
  final Set<String> cities, types;
  final int maxPrice, minArea;
  final int minPrice, maxArea;
  final Set<String> titleTypes;
  final bool roadAccess, water, electricity;

  bool get isEmpty =>
      query.trim().isEmpty &&
      cities.isEmpty &&
      types.isEmpty &&
      maxPrice >= kMaxPrice &&
      minArea <= 0 &&
      minPrice <= 0 &&
      maxArea <= 0 &&
      titleTypes.isEmpty &&
      !roadAccess &&
      !water &&
      !electricity;

  int get activeCount =>
      (query.trim().isNotEmpty ? 1 : 0) +
      cities.length +
      types.length +
      (maxPrice < kMaxPrice ? 1 : 0) +
      (minArea > 0 ? 1 : 0) +
      (minPrice > 0 ? 1 : 0) +
      (maxArea > 0 ? 1 : 0) +
      titleTypes.length +
      (roadAccess ? 1 : 0) +
      (water ? 1 : 0) +
      (electricity ? 1 : 0);

  /// Stable identity used to de-duplicate saved searches.
  String get signature {
    final sortedCities = cities.toList()..sort();
    final sortedTypes = types.toList()..sort();
    final sortedTitles = titleTypes.toList()..sort();
    return [
      query.trim().toLowerCase(),
      sortedCities.join(','),
      sortedTypes.join(','),
      maxPrice,
      minArea,
      minPrice,
      maxArea,
      sortedTitles.join(','),
      roadAccess,
      water,
      electricity,
    ].join('|');
  }

  ListingFilters copyWith({
    String? query,
    Set<String>? cities,
    Set<String>? types,
    int? maxPrice,
    int? minArea,
    int? minPrice,
    int? maxArea,
    Set<String>? titleTypes,
    bool? roadAccess,
    bool? water,
    bool? electricity,
  }) => ListingFilters(
    query: query ?? this.query,
    cities: cities ?? this.cities,
    types: types ?? this.types,
    maxPrice: maxPrice ?? this.maxPrice,
    minArea: minArea ?? this.minArea,
    minPrice: minPrice ?? this.minPrice,
    maxArea: maxArea ?? this.maxArea,
    titleTypes: titleTypes ?? this.titleTypes,
    roadAccess: roadAccess ?? this.roadAccess,
    water: water ?? this.water,
    electricity: electricity ?? this.electricity,
  );

  ListingFilters get cleared => const ListingFilters();

  Map<String, dynamic> toJson() => {
    'query': query,
    'cities': cities.toList(),
    'types': types.toList(),
    'maxPrice': maxPrice,
    'minArea': minArea,
    'minPrice': minPrice,
    'maxArea': maxArea,
    'titleTypes': titleTypes.toList(),
    'roadAccess': roadAccess,
    'water': water,
    'electricity': electricity,
  };

  static Set<String> _stringSet(dynamic raw) => raw is List
      ? raw.map((e) => e.toString()).where((e) => e.isNotEmpty).toSet()
      : <String>{};

  static int _intOr(dynamic raw, int fallback) =>
      raw is num ? raw.toInt() : fallback;

  factory ListingFilters.fromJson(Map<String, dynamic> json) => ListingFilters(
    query: json['query'] is String ? json['query'] as String : '',
    cities: _stringSet(json['cities']),
    types: _stringSet(json['types']),
    maxPrice: _intOr(json['maxPrice'], kMaxPrice).clamp(kMinPrice, kMaxPrice),
    minArea: _intOr(json['minArea'], 0).clamp(0, 1000000),
    minPrice: _intOr(json['minPrice'], 0).clamp(0, kMaxPrice),
    maxArea: _intOr(json['maxArea'], 0).clamp(0, 1000000),
    titleTypes: _stringSet(json['titleTypes']),
    roadAccess: json['roadAccess'] == true,
    water: json['water'] == true,
    electricity: json['electricity'] == true,
  );
}

bool _hasToken(String haystack, RegExp pattern) => pattern.hasMatch(haystack);

bool _matchesTitleType(Listing listing, String option) {
  final source = [
    listing.titleStatus ?? '',
    listing.titleLabel,
    listing.title,
    ...listing.legalDetails,
  ].join(' ').toLowerCase();
  switch (option) {
    case 'TCT':
      return _hasToken(source, RegExp(r'\btct\b')) ||
          source.contains('transfer certificate') ||
          source.contains('clean title') ||
          source.contains('titled');
    case 'OCT':
      return _hasToken(source, RegExp(r'\boct\b')) ||
          source.contains('original certificate');
    case 'Tax Declaration':
      return source.contains('tax declaration') ||
          _hasToken(source, RegExp(r'\btax dec'));
    default:
      return true;
  }
}

String _accessHaystack(Listing listing) => [
  listing.roadAccess ?? '',
  listing.utilities ?? '',
  ...listing.accessibility,
  ...listing.features,
  ...listing.amenities.existing,
  ...listing.amenities.advertisedOrUnconfirmed,
  ...listing.amenities.planned,
].join(' ').toLowerCase();

bool _hasRoadAccess(Listing listing) {
  final road = (listing.roadAccess ?? '').toLowerCase().trim();
  if (road == 'none' || road == 'no road access' || road.startsWith('no ')) {
    return false;
  }
  if (road.isNotEmpty) return true;
  final hay = _accessHaystack(listing);
  return hay.contains('paved road') ||
      hay.contains('road access') ||
      hay.contains('right of way') ||
      hay.contains('asphalt') ||
      hay.contains('concrete road');
}

bool _hasWater(Listing listing) {
  final hay = _accessHaystack(listing);
  return hay.contains('water') ||
      hay.contains('deep well') ||
      hay.contains('jetmatic') ||
      hay.contains('spring');
}

bool _hasElectricity(Listing listing) {
  final hay = _accessHaystack(listing);
  return hay.contains('electric') ||
      hay.contains('power') ||
      hay.contains('ceneco') ||
      hay.contains('noreco') ||
      hay.contains('solar');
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
          '${listing.id} ${listing.slug} ${listing.title} ${listing.city} ${listing.barangay ?? ''} ${listing.province} ${listing.propertyType} ${listing.description}'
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
    if (price != null && filters.minPrice > 0 && price < filters.minPrice) {
      return false;
    }
    if (listing.areaSqm < filters.minArea) return false;
    if (filters.maxArea > 0 && listing.areaSqm > filters.maxArea) return false;
    if (filters.titleTypes.isNotEmpty &&
        !filters.titleTypes.any((t) => _matchesTitleType(listing, t))) {
      return false;
    }
    if (filters.roadAccess && !_hasRoadAccess(listing)) return false;
    if (filters.water && !_hasWater(listing)) return false;
    if (filters.electricity && !_hasElectricity(listing)) return false;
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

/// Human-readable summary of the active facets in [filters].
String listingFiltersSummary(ListingFilters f) {
  final parts = <String>[];
  if (f.query.trim().isNotEmpty) parts.add('“${f.query.trim()}”');
  parts.addAll(f.cities);
  parts.addAll(f.types);
  parts.addAll(f.titleTypes);
  if (f.minPrice > 0 && f.maxPrice >= kMaxPrice) {
    parts.add('from ₱${_compactPeso(f.minPrice)}');
  } else if (f.minPrice > 0 || f.maxPrice < kMaxPrice) {
    parts.add(
      '₱${_compactPeso(f.minPrice > 0 ? f.minPrice : kMinPrice)} – '
      '₱${_compactPeso(f.maxPrice)}',
    );
  }
  if (f.minArea > 0) parts.add('${f.minArea}+ m²');
  if (f.maxArea > 0) parts.add('up to ${f.maxArea} m²');
  if (f.roadAccess) parts.add('Road access');
  if (f.water) parts.add('Water');
  if (f.electricity) parts.add('Electricity');
  return parts.isEmpty ? 'All lots' : parts.join(' · ');
}

String _compactPeso(int value) {
  if (value >= 1000000) {
    final m = value / 1000000;
    return '${m.toStringAsFixed(m == m.roundToDouble() ? 0 : 1)}M';
  }
  if (value >= 1000) return '${(value / 1000).round()}K';
  return '$value';
}
