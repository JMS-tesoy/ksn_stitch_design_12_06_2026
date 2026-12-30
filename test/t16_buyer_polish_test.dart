import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_models.dart';
import 'package:ksn_stitch_design_12_06_2026/data/listing_filters.dart';
import 'package:ksn_stitch_design_12_06_2026/data/map_area.dart';
import 'package:ksn_stitch_design_12_06_2026/models/listing.dart';
import 'package:ksn_stitch_design_12_06_2026/models/models.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/buyer/buyer_discovery.dart';
import 'package:ksn_stitch_design_12_06_2026/state/compare_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/favorites_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/listings_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/notifications_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/reservations_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/search_history.dart';
import 'package:ksn_stitch_design_12_06_2026/state/visits_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_widgets.dart';

import 'support/fake_auth_service.dart';
import 'support/fake_repositories.dart';

Future<ProviderContainer> _container({
  FakeAuthService? auth,
  FakeListingsRepository? listings,
  FakeFavoritesRepository? favorites,
  FakeNotificationsRepository? notifications,
  FakeViewingsRepository? viewings,
  FakeReservationsRepository? reservations,
  MemorySearchStore? searchStore,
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
      messagesRepositoryProvider.overrideWithValue(FakeMessagesRepository()),
      notificationsRepositoryProvider.overrideWithValue(
        notifications ?? FakeNotificationsRepository(),
      ),
      offersRepositoryProvider.overrideWithValue(FakeOffersRepository()),
      reservationsRepositoryProvider.overrideWithValue(
        reservations ?? FakeReservationsRepository(),
      ),
      handoverRepositoryProvider.overrideWithValue(FakeHandoverRepository()),
      agentListingsRepositoryProvider.overrideWithValue(
        FakeAgentListingsRepository(),
      ),
      agentLeadsRepositoryProvider.overrideWithValue(
        FakeAgentLeadsRepository(),
      ),
      agentServicesRepositoryProvider.overrideWithValue(
        FakeAgentServicesRepository(),
      ),
      agentGrowthRepositoryProvider.overrideWithValue(
        FakeAgentGrowthRepository(),
      ),
      agentApplicationsRepositoryProvider.overrideWithValue(
        FakeAgentApplicationsRepository(),
      ),
      workspaceRepositoryProvider.overrideWithValue(FakeWorkspaceRepository()),
      searchStoreProvider.overrideWithValue(
        searchStore ?? MemorySearchStore(),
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

Future<GoRouter> _pump(
  WidgetTester tester,
  ProviderContainer container,
  String initialLocation,
) async {
  final original = FlutterError.onError;
  FlutterError.onError = (d) {
    if (!d.exceptionAsString().contains('overflowed')) original?.call(d);
  };
  addTearDown(() => FlutterError.onError = original);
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

String _location(GoRouter router) => router.state.uri.toString();

class _ThrowingSearchStore implements SearchStore {
  @override
  Future<Map<String, dynamic>?> read() async => throw StateError('offline');

  @override
  Future<void> write(Map<String, dynamic> data) async =>
      throw StateError('offline');
}

Listing _richListing() => testListing(
  id: 'KSN10',
  slug: 'ksn10-beach-lot',
  title: 'Beach road lot',
  city: 'Dauin',
  province: 'Negros Oriental',
  barangay: 'Bunga',
  price: 2500000,
  areaSqm: 1000,
  titleStatus: 'TCT',
  roadAccess: 'Paved road',
  utilities: 'Deep well and CENECO power',
);

Listing _otherListing() => testListing(
  id: 'KSN20',
  slug: 'ksn20-hill-lot',
  title: 'Hill lot',
  city: 'Bacong',
  province: 'Negros Occidental',
  barangay: 'West Poblacion',
  price: 6000000,
  areaSqm: 8000,
  titleStatus: 'OCT',
  roadAccess: 'None',
  utilities: '',
);

Listing _unpricedListing() => testListing(
  id: 'KSN30',
  slug: 'ksn30-tax-declaration',
  title: 'Tax dec parcel',
  city: 'Dauin',
  province: 'Negros Oriental',
  barangay: 'Bunga',
  price: null,
  areaSqm: 500,
  titleStatus: 'Tax Declaration',
  roadAccess: 'No road access',
  utilities: 'None',
);

void main() {
  group('extended listing filters (T16)', () {
    final all = [_richListing(), _otherListing(), _unpricedListing()];
    List<String> ids(List<Listing> items) =>
        items.map((l) => l.id).toList();

    test('query matches KSN ID, slug, and province', () {
      expect(
        ids(applyListingFilters(all, const ListingFilters(query: 'KSN10'), ListingSort.newest)),
        ['KSN10'],
      );
      expect(
        ids(applyListingFilters(all, const ListingFilters(query: 'ksn20'), ListingSort.newest)),
        ['KSN20'],
      );
      expect(
        ids(applyListingFilters(all, const ListingFilters(query: 'Negros Occidental'), ListingSort.newest)),
        ['KSN20'],
      );
    });

    test('price range leaves unpriced lots eligible', () {
      expect(
        ids(applyListingFilters(
          all,
          const ListingFilters(minPrice: 3000000),
          ListingSort.newest,
        )),
        containsAll(['KSN20', 'KSN30']),
      );
      expect(
        ids(applyListingFilters(all, const ListingFilters(minPrice: 3000000), ListingSort.newest)),
        isNot(contains('KSN10')),
      );
      expect(
        ids(applyListingFilters(
          all,
          const ListingFilters(minPrice: 2000000, maxPrice: 3000000),
          ListingSort.newest,
        )),
        containsAll(['KSN10', 'KSN30']),
      );
      expect(
        ids(applyListingFilters(
          all,
          const ListingFilters(minPrice: 2000000, maxPrice: 3000000),
          ListingSort.newest,
        )),
        isNot(contains('KSN20')),
      );
    });

    test('max area, title types, and access utilities filter together', () {
      expect(
        ids(applyListingFilters(all, const ListingFilters(maxArea: 4000), ListingSort.newest)),
        containsAll(['KSN10', 'KSN30']),
      );
      expect(
        ids(applyListingFilters(all, const ListingFilters(titleTypes: {'TCT'}), ListingSort.newest)),
        ['KSN10'],
      );
      expect(
        ids(applyListingFilters(all, const ListingFilters(titleTypes: {'OCT'}), ListingSort.newest)),
        ['KSN20'],
      );
      expect(
        ids(applyListingFilters(all, const ListingFilters(titleTypes: {'Tax Declaration'}), ListingSort.newest)),
        ['KSN30'],
      );
      expect(
        ids(applyListingFilters(all, const ListingFilters(titleTypes: {'TCT', 'OCT'}), ListingSort.newest)),
        containsAll(['KSN10', 'KSN20']),
      );
      expect(
        ids(applyListingFilters(all, const ListingFilters(roadAccess: true), ListingSort.newest)),
        ['KSN10'],
      );
      expect(
        ids(applyListingFilters(all, const ListingFilters(water: true), ListingSort.newest)),
        ['KSN10'],
      );
      expect(
        ids(applyListingFilters(all, const ListingFilters(electricity: true), ListingSort.newest)),
        ['KSN10'],
      );
      expect(
        ids(applyListingFilters(
          all,
          const ListingFilters(
            titleTypes: {'TCT'},
            minPrice: 2000000,
            maxPrice: 3000000,
            maxArea: 4000,
            roadAccess: true,
            water: true,
            electricity: true,
          ),
          ListingSort.newest,
        )),
        ['KSN10'],
      );
    });

    test('active count, signature, JSON roundtrip, and summary', () {
      const filters = ListingFilters(
        query: 'Dauin',
        minPrice: 3000000,
        maxArea: 5000,
        titleTypes: {'TCT', 'OCT'},
        roadAccess: true,
        water: true,
        electricity: true,
      );
      expect(filters.activeCount, 8);
      expect(const ListingFilters().activeCount, 0);

      const same = ListingFilters(
        query: 'Dauin',
        minPrice: 3000000,
        maxArea: 5000,
        titleTypes: {'OCT', 'TCT'},
        roadAccess: true,
        water: true,
        electricity: true,
      );
      expect(same.signature, filters.signature);
      expect(
        const ListingFilters(query: 'dauin', minPrice: 3000000, maxArea: 5000)
            .signature,
        isNot(
          const ListingFilters(
            query: 'Dauin',
            minPrice: 3000000,
            maxArea: 5000,
            titleTypes: {'TCT'},
          ).signature,
        ),
      );
      expect(
        const ListingFilters(query: 'dauin', minPrice: 3000000, maxArea: 5000)
            .signature,
        const ListingFilters(query: 'Dauin', minPrice: 3000000, maxArea: 5000)
            .signature,
      );

      final decoded = ListingFilters.fromJson(
        (jsonDecode(jsonEncode(filters.toJson())) as Map).cast<String, dynamic>(),
      );
      expect(decoded.signature, filters.signature);
      expect(decoded.titleTypes, {'TCT', 'OCT'});
      expect(decoded.roadAccess, isTrue);
      expect(decoded.water, isTrue);
      expect(decoded.electricity, isTrue);

      expect(listingFiltersSummary(const ListingFilters()), 'All lots');
      expect(
        listingFiltersSummary(
          const ListingFilters(
            query: 'Bunga',
            cities: {'Dauin'},
            titleTypes: {'TCT'},
            minPrice: 3000000,
            minArea: 500,
            maxArea: 5000,
            roadAccess: true,
            electricity: true,
          ),
        ),
        '“Bunga” · Dauin · TCT · from ₱3M · 500+ m² · up to 5000 m² · Road access · Electricity',
      );
      expect(
        listingFiltersSummary(
          const ListingFilters(minPrice: 1000000, maxPrice: 5000000),
        ),
        '₱1M – ₱5M',
      );
    });
  });

  group('map area and map state (T16)', () {
    final a = testListing(
      id: 'M1',
      latitude: 9.20,
      longitude: 123.25,
    );
    final c = testListing(
      id: 'M2',
      slug: 'm2',
      latitude: 9.25,
      longitude: 123.275,
    );
    final far = testListing(
      id: 'M3',
      slug: 'm3',
      latitude: 9.40,
      longitude: 123.45,
    );

    test('viewport bounds and listing bounding box', () {
      const viewport = MapViewport(
        north: 9.30,
        south: 9.20,
        east: 123.35,
        west: 123.20,
      );
      expect(viewport.isValid, isTrue);
      expect(viewport.centerLat, closeTo(9.25, 1e-9));
      expect(viewport.centerLng, closeTo(123.275, 1e-9));
      expect(viewport.contains(9.20, 123.20), isTrue);
      expect(viewport.contains(9.31, 123.25), isFalse);

      expect(viewportForListings(const []), isNull);
      final single = viewportForListings([a])!;
      expect(single.north, closeTo(9.25, 1e-9));
      expect(single.south, closeTo(9.15, 1e-9));
      expect(single.east, closeTo(123.30, 1e-9));
      expect(single.west, closeTo(123.20, 1e-9));
      final box = viewportForListings([a, c])!;
      expect(box.north, 9.25);
      expect(box.south, 9.20);
      expect(box.east, 123.275);
      expect(box.west, 123.25);
    });

    test('distance uses haversine kilometres', () {
      expect(distanceKm(9.20, 123.25, 9.20, 123.25), 0);
      expect(distanceKm(9.20, 123.25, 10.20, 123.25), closeTo(111.2, 0.6));
    });

    test('area scope filters by viewport, radius, or whole island', () {
      final items = [a, c, far];
      expect(
        filterListingsByMapArea(items, scope: MapAreaScope.negros),
        items,
      );
      const viewport = MapViewport(
        north: 9.26,
        south: 9.19,
        east: 123.28,
        west: 123.24,
      );
      expect(
        filterListingsByMapArea(
          items,
          viewport: viewport,
          scope: MapAreaScope.visibleMap,
        ).map((l) => l.id),
        ['M1', 'M2'],
      );
      const aroundA = MapViewport(
        north: 9.21,
        south: 9.19,
        east: 123.26,
        west: 123.24,
      );
      expect(
        filterListingsByMapArea(
          items,
          viewport: aroundA,
          scope: MapAreaScope.radius5Km,
        ).map((l) => l.id),
        ['M1'],
      );
      expect(
        filterListingsByMapArea(
          items,
          viewport: aroundA,
          scope: MapAreaScope.radius15Km,
        ).map((l) => l.id),
        ['M1', 'M2'],
      );
      expect(filterListingsByMapArea(const [], scope: MapAreaScope.visibleMap), isEmpty);
      expect(
        mapAreaScopeLabel(MapAreaScope.visibleMap),
        'Visible map',
      );
      expect(mapAreaScopeLabel(MapAreaScope.radius5Km), 'Within 5 km');
      expect(mapAreaScopeLabel(MapAreaScope.radius15Km), 'Within 15 km');
      expect(mapAreaScopeLabel(MapAreaScope.negros), 'All Negros');
    });

    test('map filter state carries style, layers, and area scope', () {
      const initial = MapFilterState();
      expect(initial.mapStyle, MapStyle.terrain);
      expect(initial.areaScope, MapAreaScope.negros);
      expect(initial.showLotBoundaries, isFalse);
      final next = initial.copyWith(
        mapStyle: MapStyle.satellite,
        layers: const {MapLayer.lotBoundaries},
        areaScope: MapAreaScope.radius15Km,
      );
      expect(next.mapStyle, MapStyle.satellite);
      expect(next.showLotBoundaries, isTrue);
      expect(next.areaScope, MapAreaScope.radius15Km);
      expect(MapStyle.values, containsAll([MapStyle.terrain, MapStyle.satellite, MapStyle.street, MapStyle.minimal]));
      final street = MapStyle.street;
      expect(street, MapStyle.street);
    });
  });

  group('persistent search history (T16)', () {
    test('recents dedupe, cap at eight, and can be removed', () async {
      final store = MemorySearchStore();
      final container = ProviderContainer(
        overrides: [searchStoreProvider.overrideWithValue(store)],
      );
      addTearDown(container.dispose);
      await container.read(searchHistoryProvider.future);
      final notifier = container.read(searchHistoryProvider.notifier);

      await notifier.addRecent('Dauin', subtitle: 'City');
      await notifier.addRecent('dauin', subtitle: 'City');
      var state = container.read(searchHistoryProvider).requireValue;
      expect(state.recents.length, 1);
      expect(state.recents.first.query, 'dauin');

      for (var i = 0; i < 10; i++) {
        await notifier.addRecent('Query $i');
      }
      state = container.read(searchHistoryProvider).requireValue;
      expect(state.recents.length, kMaxRecentSearches);
      expect(state.recents.first.query, 'Query 9');
      expect(state.recents.map((r) => r.query), isNot(contains('Dauin')));

      await notifier.removeRecent('Query 9');
      state = container.read(searchHistoryProvider).requireValue;
      expect(state.recents.length, kMaxRecentSearches - 1);
      expect(state.recents.map((r) => r.query), isNot(contains('Query 9')));

      await notifier.clearRecents();
      expect(container.read(searchHistoryProvider).requireValue.recents, isEmpty);
    });

    test('saved searches dedupe by signature and persist across sessions', () async {
      final store = MemorySearchStore();
      final first = ProviderContainer(
        overrides: [searchStoreProvider.overrideWithValue(store)],
      );
      addTearDown(first.dispose);
      await first.read(searchHistoryProvider.future);
      final notifier = first.read(searchHistoryProvider.notifier);

      expect(await notifier.saveSearch(const ListingFilters()), isFalse);
      const filters = ListingFilters(
        cities: {'Dauin'},
        titleTypes: {'TCT'},
        roadAccess: true,
        maxArea: 4000,
      );
      expect(await notifier.saveSearch(filters), isTrue);
      expect(await notifier.saveSearch(filters), isFalse);
      final saved = first.read(searchHistoryProvider).requireValue.saved;
      expect(saved.length, 1);
      expect(saved.first.filters.signature, filters.signature);

      final second = ProviderContainer(
        overrides: [searchStoreProvider.overrideWithValue(store)],
      );
      addTearDown(second.dispose);
      final restored = await second.read(searchHistoryProvider.future);
      expect(restored.saved.length, 1);
      expect(restored.saved.first.filters.titleTypes, {'TCT'});
      expect(restored.saved.first.filters.roadAccess, isTrue);
      expect(restored.saved.first.filters.maxArea, 4000);

      await second
          .read(searchHistoryProvider.notifier)
          .removeSaved(restored.saved.first.id);
      expect(second.read(searchHistoryProvider).requireValue.saved, isEmpty);
    });

    test('storage failures do not break searching or saving', () async {
      final container = ProviderContainer(
        overrides: [
          searchStoreProvider.overrideWithValue(_ThrowingSearchStore()),
        ],
      );
      addTearDown(container.dispose);
      await container.read(searchHistoryProvider.future);
      final notifier = container.read(searchHistoryProvider.notifier);
      await notifier.addRecent('Dauin');
      await notifier.saveSearch(const ListingFilters(query: 'Dauin'));
      final state = container.read(searchHistoryProvider).requireValue;
      expect(state.recents.single.query, 'Dauin');
      expect(state.saved.single.filters.query, 'Dauin');
    });
  });

  group('buyer discovery polish (T16)', () {
    testWidgets('home shows trust card, title chips, and barangay browse', (
      tester,
    ) async {
      final container = await _container(
        listings: FakeListingsRepository([
          _richListing(),
          _otherListing(),
        ]),
      );
      await container.read(listingsProvider.future);
      final router = await _pump(tester, container, '/buyer/home');

      expect(find.text('Browse by area'), findsOneWidget);
      expect(find.text('Title type'), findsOneWidget);
      expect(find.text('TCT'), findsOneWidget);
      expect(find.text('Verified listing agency'), findsOneWidget);
      expect(find.text('KSN Property Finder'), findsOneWidget);
      expect(
        find.text('Credible. Reliable. Thorough. · Text-only inquiries'),
        findsOneWidget,
      );
      expect(find.text('Bunga (1)'), findsOneWidget);
      expect(find.text('West Poblacion (1)'), findsOneWidget);
      expect(
        find.text('Search Dauin, Bacong, or KSN ID'),
        findsOneWidget,
      );

      await _tap(tester, find.text('TCT'));
      expect(_location(router), '/results');
      expect(
        container.read(listingFiltersProvider).titleTypes,
        {'TCT'},
      );
      expect(find.text(listingPrice(_richListing())), findsOneWidget);
    });

    testWidgets('search resolves KSN IDs and stores a recent search', (
      tester,
    ) async {
      final store = MemorySearchStore();
      final container = await _container(
        listings: FakeListingsRepository([
          _richListing(),
          _otherListing(),
        ]),
        searchStore: store,
      );
      await container.read(listingsProvider.future);
      await container.read(searchHistoryProvider.future);
      final router = await _pump(tester, container, '/search');

      await tester.enterText(find.byType(TextField), 'KSN1');
      await tester.pump();
      expect(find.text('KSN ID lookup'), findsOneWidget);
      await _tap(tester, find.text('KSN10'));

      expect(_location(router), '/results');
      expect(container.read(listingFiltersProvider).query, 'KSN10');
      final history = container.read(searchHistoryProvider).requireValue;
      expect(history.recents.first.query, 'KSN10');
      expect(history.recents.first.subtitle, 'Beach road lot');
      final persisted = await store.read();
      expect(
        (persisted!['recents'] as List).first['query'],
        'KSN10',
      );
      expect(find.text(listingPrice(_richListing())), findsOneWidget);
    });

    testWidgets('search shows persisted recents and saved searches', (
      tester,
    ) async {
      final store = MemorySearchStore(
        const SearchHistoryState(
          recents: [
            RecentSearch(query: 'Dauin', subtitle: 'City'),
            RecentSearch(query: 'Bunga', subtitle: 'Barangay'),
          ],
          saved: [
            SavedSearch(
              id: 'saved-1',
              filters: ListingFilters(
                cities: {'Bacong'},
                maxArea: 10000,
              ),
              createdAt: 1,
            ),
          ],
        ).toJson(),
      );
      final container = await _container(
        listings: FakeListingsRepository([
          _richListing(),
          _otherListing(),
        ]),
        searchStore: store,
      );
      await container.read(listingsProvider.future);
      await container.read(searchHistoryProvider.future);
      final router = await _pump(tester, container, '/search');

      expect(find.text('Recent searches'), findsOneWidget);
      expect(find.text('City'), findsOneWidget);
      expect(find.text('Barangay'), findsOneWidget);
      expect(find.text('Saved searches'), findsOneWidget);
      expect(find.text('Bacong · up to 10000 m²'), findsOneWidget);

      await _tap(tester, find.text('Bacong · up to 10000 m²'));
      expect(_location(router), '/results');
      expect(container.read(listingFiltersProvider).cities, {'Bacong'});
      expect(find.text(listingPrice(_otherListing())), findsOneWidget);
    });

    testWidgets('recents clear without removing saved searches', (
      tester,
    ) async {
      final store = MemorySearchStore(
        const SearchHistoryState(
          recents: [RecentSearch(query: 'Dauin', subtitle: 'City')],
          saved: [
            SavedSearch(
              id: 'saved-1',
              filters: ListingFilters(cities: {'Bacong'}),
              createdAt: 1,
            ),
          ],
        ).toJson(),
      );
      final container = await _container(searchStore: store);
      await container.read(listingsProvider.future);
      await container.read(searchHistoryProvider.future);
      await _pump(tester, container, '/search');

      await _tap(tester, find.text('Clear all'));
      expect(find.text('Recent searches'), findsNothing);
      expect(find.text('Dauin'), findsNothing);
      expect(find.text('Saved searches'), findsOneWidget);
      expect(find.text('Bacong'), findsOneWidget);
      final history = container.read(searchHistoryProvider).requireValue;
      expect(history.recents, isEmpty);
      expect(history.saved.length, 1);
    });

    testWidgets('filter sheet applies price range, max area, title, and access', (
      tester,
    ) async {
      final container = await _container(
        listings: FakeListingsRepository([
          _richListing(),
          _otherListing(),
        ]),
      );
      await container.read(listingsProvider.future);
      final router = await _pump(tester, container, '/buyer/home');
      unawaited(router.push('/filter-sheet'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('filter-max-area')),
          matching: find.byType(TextField),
        ),
        '4000',
      );
      await tester.pump();
      final sheet = find.byType(FilterSheetScreen);
      await _tap(
        tester,
        find.descendant(of: sheet, matching: find.text('TCT')),
      );
      await _tap(
        tester,
        find.descendant(of: sheet, matching: find.text('Road access')),
      );
      await _tap(
        tester,
        find.descendant(of: sheet, matching: find.text('Water')),
      );
      await _tap(
        tester,
        find.descendant(of: sheet, matching: find.text('Electricity')),
      );
      expect(find.text('Show 1 result'), findsOneWidget);

      await _tap(tester, find.text('Show 1 result'));
      expect(_location(router), '/results');
      final filters = container.read(listingFiltersProvider);
      expect(filters.titleTypes, {'TCT'});
      expect(filters.maxArea, 4000);
      expect(filters.roadAccess, isTrue);
      expect(filters.water, isTrue);
      expect(filters.electricity, isTrue);
      expect(filters.minPrice, 0);
      expect(filters.maxPrice, kMaxPrice);
      expect(find.text(listingPrice(_richListing())), findsOneWidget);
      expect(find.text(listingPrice(_otherListing())), findsNothing);
    });

    testWidgets('results save the active search and persist it', (
      tester,
    ) async {
      final store = MemorySearchStore();
      final container = await _container(
        listings: FakeListingsRepository([
          _richListing(),
          _otherListing(),
        ]),
        searchStore: store,
      );
      await container.read(listingsProvider.future);
      container
          .read(listingFiltersProvider.notifier)
          .set(const ListingFilters(cities: {'Dauin'}));
      await _pump(tester, container, '/results');

      expect(
        find.text('Get notified on new KSN listings & price drops'),
        findsOneWidget,
      );
      final button = find.byKey(const ValueKey('save-search-button'));
      expect(
        find.descendant(of: button, matching: find.text('Save search')),
        findsOneWidget,
      );
      await _tap(tester, button);

      final saved = container.read(searchHistoryProvider).requireValue.saved;
      expect(saved.length, 1);
      expect(saved.first.filters.cities, {'Dauin'});
      expect(
        find.descendant(of: button, matching: find.text('Saved')),
        findsOneWidget,
      );
      final persisted = await store.read();
      expect((persisted!['saved'] as List).length, 1);
    });

    testWidgets('notifications expose a price-drop filter', (tester) async {
      final auth = FakeAuthService()..restoreProfile = testProfile();
      final notifications = FakeNotificationsRepository([
        const AppNotification(
          id: 'n-price',
          type: 'price_drop',
          title: 'Price drop on saved lot',
          body: 'Bunga lot is now cheaper.',
          createdAt: '2026-12-23T01:00:00Z',
          read: false,
        ),
        const AppNotification(
          id: 'n-message',
          type: 'message',
          title: 'Advisor replied',
          body: 'A new reply arrived.',
          createdAt: '2026-12-22T20:00:00Z',
          read: true,
        ),
      ]);
      final container = await _container(
        auth: auth,
        notifications: notifications,
      );
      await container.read(notificationsProvider.future);
      await _pump(tester, container, '/notifications');

      expect(find.text('Price drops (1)'), findsOneWidget);
      await _tap(tester, find.text('Price drops (1)'));
      expect(find.text('Price drop on saved lot'), findsOneWidget);
      expect(find.text('Advisor replied'), findsNothing);
    });

    testWidgets('map overlay saves style, boundary layer, and area scope', (
      tester,
    ) async {
      final container = await _container();
      await container.read(listingsProvider.future);
      await _pump(tester, container, '/map-filter-overlay');

      expect(find.text('Map display & pins'), findsOneWidget);
      await _tap(tester, find.text('Satellite'));
      await _tap(tester, find.text('Lot boundaries'));
      await _tap(tester, find.text('Within 5 km'));
      await _tap(tester, find.text('Apply map view'));

      final state = container.read(mapFilterProvider);
      expect(state.mapStyle, MapStyle.satellite);
      expect(state.showLotBoundaries, isTrue);
      expect(state.areaScope, MapAreaScope.radius5Km);
    });

    testWidgets('map view searches this area and clears the scope', (
      tester,
    ) async {
      final container = await _container(
        listings: FakeListingsRepository([
          testListing(id: 'M1', latitude: 9.20, longitude: 123.25),
          testListing(id: 'M2', slug: 'm2', latitude: 9.25, longitude: 123.275),
        ]),
      );
      await container.read(listingsProvider.future);
      await _pump(tester, container, '/buyer/map');

      expect(find.text('Search this area'), findsOneWidget);
      expect(find.text('List view'), findsOneWidget);
      await _tap(tester, find.text('Search this area'));
      expect(
        container.read(mapFilterProvider).areaScope,
        MapAreaScope.visibleMap,
      );
      expect(find.text('Visible map · Clear'), findsOneWidget);

      await _tap(tester, find.text('Visible map · Clear'));
      expect(
        container.read(mapFilterProvider).areaScope,
        MapAreaScope.negros,
      );
      expect(find.text('Visible map · Clear'), findsNothing);
    });

    testWidgets('saved lots use city tabs, compare toggle, and workspace CTAs', (
      tester,
    ) async {
      final dauin = testListing(
        id: 'KSN01',
        title: 'Dauin coastal lot',
        city: 'Dauin',
        price: 2500000,
      );
      final bacong = testListing(
        id: 'KSN02',
        slug: 'ksn02',
        title: 'Bacong farm lot',
        city: 'Bacong',
        price: 6000000,
      );
      final auth = FakeAuthService()..restoreProfile = testProfile();
      final container = await _container(
        auth: auth,
        listings: FakeListingsRepository([dauin, bacong]),
        favorites: FakeFavoritesRepository(['KSN01', 'KSN02']),
      );
      await container.read(listingsProvider.future);
      await container.read(favoritesProvider.future);
      final router = await _pump(tester, container, '/buyer/saved');

      expect(find.text('Compare lots side-by-side'), findsOneWidget);
      expect(find.text('Open property decision workspace'), findsOneWidget);
      expect(find.text('All (2)'), findsOneWidget);
      expect(find.text('Dauin (1)'), findsOneWidget);
      expect(find.text('Bacong (1)'), findsOneWidget);

      await _tap(tester, find.text('Bacong (1)'));
      expect(find.text(listingPrice(bacong)), findsOneWidget);
      expect(find.text(listingPrice(dauin)), findsNothing);
      await _tap(tester, find.text('All (2)'));

      await _tap(tester, find.text('Compare').first);
      expect(container.read(compareIdsProvider).length, 1);
      expect(find.text('In compare'), findsOneWidget);

      await _tap(tester, find.text('Compare lots side-by-side'));
      expect(_location(router), '/compare-lots');
    });

    testWidgets('profile shows handover shortcut and saved preferences', (
      tester,
    ) async {
      final auth = FakeAuthService()
        ..restoreProfile = testProfile(
          preferences: const UserPreferences(
            preferredProvince: 'Negros Oriental',
            targetCities: ['Bacong'],
          ),
        );
      final reservations = FakeReservationsRepository(
        reservations: [testReservation(reference: 'KSN-R-9')],
      );
      final container = await _container(
        auth: auth,
        reservations: reservations,
      );
      await container.read(listingsProvider.future);
      await container.read(reservationsProvider.future);
      await _pump(tester, container, '/buyer/profile');

      expect(find.text('Preferred province'), findsOneWidget);
      expect(find.text('Negros Oriental'), findsOneWidget);
      expect(find.text('Priority towns'), findsOneWidget);
      expect(find.text('Bacong'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Reservation handover'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      expect(find.text('Sent inquiries & offers'), findsOneWidget);
      expect(find.text('Reservation handover'), findsOneWidget);
      expect(
        find.text('Continue documents for KSN-R-9'),
        findsOneWidget,
      );
    });

    testWidgets('edit profile saves preferred province and target cities', (
      tester,
    ) async {
      final auth = FakeAuthService()..restoreProfile = testProfile();
      final container = await _container(auth: auth);
      await container.read(listingsProvider.future);
      final router = await _pump(tester, container, '/profile/edit');

      expect(find.text('Preferred province'), findsOneWidget);
      expect(find.text('Target cities & towns'), findsOneWidget);
      await _tap(tester, find.text('Negros Occidental'));
      await _tap(tester, find.text('Bacong'));
      await _tap(tester, find.text('Save changes'));

      expect(_location(router), isNot('/profile/edit'));
      final call = auth.log.firstWhere(
        (e) => (e as List)[0] == 'updatePreferences',
      ) as List;
      final prefs = call[1] as UserPreferences;
      expect(prefs.preferredProvince, 'Negros Occidental');
      expect(prefs.targetCities, ['Bacong']);
      expect(auth.calls['updatePreferences'], 1);
    });

    testWidgets('settings offer light-only appearance and account rows', (
      tester,
    ) async {
      final auth = FakeAuthService()..restoreProfile = testProfile();
      final container = await _container(
        auth: auth,
        searchStore: MemorySearchStore(
          const SearchHistoryState(
            saved: [
              SavedSearch(
                id: 'saved-1',
                filters: ListingFilters(cities: {'Dauin'}),
                createdAt: 1,
              ),
            ],
          ).toJson(),
        ),
      );
      await container.read(searchHistoryProvider.future);
      await _pump(tester, container, '/profile/settings');

      expect(find.text('Appearance'), findsOneWidget);
      expect(find.text('Light mode · Negros Forest'), findsOneWidget);
      expect(find.text('Dusk Charcoal'), findsOneWidget);
      await _tap(tester, find.text('Dusk Charcoal'));
      expect(
        find.text('Dark mode is coming soon in a future update.'),
        findsOneWidget,
      );

      expect(find.text('Saved searches'), findsOneWidget);
      expect(find.textContaining('1 saved search'), findsOneWidget);
      expect(find.text('Government ID verification'), findsOneWidget);
      expect(find.text('Two-factor SMS login'), findsOneWidget);
      expect(find.text('Deactivate buyer account'), findsOneWidget);
    });

    testWidgets('completed visit offers sending an offer', (tester) async {
      final auth = FakeAuthService()..restoreProfile = testProfile();
      final container = await _container(
        auth: auth,
        listings: FakeListingsRepository([
          testListing(id: 'KSN01', title: 'Dauin coastal lot'),
        ]),
        viewings: FakeViewingsRepository(
          viewings: [
            testViewing(
              reference: 'KSN-V-9',
              status: 'completed',
              dateKey: '2026-12-01',
            ),
          ],
        ),
      );
      await container.read(listingsProvider.future);
      await container.read(visitsProvider.future);
      final router = await _pump(tester, container, '/profile/visits');

      expect(find.text('Past (1)'), findsOneWidget);
      await _tap(tester, find.text('Past (1)'));
      await _tap(tester, find.text('Send offer'));
      expect(_location(router), '/property/KSN01/offer');
    });

    testWidgets('onboarding offers browsing as guest', (tester) async {
      final container = await _container();
      final router = await _pump(tester, container, '/onboarding/browse');

      expect(find.text('Browse as Guest'), findsOneWidget);
      await _tap(tester, find.text('Browse as Guest'));
      expect(_location(router), '/buyer/home');
    });
  });
}
