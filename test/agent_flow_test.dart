import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/data/verification_docs.dart';
import 'package:ksn_stitch_design_12_06_2026/models/listing.dart';
import 'package:ksn_stitch_design_12_06_2026/models/models.dart';
import 'package:ksn_stitch_design_12_06_2026/models/negotiation.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_billing_screen.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_boost_screen.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_common.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_leads_screen.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_offers_screen.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_reservations_screen.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_screens.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_verification_screen.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/listing_editor_screens.dart';
import 'package:ksn_stitch_design_12_06_2026/state/agent_leads_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/agent_listings_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/agent_services_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/listings_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/notifications_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/offers_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/reservations_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/visits_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_widgets.dart';

import 'support/fake_auth_service.dart';
import 'support/fake_repositories.dart';

void _ignoreOverflows() {
  final original = FlutterError.onError;
  FlutterError.onError = (d) {
    if (!d.exceptionAsString().contains('overflowed')) original?.call(d);
  };
  addTearDown(() => FlutterError.onError = original);
}

Listing _lot({
  String id = 'KSN01',
  String title = 'Bunga coastal lot',
  String status = 'active',
  String city = 'Dauin',
  String barangay = 'Bunga',
}) => testListing(
  id: id,
  slug: id.toLowerCase(),
  title: title,
  status: status,
  city: city,
  barangay: barangay,
);

Future<ProviderContainer> _container({
  bool agent = true,
  FakeAgentListingsRepository? agentListings,
  FakeAgentLeadsRepository? agentLeads,
  FakeAgentServicesRepository? agentServices,
  FakeListingsRepository? listings,
  FakeOffersRepository? offers,
  FakeReservationsRepository? reservations,
  FakeViewingsRepository? viewings,
  FakeNotificationsRepository? notifications,
}) async {
  final auth = FakeAuthService()
    ..restoreProfile = agent
        ? testProfile(
            id: 'agent-1',
            name: 'Maya Cruz',
            role: UserRole.agent,
            agentStatus: 'active',
          )
        : testProfile();
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      listingsRepositoryProvider.overrideWithValue(
        listings ?? FakeListingsRepository([testListing()]),
      ),
      favoritesRepositoryProvider.overrideWithValue(FakeFavoritesRepository()),
      viewingsRepositoryProvider.overrideWithValue(
        viewings ?? FakeViewingsRepository(),
      ),
      messagesRepositoryProvider.overrideWithValue(FakeMessagesRepository()),
      notificationsRepositoryProvider.overrideWithValue(
        notifications ?? FakeNotificationsRepository(),
      ),
      offersRepositoryProvider.overrideWithValue(
        offers ?? FakeOffersRepository(),
      ),
      reservationsRepositoryProvider.overrideWithValue(
        reservations ?? FakeReservationsRepository(),
      ),
      agentListingsRepositoryProvider.overrideWithValue(
        agentListings ?? FakeAgentListingsRepository(),
      ),
      agentLeadsRepositoryProvider.overrideWithValue(
        agentLeads ?? FakeAgentLeadsRepository(),
      ),
      agentServicesRepositoryProvider.overrideWithValue(
        agentServices ?? FakeAgentServicesRepository(),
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

Future<void> _preload(ProviderContainer container, {bool agent = true}) async {
  await container.read(notificationsProvider.future);
  await container.read(offersProvider.future);
  if (!agent) return;
  await container.read(listingsProvider.future);
  await container.read(visitsProvider.future);
  await container.read(agentListingsProvider.future);
  await container.read(agentLeadsStoreProvider.future);
  await container.read(agentOffersProvider.future);
  await container.read(agentReservationsProvider.future);
  await container.read(agentServicesProvider.future);
}

Future<GoRouter> _pump(
  WidgetTester tester,
  ProviderContainer container,
  String initialLocation, {
  Size size = const Size(390 * 3, 2600 * 3),
}) async {
  _ignoreOverflows();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final router = createAppRouter(
    () => container.read(authProvider),
    initialLocation: initialLocation,
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(theme: buildKsnTheme(), routerConfig: router),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 50));
  return router;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _pumpScreen(
  WidgetTester tester,
  ProviderContainer container,
  Widget home, {
  Size size = const Size(320 * 3, 700 * 3),
  double textScale = 1.3,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildKsnTheme(),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: Scaffold(body: home),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Uri _uri(GoRouter router) => router.state.uri;

Finder _leadCard(String name) =>
    find.ancestor(of: find.text(name), matching: find.byType(KsnCard)).last;

Finder _cardFor(String name) =>
    find.ancestor(of: find.text(name), matching: find.byType(KsnCard)).first;

bool _buttonEnabled(WidgetTester tester, String label, {Finder? within}) {
  final finder = within == null
      ? find.widgetWithText(KsnButton, label)
      : find.descendant(
          of: within,
          matching: find.widgetWithText(KsnButton, label),
        );
  return tester.widget<KsnButton>(finder).onPressed != null;
}

Future<void> _fillListingForm(
  WidgetTester tester, {
  String title = 'Sunrise Ridge Estate Lot',
  String city = 'Bacong',
  String barangay = 'Alangilan',
  String price = '4200000',
  String area = '1050',
}) async {
  await tester.enterText(find.byType(KsnTextField).at(1), title);
  await tester.pump();
  await _tap(tester, find.text('Select a city'));
  await _tap(tester, find.text(city));
  await tester.enterText(find.byType(KsnTextField).at(0), barangay);
  await tester.enterText(find.byType(KsnTextField).at(2), price);
  await tester.enterText(find.byType(KsnTextField).at(3), area);
  await tester.pump();
}

void main() {
  group('agent dashboard and listings', () {
    testWidgets('dashboard shows workspace stats and filters the shelf', (
      tester,
    ) async {
      final listings = FakeAgentListingsRepository([
        _lot(),
        _lot(id: 'KSN02', title: 'Draft parcel', status: 'draft'),
      ]);
      final container = await _container(agentListings: listings);
      await _preload(container);
      await _pump(tester, container, '/agent/dashboard');

      expect(find.text('AGENT WORKSPACE'), findsOneWidget);
      expect(find.text('Your parcels'), findsOneWidget);
      expect(find.text('All (2)'), findsOneWidget);
      expect(find.text('Live (1)'), findsOneWidget);
      expect(find.text('Drafts (1)'), findsOneWidget);
      expect(find.text('NEEDS ATTENTION'), findsOneWidget);
      expect(find.text('1 draft to review'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'New listing'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'Leads inbox'), findsOneWidget);
      expect(
        find.text('Accept, counter, or decline buyer offers'),
        findsOneWidget,
      );
      expect(find.text('Advance stages and manage holds'), findsOneWidget);
      expect(find.text('0 active offers'), findsOneWidget);
      expect(find.text('0 active holds'), findsOneWidget);
      expect(find.byType(AgentListingCard), findsNWidgets(2));

      await _tap(tester, find.text('Drafts (1)'));
      expect(find.byType(AgentListingCard), findsOneWidget);
      expect(find.text('Draft parcel'), findsOneWidget);
    });

    testWidgets('dashboard offer and reservation tools open their screens', (
      tester,
    ) async {
      final container = await _container(
        offers: FakeOffersRepository([
          testOffer(reference: 'KSN-O-1', status: 'submitted'),
        ]),
        reservations: FakeReservationsRepository(
          reservations: [testReservation(reference: 'KSN-R-1')],
        ),
        agentListings: FakeAgentListingsRepository([_lot()]),
      );
      await _preload(container);
      final router = await _pump(tester, container, '/agent/dashboard');

      expect(find.text('1 awaiting response'), findsOneWidget);
      expect(find.text('1 offer to answer'), findsOneWidget);
      expect(find.text('1 active hold'), findsOneWidget);

      await _tap(tester, find.text('Accept, counter, or decline buyer offers'));
      expect(_uri(router).path, '/agent/offers');
      expect(find.text('AGENT WORKSPACE · OFFERS'), findsOneWidget);

      await _tap(tester, find.byIcon(Icons.arrow_back));
      expect(_uri(router).path, '/agent/dashboard');
      await _tap(tester, find.text('Advance stages and manage holds'));
      expect(_uri(router).path, '/agent/reservations');
      expect(find.text('AGENT WORKSPACE · RESERVATIONS'), findsOneWidget);
    });

    testWidgets(
      'manage listings pauses, resumes, publishes, sells and deletes',
      (tester) async {
        final listings = FakeAgentListingsRepository([
          _lot(),
          _lot(id: 'KSN02', title: 'Draft parcel', status: 'draft'),
          _lot(id: 'KSN03', title: 'Extra draft', status: 'draft'),
        ]);
        final container = await _container(agentListings: listings);
        await _preload(container);
        await _pump(tester, container, '/agent/listings');

        expect(find.text('Manage listings'), findsOneWidget);
        expect(find.widgetWithText(KsnButton, 'Post lot'), findsOneWidget);
        expect(find.byType(AgentListingCard), findsNWidgets(3));

        await _tap(tester, find.byTooltip('Pause Bunga coastal lot'));
        expect(listings.log, contains('status:KSN01:paused'));
        expect(find.byTooltip('Resume Bunga coastal lot'), findsOneWidget);

        await _tap(tester, find.byTooltip('Resume Bunga coastal lot'));
        expect(listings.log, contains('status:KSN01:active'));
        expect(find.byTooltip('Pause Bunga coastal lot'), findsOneWidget);

        await _tap(tester, find.byTooltip('Submit Draft parcel for review'));
        expect(listings.log, contains('status:KSN02:pending_review'));
        expect(find.byTooltip('Pause Draft parcel'), findsNothing);
        expect(find.text('IN REVIEW'), findsOneWidget);

        await _tap(tester, find.byTooltip('Mark Bunga coastal lot as sold'));
        expect(find.text('Mark Bunga coastal lot sold?'), findsOneWidget);
        await _tap(tester, find.widgetWithText(KsnButton, 'Mark as sold'));
        expect(listings.log, contains('status:KSN01:sold'));
        expect(find.byTooltip('Edit Bunga coastal lot'), findsNothing);
        expect(find.text('SOLD'), findsOneWidget);

        await _tap(tester, find.byTooltip('Delete draft Extra draft'));
        expect(find.text('Delete this draft?'), findsOneWidget);
        await _tap(tester, find.widgetWithText(KsnButton, 'Delete draft'));
        expect(listings.log, contains('remove:KSN03'));
        expect(find.text('Extra draft'), findsNothing);
        expect(find.byType(AgentListingCard), findsNWidgets(2));
      },
    );

    testWidgets('listing editor validates fields and saves a draft', (
      tester,
    ) async {
      final listings = FakeAgentListingsRepository();
      final container = await _container(agentListings: listings);
      await _preload(container);
      final router = await _pump(tester, container, '/agent/post-listing');

      expect(find.text('Post a lot'), findsOneWidget);
      expect(find.text('Step 1 of 2'), findsOneWidget);
      expect(find.text('NEW PARCEL'), findsOneWidget);
      expect(
        find.text('Add a title, city, barangay, price, and area to continue.'),
        findsOneWidget,
      );
      expect(_buttonEnabled(tester, 'Continue to photos & pin'), isFalse);

      await tester.enterText(find.byType(KsnTextField).at(1), 'Short');
      await tester.pump();
      expect(_buttonEnabled(tester, 'Continue to photos & pin'), isFalse);

      await _fillListingForm(tester);
      expect(
        find.text('Add a title, city, barangay, price, and area to continue.'),
        findsNothing,
      );
      expect(_buttonEnabled(tester, 'Continue to photos & pin'), isTrue);
      expect(find.widgetWithText(KsnButton, 'Save as draft'), findsNothing);

      await _tap(
        tester,
        find.widgetWithText(KsnButton, 'Continue to photos & pin'),
      );
      expect(find.text('Photos & pin'), findsOneWidget);
      expect(find.text('Step 2 of 2'), findsOneWidget);
      expect(find.text('Lot photos (1 of 8)'), findsOneWidget);
      expect(find.text('0% Ready'), findsOneWidget);
      expect(_buttonEnabled(tester, 'Save as draft'), isTrue);
      expect(_buttonEnabled(tester, 'Publish lot listing'), isTrue);

      await _tap(tester, find.widgetWithText(KsnButton, 'Save as draft'));
      expect(listings.log, ['create:Sunrise Ridge Estate Lot:draft']);
      await tester.pump(const Duration(milliseconds: 400));
      expect(_uri(router).path, '/agent/listings');
      expect(find.text('Manage listings'), findsOneWidget);
      expect(find.text('Sunrise Ridge Estate Lot'), findsOneWidget);
    });

    testWidgets('publishing a new listing opens the published overlay', (
      tester,
    ) async {
      final listings = FakeAgentListingsRepository();
      final container = await _container(agentListings: listings);
      await _preload(container);
      final router = await _pump(tester, container, '/agent/post-listing');

      await _fillListingForm(tester);
      await _tap(
        tester,
        find.widgetWithText(KsnButton, 'Continue to photos & pin'),
      );
      await _tap(tester, find.widgetWithText(KsnButton, 'Publish lot listing'));

      expect(listings.log, ['create:Sunrise Ridge Estate Lot:pending_review']);
      expect(_uri(router).path, '/agent/listing-published');
      expect(find.text('Listing submitted for review'), findsOneWidget);
      expect(
        find.textContaining('We are verifying your TCT copy'),
        findsOneWidget,
      );
      expect(find.widgetWithText(KsnButton, 'Boost listing'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'Preview lot'), findsOneWidget);

      await _tap(tester, find.widgetWithText(KsnButton, 'Boost listing'));
      expect(_uri(router).path, '/agent/boost-listing');
      expect(find.text('Create a boost'), findsOneWidget);
    });

    testWidgets('editing an existing listing prefills and saves changes', (
      tester,
    ) async {
      final listings = FakeAgentListingsRepository([_lot()]);
      final container = await _container(agentListings: listings);
      await _preload(container);
      final router = await _pump(
        tester,
        container,
        '/agent/post-listing?id=KSN01',
      );

      expect(find.text('Edit listing'), findsOneWidget);
      expect(find.text('Step 1 of 2'), findsOneWidget);
      expect(find.text('EDIT PARCEL'), findsOneWidget);
      expect(
        tester
            .widget<KsnTextField>(find.byType(KsnTextField).at(1))
            .controller
            ?.text,
        'Bunga coastal lot',
      );
      expect(find.text('Dauin'), findsOneWidget);
      expect(
        tester
            .widget<KsnTextField>(find.byType(KsnTextField).at(0))
            .controller
            ?.text,
        'Bunga',
      );
      expect(
        tester
            .widget<KsnTextField>(find.byType(KsnTextField).at(2))
            .controller
            ?.text,
        '2500000',
      );
      expect(
        tester
            .widget<KsnTextField>(find.byType(KsnTextField).at(3))
            .controller
            ?.text,
        '1000',
      );
      expect(_buttonEnabled(tester, 'Continue to photos & pin'), isTrue);
      expect(find.widgetWithText(KsnButton, 'Save changes'), findsNothing);

      await tester.enterText(
        find.byType(KsnTextField).at(1),
        'Bunga coastal lot expanded',
      );
      await tester.pump();
      await _tap(
        tester,
        find.widgetWithText(KsnButton, 'Continue to photos & pin'),
      );
      expect(find.text('Step 2 of 2'), findsOneWidget);
      expect(_buttonEnabled(tester, 'Save changes'), isTrue);
      await _tap(tester, find.widgetWithText(KsnButton, 'Save changes'));

      expect(listings.log, ['update:KSN01:Bunga coastal lot expanded']);
      await tester.pump(const Duration(milliseconds: 400));
      expect(_uri(router).path, '/agent/listings');
      expect(find.text('Bunga coastal lot expanded'), findsOneWidget);
    });
  });

  group('agent leads', () {
    testWidgets('leads advance through stages and filter', (tester) async {
      const leadId = '11111111-1111-4111-8111-111111111111';
      final leads = FakeAgentLeadsRepository(stored: [testAgentLead()]);
      final offers = FakeOffersRepository([
        testOffer(reference: 'KSN-O-2', buyerName: 'Carlo Reyes'),
      ]);
      final viewings = FakeViewingsRepository(
        viewings: [
          testViewing(id: 'v1', reference: 'KSN-V-1', status: 'requested'),
        ],
      );
      final listings = FakeAgentListingsRepository([_lot()]);
      final container = await _container(
        agentListings: listings,
        agentLeads: leads,
        offers: offers,
        viewings: viewings,
        listings: FakeListingsRepository([testListing()]),
      );
      await _preload(container);
      await _pump(tester, container, '/agent/leads');

      expect(find.text('AGENT WORKSPACE · LEADS INBOX'), findsOneWidget);
      expect(find.text('3 new'), findsOneWidget);
      expect(find.text('All (3)'), findsOneWidget);
      expect(find.text('New (3)'), findsOneWidget);
      expect(find.text('3 leads'), findsOneWidget);

      await _tap(
        tester,
        find.descendant(
          of: _leadCard('Paolo Benitez'),
          matching: find.widgetWithText(KsnButton, 'Mark contacted'),
        ),
      );
      expect(leads.log, contains('status:$leadId:contacted'));
      expect(
        find.descendant(
          of: _leadCard('Paolo Benitez'),
          matching: find.text('CONTACTED'),
        ),
        findsOneWidget,
      );

      await _tap(
        tester,
        find.descendant(
          of: _leadCard('Paolo Benitez'),
          matching: find.widgetWithText(KsnButton, 'Qualify'),
        ),
      );
      expect(leads.log, contains('status:$leadId:qualified'));

      await _tap(
        tester,
        find.descendant(
          of: _leadCard('Paolo Benitez'),
          matching: find.widgetWithText(KsnButton, 'Close lead'),
        ),
      );
      expect(leads.log, contains('status:$leadId:closed'));
      expect(
        find.descendant(
          of: _leadCard('Paolo Benitez'),
          matching: find.widgetWithText(KsnButton, 'Close lead'),
        ),
        findsNothing,
      );

      await _tap(
        tester,
        find.descendant(
          of: _leadCard('Maria Santos'),
          matching: find.widgetWithText(KsnButton, 'Mark contacted'),
        ),
      );
      expect(
        leads.log.any(
          (entry) =>
              entry.startsWith('override:') && entry.endsWith(':contacted'),
        ),
        isTrue,
      );

      expect(find.text('New (1)'), findsOneWidget);
      expect(find.text('Contacted (1)'), findsOneWidget);

      await _tap(tester, find.text('Contacted (1)'));
      expect(find.text('Maria Santos'), findsWidgets);
      expect(find.text('Paolo Benitez'), findsNothing);
      expect(find.text('Carlo Reyes'), findsNothing);

      await _tap(tester, find.text('All sources'));
      expect(find.text('Filter by source'), findsOneWidget);
      await _tap(tester, find.text('Inquiries'));
      expect(find.text('INBOX ZERO'), findsOneWidget);
      expect(find.text('Nothing in this view.'), findsOneWidget);

      await _tap(tester, find.widgetWithText(KsnButton, 'Clear filters'));
      expect(find.text('All sources'), findsOneWidget);
      expect(find.text('Paolo Benitez'), findsWidgets);
      expect(find.text('Maria Santos'), findsWidgets);
      expect(find.text('Carlo Reyes'), findsWidgets);
      expect(find.text('All (3)'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'Simulate new lead'), findsNothing);
    });
  });

  group('agent offers', () {
    testWidgets('lists offers with counts, buyer details and filters', (
      tester,
    ) async {
      final offers = [
        testOffer(
          id: 'o1',
          reference: 'KSN-O-1',
          status: 'submitted',
          message: 'Ready to close.',
          history: const [
            OfferEvent(
              at: '2026-12-22T01:00:00Z',
              label: 'Offer submitted',
              note: 'Cash by Friday',
            ),
          ],
        ),
        testOffer(
          id: 'o2',
          reference: 'KSN-O-2',
          buyerName: 'Carlo Reyes',
          status: 'countered',
          counterAmount: 2600000,
          history: const [
            OfferEvent(at: '2026-12-22T01:00:00Z', label: 'Offer submitted'),
            OfferEvent(
              at: '2026-12-22T02:00:00Z',
              label: 'Advisor countered',
              note: 'Counter at ₱2,600,000',
            ),
          ],
        ),
        testOffer(
          id: 'o3',
          reference: 'KSN-O-3',
          listingId: 'KSN02',
          buyerName: 'Ana Lim',
          status: 'accepted',
        ),
        testOffer(
          id: 'o4',
          reference: 'KSN-O-4',
          listingId: 'KSN02',
          buyerName: 'Ben Uy',
          status: 'declined',
        ),
      ];
      final listings = FakeListingsRepository([
        testListing(),
        testListing(
          id: 'KSN02',
          slug: 'ksn02',
          title: 'Bacong orchard lot',
          city: 'Bacong',
          barangay: 'Poblacion',
        ),
      ]);
      final container = await _container(
        offers: FakeOffersRepository(offers),
        listings: listings,
        agentListings: FakeAgentListingsRepository(listings.listings),
      );
      await _preload(container);
      await _pump(tester, container, '/agent/offers');

      expect(find.text('AGENT WORKSPACE · OFFERS'), findsOneWidget);
      expect(find.text('Offers, in focus.'), findsOneWidget);
      expect(find.text('1 awaiting response'), findsOneWidget);
      expect(find.text('All (4)'), findsOneWidget);
      expect(find.text('Submitted (1)'), findsOneWidget);
      expect(find.text('Countered (1)'), findsOneWidget);
      expect(find.text('Accepted (1)'), findsOneWidget);
      expect(find.text('Declined (1)'), findsOneWidget);
      expect(find.text('Withdrawn (0)'), findsOneWidget);
      expect(find.text('4 offers · All'), findsOneWidget);
      expect(find.text('Maria Santos'), findsOneWidget);
      expect(find.text('maria@example.com'), findsWidgets);
      expect(find.text('+639171234567'), findsWidgets);
      expect(find.text('BUYER NOTE'), findsOneWidget);
      expect(find.text('“Ready to close.”'), findsOneWidget);
      expect(find.text('Cash by Friday'), findsOneWidget);
      expect(
        find.text('Countered at ₱2,600,000 · awaiting buyer response'),
        findsOneWidget,
      );
      expect(find.text('Counter at ₱2,600,000'), findsOneWidget);
      expect(find.text('KSN-O-1'), findsOneWidget);
      expect(find.text('KSN-O-2'), findsOneWidget);

      await _tap(tester, find.text('Accepted (1)'));
      expect(find.text('Ana Lim'), findsOneWidget);
      expect(find.text('Maria Santos'), findsNothing);

      await _tap(tester, find.text('Withdrawn (0)'));
      expect(find.text('No offers here.'), findsOneWidget);
      expect(
        find.text(
          'No offers match this status. Show all offers to see the rest.',
        ),
        findsOneWidget,
      );
      await _tap(tester, find.widgetWithText(KsnButton, 'Show all offers'));
      expect(find.text('4 offers · All'), findsOneWidget);
      expect(find.text('Maria Santos'), findsOneWidget);
    });

    testWidgets('accept confirms and notifies the buyer', (tester) async {
      final offers = FakeOffersRepository([
        testOffer(reference: 'KSN-O-1', buyerName: 'Maria Santos'),
      ]);
      final container = await _container(
        offers: offers,
        agentListings: FakeAgentListingsRepository([_lot()]),
      );
      await _preload(container);
      await _pump(tester, container, '/agent/offers');

      await _tap(
        tester,
        find.descendant(
          of: _cardFor('Maria Santos'),
          matching: find.widgetWithText(KsnButton, 'Accept'),
        ),
      );
      expect(find.text('Accept KSN-O-1?'), findsOneWidget);
      await _tap(
        tester,
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(KsnButton, 'Accept offer'),
        ),
      );

      expect(offers.log, contains('agent:KSN-O-1:accept::'));
      expect(
        find.text(
          'Offer KSN-O-1 accepted. Maria Santos has been notified in KSN.',
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _cardFor('Maria Santos'),
          matching: find.widgetWithText(KsnButton, 'Release'),
        ),
        findsOneWidget,
      );
      expect(find.text('Submitted (0)'), findsOneWidget);
      expect(find.text('Accepted (1)'), findsOneWidget);
    });

    testWidgets('counter validates the amount and sends a note', (
      tester,
    ) async {
      final offers = FakeOffersRepository([
        testOffer(reference: 'KSN-O-1', buyerName: 'Maria Santos'),
      ]);
      final container = await _container(
        offers: offers,
        agentListings: FakeAgentListingsRepository([_lot()]),
      );
      await _preload(container);
      await _pump(tester, container, '/agent/offers');

      await _tap(
        tester,
        find.descendant(
          of: _cardFor('Maria Santos'),
          matching: find.widgetWithText(KsnButton, 'Counter'),
        ),
      );
      expect(find.text('Send a counteroffer.'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('agent-counter-amount')),
        '2100000',
      );
      await _tap(tester, find.widgetWithText(KsnButton, 'Send counteroffer'));
      expect(
        find.text('Counter must be at least the buyer’s offer of ₱2,300,000.'),
        findsOneWidget,
      );
      expect(offers.log, isEmpty);

      await tester.enterText(
        find.byKey(const ValueKey('agent-counter-amount')),
        '2600000',
      );
      await tester.enterText(
        find.byKey(const ValueKey('agent-counter-note')),
        'Meet in the middle.',
      );
      await tester.pump();
      await _tap(tester, find.widgetWithText(KsnButton, 'Send counteroffer'));

      expect(
        offers.log,
        contains('agent:KSN-O-1:counter:2600000:Meet in the middle.'),
      );
      expect(
        find.text('Counteroffer of ₱2,600,000 sent to Maria Santos.'),
        findsOneWidget,
      );
      expect(find.text('Countered (1)'), findsOneWidget);
      expect(find.text('Meet in the middle.'), findsOneWidget);
    });

    testWidgets('decline and release confirm before closing the offer', (
      tester,
    ) async {
      final offers = FakeOffersRepository([
        testOffer(reference: 'KSN-O-1', buyerName: 'Maria Santos'),
        testOffer(
          id: 'o2',
          reference: 'KSN-O-2',
          listingId: 'KSN02',
          buyerName: 'Carlo Reyes',
          status: 'accepted',
        ),
      ]);
      final container = await _container(
        offers: offers,
        agentListings: FakeAgentListingsRepository([
          _lot(),
          _lot(id: 'KSN02', title: 'Bacong orchard lot'),
        ]),
      );
      await _preload(container);
      await _pump(tester, container, '/agent/offers');

      await _tap(
        tester,
        find.descendant(
          of: _cardFor('Maria Santos'),
          matching: find.widgetWithText(KsnButton, 'Decline'),
        ),
      );
      expect(find.text('Decline KSN-O-1?'), findsOneWidget);
      await _tap(
        tester,
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(KsnButton, 'Decline offer'),
        ),
      );
      expect(offers.log, contains('agent:KSN-O-1:decline::'));
      expect(
        find.text(
          'Offer KSN-O-1 declined. Maria Santos has been notified in KSN.',
        ),
        findsOneWidget,
      );

      await _tap(
        tester,
        find.descendant(
          of: _cardFor('Carlo Reyes'),
          matching: find.widgetWithText(KsnButton, 'Release'),
        ),
      );
      expect(find.text('Release KSN-O-2?'), findsOneWidget);
      await _tap(
        tester,
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(KsnButton, 'Release offer'),
        ),
      );
      expect(offers.log, contains('agent:KSN-O-2:decline::'));
      expect(
        find.text(
          'Offer KSN-O-2 released. The parcel is open to offers again.',
        ),
        findsOneWidget,
      );
      expect(find.text('Accepted offer released'), findsOneWidget);
      expect(find.text('2 offers · Declined'), findsNothing);
      expect(find.text('Declined (2)'), findsOneWidget);
    });
  });

  group('agent reservations', () {
    testWidgets('lists reservations with stage, contact and filters', (
      tester,
    ) async {
      final bookings = FakeReservationsRepository(
        reservations: [
          testReservation(id: 'r1', reference: 'KSN-R-1', agentId: 'agent-1'),
          testReservation(
            id: 'r2',
            reference: 'KSN-R-2',
            listingId: 'KSN02',
            agentId: 'agent-1',
            status: 'payments',
            contactName: 'Carlo Reyes',
            contactEmail: 'carlo@example.com',
          ),
          testReservation(
            id: 'r3',
            reference: 'KSN-R-3',
            listingId: 'KSN02',
            agentId: 'agent-1',
            status: 'cancelled',
            contactName: 'Ana Lim',
          ),
          testReservation(
            id: 'r4',
            reference: 'KSN-R-4',
            listingId: 'KSN02',
            agentId: 'agent-2',
          ),
        ],
      );
      final listings = FakeListingsRepository([
        testListing(),
        testListing(
          id: 'KSN02',
          slug: 'ksn02',
          title: 'Bacong orchard lot',
          city: 'Bacong',
          barangay: 'Poblacion',
        ),
      ]);
      final container = await _container(
        reservations: bookings,
        listings: listings,
        agentListings: FakeAgentListingsRepository(listings.listings),
        offers: FakeOffersRepository(),
      );
      await _preload(container);
      await _pump(tester, container, '/agent/reservations');

      expect(find.text('AGENT WORKSPACE · RESERVATIONS'), findsOneWidget);
      expect(find.text('Reservations, on track.'), findsOneWidget);
      expect(find.text('2 active holds'), findsOneWidget);
      expect(find.text('All (3)'), findsOneWidget);
      expect(find.text('Reserved (1)'), findsOneWidget);
      expect(find.text('Due diligence (0)'), findsOneWidget);
      expect(find.text('Payments (1)'), findsOneWidget);
      expect(find.text('Completed (0)'), findsOneWidget);
      expect(find.text('Cancelled (1)'), findsOneWidget);
      expect(find.text('3 reservations · All'), findsOneWidget);
      expect(find.text('Maria Santos'), findsOneWidget);
      expect(find.text('Carlo Reyes'), findsOneWidget);
      expect(find.text('Ana Lim'), findsOneWidget);
      expect(find.text('KSN-R-4'), findsNothing);
      expect(find.text('Stage 1 of 4 · Reserved'), findsOneWidget);
      expect(find.text('Next step: Documents & due diligence'), findsOneWidget);
      expect(find.text('Stage 3 of 4 · Payments'), findsOneWidget);
      expect(find.text('HOLD EXPIRES'), findsNWidgets(2));
      expect(find.text('Released — parcel back on the market'), findsOneWidget);
      expect(find.text('2 reservations · Payments'), findsNothing);

      await _tap(tester, find.text('Cancelled (1)'));
      expect(find.text('Ana Lim'), findsOneWidget);
      expect(find.text('Maria Santos'), findsNothing);
      expect(find.widgetWithText(KsnButton, 'Advance stage'), findsNothing);

      await _tap(tester, find.text('Completed (0)'));
      expect(find.text('No reservations here.'), findsOneWidget);
      await _tap(
        tester,
        find.widgetWithText(KsnButton, 'Show all reservations'),
      );
      expect(find.text('3 reservations · All'), findsOneWidget);
    });

    testWidgets('advance and cancel confirm and update the reservation', (
      tester,
    ) async {
      final bookings = FakeReservationsRepository(
        reservations: [
          testReservation(id: 'r1', reference: 'KSN-R-1'),
          testReservation(
            id: 'r2',
            reference: 'KSN-R-2',
            listingId: 'KSN02',
            contactName: 'Carlo Reyes',
          ),
        ],
      );
      final container = await _container(
        reservations: bookings,
        agentListings: FakeAgentListingsRepository([
          _lot(),
          _lot(id: 'KSN02', title: 'Bacong orchard lot'),
        ]),
      );
      await _preload(container);
      await _pump(tester, container, '/agent/reservations');

      await _tap(
        tester,
        find.descendant(
          of: _cardFor('Maria Santos'),
          matching: find.widgetWithText(KsnButton, 'Advance stage'),
        ),
      );
      expect(
        find.text('Advance to Documents & due diligence?'),
        findsOneWidget,
      );
      await _tap(
        tester,
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(KsnButton, 'Yes, advance'),
        ),
      );
      expect(bookings.log, contains('advance:KSN-R-1'));
      expect(
        find.text(
          'Reservation KSN-R-1 moved to Documents & due diligence. The buyer has been notified in KSN.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Stage 2 of 4 · Documents & due diligence'),
        findsOneWidget,
      );
      expect(find.text('Verifying documents'), findsOneWidget);

      await _tap(
        tester,
        find.descendant(
          of: _cardFor('Carlo Reyes'),
          matching: find.widgetWithText(KsnButton, 'Cancel reservation'),
        ),
      );
      expect(find.text('Cancel KSN-R-2?'), findsOneWidget);
      await _tap(
        tester,
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(KsnButton, 'Yes, cancel'),
        ),
      );
      expect(bookings.log, contains('cancel:KSN-R-2'));
      expect(
        find.text(
          'Reservation KSN-R-2 cancelled. The parcel is back on the public listings.',
        ),
        findsOneWidget,
      );
      expect(find.text('Released — parcel back on the market'), findsOneWidget);
      expect(find.text('1 active hold'), findsOneWidget);
    });
  });

  group('agent services', () {
    testWidgets(
      'verification uploads, replaces and removes documents before submit',
      (tester) async {
        final services = FakeAgentServicesRepository();
        final container = await _container(agentServices: services);
        await _preload(container);
        final pdf = Uint8List.fromList(const [0x25, 0x50, 0x44, 0x46, 0x2D]);
        final picks = <VerificationDocPick?>[];
        await _pumpScreen(
          tester,
          container,
          AgentVerificationScreen(
            pickDocument: () async => picks.isEmpty ? null : picks.removeAt(0),
          ),
          size: const Size(390 * 3, 2600 * 3),
          textScale: 1,
        );

        expect(find.text('Action needed'), findsOneWidget);
        expect(find.text('Finish your verification'), findsOneWidget);
        expect(
          find.text('Upload 3 more documents to submit for review.'),
          findsOneWidget,
        );
        expect(find.text('0 of 3 uploaded'), findsOneWidget);
        expect(_buttonEnabled(tester, 'Submit for review'), isFalse);
        expect(find.widgetWithText(KsnButton, 'Upload'), findsNWidgets(3));
        expect(find.widgetWithText(KsnButton, 'Remove'), findsNothing);

        // Cancelling the picker leaves the checklist untouched.
        await _tap(tester, find.widgetWithText(KsnButton, 'Upload').first);
        expect(services.log, ['ensure']);
        expect(find.text('0 of 3 uploaded'), findsOneWidget);

        picks.add(VerificationDocPick(bytes: pdf, name: 'passport.pdf'));
        await _tap(tester, find.widgetWithText(KsnButton, 'Upload').first);
        expect(services.log, contains('upload:identity'));
        expect(find.text('1 of 3 uploaded'), findsOneWidget);
        expect(find.text('passport.pdf'), findsOneWidget);
        expect(find.text('Government ID uploaded.'), findsOneWidget);
        expect(
          find.text('Upload 2 more documents to submit for review.'),
          findsOneWidget,
        );
        expect(_buttonEnabled(tester, 'Submit for review'), isFalse);

        // Unsupported files are rejected before any upload call.
        picks.add(
          VerificationDocPick(
            bytes: Uint8List.fromList(const [0x00, 0x01]),
            name: 'notes.txt',
          ),
        );
        await _tap(tester, find.widgetWithText(KsnButton, 'Upload').first);
        expect(
          find.text('Choose a JPEG, PNG, WebP, or PDF document.'),
          findsOneWidget,
        );
        expect(find.text('1 of 3 uploaded'), findsOneWidget);
        expect(services.log.where((e) => e.startsWith('upload:')).length, 1);

        picks.add(VerificationDocPick(bytes: pdf, name: 'passport-v2.pdf'));
        await _tap(tester, find.widgetWithText(KsnButton, 'Replace').first);
        expect(find.text('passport-v2.pdf'), findsOneWidget);
        expect(find.text('passport.pdf'), findsNothing);
        expect(services.log.where((e) => e == 'upload:identity').length, 2);

        picks.add(VerificationDocPick(bytes: pdf, name: 'prc-licence.pdf'));
        await _tap(tester, find.widgetWithText(KsnButton, 'Upload').first);
        picks.add(
          VerificationDocPick(bytes: pdf, name: 'seller-authority.pdf'),
        );
        await _tap(tester, find.widgetWithText(KsnButton, 'Upload').first);
        expect(
          services.log,
          containsAll(['upload:license', 'upload:authority']),
        );
        expect(find.text('3 of 3 uploaded'), findsOneWidget);
        expect(find.widgetWithText(KsnButton, 'Upload'), findsNothing);
        expect(find.widgetWithText(KsnButton, 'Replace'), findsNWidgets(3));
        expect(find.widgetWithText(KsnButton, 'Remove'), findsNWidgets(3));
        expect(
          find.text('All documents are uploaded. Ready to submit for review.'),
          findsOneWidget,
        );
        expect(_buttonEnabled(tester, 'Submit for review'), isTrue);

        await _tap(tester, find.widgetWithText(KsnButton, 'Remove').last);
        expect(services.log, contains('remove:authority'));
        expect(find.text('2 of 3 uploaded'), findsOneWidget);
        expect(
          find.text('Upload 1 more document to submit for review.'),
          findsOneWidget,
        );
        expect(_buttonEnabled(tester, 'Submit for review'), isFalse);

        picks.add(
          VerificationDocPick(bytes: pdf, name: 'authority-signed.pdf'),
        );
        await _tap(tester, find.widgetWithText(KsnButton, 'Upload'));
        expect(find.text('3 of 3 uploaded'), findsOneWidget);

        await _tap(tester, find.widgetWithText(KsnButton, 'Submit for review'));
        expect(services.log.last, 'submit');
        expect(find.text('Submitted for review'), findsOneWidget);
        expect(find.text('In review'), findsOneWidget);
        expect(
          find.widgetWithText(KsnButton, 'Submit for review'),
          findsNothing,
        );
        expect(find.widgetWithText(KsnButton, 'Upload'), findsNothing);
        expect(find.widgetWithText(KsnButton, 'Replace'), findsNothing);
        expect(find.widgetWithText(KsnButton, 'Remove'), findsNothing);
      },
    );

    testWidgets(
      'verification shows the review note after changes are requested',
      (tester) async {
        final services = FakeAgentServicesRepository(
          verification: testVerification(
            status: 'action_required',
            documents: const {
              'identity': true,
              'license': false,
              'authority': false,
            },
            files: testVerificationFiles(const ['identity']),
            reviewedAt: '2026-12-24T03:00:00Z',
            reviewNote: 'The licence photo is blurry. Upload a clearer copy.',
          ),
        );
        final container = await _container(agentServices: services);
        await _preload(container);
        await _pumpScreen(
          tester,
          container,
          const AgentVerificationScreen(),
          size: const Size(390 * 3, 2600 * 3),
          textScale: 1,
        );

        expect(find.text('Changes requested by KSN review'), findsOneWidget);
        expect(
          find.text('The licence photo is blurry. Upload a clearer copy.'),
          findsOneWidget,
        );
        expect(find.text('1 of 3 uploaded'), findsOneWidget);
        expect(find.text('identity-document.pdf'), findsOneWidget);
        expect(find.widgetWithText(KsnButton, 'Replace'), findsOneWidget);
        expect(find.widgetWithText(KsnButton, 'Upload'), findsNWidgets(2));
        expect(_buttonEnabled(tester, 'Submit for review'), isFalse);
      },
    );

    testWidgets('verification hides upload controls once submitted', (
      tester,
    ) async {
      final services = FakeAgentServicesRepository(
        verification: testVerification(
          status: 'in_review',
          documents: const {
            'identity': true,
            'license': true,
            'authority': true,
          },
          files: testVerificationFiles(const [
            'identity',
            'license',
            'authority',
          ]),
          submittedAt: '2026-12-23T06:00:00Z',
        ),
      );
      final container = await _container(agentServices: services);
      await _preload(container);
      await _pumpScreen(
        tester,
        container,
        const AgentVerificationScreen(),
        size: const Size(390 * 3, 2600 * 3),
        textScale: 1,
      );

      expect(find.text('In review'), findsOneWidget);
      expect(find.text('Submitted for review'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'Upload'), findsNothing);
      expect(find.widgetWithText(KsnButton, 'Replace'), findsNothing);
      expect(find.widgetWithText(KsnButton, 'Remove'), findsNothing);
      expect(find.widgetWithText(KsnButton, 'Submit for review'), findsNothing);
      expect(find.text('Submitted'), findsNWidgets(3));
    });

    testWidgets('billing switches cycle and plan', (tester) async {
      final services = FakeAgentServicesRepository();
      final container = await _container(agentServices: services);
      await _preload(container);
      await _pump(tester, container, '/agent/billing');

      expect(find.text('Billing'), findsOneWidget);
      expect(find.text('Payments confirmed by KSN admin'), findsOneWidget);
      expect(find.text('Your current plan'), findsOneWidget);
      expect(find.text('₱499 · Monthly'), findsOneWidget);
      expect(
        find.widgetWithText(KsnButton, 'Switch to Free'),
        findsOneWidget,
      );

      await _tap(tester, find.text('Annual · 2 months free'));
      expect(services.log, contains('plan:pro:annual'));
      expect(find.text('₱4,990 · Annual'), findsOneWidget);
      expect(find.text('₱4,990 · yearly'), findsOneWidget);

      await _tap(tester, find.widgetWithText(KsnButton, 'Switch to Free'));
      expect(find.text('Switch to Free?'), findsOneWidget);
      await _tap(tester, find.widgetWithText(KsnButton, 'Switch plan'));

      expect(services.log, contains('plan:starter:annual'));
      expect(find.text('Switch to Free?'), findsNothing);
      expect(services.billing.planId, 'starter');
      expect(services.billing.cycle, 'annual');
      expect(find.widgetWithText(KsnButton, 'Switch to Pro'), findsOneWidget);
    });

    testWidgets(
      'billing submits an invoice reference and updates the payment method',
      (tester) async {
        final services = FakeAgentServicesRepository(invoices: [testInvoice()]);
        final container = await _container(agentServices: services);
        await _preload(container);
        await _pump(tester, container, '/agent/billing');

        expect(find.text('1 invoice awaiting payment · ₱499'), findsOneWidget);
        expect(find.text('Due'), findsOneWidget);
        expect(
          find.widgetWithText(KsnButton, 'Submit payment for INV-3001'),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(KsnButton, 'Submit payment'),
          findsOneWidget,
        );

        await _tap(
          tester,
          find.widgetWithText(KsnButton, 'Submit payment for INV-3001'),
        );
        expect(find.text('SUBMIT PAYMENT REFERENCE'), findsOneWidget);
        expect(find.text('INV-3001 · ₱499'), findsOneWidget);
        expect(find.byType(KsnTextField), findsOneWidget);

        await _tap(tester, find.widgetWithText(KsnButton, 'Submit reference'));
        expect(
          find.text('Enter a payment reference between 4 and 64 characters.'),
          findsOneWidget,
        );
        expect(
          services.log.where((e) => e.startsWith('submitInvoice:')),
          isEmpty,
        );

        await tester.enterText(find.byType(KsnTextField), '  GCASH-7788  ');
        await tester.pump();
        await _tap(tester, find.widgetWithText(KsnButton, 'Submit reference'));

        expect(services.log, contains('submitInvoice:INV-3001:GCASH-7788'));
        expect(
          find.text(
            'Payment reference submitted. A KSN admin will confirm it.',
          ),
          findsOneWidget,
        );
        expect(find.text('1 invoice awaiting payment · ₱499'), findsNothing);
        expect(
          find.text('1 invoice awaiting KSN confirmation · ₱499'),
          findsOneWidget,
        );
        expect(find.text('Awaiting verification'), findsOneWidget);
        expect(find.text('Reference GCASH-7788'), findsOneWidget);
        expect(find.text('Submitted Dec 23, 2026'), findsOneWidget);
        expect(find.text('Due'), findsNothing);
        expect(find.text('Paid'), findsNothing);
        expect(find.widgetWithText(KsnButton, 'Submit payment'), findsNothing);
        expect(
          find.widgetWithText(KsnButton, 'Update reference'),
          findsOneWidget,
        );

        await _tap(tester, find.widgetWithText(KsnButton, 'Update reference'));
        expect(find.text('UPDATE PAYMENT REFERENCE'), findsOneWidget);
        expect(find.byType(KsnTextField), findsOneWidget);
        await _tap(tester, find.widgetWithText(KsnButton, 'Cancel'));

        await _tap(tester, find.widgetWithText(KsnButton, 'Update'));
        expect(find.text('Update payment method'), findsOneWidget);

        await _tap(tester, find.widgetWithText(KsnButton, 'Save method'));
        expect(
          find.text(
            'Enter at least the last 4 characters of a payment reference.',
          ),
          findsOneWidget,
        );
        expect(services.log.where((e) => e.startsWith('method:')), isEmpty);

        await tester.enterText(find.byType(KsnTextField).last, '9988');
        await tester.pump();
        await _tap(tester, find.text('Card'));
        await _tap(tester, find.widgetWithText(KsnButton, 'Save method'));

        expect(services.log, contains('method:card:9988'));
        expect(find.text('Update payment method'), findsNothing);
        expect(services.billing.paymentKind, 'card');
        expect(find.text('Card'), findsOneWidget);
        expect(find.text('•••• 9988'), findsOneWidget);
      },
    );

    testWidgets('billing shows an empty state without a saved payment method', (
      tester,
    ) async {
      final services = FakeAgentServicesRepository(
        billing: testBilling(paymentKind: null, paymentDetail: null),
      );
      final container = await _container(agentServices: services);
      await _preload(container);
      await _pump(tester, container, '/agent/billing');

      expect(find.text('No payment method saved'), findsOneWidget);
      expect(
        find.widgetWithText(KsnButton, 'Add payment method'),
        findsOneWidget,
      );
      expect(find.widgetWithText(KsnButton, 'Update'), findsNothing);
      expect(find.textContaining('never charges'), findsNothing);

      await _tap(tester, find.widgetWithText(KsnButton, 'Add payment method'));
      expect(find.text('Add payment method'), findsNWidgets(2));

      await tester.enterText(find.byType(KsnTextField).last, '0142');
      await tester.pump();
      await _tap(tester, find.widgetWithText(KsnButton, 'Save method'));

      expect(services.log, contains('method:gcash:0142'));
      expect(find.text('No payment method saved'), findsNothing);
      expect(find.text('GCash'), findsOneWidget);
      expect(find.text('•••• 0142'), findsOneWidget);
    });

    testWidgets('boosts create a payment request, submit reference, cancel and end', (
      tester,
    ) async {
      final services = FakeAgentServicesRepository(
        boosts: [
          testBoost(
            id: 'BST-2001',
            listingId: 'KSN01',
            status: 'active',
            startedAt: '2026-12-23',
            expiresAt: '2026-12-30',
          ),
        ],
      );
      final listings = FakeAgentListingsRepository([
        _lot(),
        _lot(
          id: 'KSN02',
          title: 'Bacong orchard lot',
          city: 'Bacong',
          barangay: 'West Poblacion',
        ),
      ]);
      final container = await _container(
        agentListings: listings,
        agentServices: services,
      );
      await _preload(container);
      await _pump(tester, container, '/agent/boost-listing');

      expect(find.text('1 active boost'), findsOneWidget);
      expect(find.text('Create a boost'), findsOneWidget);
      expect(find.text('Bunga coastal lot · Dauin'), findsOneWidget);
      expect(
        find.text(
          'This listing already has an active boost. Pick another live listing or end its boost first.',
        ),
        findsOneWidget,
      );
      expect(_buttonEnabled(tester, 'Promote lot for ₱549'), isFalse);

      await _tap(tester, find.text('Bunga coastal lot · Dauin'));
      expect(find.byType(KsnSheetHandle), findsOneWidget);
      expect(find.text('Live listing'), findsNWidgets(2));
      await _tap(tester, find.text('Bacong orchard lot · Bacong'));
      expect(
        find.text(
          'This listing already has an active boost. Pick another live listing or end its boost first.',
        ),
        findsNothing,
      );
      expect(_buttonEnabled(tester, 'Promote lot for ₱549'), isTrue);

      await _tap(tester, find.text('7-Day Spotlight'));
      expect(find.text('₱299'), findsWidgets);
      expect(find.text('3x views (~1,500 buyers)'), findsOneWidget);
      expect(_buttonEnabled(tester, 'Promote lot for ₱299'), isTrue);
      await _tap(tester, find.widgetWithText(KsnButton, 'Promote lot for ₱299'));
      expect(find.text('Boost Bacong orchard lot?'), findsOneWidget);
      expect(
        find.textContaining('7-Day Spotlight for 7 days'),
        findsOneWidget,
      );
      expect(find.textContaining('Pay via GCash.'), findsOneWidget);
      expect(find.textContaining('KSN admin confirms'), findsWidgets);
      await _tap(tester, find.widgetWithText(KsnButton, 'Request boost'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(services.log, contains('requestBoost:KSN02:spotlight'));
      expect(services.boostRequests.first.listingId, 'KSN02');
      expect(services.boostRequests.first.status, 'pending_payment');
      expect(services.boostRequests.first.amount, 299);
      expect(services.boosts.length, 1);
      expect(find.text('SUBMIT BOOST PAYMENT'), findsOneWidget);
      expect(find.text('7-Day Spotlight · ₱299'), findsOneWidget);

      await _tap(tester, find.widgetWithText(KsnButton, 'Submit reference'));
      expect(
        find.text('Enter a payment reference between 4 and 64 characters.'),
        findsOneWidget,
      );
      await tester.enterText(find.byType(KsnTextField).last, 'BC-778899');
      await tester.pump();
      await _tap(tester, find.widgetWithText(KsnButton, 'Submit reference'));

      expect(services.log, contains('submitBoostPayment:BR-4001:BC-778899'));
      expect(
        find.text(
          'Payment reference submitted. A KSN admin will activate the boost once confirmed.',
        ),
        findsOneWidget,
      );
      expect(services.boosts.length, 1);
      expect(find.text('1 active boost'), findsOneWidget);
      expect(find.text('1 running'), findsOneWidget);
      expect(find.text('Awaiting verification'), findsOneWidget);
      expect(find.text('Reference BC-778899'), findsOneWidget);
      expect(find.text('Submitted Dec 23, 2026'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'Submit payment'), findsNothing);
      expect(
        find.text(
          'This listing already has a boost request awaiting payment or confirmation. Submit its reference or cancel it first.',
        ),
        findsOneWidget,
      );
      expect(_buttonEnabled(tester, 'Promote lot for ₱299'), isFalse);

      await _tap(tester, find.widgetWithText(KsnButton, 'Cancel request'));
      expect(find.text('Cancel this boost request?'), findsOneWidget);
      await _tap(
        tester,
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(KsnButton, 'Cancel request'),
        ),
      );

      expect(services.log, contains('cancelBoostRequest:BR-4001'));
      expect(find.text('Payment requests'), findsNothing);
      expect(find.text('Recent requests'), findsOneWidget);
      expect(find.text('Cancelled'), findsOneWidget);
      expect(find.text('Cancelled before activation.'), findsOneWidget);
      expect(
        find.text(
          'This listing already has a boost request awaiting payment or confirmation. Submit its reference or cancel it first.',
        ),
        findsNothing,
      );
      expect(_buttonEnabled(tester, 'Promote lot for ₱299'), isTrue);

      await _tap(tester, find.widgetWithText(KsnButton, 'End boost').first);
      expect(find.text('End this boost early?'), findsOneWidget);
      await _tap(
        tester,
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(KsnButton, 'End boost'),
        ),
      );

      expect(
        services.log.any((entry) => entry.startsWith('endBoost:BST-')),
        isTrue,
      );
      expect(
        services.boosts.where((boost) => boost.status == 'ended').length,
        1,
      );
      expect(find.text('0 active boosts'), findsOneWidget);
      expect(find.text('0 running'), findsOneWidget);
      expect(find.text('Past boosts'), findsOneWidget);
    });
  });

  group('notification routing', () {
    testWidgets('buyer notification href opens the matching offer detail', (
      tester,
    ) async {
      final notifications = FakeNotificationsRepository([
        const AppNotification(
          id: 'n1',
          type: 'offer',
          title: 'Seller countered',
          body: 'Open your offer to respond.',
          createdAt: '2026-12-23T01:00:00Z',
          read: false,
          href: '/offers/KSN-O-1',
        ),
      ]);
      final container = await _container(
        agent: false,
        offers: FakeOffersRepository([
          testOffer(reference: 'KSN-O-1', status: 'submitted'),
        ]),
        notifications: notifications,
      );
      await _preload(container, agent: false);
      final router = await _pump(tester, container, '/notifications');

      await _tap(tester, find.text('Seller countered'));
      expect(notifications.log, contains('read:n1:buyer-1'));
      expect(_uri(router).path, '/buyer/offers/KSN-O-1');
      expect(find.text('Offer KSN-O-1'), findsOneWidget);
    });

    testWidgets('agent notification href opens the agent leads inbox', (
      tester,
    ) async {
      final notifications = FakeNotificationsRepository([
        const AppNotification(
          id: 'n2',
          type: 'lead',
          title: 'New buyer inquiry',
          body: 'A buyer asked about your lot.',
          createdAt: '2026-12-23T01:00:00Z',
          read: false,
          href: '/agent/leads',
        ),
      ]);
      final container = await _container(notifications: notifications);
      await _preload(container);
      final router = await _pump(tester, container, '/notifications');

      await _tap(tester, find.text('New buyer inquiry'));
      expect(notifications.log, contains('read:n2:agent-1'));
      expect(_uri(router).path, '/agent/leads');
      expect(find.text('AGENT WORKSPACE · LEADS INBOX'), findsOneWidget);
    });

    testWidgets('agent notification href opens agent offers and reservations', (
      tester,
    ) async {
      for (final entry in [
        (href: '/agent/offers', heading: 'AGENT WORKSPACE · OFFERS'),
        (
          href: '/agent/reservations',
          heading: 'AGENT WORKSPACE · RESERVATIONS',
        ),
      ]) {
        final notifications = FakeNotificationsRepository([
          AppNotification(
            id: 'n-${entry.href}',
            type: 'offer',
            title: 'Update on ${entry.href}',
            body: 'Open your workspace.',
            createdAt: '2026-12-23T01:00:00Z',
            read: false,
            href: entry.href,
          ),
        ]);
        final container = await _container(
          notifications: notifications,
          agentListings: FakeAgentListingsRepository([_lot()]),
        );
        await _preload(container);
        final router = await _pump(tester, container, '/notifications');

        await _tap(tester, find.text('Update on ${entry.href}'));
        expect(_uri(router).path, entry.href);
        expect(find.text(entry.heading), findsOneWidget);
      }
    });
  });

  group('notification filters', () {
    FakeNotificationsRepository sample() => FakeNotificationsRepository([
      const AppNotification(
        id: 'f-visit',
        type: 'visit',
        title: 'Visit confirmed',
        body: 'Your visit is confirmed.',
        createdAt: '2026-12-23T01:00:00Z',
        read: false,
      ),
      const AppNotification(
        id: 'f-listing',
        type: 'listing',
        title: 'Offer received',
        body: 'An offer arrived on your lot.',
        createdAt: '2026-12-23T00:30:00Z',
        read: true,
      ),
      const AppNotification(
        id: 'f-message',
        type: 'message',
        title: 'New reply',
        body: 'The advisor replied to your inquiry.',
        createdAt: '2026-12-22T23:00:00Z',
        read: true,
      ),
      const AppNotification(
        id: 'f-system',
        type: 'system',
        title: 'Verification update',
        body: 'Your documents were reviewed.',
        createdAt: '2026-12-22T22:00:00Z',
        read: false,
      ),
    ]);

    testWidgets('type chips show counts and filter the list', (tester) async {
      final container = await _container(agent: false, notifications: sample());
      await _preload(container, agent: false);
      await _pump(tester, container, '/notifications');

      for (final chip in [
        'All (4)',
        'Unread (2)',
        'Visits (1)',
        'Listings (1)',
        'Messages (1)',
        'System (1)',
      ]) {
        expect(find.text(chip), findsOneWidget, reason: chip);
      }
      expect(find.text('Visit confirmed'), findsOneWidget);
      expect(find.text('Offer received'), findsOneWidget);
      expect(find.text('New reply'), findsOneWidget);
      expect(find.text('Verification update'), findsOneWidget);

      await _tap(tester, find.text('Visits (1)'));
      expect(find.text('Visit confirmed'), findsOneWidget);
      expect(find.text('Offer received'), findsNothing);
      expect(find.text('New reply'), findsNothing);
      expect(find.text('Verification update'), findsNothing);

      await _tap(tester, find.text('Unread (2)'));
      expect(find.text('Visit confirmed'), findsOneWidget);
      expect(find.text('Verification update'), findsOneWidget);
      expect(find.text('Offer received'), findsNothing);
      expect(find.text('New reply'), findsNothing);

      await _tap(tester, find.text('Messages (1)'));
      expect(find.text('New reply'), findsOneWidget);
      expect(find.text('Visit confirmed'), findsNothing);

      await _tap(tester, find.text('Listings (1)'));
      expect(find.text('Offer received'), findsOneWidget);
      expect(find.text('New reply'), findsNothing);

      await _tap(tester, find.text('System (1)'));
      expect(find.text('Verification update'), findsOneWidget);
      expect(find.text('Offer received'), findsNothing);

      await _tap(tester, find.text('All (4)'));
      expect(find.text('Visit confirmed'), findsOneWidget);
      expect(find.text('Offer received'), findsOneWidget);
    });

    testWidgets('empty type chip shows its empty copy', (tester) async {
      final container = await _container(
        agent: false,
        notifications: FakeNotificationsRepository([
          const AppNotification(
            id: 'e-visit',
            type: 'visit',
            title: 'Visit confirmed',
            body: 'Your visit is confirmed.',
            createdAt: '2026-12-23T01:00:00Z',
            read: false,
          ),
        ]),
      );
      await _preload(container, agent: false);
      await _pump(tester, container, '/notifications');

      expect(find.text('Messages (0)'), findsOneWidget);
      await _tap(tester, find.text('Messages (0)'));
      expect(find.text('No messages updates.'), findsOneWidget);
      expect(find.text('Visit confirmed'), findsNothing);
    });
  });

  group('narrow layout', () {
    testWidgets('agent screens fit narrow screens with larger text', (
      tester,
    ) async {
      final container = await _container(
        agentListings: FakeAgentListingsRepository([_lot()]),
        agentLeads: FakeAgentLeadsRepository(stored: [testAgentLead()]),
        agentServices: FakeAgentServicesRepository(
          invoices: [
            testInvoice(),
            testInvoice(
              id: 'INV-3002',
              status: 'due',
              paymentReference: 'GCASH-7788',
              submittedAt: '2026-12-22T00:00:00Z',
            ),
            testInvoice(
              id: 'INV-3003',
              status: 'paid',
              paidAt: '2026-12-21T00:00:00Z',
              paymentReference: 'GCASH-0000',
              submittedAt: '2026-12-20T00:00:00Z',
            ),
          ],
          boosts: [testBoost()],
          boostRequests: [
            testBoostRequest(
              id: 'BR-4001',
              listingId: 'KSN01',
              status: 'pending_payment',
            ),
            testBoostRequest(
              id: 'BR-4002',
              listingId: 'KSN01',
              status: 'awaiting_verification',
              paymentReference: 'BC-123456',
              submittedAt: '2026-12-22T00:00:00Z',
            ),
          ],
        ),
        viewings: FakeViewingsRepository(
          viewings: [testViewing(status: 'requested')],
        ),
      );
      await _preload(container);

      await _pumpScreen(tester, container, const AgentDashboardScreen());
      expect(tester.takeException(), isNull);

      await _pumpScreen(tester, container, const AgentLeadsScreen());
      expect(tester.takeException(), isNull);

      await _pumpScreen(tester, container, const AgentOffersScreen());
      expect(tester.takeException(), isNull);

      await _pumpScreen(tester, container, const AgentReservationsScreen());
      expect(tester.takeException(), isNull);

      await _pumpScreen(tester, container, const AgentVerificationScreen());
      expect(tester.takeException(), isNull);

      await _pumpScreen(tester, container, const AgentBillingScreen());
      expect(tester.takeException(), isNull);

      await _pumpScreen(
        tester,
        container,
        const BoostListingScreen(lotId: 'KSN01'),
      );
      expect(tester.takeException(), isNull);

      await _pumpScreen(tester, container, const ListingEditorScreen());
      expect(tester.takeException(), isNull);
    });
  });
}
