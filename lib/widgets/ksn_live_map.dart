import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../data/geo.dart';
import '../data/map_area.dart';
import '../data/mock_data.dart' show Assets;
import '../models/listing.dart';
import '../models/models.dart' hide LatLng;
import '../theme/app_theme.dart';
import 'ksn_map.dart';
import 'ksn_widgets.dart';

class LiveListingsMap extends StatefulWidget {
  const LiveListingsMap({
    super.key,
    required this.listings,
    this.selectedId,
    this.onPinTap,
    this.onDeselect,
    this.mapStyle = MapStyle.terrain,
    this.pinDisplay = PinDisplay.price,
    this.interactive = true,
    this.fitToken,
    this.showLotBoundaries = false,
    this.onViewportChanged,
  });

  final List<Listing> listings;
  final String? selectedId;
  final ValueChanged<String>? onPinTap;
  final VoidCallback? onDeselect;
  final MapStyle mapStyle;
  final PinDisplay pinDisplay;
  final bool interactive;
  final bool showLotBoundaries;
  final ValueChanged<MapViewport>? onViewportChanged;

  /// Change this value to re-fit the camera to all listings.
  final int? fitToken;

  @override
  State<LiveListingsMap> createState() => _LiveListingsMapState();
}

class _LiveListingsMapState extends State<LiveListingsMap> {
  final MapController _controller = MapController();
  double _zoom = 11;
  String _lastFit = '';
  String? _lastSelected;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<({Listing listing, ListingPoint point})> _pins() => [
    for (final l in widget.listings) (listing: l, point: resolveListingPoint(l)),
  ];

  LatLng _latLng(ListingPoint p) => LatLng(p.lat, p.lng);

  void _fitAll(List<({Listing listing, ListingPoint point})> pins) {
    if (pins.isEmpty) return;
    final coords = pins.map((e) => _latLng(e.point)).toList();
    if (coords.length == 1) {
      _controller.move(coords.first, 13);
      return;
    }
    _controller.fitCamera(
      CameraFit.coordinates(
        coordinates: coords,
        padding: const EdgeInsets.all(48),
        maxZoom: 14,
      ),
    );
  }

  void _focusSelected(List<({Listing listing, ListingPoint point})> pins) {
    final id = widget.selectedId;
    if (id == null) return;
    for (final pin in pins) {
      if (pin.listing.id == id) {
        final target = _latLng(pin.point);
        _controller.move(target, math.max(_zoom, 13));
        return;
      }
    }
  }

  void _afterFrame(List<({Listing listing, ListingPoint point})> pins) {
    if (!mounted || pins.isEmpty) return;
    final signature = [
      widget.fitToken ?? '',
      for (final p in pins) p.listing.id,
    ].join('|');
    if (_lastSelected != widget.selectedId) {
      _lastSelected = widget.selectedId;
      if (widget.selectedId != null) _focusSelected(pins);
    }
    if (_lastFit != signature) {
      _lastFit = signature;
      _fitAll(pins);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pins = _pins();
    ({Listing listing, ListingPoint point})? selectedPin;
    for (final p in pins) {
      if (p.listing.id == widget.selectedId) selectedPin = p;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _afterFrame(pins));

    final initialFit = pins.isEmpty
        ? null
        : pins.length == 1
        ? null
        : CameraFit.coordinates(
            coordinates: pins.map((e) => _latLng(e.point)).toList(),
            padding: const EdgeInsets.all(48),
            maxZoom: 14,
          );

    final dark =
        Theme.of(context).brightness == Brightness.dark ||
        KsnColors.surface.computeLuminance() < 0.35;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Painted fallback shown while tiles load or if the network is down.
        Image.asset(Assets.terrainMap, fit: BoxFit.cover),
        FlutterMap(
          mapController: _controller,
          options: MapOptions(
            initialCenter: selectedPin != null
                ? _latLng(selectedPin.point)
                : pins.isNotEmpty
                ? _latLng(pins.first.point)
                : const LatLng(9.21, 123.28),
            initialZoom: selectedPin != null ? 13 : 11,
            initialCameraFit: selectedPin == null ? initialFit : null,
            minZoom: 7,
            maxZoom: 17,
            backgroundColor: Colors.transparent,
            interactionOptions: widget.interactive
                ? const InteractionOptions()
                : const InteractionOptions(flags: InteractiveFlag.none),
            onTap: (_, _) => widget.onDeselect?.call(),
            onMapReady: () {
              if (mounted) _emitViewport(_controller.camera);
            },
            onPositionChanged: (camera, hasGesture) {
              _emitViewport(camera);
              if (hasGesture && (camera.zoom - _zoom).abs() > 0.4) {
                setState(() => _zoom = camera.zoom);
              }
            },
          ),
          children: [
            TileLayer(
              urlTemplate: _tileUrl(widget.mapStyle, dark: dark),
              subdomains: const ['a', 'b', 'c'],
              userAgentPackageName: 'online.tesoy.ksn',
              maxZoom: 17,
            ),
            if (widget.showLotBoundaries)
              CircleLayer(
                circles: [
                  for (final pin in pins)
                    CircleMarker(
                      point: _latLng(pin.point),
                      radius: math.max(
                        12,
                        math.sqrt(math.max(pin.listing.areaSqm, 1)) / 2,
                      ),
                      useRadiusInMeter: true,
                      color: KsnColors.primary.withValues(alpha: .12),
                      borderColor: KsnColors.primary.withValues(alpha: .65),
                      borderStrokeWidth: 1.5,
                    ),
                ],
              ),
            MarkerLayer(
              markers: widget.pinDisplay == PinDisplay.cluster
                  ? _clusterMarkers(pins)
                  : _priceMarkers(pins),
            ),
          ],
        ),
      ],
    );
  }

  void _emitViewport(MapCamera camera) {
    final bounds = camera.visibleBounds;
    widget.onViewportChanged?.call(
      MapViewport(
        north: bounds.north,
        south: bounds.south,
        east: bounds.east,
        west: bounds.west,
      ),
    );
  }

  String _tileUrl(MapStyle style, {required bool dark}) {
    switch (style) {
      case MapStyle.minimal:
        return dark
            ? 'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}.png'
            : 'https://{s}.basemaps.cartocdn.com/light_all/{z}/{x}/{y}.png';
      case MapStyle.satellite:
        return 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
      case MapStyle.street:
        return 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
      case MapStyle.terrain:
        return 'https://{s}.tile.opentopomap.org/{z}/{x}/{y}.png';
    }
  }

  String _pinLabel(Listing l) {
    if (!l.hasPrice) return 'Ask';
    return phpShort(l.price!);
  }

  List<Marker> _priceMarkers(
    List<({Listing listing, ListingPoint point})> pins,
  ) => [
    for (final pin in pins)
      Marker(
        point: _latLng(pin.point),
        width: 96,
        height: 34,
        child: GestureDetector(
          onTap: widget.onPinTap == null
              ? null
              : () => widget.onPinTap!(pin.listing.id),
          child: Center(
            child: KsnPricePin(
              label: _pinLabel(pin.listing),
              selected: pin.listing.id == widget.selectedId,
            ),
          ),
        ),
      ),
  ];

  List<Marker> _clusterMarkers(
    List<({Listing listing, ListingPoint point})> pins,
  ) {
    if (pins.isEmpty) return const [];
    final cell = 112.5 / math.pow(2, _zoom.clamp(7, 16));
    final groups = <String, List<({Listing listing, ListingPoint point})>>{};
    for (final pin in pins) {
      final key =
          '${(pin.point.lat / cell).floor()}:${(pin.point.lng / cell).floor()}';
      (groups[key] ??= []).add(pin);
    }
    final markers = <Marker>[];
    for (final group in groups.values) {
      if (group.length == 1) {
        final pin = group.first;
        markers.add(
          Marker(
            point: _latLng(pin.point),
            width: 64,
            height: 34,
            child: GestureDetector(
              onTap: widget.onPinTap == null
                  ? null
                  : () => widget.onPinTap!(pin.listing.id),
              child: Center(
                child: KsnPricePin(
                  label: _pinLabel(pin.listing),
                  selected: pin.listing.id == widget.selectedId,
                ),
              ),
            ),
          ),
        );
        continue;
      }
      final lat =
          group.fold<double>(0, (s, p) => s + p.point.lat) / group.length;
      final lng =
          group.fold<double>(0, (s, p) => s + p.point.lng) / group.length;
      markers.add(
        Marker(
          point: LatLng(lat, lng),
          width: 44,
          height: 44,
          child: GestureDetector(
            onTap: () => _zoomInto(lat, lng),
            child: Center(child: _LiveClusterBubble(count: group.length)),
          ),
        ),
      );
    }
    return markers;
  }

  void _zoomInto(double lat, double lng) {
    final next = math.min(15.0, _zoom + 2.5);
    _controller.move(LatLng(lat, lng), next);
  }
}

class _LiveClusterBubble extends StatelessWidget {
  const _LiveClusterBubble({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: KsnColors.secondaryContainer,
      shape: BoxShape.circle,
      border: Border.all(color: KsnColors.warmSand, width: 2),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: .15),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: Text(
      '$count',
      style: KsnText.labelLg.colored(KsnColors.onWarmSand),
    ),
  );
}
