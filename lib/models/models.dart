enum UserRole { buyer, agent }

enum Zoning { agricultural, residential, coastal, commercial }

enum TitleStatus { clean, titled, taxDec }

enum MapStyle { terrain, satellite, street }

enum PinDisplay { price, cluster }

enum RequestStatus { requested, confirmed, completed, held, cancelled }

class KsnUser {
  const KsnUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.verified = false,
    this.avatarAsset,
  });
  final String id, name, email;
  final UserRole role;
  final bool verified;
  final String? avatarAsset;
}

class Agent {
  const Agent({
    required this.id,
    required this.name,
    required this.agency,
    required this.avatarAsset,
    this.prcNo = '0024819',
    this.activeLots = 0,
  });
  final String id, name, agency, avatarAsset, prcNo;
  final int activeLots;
}

class LatLng {
  const LatLng(this.lat, this.lng);
  final double lat, lng;
}

class LotListing {
  const LotListing({
    required this.id,
    required this.title,
    required this.barangay,
    required this.municipality,
    required this.province,
    required this.pricePhp,
    required this.areaSqm,
    required this.zoning,
    required this.titleStatus,
    required this.titleLabel,
    required this.latLng,
    required this.photos,
    required this.agentId,
    this.polygonCoords = const [],
    this.isBoosted = false,
    this.tag,
    this.shortLabel,
    this.description = '',
    this.detail = '',
  });

  final String id, title, barangay, municipality, province;
  final int pricePhp, areaSqm;
  final Zoning zoning;
  final TitleStatus titleStatus;
  final String titleLabel;
  final LatLng latLng;
  final List<LatLng> polygonCoords;
  final List<String> photos;
  final String agentId;
  final bool isBoosted;
  final String? tag;
  final String? shortLabel;
  final String description, detail;

  String get cover => photos.first;
  int get pricePerSqm => (pricePhp / areaSqm).round();
  String get locationLine => 'Brgy. $barangay, $municipality';
  String get cityShort => municipality.replaceAll(' City', '');
}

class MapFilterState {
  const MapFilterState({
    this.mapStyle = MapStyle.terrain,
    this.layers = const {
      'boundaries': true,
      'roads': true,
      'floodHazard': false,
      'landmarks': false,
    },
    this.pinDisplay = PinDisplay.price,
    this.searchRadiusKm = 0,
  });
  final MapStyle mapStyle;
  final Map<String, bool> layers;
  final PinDisplay pinDisplay;

  /// 0 = visible map, 5 / 15 = radius in km, -1 = all of Negros.
  final int searchRadiusKm;

  MapFilterState copyWith({
    MapStyle? mapStyle,
    Map<String, bool>? layers,
    PinDisplay? pinDisplay,
    int? searchRadiusKm,
  }) =>
      MapFilterState(
        mapStyle: mapStyle ?? this.mapStyle,
        layers: layers ?? this.layers,
        pinDisplay: pinDisplay ?? this.pinDisplay,
        searchRadiusKm: searchRadiusKm ?? this.searchRadiusKm,
      );
}

class Inquiry {
  const Inquiry({
    required this.id,
    required this.lotId,
    required this.buyerId,
    required this.agentId,
    required this.status,
    this.message = '',
    this.offerPhp,
  });
  final String id, lotId, buyerId, agentId, message;
  final RequestStatus status;
  final int? offerPhp;
}

class SiteVisit {
  const SiteVisit({
    required this.id,
    required this.lotId,
    required this.buyerId,
    required this.agentId,
    required this.status,
    required this.scheduledAt,
    this.meetingPoint = '',
  });
  final String id, lotId, buyerId, agentId, meetingPoint;
  final RequestStatus status;
  final DateTime scheduledAt;
}

class Reservation {
  const Reservation({
    required this.id,
    required this.lotId,
    required this.buyerId,
    required this.agentId,
    required this.status,
    required this.scheduledAt,
    required this.depositPhp,
  });
  final String id, lotId, buyerId, agentId;
  final RequestStatus status;
  final DateTime scheduledAt;
  final int depositPhp;
}

class MessageThread {
  const MessageThread({
    required this.id,
    required this.lotId,
    required this.agentId,
    required this.lastMessage,
    required this.time,
    this.unreadCount = 0,
  });
  final String id, lotId, agentId, lastMessage, time;
  final int unreadCount;
}
