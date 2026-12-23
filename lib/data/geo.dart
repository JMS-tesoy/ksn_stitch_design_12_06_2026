import 'dart:math' as math;

import '../models/listing.dart';

/// Port of the web map-point resolver (`src/lib/geo.ts`). Town/barangay
/// centers only locate the general area; they are never parcel coordinates.
class GeoPoint {
  const GeoPoint(this.lng, this.lat);
  final double lng, lat;
}

enum PointPrecision { exact, barangay, town }

class ListingPoint {
  const ListingPoint({
    required this.lng,
    required this.lat,
    required this.precision,
    required this.label,
  });
  final double lng, lat;
  final PointPrecision precision;
  final String label;
}

const Map<String, GeoPoint> kTownCenters = {
  'Dauin': GeoPoint(123.26577, 9.1897165),
  'Bacong': GeoPoint(123.2951117, 9.2452115),
};

const Map<String, Map<String, GeoPoint>> kBarangayCenters = {
  'Dauin': {
    'Bunga': GeoPoint(123.2259155, 9.1905498),
  },
  'Bacong': {
    'West Poblacion': GeoPoint(123.2943464, 9.2466613),
  },
};

/// Bounds of the catalog's service area: west/south/east/north.
const GeoPoint kNegrosOrientalSouthWest = GeoPoint(123.05, 9.05);
const GeoPoint kNegrosOrientalNorthEast = GeoPoint(123.45, 9.4);
const double kBoundsPaddingDeg = 0.012;

int hashString(String value) {
  var hash = 0x811C9DC5;
  for (var i = 0; i < value.length; i++) {
    hash ^= value.codeUnitAt(i);
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return hash;
}

GeoPoint _offsetFromCenter(GeoPoint center, String seedValue) {
  final seed = hashString(seedValue);
  // Favor the landward (western) half around the coastal town centers so pins
  // avoid the sea.
  final angle = math.pi / 2 + ((seed % 360) / 360) * math.pi;
  final meters = 260 + ((seed >> 9) % 640);
  final dLat = (math.sin(angle) * meters) / 110540;
  final dLng = (math.cos(angle) * meters) /
      (111320 * math.cos(center.lat * math.pi / 180));
  return GeoPoint(center.lng + dLng, center.lat + dLat);
}

ListingPoint resolveListingPoint(Listing listing) {
  final lat = listing.latitude;
  final lng = listing.longitude;
  if (lat != null && lng != null && lat.isFinite && lng.isFinite) {
    return ListingPoint(
      lng: lng,
      lat: lat,
      precision: PointPrecision.exact,
      label: 'Exact location supplied for this parcel',
    );
  }

  GeoPoint? barangayCenter;
  if (listing.barangay != null) {
    final cityCenters = kBarangayCenters[listing.city];
    barangayCenter = cityCenters?[listing.barangay];
  }
  final barangay = listing.barangay;
  if (barangayCenter != null) {
    final point = _offsetFromCenter(barangayCenter, listing.id);
    return ListingPoint(
      lng: point.lng,
      lat: point.lat,
      precision: PointPrecision.barangay,
      label: 'Approximate — $barangay area, ${listing.city}',
    );
  }

  final townCenter = kTownCenters[listing.city];
  if (townCenter != null) {
    final point = _offsetFromCenter(townCenter, listing.id);
    return ListingPoint(
      lng: point.lng,
      lat: point.lat,
      precision: PointPrecision.town,
      label: barangay != null && barangay.trim().isNotEmpty
          ? 'Approximate — $barangay area shown near ${listing.city} town'
          : 'Approximate — ${listing.city} town area',
    );
  }

  final fallback = _offsetFromCenter(const GeoPoint(123.3, 9.3), listing.id);
  return ListingPoint(
    lng: fallback.lng,
    lat: fallback.lat,
    precision: PointPrecision.town,
    label: 'Approximate — Negros Oriental',
  );
}

List<({String city, double lng, double lat})> townCentersFor(
  List<Listing> listings,
) {
  final seen = <String>{};
  final towns = <({String city, double lng, double lat})>[];
  for (final listing in listings) {
    if (seen.contains(listing.city)) continue;
    final center = kTownCenters[listing.city];
    if (center == null) continue;
    seen.add(listing.city);
    towns.add((city: listing.city, lng: center.lng, lat: center.lat));
  }
  return towns;
}

class MapBounds {
  const MapBounds(this.west, this.south, this.east, this.north);
  final double west, south, east, north;

  bool contains(ListingPoint p) =>
      p.lng >= west && p.lng <= east && p.lat >= south && p.lat <= north;
}

MapBounds boundsForPoints(List<ListingPoint> points) {
  if (points.isEmpty) {
    return MapBounds(
      kNegrosOrientalSouthWest.lng,
      kNegrosOrientalSouthWest.lat,
      kNegrosOrientalNorthEast.lng,
      kNegrosOrientalNorthEast.lat,
    );
  }
  var minLng = double.infinity, maxLng = double.negativeInfinity;
  var minLat = double.infinity, maxLat = double.negativeInfinity;
  for (final p in points) {
    if (p.lng < minLng) minLng = p.lng;
    if (p.lng > maxLng) maxLng = p.lng;
    if (p.lat < minLat) minLat = p.lat;
    if (p.lat > maxLat) maxLat = p.lat;
  }
  return MapBounds(
    minLng - kBoundsPaddingDeg,
    minLat - kBoundsPaddingDeg,
    maxLng + kBoundsPaddingDeg,
    maxLat + kBoundsPaddingDeg,
  );
}
