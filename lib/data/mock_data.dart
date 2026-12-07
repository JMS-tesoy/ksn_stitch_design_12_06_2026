import '../models/models.dart';

class Assets {
  static const _p = 'assets/images/';
  static const silay = '${_p}featured_silay_lot.jpeg';
  static const bacolod = '${_p}featured_bacolod_lot.jpeg';
  static const aerial = '${_p}aerial_negros_lot.jpeg';
  static const valencia = '${_p}valencia_highland_lot.jpeg';
  static const dauin = '${_p}dauin_beachfront_lot.jpeg';
  static const terrainMap = '${_p}negros_terrain_map.jpeg';
  static const mapIllustration = '${_p}negros_map_illustration.jpeg';
  static const clarisse = '${_p}agent_avatar_clarisse.jpeg';
  static const marco = '${_p}agent_avatar_marco.jpeg';
  static const rafael = '${_p}agent_avatar_rafael.jpeg';
  static const logo = '${_p}app_logo_combined_ksn.jpeg';
  static const logoDrone = '${_p}app_logo_combined_ksn_drone.jpeg';
  static const logoPeaksTree = '${_p}app_logo_peaks_tree.jpeg';
}

const buyerUser = KsnUser(
  id: 'u-juan',
  name: 'Juan Dela Cruz',
  email: 'juan@negrosland.ph',
  role: UserRole.buyer,
  verified: true,
);

const agentUser = KsnUser(
  id: 'a-clarisse',
  name: 'Clarisse Santos',
  email: 'clarisse@silayrealty.ph',
  role: UserRole.agent,
  verified: true,
  avatarAsset: Assets.clarisse,
);

const agents = <Agent>[
  Agent(id: 'a-clarisse', name: 'Clarisse Santos', agency: 'Silay Realty', avatarAsset: Assets.clarisse, activeLots: 31),
  Agent(id: 'a-marco', name: 'Marco Villanueva', agency: 'Negros Land', avatarAsset: Assets.marco, prcNo: '0019352', activeLots: 42),
  Agent(id: 'a-rafael', name: 'Rafael Lim', agency: 'Oriental Co.', avatarAsset: Assets.rafael, prcNo: '0027761', activeLots: 28),
];

Agent agentById(String id) => agents.firstWhere((a) => a.id == id);

const lots = <LotListing>[
  LotListing(
    id: 'silay-500',
    title: 'Prime 500 sqm Residential Lot near Silay Airport',
    barangay: 'Guinhalaran',
    municipality: 'Silay City',
    province: 'Negros Occidental',
    pricePhp: 2800000,
    areaSqm: 500,
    zoning: Zoning.residential,
    titleStatus: TitleStatus.clean,
    titleLabel: 'TCT · Clean Title',
    latLng: LatLng(10.7950, 122.9760),
    photos: [Assets.silay, Assets.aerial, Assets.bacolod, Assets.valencia, Assets.terrainMap],
    agentId: 'a-clarisse',
    isBoosted: true,
    tag: 'Clean Title',
    shortLabel: '500 sqm Residential Lot',
    description:
        'Titled 500 sqm flat residential lot along a cemented barangay road in Brgy. Guinhalaran, Silay City. Flood-free elevation with direct access to BACIWA water lines, CENECO power, and fiber internet—just 8 minutes from Bacolod-Silay Airport.',
  ),
  LotListing(
    id: 'bacolod-1200',
    title: '1,200 sqm Corner Lot in Bacolod City',
    barangay: 'Mandalagan',
    municipality: 'Bacolod City',
    province: 'Negros Occidental',
    pricePhp: 5400000,
    areaSqm: 1200,
    zoning: Zoning.residential,
    titleStatus: TitleStatus.clean,
    titleLabel: 'TCT · Clean Title',
    latLng: LatLng(10.6950, 122.9650),
    photos: [Assets.bacolod],
    agentId: 'a-marco',
    isBoosted: true,
    tag: 'Clean Title',
    shortLabel: '1,200 sqm Subdivision Lot',
    description:
        'Titled residential corner lot with paved road frontage, ready water & power lines.',
    detail: 'Gated community · 24/7 security',
  ),
  LotListing(
    id: 'bago-2400',
    title: '2,400 sqm Agricultural Lot in Bago City',
    barangay: 'Ma-ao',
    municipality: 'Bago City',
    province: 'Negros Occidental',
    pricePhp: 3600000,
    areaSqm: 2400,
    zoning: Zoning.agricultural,
    titleStatus: TitleStatus.clean,
    titleLabel: 'TCT · Clean Title',
    latLng: LatLng(10.5380, 122.8350),
    photos: [Assets.aerial],
    agentId: 'a-marco',
    tag: 'Clean Title',
    shortLabel: '2,400 sqm Agricultural Lot',
    detail: 'Flat terrain · Cemented barangay road',
  ),
  LotListing(
    id: 'valencia-750',
    title: '750 sqm Highland View Lot in Valencia',
    barangay: 'Palinpinon',
    municipality: 'Valencia',
    province: 'Negros Oriental',
    pricePhp: 1950000,
    areaSqm: 750,
    zoning: Zoning.residential,
    titleStatus: TitleStatus.taxDec,
    titleLabel: 'Tax Dec',
    latLng: LatLng(9.2950, 123.2400),
    photos: [Assets.valencia],
    agentId: 'a-rafael',
    tag: 'Price Reduced',
    shortLabel: '750 sqm Highland View Lot',
    detail: 'Cool climate · 15 mins to Dumaguete',
  ),
  LotListing(
    id: 'dauin-900',
    title: '900 sqm Coastal Lot in Dauin',
    barangay: 'Masaplod Norte',
    municipality: 'Dauin',
    province: 'Negros Oriental',
    pricePhp: 7200000,
    areaSqm: 900,
    zoning: Zoning.coastal,
    titleStatus: TitleStatus.titled,
    titleLabel: 'OCT · Beachfront',
    latLng: LatLng(9.1900, 123.2650),
    photos: [Assets.dauin],
    agentId: 'a-rafael',
    tag: 'Beachfront',
    shortLabel: '900 sqm Coastal Lot',
    detail: '25m beach frontage · Resort zoning',
  ),
];

LotListing lotById(String id) => lots.firstWhere((l) => l.id == id, orElse: () => lots.first);

final siteVisits = <SiteVisit>[
  SiteVisit(
    id: 'KSN-8492',
    lotId: 'silay-500',
    buyerId: 'u-juan',
    agentId: 'a-clarisse',
    status: RequestStatus.confirmed,
    scheduledAt: DateTime(2026, 12, 9, 10, 30),
    meetingPoint: 'Brgy. Guinhalaran Hall, Silay City',
  ),
  SiteVisit(
    id: 'KSN-8510',
    lotId: 'bacolod-1200',
    buyerId: 'u-juan',
    agentId: 'a-marco',
    status: RequestStatus.requested,
    scheduledAt: DateTime(2026, 12, 12, 14, 0),
    meetingPoint: 'Robinsons Place Bacolod North Wing',
  ),
  SiteVisit(
    id: 'KSN-8314',
    lotId: 'bago-2400',
    buyerId: 'u-juan',
    agentId: 'a-marco',
    status: RequestStatus.completed,
    scheduledAt: DateTime(2026, 11, 24, 9, 30),
  ),
];

const threads = <MessageThread>[
  MessageThread(
    id: 't1',
    lotId: 'silay-500',
    agentId: 'a-clarisse',
    time: '10:14 AM',
    unreadCount: 1,
    lastMessage: "Hi Juan! Yes, it's available. Your visit on Dec 9 at "
        "10:30 AM is confirmed. I'll bring copies of the TCT and latest "
        'tax declaration.',
  ),
  MessageThread(
    id: 't2',
    lotId: 'bago-2400',
    agentId: 'a-marco',
    time: 'Yesterday',
    lastMessage: "I've sent you the road access pin for the Bago farm lot.",
  ),
  MessageThread(
    id: 't3',
    lotId: 'valencia-750',
    agentId: 'a-rafael',
    time: 'Dec 1',
    lastMessage:
        "Let me know if you'd like to schedule a viewing on Saturday morning.",
  ),
];

const cityChips = ['Bacolod', 'Silay', 'Bago', 'Dumaguete', 'Valencia'];
