import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/data/agent_growth_copy.dart';
import 'package:ksn_stitch_design_12_06_2026/models/agent_growth.dart';
import 'package:ksn_stitch_design_12_06_2026/models/listing.dart';
import 'package:ksn_stitch_design_12_06_2026/models/models.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/router/navigation.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_analytics_screen.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_cobroke_screen.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_flyer_screen.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_widgets.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/listing_impression_tracker.dart';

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
  String slug = 'ksn01',
  String title = 'Bunga coastal lot',
  String status = 'active',
  String city = 'Dauin',
  String? barangay = 'Bunga',
  int? price = 2500000,
  double areaSqm = 1000,
  String? titleStatus,
  String? roadAccess,
  String? utilities,
  bool floodFreeElevated = false,
}) => testListing(
  id: id,
  slug: slug,
  title: title,
  status: status,
  city: city,
  barangay: barangay,
  price: price,
  areaSqm: areaSqm,
  titleStatus: titleStatus,
  roadAccess: roadAccess,
  utilities: utilities,
  floodFreeElevated: floodFreeElevated,
);

ListingAnalytics _analytics({
  String id = 'KSN01',
  String title = 'Bunga coastal lot',
  String city = 'Dauin',
  int price = 2500000,
  double areaSqm = 1000,
  int views = 42,
  int impressions = 200,
  int previousViews = 30,
  int saves = 5,
  int inquiries = 3,
  int offers = 1,
  int visits = 2,
  List<DailyListingViews> dailyViews = const [],
  String? areaBasis = 'barangay',
  double? areaAvg = 2400,
  int areaSample = 4,
}) => ListingAnalytics(
  listingId: id,
  title: title,
  city: city,
  barangay: 'Bunga',
  status: 'active',
  price: price,
  areaSqm: areaSqm,
  views: views,
  impressions: impressions,
  previousViews: previousViews,
  saves: saves,
  inquiries: inquiries,
  offers: offers,
  visits: visits,
  dailyViews: dailyViews,
  areaBasis: areaBasis,
  areaAvgPricePerSqm: areaAvg,
  areaSampleSize: areaSample,
);

ListingAnalyticsReport _report() => ListingAnalyticsReport(
  days: 7,
  listings: [
    _analytics(
      dailyViews: const [
        DailyListingViews(date: '2026-12-24', views: 4),
        DailyListingViews(date: '2026-12-25', views: 7),
        DailyListingViews(date: '2026-12-26', views: 9),
        DailyListingViews(date: '2026-12-27', views: 6),
        DailyListingViews(date: '2026-12-28', views: 8),
        DailyListingViews(date: '2026-12-29', views: 5),
        DailyListingViews(date: '2026-12-30', views: 3),
      ],
    ),
    _analytics(
      id: 'KSN02',
      title: 'Bacong hilltop lot',
      city: 'Bacong',
      price: 3100000,
      areaSqm: 620,
      views: 8,
      impressions: 50,
      previousViews: 10,
      saves: 1,
      inquiries: 1,
      offers: 0,
      visits: 1,
      dailyViews: const [
        DailyListingViews(date: '2026-12-29', views: 3),
        DailyListingViews(date: '2026-12-30', views: 5),
      ],
      areaBasis: 'city',
      areaAvg: 4500,
      areaSample: 2,
    ),
  ],
);

Future<ProviderContainer> _container({
  bool? agent,
  List<Listing>? catalog,
  FakeAgentGrowthRepository? growth,
  bool buyer = false,
}) async {
  final auth = FakeAuthService();
  if (agent == true) {
    auth.restoreProfile = testProfile(
      id: 'agent-1',
      name: 'Maya Cruz',
      role: UserRole.agent,
      agentStatus: 'active',
    );
  } else if (buyer || agent == false) {
    auth.restoreProfile = testProfile();
  }
  final listings = catalog ?? [_lot()];
  final growthRepo = growth ?? FakeAgentGrowthRepository();
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      listingsRepositoryProvider.overrideWithValue(
        FakeListingsRepository(listings),
      ),
      favoritesRepositoryProvider.overrideWithValue(FakeFavoritesRepository()),
      viewingsRepositoryProvider.overrideWithValue(FakeViewingsRepository()),
      messagesRepositoryProvider.overrideWithValue(FakeMessagesRepository()),
      notificationsRepositoryProvider.overrideWithValue(
        FakeNotificationsRepository(),
      ),
      offersRepositoryProvider.overrideWithValue(FakeOffersRepository()),
      reservationsRepositoryProvider.overrideWithValue(
        FakeReservationsRepository(),
      ),
      agentListingsRepositoryProvider.overrideWithValue(
        FakeAgentListingsRepository(listings),
      ),
      agentLeadsRepositoryProvider.overrideWithValue(FakeAgentLeadsRepository()),
      agentServicesRepositoryProvider.overrideWithValue(
        FakeAgentServicesRepository(),
      ),
      workspaceRepositoryProvider.overrideWithValue(FakeWorkspaceRepository()),
      agentGrowthRepositoryProvider.overrideWithValue(growthRepo),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(auth.dispose);
  container.read(authProvider);
  for (var i = 0; i < 6; i++) {
    await Future<void>.microtask(() {});
  }
  return container;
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
  addTearDown(router.dispose);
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

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 50));
}

void _mockClipboard(WidgetTester tester, void Function(String?) onCopy) {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') {
      onCopy((call.arguments as Map)['text'] as String?);
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
}

void main() {
  group('co-broke & referrals', () {
    testWidgets('renders listings, split totals, toggles and copies brief', (
      tester,
    ) async {
      String? copied;
      _mockClipboard(tester, (value) => copied = value);
      final growth = FakeAgentGrowthRepository(
        cobroke: CobrokeState(
          settings: {
            'KSN01': const CobrokeSetting(listingId: 'KSN01', isOpen: true),
          },
          referrals: [
            const CobrokeReferral(
              id: 'ref1',
              listingId: 'KSN01',
              partnerName: 'Andrea Lim',
              partnerPrc: '12345',
              buyerName: 'James Tan',
              buyerNote: 'GCash proof sent',
            ),
            const CobrokeReferral(
              id: 'ref2',
              listingId: 'KSN01',
              partnerName: 'Paolo Reyes',
              partnerArea: 'Dumaguete',
              buyerName: 'Nina Ong',
              status: 'hold',
            ),
            const CobrokeReferral(
              id: 'ref3',
              listingId: 'KSN01',
              partnerName: 'Grace Uy',
              buyerName: 'Lito Go',
              status: 'closed',
            ),
          ],
        ),
      );
      final catalog = [
        _lot(titleStatus: 'Clean TCT', roadAccess: 'Concrete road'),
        _lot(
          id: 'KSN02',
          slug: 'ksn02',
          title: 'Paused ridge lot',
          status: 'paused',
          price: 1600000,
          areaSqm: 500,
        ),
        _lot(
          id: 'KSN03',
          slug: 'ksn03',
          title: 'Draft parcel',
          status: 'draft',
        ),
      ];
      final container = await _container(
        agent: true,
        catalog: catalog,
        growth: growth,
      );
      final router = await _pump(tester, container, '/agent/co-broke');

      expect(find.text('Co-Broke & Referrals'), findsOneWidget);
      expect(find.text('PRC-safe broker splits'), findsOneWidget);
      expect(find.text('50/50 Split'), findsOneWidget);
      expect(find.text('1 Partner'), findsOneWidget);
      expect(find.text(php(37500)), findsOneWidget);
      expect(find.text('Your co-broke listings'), findsOneWidget);
      expect(find.text('Owner info masked'), findsOneWidget);
      expect(find.text('Bunga coastal lot · KSN01'), findsOneWidget);
      expect(find.text('Paused ridge lot · KSN02'), findsOneWidget);
      expect(find.text('Draft parcel · KSN03'), findsNothing);
      expect(
        find.text('3% total comm · 50/50 split'),
        findsNWidgets(2),
      );

      expect(find.text('Andrea Lim · PRC #12345'), findsOneWidget);
      expect(
        find.text('Referred buyer: James Tan (GCash proof sent)'),
        findsOneWidget,
      );
      expect(find.text('Visit Set'), findsOneWidget);
      expect(find.text('₱20k Hold'), findsOneWidget);
      expect(find.text('Closed'), findsOneWidget);
      expect(find.textContaining('₱37.5k each'), findsNWidgets(3));
      expect(find.widgetWithText(KsnButton, 'View slot'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'Message broker'), findsOneWidget);
      expect(
        find.widgetWithText(KsnButton, 'Track closing milestones'),
        findsNWidgets(2),
      );

      final pausedCard = find.ancestor(
        of: find.text('Paused ridge lot · KSN02'),
        matching: find.byType(KsnCard),
      );
      await _tap(
        tester,
        find.descendant(of: pausedCard, matching: find.byType(Checkbox)),
      );
      expect(growth.openLog, ['KSN02:true']);
      expect(find.text('Co-broke opened for Paused ridge lot'), findsOneWidget);

      await _tap(tester, find.widgetWithText(KsnButton, 'Preview & copy').first);
      expect(find.text('PRC-Safe Co-Broke Brief'), findsOneWidget);
      expect(find.textContaining(kCobrokeMaskedNotice), findsOneWidget);
      expect(find.text('3% total comm · 50/50 split'), findsNWidgets(3));
      await _tap(
        tester,
        find.widgetWithText(KsnButton, 'Copy to clipboard'),
      );
      expect(copied, contains('PRC-Safe Co-Broke Brief'));
      expect(copied, contains('Bunga coastal lot'));
      expect(copied, contains('Owner contact & exact TCT number masked'));
      expect(copied, contains('3% total comm · 50/50 split'));
      expect(
        find.text('Copied 50/50 Co-Broke Brief for Bunga coastal lot'),
        findsOneWidget,
      );

      await _tap(tester, find.widgetWithText(KsnButton, 'View slot'));
      expect(router.state.uri.path, '/agent/visits');
    });

    testWidgets('empty and error states render without listings', (
      tester,
    ) async {
      final empty = await _container(
        agent: true,
        catalog: [_lot(status: 'draft')],
      );
      await _pumpScreen(tester, empty, const AgentCobrokeScreen());
      await tester.pump();
      expect(find.text('No listings open for co-broke yet.'), findsOneWidget);
      expect(find.textContaining('No partner referrals yet'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'Post a lot'), findsOneWidget);

      final failing = FakeAgentGrowthRepository()
        ..fetchError = StateError('row-level security');
      final errorContainer = await _container(agent: true, growth: failing);
      await _pumpScreen(tester, errorContainer, const AgentCobrokeScreen());
      await tester.pump();
      expect(
        find.text('Something went wrong with your growth tools. Please try again.'),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox());
      final smoke = await _container(
        agent: true,
        growth: FakeAgentGrowthRepository(),
        catalog: [_lot(titleStatus: 'Clean TCT')],
      );
      await _pumpScreen(tester, smoke, const AgentCobrokeScreen());
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('flyer & share kit', () {
    testWidgets('renders listing copy, QR link and switches lots', (
      tester,
    ) async {
      String? copied;
      _mockClipboard(tester, (value) => copied = value);
      final catalog = [
        _lot(
          titleStatus: 'Clean TCT',
          roadAccess: 'Concrete road',
          utilities: 'Meralco & deep well',
          floodFreeElevated: true,
        ),
        _lot(
          id: 'KSN02',
          slug: 'ksn02',
          title: 'Bacong hilltop lot',
          city: 'Bacong',
          barangay: 'Alangilan',
          price: 3800000,
          areaSqm: 620,
          titleStatus: 'TCT verified',
          roadAccess: 'Barangay road',
        ),
        _lot(
          id: 'KSN03',
          slug: 'ksn03',
          title: 'Draft parcel',
          status: 'draft',
        ),
      ];
      final container = await _container(agent: true, catalog: catalog);
      await _pump(tester, container, '/agent/flyer?lot=KSN01');

      expect(find.text('Flyer & Share Kit'), findsOneWidget);
      expect(find.text('Ready for FB, Viber & signboards'), findsOneWidget);
      expect(find.text('1,000 sqm Dauin'), findsOneWidget);
      expect(find.text('620 sqm Bacong'), findsOneWidget);
      expect(find.text('Verified Clean TCT'), findsOneWidget);
      expect(find.text('₱2,500,000 · 1,000 sqm'), findsOneWidget);
      expect(
        find.text('Bunga, Dauin, Negros Oriental'),
        findsOneWidget,
      );
      expect(
        find.text('Concrete road · Flood-free · Meralco & deep well'),
        findsOneWidget,
      );
      const post =
          'FOR SALE: 1,000 sqm Clean TCT in Bunga, Dauin (₱2,500,000). '
          'Concrete road, Flood-free, Meralco & deep well. '
          'DM for TCT summary & site viewing!';
      expect(find.text(post), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.bySemanticsLabel('QR code for Bunga coastal lot'), findsOneWidget);

      await _tap(tester, find.widgetWithText(KsnButton, 'Copy FB / Viber post'));
      expect(copied, post);
      expect(find.text('Copied formatted FB & Viber post copy'), findsOneWidget);

      await _tap(tester, find.widgetWithText(KsnButton, 'Copy lot link'));
      expect(copied, 'https://ksn.tesoy.online/listings/ksn01');
      expect(find.text('Copied lot QR link to clipboard'), findsOneWidget);

      await _tap(tester, find.text('620 sqm Bacong'));
      expect(find.text('Verified TCT verified'), findsOneWidget);
      expect(find.text('₱3,800,000 · 620 sqm'), findsOneWidget);
      expect(find.text('Alangilan, Bacong, Negros Oriental'), findsOneWidget);
      expect(
        find.textContaining('FOR SALE: 620 sqm TCT verified in Alangilan, Bacong'),
        findsOneWidget,
      );
    });

    testWidgets('empty state and small-screen smoke render cleanly', (
      tester,
    ) async {
      final empty = await _container(
        agent: true,
        catalog: [_lot(status: 'draft')],
      );
      await _pumpScreen(tester, empty, const AgentFlyerScreen());
      await tester.pump();
      expect(
        find.text(
          'No live listings yet. Publish a lot to create its flyer and QR signboard.',
        ),
        findsOneWidget,
      );
      expect(find.widgetWithText(KsnButton, 'Post a lot'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      final smoke = await _container(
        agent: true,
        catalog: [_lot(titleStatus: 'Clean TCT', roadAccess: 'Concrete road')],
      );
      await _pumpScreen(tester, smoke, const AgentFlyerScreen());
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('listing analytics', () {
    testWidgets('shows KPIs, funnel, pricing insight and per-lot actions', (
      tester,
    ) async {
      final growth = FakeAgentGrowthRepository(analytics: _report());
      final catalog = [
        _lot(),
        _lot(id: 'KSN02', slug: 'ksn02', title: 'Bacong hilltop lot', city: 'Bacong', price: 3100000, areaSqm: 620),
      ];
      final container = await _container(
        agent: true,
        catalog: catalog,
        growth: growth,
      );
      final router = await _pump(tester, container, '/agent/analytics');

      expect(find.text('Listing analytics'), findsOneWidget);
      expect(find.text('Last 7 days'), findsOneWidget);
      expect(find.text('1,000 sqm Dauin'), findsOneWidget);
      expect(find.text('620 sqm Bacong'), findsOneWidget);
      expect(find.text('Total views'), findsOneWidget);
      expect(find.text('42'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(find.text('11.9%'), findsOneWidget);
      expect(find.text('Daily views'), findsOneWidget);
      expect(find.text('+40% vs last wk'), findsOneWidget);
      expect(find.text('Mon'), findsOneWidget);
      expect(find.text('Sun'), findsOneWidget);
      expect(find.text('Buyer conversion funnel'), findsOneWidget);
      expect(find.text('Search & map impressions'), findsOneWidget);
      expect(find.text('200'), findsOneWidget);
      expect(find.text('42 (21%)'), findsOneWidget);
      expect(find.text('Inquiries & offers'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.text('Site visits booked'), findsOneWidget);
      expect(find.text('2'), findsWidgets);
      expect(find.text('Area pricing & boost insight'), findsOneWidget);
      expect(find.text('Your price / sqm'), findsOneWidget);
      expect(find.text('₱2,500'), findsOneWidget);
      expect(find.text('Barangay avg'), findsOneWidget);
      expect(find.text('₱2,400'), findsOneWidget);
      expect(
        find.text('Your price is 4% above comparable active barangay listings.'),
        findsOneWidget,
      );
      expect(find.text(kAnalyticsBoostInsight), findsOneWidget);
      expect(
        find.textContaining('Showing the last 7 days in Asia/Manila.'),
        findsOneWidget,
      );

      await _tap(tester, find.text('All lots'));
      expect(find.text('50'), findsOneWidget);
      expect(find.text('12.0%'), findsOneWidget);
      expect(
        find.textContaining('above comparable active area listings'),
        findsOneWidget,
      );
      expect(find.widgetWithText(KsnButton, 'Adjust price'), findsOneWidget);

      await _tap(tester, find.text('620 sqm Bacong'));
      expect(find.text('8'), findsWidgets);
      expect(find.text('₱5,000'), findsOneWidget);
      expect(find.text('City avg'), findsOneWidget);
      expect(find.text('₱4,500'), findsOneWidget);
      expect(
        find.text('Your price is 11% above comparable active city listings.'),
        findsOneWidget,
      );

      await _tap(tester, find.widgetWithText(KsnButton, 'Boost listing'));
      expect(router.state.uri.path, '/agent/boost-listing');
      expect(router.state.uri.queryParameters['lot'], 'KSN02');

      router.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await _tap(tester, find.widgetWithText(KsnButton, 'Adjust price'));
      expect(router.state.uri.path, '/agent/post-listing');
      expect(router.state.uri.queryParameters['id'], 'KSN02');
    });

    testWidgets('all-lots adjust price falls back to the listings shelf', (
      tester,
    ) async {
      final growth = FakeAgentGrowthRepository(analytics: _report());
      final container = await _container(agent: true, growth: growth);
      final router = await _pump(tester, container, '/agent/analytics');
      await _tap(tester, find.text('All lots'));
      await _tap(tester, find.widgetWithText(KsnButton, 'Adjust price'));
      expect(router.state.uri.path, '/agent/listings');
    });

    testWidgets('empty, error and small-screen states', (tester) async {
      final empty = await _container(agent: true);
      await _pumpScreen(tester, empty, const AgentAnalyticsScreen());
      await tester.pump();
      expect(
        find.text(
          'No listings yet. Publish a parcel to see views, saves, and area pricing here.',
        ),
        findsOneWidget,
      );
      expect(find.widgetWithText(KsnButton, 'Post a lot'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      final failing = FakeAgentGrowthRepository()
        ..analyticsError = StateError('row-level security');
      final errorContainer = await _container(agent: true, growth: failing);
      await _pumpScreen(tester, errorContainer, const AgentAnalyticsScreen());
      await tester.pump();
      expect(
        find.text('Something went wrong with your growth tools. Please try again.'),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox());
      final smoke = await _container(
        agent: true,
        growth: FakeAgentGrowthRepository(analytics: _report()),
      );
      await _pumpScreen(tester, smoke, const AgentAnalyticsScreen());
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('dashboard links and notifications', () {
    testWidgets('dashboard growth rows open each screen', (tester) async {
      final growth = FakeAgentGrowthRepository(analytics: _report());
      final container = await _container(agent: true, growth: growth);
      final router = await _pump(tester, container, '/agent/dashboard');

      await _tap(tester, find.text('Analytics'));
      expect(router.state.uri.path, '/agent/analytics');
      expect(find.text('Listing analytics'), findsOneWidget);

      await _tap(tester, find.byIcon(Icons.arrow_back));
      expect(router.state.uri.path, '/agent/dashboard');

      await _tap(tester, find.text('Co-Broke'));
      expect(router.state.uri.path, '/agent/co-broke');
      expect(find.text('Co-Broke & Referrals'), findsOneWidget);

      await _tap(tester, find.byIcon(Icons.arrow_back));
      await _tap(tester, find.text('Flyer & QR'));
      expect(router.state.uri.path, '/agent/flyer');
      expect(find.text('Flyer & Share Kit'), findsOneWidget);

      final router2 = await _pump(tester, container, '/agent/dashboard');
      await _tap(tester, find.text('Flyer & QR'));
      expect(router2.state.uri.path, '/agent/flyer');
      await _tap(tester, find.text('Co-Broke').first);
      expect(router2.state.uri.path, '/agent/co-broke');
    });

    test('agent growth notification hrefs map to Flutter routes', () {
      expect(notificationRoute('/agent/analytics'), '/agent/analytics');
      expect(notificationRoute('/agent/co-broke'), '/agent/co-broke');
      expect(notificationRoute('/agent/flyer'), '/agent/flyer');
      expect(notificationRoute('/agent/analytics/extra'), isNull);
    });
  });

  group('analytics tracking events', () {
    testWidgets('impression tracker records once per buyer card mount', (
      tester,
    ) async {
      final growth = FakeAgentGrowthRepository();
      final container = await _container(buyer: true, growth: growth);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: ListingImpressionTracker(
                listingId: 'KSN01',
                agentId: 'agent-1',
                child: SizedBox.shrink(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(growth.tracked, ['KSN01:impression']);
      await tester.pump();
      expect(growth.tracked, ['KSN01:impression']);
    });

    testWidgets('impression tracker skips owners and signed-out users', (
      tester,
    ) async {
      final ownerGrowth = FakeAgentGrowthRepository();
      final owner = await _container(agent: true, growth: ownerGrowth);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: owner,
          child: const MaterialApp(
            home: Scaffold(
              body: ListingImpressionTracker(
                listingId: 'KSN01',
                agentId: 'agent-1',
                child: SizedBox.shrink(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(ownerGrowth.tracked, isEmpty);

      final guestGrowth = FakeAgentGrowthRepository();
      final guest = await _container(growth: guestGrowth);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: guest,
          child: const MaterialApp(
            home: Scaffold(
              body: ListingImpressionTracker(
                listingId: 'KSN01',
                agentId: 'agent-1',
                child: SizedBox.shrink(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(guestGrowth.tracked, isEmpty);
    });

    testWidgets('property details sends one view event for signed-in buyers', (
      tester,
    ) async {
      final growth = FakeAgentGrowthRepository();
      final container = await _container(buyer: true, growth: growth);
      await _pump(tester, container, '/property/KSN01');
      await tester.pump();
      await tester.pump();
      expect(growth.tracked, ['KSN01:view']);
    });

    testWidgets('property details skips tracking when owner opens listing', (
      tester,
    ) async {
      final growth = FakeAgentGrowthRepository();
      final container = await _container(agent: true, growth: growth);
      await _pump(tester, container, '/property/KSN01');
      await tester.pump();
      await tester.pump();
      expect(growth.tracked, isEmpty);
    });

    testWidgets('home discovery cards send impression events', (tester) async {
      final growth = FakeAgentGrowthRepository();
      final container = await _container(buyer: true, growth: growth);
      await _pump(tester, container, '/buyer/home');
      await tester.pump();
      await tester.pump();
      expect(
        growth.tracked.where((event) => event == 'KSN01:impression'),
        isNotEmpty,
      );
    });
  });
}
