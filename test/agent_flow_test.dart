import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/models/listing.dart';
import 'package:ksn_stitch_design_12_06_2026/models/models.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_billing_screen.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_boost_screen.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_common.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_leads_screen.dart';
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
        FakeReservationsRepository(),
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
      child: MaterialApp.router(
        theme: buildKsnTheme(),
        routerConfig: router,
      ),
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

Finder _leadCard(String name) => find
    .ancestor(of: find.text(name), matching: find.byType(KsnCard))
    .first;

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
  await tester.enterText(find.byType(KsnTextField).at(0), title);
  await tester.pump();
  await _tap(tester, find.text('Select a city'));
  await _tap(tester, find.text(city));
  await tester.enterText(find.byType(KsnTextField).at(1), barangay);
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
      expect(find.byType(AgentListingCard), findsNWidgets(2));

      await _tap(tester, find.text('Drafts (1)'));
      expect(find.byType(AgentListingCard), findsOneWidget);
      expect(find.text('Draft parcel'), findsOneWidget);
    });

    testWidgets('manage listings pauses, resumes, publishes, sells and deletes', (
      tester,
    ) async {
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

      await _tap(tester, find.byTooltip('Publish Draft parcel'));
      expect(listings.log, contains('status:KSN02:active'));
      expect(find.byTooltip('Pause Draft parcel'), findsOneWidget);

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
    });

    testWidgets('listing editor validates fields and saves a draft', (
      tester,
    ) async {
      final listings = FakeAgentListingsRepository();
      final container = await _container(agentListings: listings);
      await _preload(container);
      final router = await _pump(tester, container, '/agent/post-listing');

      expect(find.text('New listing'), findsOneWidget);
      expect(find.text('NEW PARCEL'), findsOneWidget);
      expect(find.text('Add a title, city, barangay, price, and area to continue.'), findsOneWidget);
      expect(_buttonEnabled(tester, 'Save as draft'), isFalse);
      expect(_buttonEnabled(tester, 'Publish listing'), isFalse);

      await tester.enterText(find.byType(KsnTextField).at(0), 'Short');
      await tester.pump();
      expect(_buttonEnabled(tester, 'Save as draft'), isFalse);

      await _fillListingForm(tester);
      expect(
        find.text('Add a title, city, barangay, price, and area to continue.'),
        findsNothing,
      );
      expect(_buttonEnabled(tester, 'Save as draft'), isTrue);
      expect(_buttonEnabled(tester, 'Publish listing'), isTrue);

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
      await _tap(tester, find.widgetWithText(KsnButton, 'Publish listing'));

      expect(listings.log, ['create:Sunrise Ridge Estate Lot:active']);
      expect(_uri(router).path, '/agent/listing-published');
      expect(find.text('Sunrise Ridge Estate Lot is now live'), findsOneWidget);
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
      expect(find.text('EDIT PARCEL'), findsOneWidget);
      expect(
        tester.widget<KsnTextField>(find.byType(KsnTextField).at(0)).controller?.text,
        'Bunga coastal lot',
      );
      expect(find.text('Dauin'), findsOneWidget);
      expect(
        tester.widget<KsnTextField>(find.byType(KsnTextField).at(1)).controller?.text,
        'Bunga',
      );
      expect(
        tester.widget<KsnTextField>(find.byType(KsnTextField).at(2)).controller?.text,
        '2500000',
      );
      expect(
        tester.widget<KsnTextField>(find.byType(KsnTextField).at(3)).controller?.text,
        '1000',
      );
      expect(_buttonEnabled(tester, 'Save changes'), isTrue);

      await tester.enterText(
        find.byType(KsnTextField).at(0),
        'Bunga coastal lot expanded',
      );
      await tester.pump();
      await _tap(tester, find.widgetWithText(KsnButton, 'Save changes'));

      expect(listings.log, ['update:KSN01:Bunga coastal lot expanded']);
      await tester.pump(const Duration(milliseconds: 400));
      expect(_uri(router).path, '/agent/listings');
      expect(find.text('Bunga coastal lot expanded'), findsOneWidget);
    });
  });

  group('agent leads', () {
    testWidgets('leads advance through stages, simulate, and filter', (
      tester,
    ) async {
      const leadId = '11111111-1111-4111-8111-111111111111';
      final leads = FakeAgentLeadsRepository(stored: [testAgentLead()]);
      final offers = FakeOffersRepository([
        testOffer(reference: 'KSN-O-2', buyerName: 'Carlo Reyes'),
      ]);
      final viewings = FakeViewingsRepository(
        viewings: [
          testViewing(
            id: 'v1',
            reference: 'KSN-V-1',
            status: 'requested',
          ),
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
          (entry) => entry.startsWith('override:') && entry.endsWith(':contacted'),
        ),
        isTrue,
      );

      expect(find.text('New (1)'), findsOneWidget);
      expect(find.text('Contacted (1)'), findsOneWidget);

      await _tap(tester, find.text('Contacted (1)'));
      expect(find.text('Maria Santos'), findsOneWidget);
      expect(find.text('Paolo Benitez'), findsNothing);
      expect(find.text('Carlo Reyes'), findsNothing);

      await _tap(tester, find.text('All sources'));
      expect(find.text('Filter by source'), findsOneWidget);
      await _tap(tester, find.text('Inquiries'));
      expect(find.text('INBOX ZERO'), findsOneWidget);
      expect(find.text('Nothing in this view.'), findsOneWidget);

      await _tap(tester, find.widgetWithText(KsnButton, 'Clear filters'));
      expect(find.text('All sources'), findsOneWidget);
      expect(find.text('Paolo Benitez'), findsOneWidget);
      expect(find.text('Maria Santos'), findsOneWidget);
      expect(find.text('Carlo Reyes'), findsOneWidget);

      await _tap(
        tester,
        find.widgetWithText(KsnButton, 'Simulate new lead'),
      );
      expect(
        leads.log.any((entry) => entry.startsWith('add:KSN01:')),
        isTrue,
      );
      expect(find.text('All (4)'), findsOneWidget);
    });
  });

  group('agent services', () {
    testWidgets('verification gates submit until every document is attached', (
      tester,
    ) async {
      final services = FakeAgentServicesRepository();
      final container = await _container(agentServices: services);
      await _preload(container);
      await _pump(tester, container, '/agent/verification');

      expect(find.text('Verification'), findsOneWidget);
      expect(find.text('Action needed'), findsOneWidget);
      expect(find.text('Finish your verification'), findsOneWidget);
      expect(
        find.text('Attach 3 more documents to submit for review.'),
        findsOneWidget,
      );
      expect(find.text('0 of 3 attached'), findsOneWidget);
      expect(_buttonEnabled(tester, 'Submit for review'), isFalse);

      await _tap(tester, find.widgetWithText(KsnButton, 'Mark attached').first);
      expect(services.log, contains('toggle:identity'));
      expect(find.text('1 of 3 attached'), findsOneWidget);
      expect(
        find.text('Attach 2 more documents to submit for review.'),
        findsOneWidget,
      );
      expect(_buttonEnabled(tester, 'Submit for review'), isFalse);

      await _tap(tester, find.widgetWithText(KsnButton, 'Mark attached').first);
      expect(services.log, contains('toggle:license'));
      expect(find.text('2 of 3 attached'), findsOneWidget);
      expect(
        find.text('Attach 1 more document to submit for review.'),
        findsOneWidget,
      );

      await _tap(tester, find.widgetWithText(KsnButton, 'Mark attached'));
      expect(services.log, contains('toggle:authority'));
      expect(find.text('3 of 3 attached'), findsOneWidget);
      expect(
        find.text(
          'All documents are marked as attached. Ready to submit for review.',
        ),
        findsOneWidget,
      );
      expect(_buttonEnabled(tester, 'Submit for review'), isTrue);

      await _tap(
        tester,
        find.widgetWithText(KsnButton, 'Submit for review'),
      );
      expect(services.log.last, 'submit');
      expect(find.text('Submitted for review'), findsOneWidget);
      expect(find.text('In review'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'Submit for review'), findsNothing);
      expect(find.widgetWithText(KsnButton, 'Mark attached'), findsNothing);
      expect(find.widgetWithText(KsnButton, 'Remove'), findsNothing);
    });

    testWidgets('billing switches cycle and plan', (tester) async {
      final services = FakeAgentServicesRepository();
      final container = await _container(agentServices: services);
      await _preload(container);
      await _pump(tester, container, '/agent/billing');

      expect(find.text('Billing'), findsOneWidget);
      expect(find.text('No real charges'), findsOneWidget);
      expect(find.text('Your current plan'), findsOneWidget);
      expect(find.text('₱1,499 · Monthly'), findsOneWidget);
      expect(
        find.widgetWithText(KsnButton, 'Switch to Starter'),
        findsOneWidget,
      );

      await _tap(tester, find.text('Annual · 2 months free'));
      expect(services.log, contains('plan:pro:annual'));
      expect(find.text('₱14,990 · Annual'), findsOneWidget);
      expect(find.text('₱14,990 · yearly'), findsOneWidget);

      await _tap(tester, find.widgetWithText(KsnButton, 'Switch to Starter'));
      expect(find.text('Switch to Starter?'), findsOneWidget);
      await _tap(tester, find.widgetWithText(KsnButton, 'Switch plan'));

      expect(services.log, contains('plan:starter:annual'));
      expect(find.text('Switch to Starter?'), findsNothing);
      expect(services.billing.planId, 'starter');
      expect(services.billing.cycle, 'annual');
      expect(
        find.widgetWithText(KsnButton, 'Switch to Pro'),
        findsOneWidget,
      );
    });

    testWidgets('billing pays an invoice and updates the payment method', (
      tester,
    ) async {
      final services = FakeAgentServicesRepository(
        invoices: [testInvoice()],
      );
      final container = await _container(agentServices: services);
      await _preload(container);
      await _pump(tester, container, '/agent/billing');

      expect(find.text('1 invoice awaiting payment · ₱1,499'), findsOneWidget);
      expect(find.text('Due'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'Pay INV-3001'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'Pay now'), findsOneWidget);

      await _tap(tester, find.widgetWithText(KsnButton, 'Pay INV-3001'));
      expect(find.text('Pay ₱1,499?'), findsOneWidget);
      await _tap(tester, find.widgetWithText(KsnButton, 'Simulate payment'));

      expect(services.log, contains('pay:INV-3001'));
      expect(find.text('1 invoice awaiting payment · ₱1,499'), findsNothing);
      expect(find.text('Paid'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'Pay now'), findsNothing);

      await _tap(tester, find.widgetWithText(KsnButton, 'Update'));
      expect(find.text('Update payment method'), findsOneWidget);

      await _tap(tester, find.widgetWithText(KsnButton, 'Save method'));
      expect(
        find.text('Enter at least the last 4 characters of a payment reference.'),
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
    });

    testWidgets('boosts start on another listing and end an active boost', (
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
      expect(_buttonEnabled(tester, 'Boost listing'), isFalse);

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
      expect(_buttonEnabled(tester, 'Boost listing'), isTrue);

      await _tap(tester, find.text('Spotlight'));
      expect(find.text('₱499'), findsWidgets);
      await _tap(tester, find.widgetWithText(KsnButton, 'Boost listing'));
      expect(find.text('Boost Bacong orchard lot?'), findsOneWidget);
      expect(find.textContaining('Spotlight for 3 days'), findsOneWidget);
      await _tap(
        tester,
        find.widgetWithText(KsnButton, 'Start 3-day boost'),
      );

      expect(services.log, contains('boost:KSN02:spotlight'));
      expect(services.boosts.first.listingId, 'KSN02');
      expect(services.boosts.first.packageId, 'spotlight');
      expect(services.boosts.first.status, 'active');
      expect(find.text('2 active boosts'), findsOneWidget);
      expect(find.text('2 running'), findsOneWidget);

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
      expect(find.text('1 active boost'), findsOneWidget);
      expect(find.text('1 running'), findsOneWidget);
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
  });

  group('narrow layout', () {
    testWidgets('agent screens fit narrow screens with larger text', (
      tester,
    ) async {
      final container = await _container(
        agentListings: FakeAgentListingsRepository([_lot()]),
        agentLeads: FakeAgentLeadsRepository(stored: [testAgentLead()]),
        agentServices: FakeAgentServicesRepository(
          invoices: [testInvoice()],
          boosts: [testBoost()],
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
