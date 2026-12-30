import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/main.dart';
import 'package:ksn_stitch_design_12_06_2026/models/models.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/router/navigation.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/buyer/buyer_account.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/buyer/buyer_discovery.dart';
import 'package:ksn_stitch_design_12_06_2026/state/compare_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/listings_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/visits_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_widgets.dart';

import 'support/fake_auth_service.dart';
import 'support/fake_repositories.dart';

Future<void> _pumpRouter(
  WidgetTester tester,
  GoRouter router, {
  UserRole role = UserRole.buyer,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [roleProvider.overrideWithValue(role)],
      child: MaterialApp.router(theme: buildKsnTheme(), routerConfig: router),
    ),
  );
  await tester.pump();
}

Future<ProviderContainer> _container({
  FakeAuthService? auth,
  FakeListingsRepository? listings,
  FakeFavoritesRepository? favorites,
  FakeViewingsRepository? viewings,
  FakeMessagesRepository? messages,
  FakeNotificationsRepository? notifications,
  FakeOffersRepository? offers,
  FakeReservationsRepository? reservations,
  FakeAgentListingsRepository? agentListings,
  FakeAgentLeadsRepository? agentLeads,
  FakeAgentServicesRepository? agentServices,
}) async {
  final fakeAuth = auth ?? FakeAuthService();
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(fakeAuth),
      listingsRepositoryProvider.overrideWithValue(
        listings ?? FakeListingsRepository(),
      ),
      favoritesRepositoryProvider.overrideWithValue(
        favorites ?? FakeFavoritesRepository(),
      ),
      viewingsRepositoryProvider.overrideWithValue(
        viewings ?? FakeViewingsRepository(),
      ),
      messagesRepositoryProvider.overrideWithValue(
        messages ?? FakeMessagesRepository(),
      ),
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
  addTearDown(fakeAuth.dispose);
  container.read(authProvider);
  for (var i = 0; i < 5; i++) {
    await Future<void>.microtask(() {});
  }
  return container;
}

Future<void> _pumpScreen(
  WidgetTester tester,
  ProviderContainer container,
  Widget home, {
  Size size = const Size(390 * 3, 844 * 3),
  double textScale = 1,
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
            child: home,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

Future<GoRouter> _pumpApp(
  WidgetTester tester,
  ProviderContainer container,
  String initialLocation,
) async {
  _ignoreOverflows();
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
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
  return router;
}

void _ignoreOverflows() {
  final original = FlutterError.onError;
  FlutterError.onError = (d) {
    if (!d.exceptionAsString().contains('overflowed')) original?.call(d);
  };
  addTearDown(() => FlutterError.onError = original);
}

String _location(GoRouter router) =>
    router.routerDelegate.currentConfiguration.uri.toString();

void main() {
  testWidgets('app boots to the splash screen', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    // The test font (Ahem) is much wider than Inter, so ignore overflow reports.
    _ignoreOverflows();

    await tester.pumpWidget(const ProviderScope(child: KsnApp()));
    expect(find.text('Find your land in Negros.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('buyer messages show real threads and mark them read', (
    tester,
  ) async {
    final auth = FakeAuthService()
      ..restoreProfile = testProfile(name: 'Maria Santos');
    final messages = FakeMessagesRepository([
      testThread(
        id: 't1',
        unread: 1,
        messages: [
          testMessage(id: 'm1', body: 'Is the title clean and transferable?'),
          testMessage(
            id: 'm2',
            body: 'Yes, the title is clean.',
            fromBuyer: false,
            sentAt: '2026-12-20T01:10:00Z',
          ),
        ],
      ),
    ]);
    final container = await _container(
      auth: auth,
      listings: FakeListingsRepository([testListing()]),
      messages: messages,
    );
    await _pumpScreen(
      tester,
      container,
      const Scaffold(body: MessagesScreen()),
    );

    expect(find.text('Message the KSN advisory desk…'), findsOneWidget);
    expect(find.text('KSN advisory desk'), findsWidgets);
    expect(find.text('Is the title clean and transferable?'), findsOneWidget);
    expect(find.text('Yes, the title is clean.'), findsOneWidget);

    final buyerRow = tester.widget<Row>(
      find
          .ancestor(
            of: find.text('Is the title clean and transferable?'),
            matching: find.byType(Row),
          )
          .first,
    );
    expect(buyerRow.mainAxisAlignment, MainAxisAlignment.end);
    final advisorRow = tester.widget<Row>(
      find
          .ancestor(
            of: find.text('Yes, the title is clean.'),
            matching: find.byType(Row),
          )
          .first,
    );
    expect(advisorRow.mainAxisAlignment, MainAxisAlignment.start);
    expect(messages.log, contains('read:t1'));
  });

  testWidgets('messages send through the repository and cap at 600 chars', (
    tester,
  ) async {
    final auth = FakeAuthService()
      ..restoreProfile = testProfile(name: 'Maria Santos');
    final messages = FakeMessagesRepository([
      testThread(
        id: 't1',
        messages: [testMessage(id: 'm1', body: 'Hello advisor')],
      ),
    ]);
    final container = await _container(
      auth: auth,
      listings: FakeListingsRepository([testListing()]),
      messages: messages,
    );
    await _pumpScreen(
      tester,
      container,
      const Scaffold(body: MessagesScreen()),
    );

    await tester.enterText(find.byType(TextField), 'Can I visit this week?');
    await tester.pump();
    expect(find.text('22 / 600'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.send));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(messages.log, contains('message:t1:Can I visit this week?'));
    expect(find.text('Can I visit this week?'), findsOneWidget);
  });

  testWidgets('agent messages use the agent-side conversation layout', (
    tester,
  ) async {
    final auth = FakeAuthService()
      ..restoreProfile = testProfile(
        id: 'agent-1',
        role: UserRole.agent,
        agentStatus: 'active',
      );
    final messages = FakeMessagesRepository([
      testThread(
        id: 't1',
        messages: [
          testMessage(id: 'm1', body: 'Is the title clean and transferable?'),
          testMessage(
            id: 'm2',
            body: 'Yes, the title is clean.',
            fromBuyer: false,
          ),
        ],
      ),
    ]);
    final container = await _container(
      auth: auth,
      listings: FakeListingsRepository([testListing()]),
      messages: messages,
    );
    await _pumpScreen(
      tester,
      container,
      const Scaffold(body: MessagesScreen(isAgent: true)),
      size: const Size(324 * 3, 700 * 3),
    );

    expect(find.text('Agent'), findsOneWidget);
    expect(find.text('Reply as KSN advisory desk…'), findsOneWidget);
    expect(find.text('Is the title clean and transferable?'), findsOneWidget);
    final advisorRow = tester.widget<Row>(
      find
          .ancestor(
            of: find.text('Yes, the title is clean.'),
            matching: find.byType(Row),
          )
          .first,
    );
    expect(advisorRow.mainAxisAlignment, MainAxisAlignment.end);
  });

  testWidgets('site visits fit narrow screens with larger text', (
    tester,
  ) async {
    final auth = FakeAuthService()
      ..restoreProfile = testProfile(name: 'Maria Santos');
    final container = await _container(
      auth: auth,
      listings: FakeListingsRepository([testListing()]),
      viewings: FakeViewingsRepository(
        viewings: [
          testViewing(
            id: 'v1',
            reference: 'KSN-V-1',
            note: 'Bring the survey plan copy.',
          ),
          testViewing(
            id: 'v2',
            reference: 'KSN-V-2',
            status: 'confirmed',
            dateKey: '2027-01-08',
            time: '10:30',
          ),
          testViewing(
            id: 'v3',
            reference: 'KSN-V-3',
            status: 'completed',
            dateKey: '2026-12-18',
          ),
          testViewing(
            id: 'v4',
            reference: 'KSN-V-4',
            status: 'cancelled',
            dateKey: '2026-12-19',
          ),
        ],
      ),
    );
    await _pumpScreen(
      tester,
      container,
      const MySiteVisitsScreen(),
      size: const Size(320 * 3, 700 * 3),
      textScale: 1.3,
    );

    expect(find.textContaining('#KSN-V-1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // Regression: Home's carousel and chip rows used to sit in height-clamped
  // boxes that overflowed or clipped as text scaled. Pump the real HomeScreen
  // and require the cards and chips to grow with text; a hardcoded height
  // clamp reintroduced in production code fails this test.
  testWidgets('HomeScreen lots and chips size to content as text scales', (
    tester,
  ) async {
    _ignoreOverflows();
    final listings = [
      testListing(
        id: 'KSN01',
        featured: true,
        listedAt: '2026-12-20T00:00:00Z',
      ),
      testListing(
        id: 'KSN02',
        slug: 'ksn02',
        title: 'Bacong orchard lot',
        city: 'Bacong',
        barangay: 'West Poblacion',
        propertyType: 'Agricultural Land',
        isNew: true,
        price: 4200000,
        areaSqm: 2500,
      ),
    ];

    Future<({double chip, double card})> pumpAt(double scale) async {
      final container = await _container(
        listings: FakeListingsRepository(listings),
      );
      await _pumpScreen(
        tester,
        container,
        const Scaffold(body: HomeScreen()),
        textScale: scale,
      );
      await tester.pump(const Duration(milliseconds: 50));
      return (
        chip: tester.getSize(find.byType(KsnChip).first).height,
        card: tester.getSize(find.byType(KsnLotCard).first).height,
      );
    }

    final base = await pumpAt(1.0);
    expect(find.text('Featured lots'), findsOneWidget);
    expect(base.chip, greaterThanOrEqualTo(36.0));

    final scaled = await pumpAt(1.3);
    expect(scaled.chip, greaterThan(base.chip));
    expect(scaled.card, greaterThan(base.card));
  });

  testWidgets('legacy /auth/login URL opens the Log in form', (tester) async {
    final container = await _container();
    final router = await _pumpApp(tester, container, '/auth/login');
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Create your account'), findsNothing);
    expect(_location(router), '/auth?mode=login');
  });

  testWidgets('agent chat layout comes from role, not the URL', (tester) async {
    final auth = FakeAuthService()
      ..restoreProfile = testProfile(
        id: 'buyer-1',
        name: 'Maria Santos',
        role: UserRole.buyer,
      );
    final container = await _container(
      auth: auth,
      listings: FakeListingsRepository([testListing()]),
      messages: FakeMessagesRepository([
        testThread(
          id: 't1',
          messages: [testMessage(id: 'm1', body: 'Hello advisor')],
        ),
      ]),
    );
    await _pumpApp(tester, container, '/messages?as=agent');
    expect(find.text('Message the KSN advisory desk…'), findsOneWidget);
    expect(find.text('Agent'), findsNothing);
  });

  testWidgets('legacy message URLs redirect to the pushed chat route', (
    tester,
  ) async {
    final auth = FakeAuthService()
      ..restoreProfile = testProfile(
        id: 'agent-1',
        name: 'Maya Cruz',
        role: UserRole.agent,
        agentStatus: 'active',
      );
    final container = await _container(
      auth: auth,
      listings: FakeListingsRepository([testListing()]),
      messages: FakeMessagesRepository([
        testThread(
          id: 't1',
          messages: [testMessage(id: 'm1', body: 'Hello advisor')],
        ),
      ]),
    );
    final router = await _pumpApp(
      tester,
      container,
      '/agent/messages?thread=t1',
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(_location(router), '/agent/inbox?thread=t1');
    expect(find.text('Buyer inquiry'), findsOneWidget);
    expect(find.text('Hello advisor'), findsOneWidget);
  });

  testWidgets('signed-out booking confirmation asks for sign in', (
    tester,
  ) async {
    final container = await _container();
    final router = await _pumpApp(
      tester,
      container,
      '/booking-confirmation?ref=KSN-V-1',
    );
    final uri = router.state.uri;
    expect(uri.path, '/auth');
    expect(uri.queryParameters['mode'], 'login');
    expect(
      uri.queryParameters['redirect'],
      '/booking-confirmation?ref=KSN-V-1',
    );
  });

  testWidgets('booking confirmation uses the owned viewing data, not the URL', (
    tester,
  ) async {
    final auth = FakeAuthService()..restoreProfile = testProfile(id: 'buyer-1');
    final container = await _container(
      auth: auth,
      listings: FakeListingsRepository([
        testListing(id: 'KSN01', title: 'Bunga coastal lot'),
        testListing(
          id: 'KSN99',
          slug: 'ksn99',
          title: 'Tampered lot',
          barangay: 'Tampered area',
          city: 'Elsewhere',
        ),
      ]),
      viewings: FakeViewingsRepository(
        viewings: [
          testViewing(
            reference: 'KSN-V-1',
            listingId: 'KSN01',
            buyerId: 'buyer-1',
            dateKey: '2027-01-06',
            time: '09:00',
          ),
        ],
      ),
    );
    await container.read(listingsProvider.future);
    await container.read(visitsProvider.future);
    await _pumpApp(
      tester,
      container,
      '/booking-confirmation?ref=KSN-V-1&lot=KSN99&date=2030-12-31&time=23:59',
    );

    expect(find.text('Site visit requested'), findsOneWidget);
    expect(find.textContaining('Bunga'), findsOneWidget);
    expect(find.textContaining('Tampered'), findsNothing);
    expect(find.text('Wed, Jan 6, 2027'), findsOneWidget);
    expect(find.text('#KSN-V-1'), findsOneWidget);
    expect(find.textContaining('2030'), findsNothing);
    expect(find.textContaining('23:59'), findsNothing);
  });

  testWidgets('booking confirmation without a reference shows not found', (
    tester,
  ) async {
    final auth = FakeAuthService()..restoreProfile = testProfile(id: 'buyer-1');
    final container = await _container(
      auth: auth,
      listings: FakeListingsRepository([testListing()]),
      viewings: FakeViewingsRepository(viewings: [testViewing()]),
    );
    await container.read(listingsProvider.future);
    await container.read(visitsProvider.future);
    await _pumpApp(
      tester,
      container,
      '/booking-confirmation?lot=KSN01&date=2027-01-06&time=09:00',
    );

    expect(
      find.text('We could not find that site visit booking.'),
      findsOneWidget,
    );
    expect(find.text('Site visit requested'), findsNothing);
  });

  testWidgets('booking confirmation rejects an unowned reference', (
    tester,
  ) async {
    final auth = FakeAuthService()..restoreProfile = testProfile(id: 'buyer-1');
    final container = await _container(
      auth: auth,
      listings: FakeListingsRepository([testListing()]),
      viewings: FakeViewingsRepository(
        viewings: [
          testViewing(reference: 'KSN-V-1', buyerId: 'buyer-1'),
          testViewing(reference: 'KSN-V-2', buyerId: 'buyer-2'),
        ],
      ),
    );
    await container.read(listingsProvider.future);
    await container.read(visitsProvider.future);
    await _pumpApp(
      tester,
      container,
      '/booking-confirmation?ref=KSN-V-2&lot=KSN01&date=2027-01-06&time=09:00',
    );

    expect(
      find.text('We could not find that site visit booking.'),
      findsOneWidget,
    );
    expect(find.text('Site visit requested'), findsNothing);
    expect(find.text('#KSN-V-2'), findsNothing);
  });

  testWidgets('booking confirmation offers a calendar invite', (tester) async {
    final auth = FakeAuthService()..restoreProfile = testProfile(id: 'buyer-1');
    final container = await _container(
      auth: auth,
      listings: FakeListingsRepository([testListing(id: 'KSN01')]),
      viewings: FakeViewingsRepository(
        viewings: [
          testViewing(
            reference: 'KSN-V-1',
            listingId: 'KSN01',
            buyerId: 'buyer-1',
            status: 'confirmed',
          ),
        ],
      ),
    );
    await container.read(listingsProvider.future);
    await container.read(visitsProvider.future);
    await _pumpApp(tester, container, '/booking-confirmation?ref=KSN-V-1');

    expect(find.text('Site visit confirmed!'), findsOneWidget);
    expect(find.text('Add to calendar'), findsOneWidget);
  });

  testWidgets(
    'active site visits offer a calendar invite but cancelled do not',
    (tester) async {
      final auth = FakeAuthService()
        ..restoreProfile = testProfile(id: 'buyer-1');
      final container = await _container(
        auth: auth,
        listings: FakeListingsRepository([testListing(id: 'KSN01')]),
        viewings: FakeViewingsRepository(
          viewings: [
            testViewing(
              id: 'v1',
              reference: 'KSN-V-1',
              listingId: 'KSN01',
              buyerId: 'buyer-1',
              status: 'confirmed',
            ),
            testViewing(
              id: 'v2',
              reference: 'KSN-V-2',
              listingId: 'KSN01',
              buyerId: 'buyer-1',
              status: 'cancelled',
            ),
          ],
        ),
      );
      await container.read(listingsProvider.future);
      await container.read(visitsProvider.future);
      await _pumpApp(tester, container, '/profile/visits');

      expect(find.text('Add to calendar'), findsOneWidget);
      await tester.tap(find.text('Cancelled (1)'));
      await tester.pumpAndSettle();
      expect(find.text('#KSN-V-2'), findsOneWidget);
      expect(find.text('Add to calendar'), findsNothing);
    },
  );

  testWidgets('buyers deep-linking the agent area land on buyer home', (
    tester,
  ) async {
    final auth = FakeAuthService()
      ..restoreProfile = testProfile(role: UserRole.buyer);
    final container = await _container(
      auth: auth,
      listings: FakeListingsRepository([testListing(featured: true)]),
    );
    final router = await _pumpApp(tester, container, '/agent/dashboard');
    expect(router.routerDelegate.currentConfiguration.uri.path, '/buyer/home');
  });

  testWidgets('unknown routes show NotFound without echoing the URL', (
    tester,
  ) async {
    final container = await _container();
    await _pumpApp(tester, container, '/nope?token=secret');
    expect(find.text('We could not find that page'), findsOneWidget);
    expect(find.textContaining('/nope'), findsNothing);
    expect(find.textContaining('secret'), findsNothing);
  });

  testWidgets('ksnPop on a first-route screen falls back to the role home', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/detail',
      routes: [
        GoRoute(
          path: '/detail',
          builder: (c, s) => Scaffold(
            body: TextButton(
              onPressed: () => ksnPop(c),
              child: const Text('back'),
            ),
          ),
        ),
        GoRoute(
          path: '/buyer/home',
          builder: (c, s) => const Scaffold(body: Text('buyer home')),
        ),
        GoRoute(
          path: '/agent/dashboard',
          builder: (c, s) => const Scaffold(body: Text('agent home')),
        ),
      ],
    );
    await _pumpRouter(tester, router, role: UserRole.agent);
    await tester.tap(find.text('back'));
    await tester.pumpAndSettle();
    expect(find.text('agent home'), findsOneWidget);
  });

  group('compare', () {
    testWidgets('shows an empty state without selections', (tester) async {
      final container = await _container(
        listings: FakeListingsRepository([testListing()]),
      );
      await _pumpApp(tester, container, '/compare-lots');

      expect(find.text('Compare lots'), findsOneWidget);
      expect(
        find.textContaining('Tap the compare icon on any listing'),
        findsOneWidget,
      );
      expect(find.text('Browse listings'), findsOneWidget);
    });

    testWidgets('/compare redirects to /compare-lots', (tester) async {
      final container = await _container();
      final router = await _pumpApp(tester, container, '/compare');
      expect(_location(router), '/compare-lots');
    });

    testWidgets('compares real listings with best-value flags and removal', (
      tester,
    ) async {
      final listings = [
        testListing(
          id: 'KSN01',
          title: 'Bunga coastal lot',
          price: 2500000,
          areaSqm: 1000,
          titleStatus: 'Clean Title (TCT)',
          accessibility: const ['Cemented road'],
          legalDetails: const ['TCT No. 123', 'Tax Declaration'],
          paymentTerms: const ['Cash', 'Bank loan'],
          listedAt: '2026-12-01T12:00:00Z',
        ),
        testListing(
          id: 'KSN02',
          slug: 'ksn02',
          title: 'Talisay ridge lot',
          price: 3000000,
          areaSqm: 1500,
          propertyType: 'Agricultural Lot',
          verificationStatus: 'needs_verification',
          roadAccess: 'Barangay road',
          listedAt: null,
        ),
        testListing(
          id: 'KSN03',
          slug: 'ksn03',
          title: 'Dumaguete corner lot',
          price: 2000000,
          areaSqm: 800,
          titleStatus: 'Transfer Certificate of Title',
          accessibility: const ['National highway'],
          legalDetails: const ['TCT 456'],
          paymentTerms: const ['Cash'],
          listedAt: '2026-11-15T12:00:00Z',
        ),
      ];
      final container = await _container(
        listings: FakeListingsRepository(listings),
      );
      await container.read(listingsProvider.future);
      final notifier = container.read(compareIdsProvider.notifier);
      notifier.toggle('KSN01');
      notifier.toggle('KSN02');
      notifier.toggle('KSN03');
      await _pumpApp(tester, container, '/compare-lots');

      expect(find.text('3 of 4 selected'), findsOneWidget);
      expect(find.text('3 parcels compared'), findsOneWidget);
      for (final label in [
        'Asking price',
        'Price per sqm',
        'Lot area',
        'Property type',
        'Title status',
        'Road & access',
        'Legal details',
        'Payment options',
        'Listed on',
        'Agency',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('KSN Property Finder'), findsNWidgets(3));
      expect(find.text('Bunga coastal lot'), findsOneWidget);
      expect(find.text('Talisay ridge lot'), findsOneWidget);
      expect(find.text('Dumaguete corner lot'), findsOneWidget);
      expect(find.text('₱2,000,000'), findsOneWidget);
      expect(find.text('₱2,000 / sqm'), findsOneWidget);
      expect(find.text('1,500 sqm'), findsOneWidget);
      expect(find.text('Clean Title (TCT)'), findsOneWidget);
      expect(find.text('Needs verification'), findsOneWidget);
      expect(find.text('Cemented road'), findsOneWidget);
      expect(find.text('Barangay road'), findsOneWidget);
      expect(find.text('TCT No. 123 (+1 more)'), findsOneWidget);
      expect(find.text('Cash · Bank loan'), findsOneWidget);
      expect(find.text('Dec 1, 2026'), findsOneWidget);
      expect(find.text('Nov 15, 2026'), findsOneWidget);
      expect(find.text('Lowest price'), findsOneWidget);
      expect(find.text('Best per m²'), findsOneWidget);
      expect(find.text('Largest'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('compare-remove-KSN01')));
      await tester.pump();
      expect(container.read(compareIdsProvider), ['KSN02', 'KSN03']);
      expect(find.text('2 of 4 selected'), findsOneWidget);
      expect(find.text('Bunga coastal lot'), findsNothing);
      expect(
        find.text('Bunga coastal lot removed from compare.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Clear all'));
      await tester.pump();
      expect(container.read(compareIdsProvider), isEmpty);
      expect(find.text('Browse listings'), findsOneWidget);
    });

    testWidgets('highlights every tie for best value', (tester) async {
      final container = await _container(
        listings: FakeListingsRepository([
          testListing(id: 'KSN01', title: 'Alpha lot', price: 1000000),
          testListing(
            id: 'KSN02',
            slug: 'ksn02',
            title: 'Beta lot',
            price: 1000000,
          ),
        ]),
      );
      await container.read(listingsProvider.future);
      final notifier = container.read(compareIdsProvider.notifier);
      notifier.toggle('KSN01');
      notifier.toggle('KSN02');
      await _pumpApp(tester, container, '/compare-lots');

      expect(find.text('Lowest price'), findsNWidgets(2));
      expect(find.text('Best per m²'), findsNWidgets(2));
      expect(find.text('Largest'), findsNWidgets(2));
    });

    testWidgets('single selection explains how to add another parcel', (
      tester,
    ) async {
      final container = await _container(
        listings: FakeListingsRepository([testListing()]),
      );
      await container.read(listingsProvider.future);
      container.read(compareIdsProvider.notifier).toggle('KSN01');
      await _pumpApp(tester, container, '/compare-lots');

      expect(find.text('1 of 4 selected'), findsOneWidget);
      expect(
        find.text('Add at least one more parcel to see them side by side.'),
        findsOneWidget,
      );
      expect(find.text('Add another parcel'), findsOneWidget);
      expect(find.text('Lowest price'), findsNothing);
      expect(find.text('Best per m²'), findsNothing);
      expect(find.text('Largest'), findsNothing);
    });

    testWidgets('listing cards toggle compare and reveal the tray', (
      tester,
    ) async {
      final auth = FakeAuthService()
        ..restoreProfile = testProfile(id: 'buyer-1');
      final container = await _container(
        auth: auth,
        listings: FakeListingsRepository([
          testListing(featured: true),
          testListing(id: 'KSN02', slug: 'ksn02', title: 'Second lot'),
        ]),
      );
      await container.read(listingsProvider.future);
      await _pumpApp(tester, container, '/buyer/home');

      expect(find.textContaining('selected'), findsNothing);
      await tester.tap(find.byType(KsnCompareButton).first);
      await tester.pump();
      expect(container.read(compareIdsProvider), ['KSN01']);
      expect(
        find.text('Bunga coastal lot added to compare (1 of 4).'),
        findsOneWidget,
      );
      expect(find.text('1 of 4 selected'), findsOneWidget);

      await tester.tap(find.byType(KsnCompareButton).first);
      await tester.pump();
      expect(container.read(compareIdsProvider), isEmpty);
      expect(find.text('1 of 4 selected'), findsNothing);
    });

    testWidgets('property detail toggles compare and explains a full compare', (
      tester,
    ) async {
      final auth = FakeAuthService()
        ..restoreProfile = testProfile(id: 'buyer-1');
      final container = await _container(
        auth: auth,
        listings: FakeListingsRepository([
          testListing(id: 'KSN01'),
          testListing(
            id: 'KSN02',
            slug: 'ksn02',
            title: 'Second lot',
            price: 2000000,
            areaSqm: 900,
          ),
        ]),
      );
      await container.read(listingsProvider.future);
      await _pumpApp(tester, container, '/property/KSN01');

      expect(find.text('Compare'), findsOneWidget);
      await tester.ensureVisible(find.text('Compare'));
      await tester.pump();
      await tester.tap(find.text('Compare'));
      await tester.pump();
      expect(container.read(compareIdsProvider), ['KSN01']);
      expect(find.text('Comparing'), findsOneWidget);
      expect(find.text('1 of 4 selected'), findsOneWidget);

      await tester.ensureVisible(find.text('Comparing'));
      await tester.pump();
      await tester.tap(find.text('Comparing'));
      await tester.pump();
      expect(container.read(compareIdsProvider), isEmpty);
      expect(find.text('1 of 4 selected'), findsNothing);
      expect(find.text('Compare'), findsOneWidget);

      final notifier = container.read(compareIdsProvider.notifier);
      for (final id in ['a', 'b', 'c', 'd']) {
        notifier.toggle(id);
      }
      await tester.pump();
      await tester.ensureVisible(find.text('Compare'));
      await tester.pump();
      await tester.tap(find.text('Compare'));
      await tester.pump();
      expect(container.read(compareIdsProvider), ['a', 'b', 'c', 'd']);
      expect(
        find.text('Compare holds 4 lots. Remove one to add another.'),
        findsOneWidget,
      );
    });
  });
}
