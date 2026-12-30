import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/models/listing.dart';
import 'package:ksn_stitch_design_12_06_2026/models/models.dart';
import 'package:ksn_stitch_design_12_06_2026/models/negotiation.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_offers_screen.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/buyer/buyer_account.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/property/property_screens.dart';
import 'package:ksn_stitch_design_12_06_2026/state/agent_leads_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/agent_listings_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/compare_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/favorites_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/listings_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/offers_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/reservations_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/visits_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';

import 'support/fake_auth_service.dart';
import 'support/fake_repositories.dart';

const _goldenKey = ValueKey('t18-golden-root');

Future<void> _loadGoldenFonts() async {
  final root =
      Platform.environment['FLUTTER_ROOT'] ?? r'D:\Flutter\SDK\flutter';
  final dir = Directory('$root/bin/cache/artifacts/material_fonts');
  Future<ByteData> bytes(String name) async =>
      ByteData.sublistView(await File('${dir.path}/$name').readAsBytes());

  final families = <String, List<String>>{
    'Inter': ['roboto-regular.ttf', 'roboto-medium.ttf', 'roboto-bold.ttf'],
    'Inter_regular': ['roboto-regular.ttf'],
    'Inter_500': ['roboto-medium.ttf'],
    'Inter_600': ['roboto-medium.ttf'],
    'Inter_700': ['roboto-bold.ttf'],
    'Roboto': ['roboto-regular.ttf', 'roboto-medium.ttf', 'roboto-bold.ttf'],
  };
  for (final entry in families.entries) {
    final loader = FontLoader(entry.key);
    for (final file in entry.value) {
      loader.addFont(bytes(file));
    }
    await loader.load();
  }
  final icons = FontLoader('MaterialIcons')
    ..addFont(bytes('materialicons-regular.otf'));
  await icons.load();
}

enum _Who { signedOut, buyer, agent }

FakeAuthService _authFor(_Who who) => switch (who) {
  _Who.signedOut => FakeAuthService(),
  _Who.buyer => FakeAuthService()..restoreProfile = testProfile(id: 'buyer-1'),
  _Who.agent =>
    FakeAuthService()
      ..restoreProfile = testProfile(
        id: 'agent-1',
        role: UserRole.agent,
        agentStatus: 'active',
        email: 'agent@example.com',
      ),
};

Future<ProviderContainer> _container({
  _Who who = _Who.buyer,
  List<Listing>? catalog,
  List<Viewing>? viewings,
  List<Offer>? offers,
  List<Reservation>? reservations,
}) async {
  final auth = _authFor(who);
  final listings = catalog ?? [testListing()];
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      listingsRepositoryProvider.overrideWithValue(
        FakeListingsRepository(listings),
      ),
      favoritesRepositoryProvider.overrideWithValue(FakeFavoritesRepository()),
      viewingsRepositoryProvider.overrideWithValue(
        FakeViewingsRepository(viewings: viewings ?? [testViewing()]),
      ),
      messagesRepositoryProvider.overrideWithValue(FakeMessagesRepository()),
      notificationsRepositoryProvider.overrideWithValue(
        FakeNotificationsRepository(),
      ),
      offersRepositoryProvider.overrideWithValue(
        FakeOffersRepository(offers ?? [testOffer()]),
      ),
      reservationsRepositoryProvider.overrideWithValue(
        FakeReservationsRepository(reservations: reservations ?? []),
      ),
      agentApplicationsRepositoryProvider.overrideWithValue(
        FakeAgentApplicationsRepository(),
      ),
      agentListingsRepositoryProvider.overrideWithValue(
        FakeAgentListingsRepository(listings),
      ),
      agentLeadsRepositoryProvider.overrideWithValue(
        FakeAgentLeadsRepository(),
      ),
      agentServicesRepositoryProvider.overrideWithValue(
        FakeAgentServicesRepository(),
      ),
      workspaceRepositoryProvider.overrideWithValue(FakeWorkspaceRepository()),
      agentGrowthRepositoryProvider.overrideWithValue(
        FakeAgentGrowthRepository(),
      ),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(auth.dispose);
  container.read(authProvider);
  for (var i = 0; i < 5; i++) {
    await Future<void>.microtask(() {});
  }
  return container;
}

Future<GoRouter> _pumpRoute(
  WidgetTester tester,
  ProviderContainer container,
  String location, {
  Size size = const Size(390, 844),
  double devicePixelRatio = 1,
  bool wrapGolden = false,
}) async {
  tester.view.physicalSize = size * devicePixelRatio;
  tester.view.devicePixelRatio = devicePixelRatio;
  addTearDown(tester.view.reset);
  final router = createAppRouter(
    () => container.read(authProvider),
    initialLocation: location,
  );
  addTearDown(router.dispose);
  final app = MaterialApp.router(
    debugShowCheckedModeBanner: false,
    theme: buildKsnTheme(),
    routerConfig: router,
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: wrapGolden ? RepaintBoundary(key: _goldenKey, child: app) : app,
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 100));
  return router;
}

Future<void> _pumpDirect(
  WidgetTester tester,
  ProviderContainer container,
  Widget home,
) async {
  tester.view.physicalSize = const Size(320 * 3, 700 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildKsnTheme(),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: home,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Listing _galleryListing() => testListing(
  title: "Jon's Place Residential Development",
  city: 'Dauin',
  barangay: 'Bunga',
  price: 2700000,
  areaSqm: 1000,
  images: const [
    '/images/listings/jon-cover.jpg',
    '/images/listings/jon-road.jpg',
    '/images/listings/jon-boundary.jpg',
  ],
);

List<Listing> _compareLots() => [
  testListing(
    id: 'KSN01',
    slug: 'ksn01',
    title: "Jon's Place Residential Development",
    city: 'Dauin',
    barangay: 'Bunga',
    price: 2700000,
    areaSqm: 1000,
    pricePerSqm: 2700,
    titleStatus: 'Clean Title (TCT)',
    accessibility: const ['National highway'],
    legalDetails: const ['TCT No. 123'],
    paymentTerms: const ['Cash', 'Bank loan'],
    listedAt: '2026-12-01T12:00:00Z',
    images: const ['/images/listings/jon-cover.jpg'],
  ),
  testListing(
    id: 'KSN02',
    slug: 'ksn02',
    title: 'Bacong orchard lot',
    city: 'Bacong',
    barangay: 'West Poblacion',
    price: 4200000,
    areaSqm: 2500,
    pricePerSqm: 1680,
    titleStatus: 'Transfer Certificate of Title',
    accessibility: const ['Barangay road'],
    legalDetails: const ['TCT No. 456'],
    paymentTerms: const ['Cash'],
    listedAt: '2026-11-15T12:00:00Z',
    images: const ['/images/listings/ksn02.jpg'],
  ),
];

List<Offer> _offers() => [
  testOffer(
    id: 'o2',
    reference: 'KSN-O-2',
    listingId: 'KSN01',
    buyerId: 'buyer-2',
    agentId: 'agent-1',
    amount: 2450000,
    terms: 'bank',
    status: 'accepted',
    buyerName: 'Maria Santos',
    createdAt: '2026-12-21T01:00:00Z',
    respondedAt: '2026-12-22T03:00:00Z',
    history: const [
      OfferEvent(at: '2026-12-21T01:00:00Z', label: 'Offer submitted'),
      OfferEvent(at: '2026-12-22T03:00:00Z', label: 'Offer accepted'),
    ],
  ),
];

List<Reservation> _reservations() => [
  testReservation(
    reference: 'KSN-R-1',
    listingId: 'KSN01',
    buyerId: 'buyer-2',
    agentId: 'agent-1',
    status: 'reserved',
  ),
];

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
    await _loadGoldenFonts();
  });

  group('T18 polish copy and interaction', () {
    testWidgets('P2 gallery shows Cover View and navigates with chevrons', (
      tester,
    ) async {
      final container = await _container(catalog: [_galleryListing()]);
      await container.read(listingsProvider.future);
      await container.read(favoritesProvider.future);
      await _pumpRoute(tester, container, '/property/KSN01/gallery');

      expect(find.text('1 / 3'), findsOneWidget);
      expect(find.text('Cover View'), findsOneWidget);
      expect(
        find.text("Jon's Place Residential Development · Brgy. Bunga, Dauin"),
        findsOneWidget,
      );
      expect(find.byTooltip('Previous photo'), findsOneWidget);
      expect(find.byTooltip('Next photo'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('gallery-next')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('2 / 3'), findsOneWidget);
      expect(find.text('Photo 2 of 3'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('gallery-next')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('3 / 3'), findsOneWidget);
      expect(find.text('Photo 3 of 3'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('gallery-prev')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('2 / 3'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('P8 confirmed booking uses agency copy and Message Agent', (
      tester,
    ) async {
      final container = await _container(
        viewings: [
          testViewing(
            reference: 'KSN-V-1',
            status: 'confirmed',
            dateKey: '2026-12-09',
            time: '10:30',
          ),
        ],
      );
      await container.read(listingsProvider.future);
      await container.read(visitsProvider.future);
      await _pumpRoute(tester, container, '/booking-confirmation?ref=KSN-V-1');

      expect(find.text('Site visit confirmed!'), findsOneWidget);
      expect(
        find.text(
          'KSN Property Finder (Bacong, Negros Oriental) will meet you at the property.',
        ),
        findsOneWidget,
      );
      expect(find.text('Agency'), findsOneWidget);
      expect(find.text('KSN Property Finder'), findsOneWidget);
      expect(find.text('Message Agent'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('P8 requested booking keeps its pending message', (
      tester,
    ) async {
      final container = await _container(
        viewings: [testViewing(reference: 'KSN-V-1', status: 'requested')],
      );
      await container.read(listingsProvider.future);
      await container.read(visitsProvider.future);
      await _pumpRoute(tester, container, '/booking-confirmation?ref=KSN-V-1');

      expect(find.text('Site visit requested'), findsOneWidget);
      expect(
        find.text(
          'Your visit request was sent. KSN Property Finder will confirm it shortly — check My site visits for updates.',
        ),
        findsOneWidget,
      );
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('Message Agent'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('B11 buying guide uses the 2.7M Dauin sample closing costs', (
      tester,
    ) async {
      final container = await _container(who: _Who.signedOut);
      await _pumpRoute(tester, container, '/buying-guide');

      expect(
        find.text('Sample buyer closing costs (₱2.7M Dauin lot)'),
        findsOneWidget,
      );
      expect(find.text('₱40,500'), findsOneWidget);
      expect(find.text('₱13,500 – ₱20,250'), findsOneWidget);
      expect(find.text('~₱27,000'), findsOneWidget);
      expect(find.text('₱42,000'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('T18 golden key states', () {
    testWidgets('P2 gallery cover view', (tester) async {
      final container = await _container(catalog: [_galleryListing()]);
      await container.read(listingsProvider.future);
      await container.read(favoritesProvider.future);
      await _pumpRoute(
        tester,
        container,
        '/property/KSN01/gallery',
        wrapGolden: true,
      );
      await expectLater(
        find.byKey(_goldenKey),
        matchesGoldenFile('goldens/t18_p2_gallery_cover.png'),
      );
    });

    testWidgets('P8 booking confirmed', (tester) async {
      final container = await _container(
        viewings: [
          testViewing(
            reference: 'KSN-V-1',
            status: 'confirmed',
            dateKey: '2026-12-09',
            time: '10:30',
          ),
        ],
      );
      await container.read(listingsProvider.future);
      await container.read(visitsProvider.future);
      await _pumpRoute(
        tester,
        container,
        '/booking-confirmation?ref=KSN-V-1',
        wrapGolden: true,
      );
      await expectLater(
        find.byKey(_goldenKey),
        matchesGoldenFile('goldens/t18_p8_booking_confirmed.png'),
      );
    });

    testWidgets('P8 booking requested', (tester) async {
      final container = await _container(
        viewings: [testViewing(reference: 'KSN-V-1', status: 'requested')],
      );
      await container.read(listingsProvider.future);
      await container.read(visitsProvider.future);
      await _pumpRoute(
        tester,
        container,
        '/booking-confirmation?ref=KSN-V-1',
        wrapGolden: true,
      );
      await expectLater(
        find.byKey(_goldenKey),
        matchesGoldenFile('goldens/t18_p8_booking_requested.png'),
      );
    });

    testWidgets('B2 compare two lots', (tester) async {
      final container = await _container(
        who: _Who.signedOut,
        catalog: _compareLots(),
      );
      await container.read(listingsProvider.future);
      final compare = container.read(compareIdsProvider.notifier);
      compare.toggle('KSN01');
      compare.toggle('KSN02');
      await _pumpRoute(
        tester,
        container,
        '/compare-lots',
        size: const Size(390, 1250),
        wrapGolden: true,
      );
      await expectLater(
        find.byKey(_goldenKey),
        matchesGoldenFile('goldens/t18_b2_compare_lots.png'),
      );
    });

    testWidgets('B11 buying guide checklist and costs', (tester) async {
      final container = await _container(who: _Who.signedOut);
      await _pumpRoute(
        tester,
        container,
        '/buying-guide',
        size: const Size(390, 1100),
        wrapGolden: true,
      );
      await expectLater(
        find.byKey(_goldenKey),
        matchesGoldenFile('goldens/t18_b11_buying_guide.png'),
      );
    });

    testWidgets('G19 agent offers accepted state', (tester) async {
      final container = await _container(
        who: _Who.agent,
        offers: _offers(),
        reservations: _reservations(),
      );
      await container.read(listingsProvider.future);
      await container.read(agentListingsProvider.future);
      await container.read(agentOffersProvider.future);
      await container.read(agentReservationsProvider.future);
      await _pumpRoute(
        tester,
        container,
        '/agent/offers',
        size: const Size(390, 1000),
        wrapGolden: true,
      );
      expect(find.text('Track closing'), findsOneWidget);
      await expectLater(
        find.byKey(_goldenKey),
        matchesGoldenFile('goldens/t18_g19_agent_offers_accepted.png'),
      );
    });
  });

  group('T18 narrow layout 320 px at 1.3 text', () {
    testWidgets('P2 gallery fits narrow layout', (tester) async {
      final container = await _container(catalog: [_galleryListing()]);
      await container.read(listingsProvider.future);
      await container.read(favoritesProvider.future);
      await _pumpDirect(
        tester,
        container,
        const PhotoGalleryScreen(lotId: 'KSN01'),
      );
      expect(find.text('Cover View'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('P8 booking confirmation fits narrow layout', (tester) async {
      final container = await _container(
        viewings: [
          testViewing(
            reference: 'KSN-V-1',
            status: 'confirmed',
            dateKey: '2026-12-09',
            time: '10:30',
          ),
        ],
      );
      await container.read(listingsProvider.future);
      await container.read(visitsProvider.future);
      await _pumpDirect(
        tester,
        container,
        const BookingConfirmationScreen(reference: 'KSN-V-1'),
      );
      expect(find.text('Site visit confirmed!'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('P8 requested confirmation fits narrow layout', (tester) async {
      final container = await _container(
        viewings: [testViewing(reference: 'KSN-V-1', status: 'requested')],
      );
      await container.read(listingsProvider.future);
      await container.read(visitsProvider.future);
      await _pumpDirect(
        tester,
        container,
        const BookingConfirmationScreen(reference: 'KSN-V-1'),
      );
      expect(find.text('Site visit requested'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('B2 compare lots fits narrow layout', (tester) async {
      final container = await _container(
        who: _Who.signedOut,
        catalog: _compareLots(),
      );
      await container.read(listingsProvider.future);
      final compare = container.read(compareIdsProvider.notifier);
      compare.toggle('KSN01');
      compare.toggle('KSN02');
      await _pumpDirect(tester, container, const CompareLotsScreen());
      expect(find.text('2 of 4 selected'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('B11 buying guide fits narrow layout', (tester) async {
      final container = await _container(who: _Who.signedOut);
      await _pumpDirect(tester, container, const BuyingGuideScreen());
      expect(find.text('Buyer checklist'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('G19 agent offers fits narrow layout', (tester) async {
      final container = await _container(
        who: _Who.agent,
        offers: _offers(),
        reservations: _reservations(),
      );
      await container.read(offersProvider.future);
      await container.read(listingsProvider.future);
      await container.read(agentListingsProvider.future);
      await container.read(agentOffersProvider.future);
      await container.read(agentReservationsProvider.future);
      await _pumpDirect(tester, container, const AgentOffersScreen());
      expect(find.text('Track closing'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
