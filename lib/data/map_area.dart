import 'dart:math' as math;

import '../models/listing.dart';
import '../models/models.dart';
import 'geo.dart';

class MapViewport {
  const MapViewport({
    required this.north,
    required this.south,
    required this.east,
    required this.west,
  });

  final double north, south, east, west;

  double get centerLat => (north + south) / 2;
  double get centerLng => (east + west) / 2;

  bool get isValid => north > south && east > west;

  bool contains(double lat, double lng) =>
      lat <= north && lat >= south && lng <= east && lng >= west;
}

MapViewport? viewportForListings(List<Listing> listings) {
  if (listings.isEmpty) return null;
  var north = double.negativeInfinity;
  var south = double.infinity;
  var east = double.negativeInfinity;
  var west = double.infinity;
  for (final listing in listings) {
    final point = resolveListingPoint(listing);
    north = math.max(north, point.lat);
    south = math.min(south, point.lat);
    east = math.max(east, point.lng);
    west = math.min(west, point.lng);
  }
  if (north == south && east == west) {
    return MapViewport(
      north: north + 0.05,
      south: south - 0.05,
      east: east + 0.05,
      west: west - 0.05,
    );
  }
  return MapViewport(north: north, south: south, east: east, west: west);
}

double distanceKm(double lat1, double lng1, double lat2, double lng2) {
  const earthRadiusKm = 6371.0;
  final dLat = _rad(lat2 - lat1);
  final dLng = _rad(lng2 - lng1);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_rad(lat1)) *
          math.cos(_rad(lat2)) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  return earthRadiusKm * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

double _rad(double degrees) => degrees * math.pi / 180;

/// Filters [items] to the chosen scope. When [viewport] is null, visible-map
/// and radius scopes fall back to the bounding box of [items] so the search
/// never silently hides the whole catalog.
List<Listing> filterListingsByMapArea(
  List<Listing> items, {
  MapViewport? viewport,
  MapAreaScope scope = MapAreaScope.negros,
}) {
  if (scope == MapAreaScope.negros || items.isEmpty) return items;
  final anchor = viewport ?? viewportForListings(items);
  if (anchor == null || !anchor.isValid) return items;
  switch (scope) {
    case MapAreaScope.visibleMap:
      return items
          .where((l) {
            final p = resolveListingPoint(l);
            return anchor.contains(p.lat, p.lng);
          })
          .toList();
    case MapAreaScope.radius5Km:
    case MapAreaScope.radius15Km:
      final radius = scope == MapAreaScope.radius5Km ? 5.0 : 15.0;
      return items
          .where((l) {
            final p = resolveListingPoint(l);
            return distanceKm(anchor.centerLat, anchor.centerLng, p.lat, p.lng) <=
                radius;
          })
          .toList();
    case MapAreaScope.negros:
      return items;
  }
}

String mapAreaScopeLabel(MapAreaScope scope) {
  switch (scope) {
    case MapAreaScope.visibleMap:
      return 'Visible map';
    case MapAreaScope.radius5Km:
      return 'Within 5 km';
    case MapAreaScope.radius15Km:
      return 'Within 15 km';
    case MapAreaScope.negros:
      return 'All Negros';
  }
}
