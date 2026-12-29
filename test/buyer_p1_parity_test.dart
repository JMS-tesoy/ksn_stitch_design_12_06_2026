import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/data/listing_filters.dart';
import 'package:ksn_stitch_design_12_06_2026/models/listing.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/state/favorites_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/listings_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/notifications_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';

import 'support/fake_auth_service.dart';
import 'support/fake_repositories.dart';

Future<ProviderContainer> _container({
  FakeAuthService? auth,
  FakeListingsRepository? listings,
  FakeFavoritesRepository? favorites,
  FakeNotificationsRepository? notifications,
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
      viewingsRepositoryProvider.overrideWithValue(FakeViewingsRepository()),
      messagesRepositoryProvider.overrideWithValue(FakeMessagesRepository()),
      notificationsRepositoryProvider.overrideWithValue(
        notifications ?? FakeNotificationsRepository(),
      ),
      offersRepositoryProvider.overrideWithValue(FakeOffersRepository()),
      reservationsRepositoryProvider.overrideWithValue(
        FakeReservationsRepository(),
      ),
      agentListingsRepositoryProvider.overrideWithValue(
        FakeAgentListingsRepository(),
      ),
      agentLeadsRepositoryProvider.overrideWithValue(
        FakeAgentLeadsRepository(),
      ),
      agentServicesRepositoryProvider.overrideWithValue(
        FakeAgentServicesRepository(),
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

void main() {
  group('Home discovery filters', () {
    testWidgets('province selection scopes the visible home sections', (
      tester,
    ) async {
      final container = await _container(
        listings: FakeListingsRepository([
          testListing(
            id: 'KSN01',
            title: 'Dauin coastal lot',
            city: 'Dauin',
            province: 'Negros Oriental',
            featured: true,
          ),
          testListing(
            id: 'KSN02',
            slug: 'ksn02',
            title: 'Bacolod farm lot',
            city: 'Bacolod',
            province: 'Negros Occidental',
            propertyType: 'Farm Lot',
          ),
        ]),
      );
      await container.read(listingsProvider.future);
      await _pump(tester, container, '/buyer/home');

      expect(find.text('See all (2)'), findsOneWidget);
      expect(find.text('Dauin (1)'), findsOneWidget);
      expect(find.text('Bacolod (1)'), findsOneWidget);

      await _tap(tester, find.text('Negros Oriental').first);
      await _tap(tester, find.text('Negros Occidental').last);

      expect(find.text('See all (1)'), findsOneWidget);
      expect(find.text('Bacolod (1)'), findsOneWidget);
      expect(find.text('Dauin (1)'), findsNothing);
      expect(find.textContaining('1 active lot plotted'), findsOneWidget);
    });

    testWidgets('category chips replace stale discovery filters', (
      tester,
    ) async {
      final container = await _container(
        listings: FakeListingsRepository([
          testListing(
            id: 'KSN01',
            propertyType: 'Residential Lot',
            city: 'Dauin',
          ),
          testListing(
            id: 'KSN02',
            slug: 'ksn02',
            propertyType: 'Farm Lot',
            city: 'Bacong',
            barangay: 'West Poblacion',
          ),
        ]),
      );
      await container.read(listingsProvider.future);
      container
          .read(listingFiltersProvider.notifier)
          .set(
            const ListingFilters(
              query: 'stale query',
              cities: {'Bacong'},
              maxPrice: kMinPrice,
              minArea: 5000,
            ),
          );
      await _pump(tester, container, '/buyer/home');

      await _tap(tester, find.text('Residential Lot'));

      final filters = container.read(listingFiltersProvider);
      expect(filters.types, {'Residential Lot'});
      expect(filters.query, isEmpty);
      expect(filters.cities, isEmpty);
      expect(filters.maxPrice, kMaxPrice);
      expect(filters.minArea, 0);
      expect(find.text('Sort: Newest first'), findsOneWidget);
      expect(find.text('1 active lot'), findsOneWidget);
    });

    testWidgets('city chips replace stale discovery filters', (tester) async {
      final container = await _container(
        listings: FakeListingsRepository([
          testListing(
            id: 'KSN01',
            city: 'Dauin',
            propertyType: 'Residential Lot',
          ),
          testListing(
            id: 'KSN02',
            slug: 'ksn02',
            city: 'Bacong',
            barangay: 'West Poblacion',
            propertyType: 'Farm Lot',
          ),
        ]),
      );
      await container.read(listingsProvider.future);
      container
          .read(listingFiltersProvider.notifier)
          .set(
            const ListingFilters(
              query: 'stale query',
              types: {'Farm Lot'},
              maxPrice: kMinPrice,
            ),
          );
      await _pump(tester, container, '/buyer/home');

      await _tap(tester, find.text('Bacong (1)'));

      final filters = container.read(listingFiltersProvider);
      expect(filters.query, isEmpty);
      expect(filters.types, isEmpty);
      expect(filters.cities, {'Bacong'});
      expect(filters.maxPrice, kMaxPrice);
      expect(find.text('Sort: Newest first'), findsOneWidget);
      expect(find.text('1 active lot'), findsOneWidget);
    });
  });

  group('Saved price-drop banner', () {
    AppNotification drop({
      required String id,
      required String href,
      required String title,
      required String body,
    }) => AppNotification(
      id: id,
      type: 'price_drop',
      title: title,
      body: body,
      createdAt: '2026-12-23T01:00:00Z',
      read: false,
      href: href,
    );

    testWidgets('shows only a true price drop for a saved listing', (
      tester,
    ) async {
      final auth = FakeAuthService()
        ..restoreProfile = testProfile(name: 'Maria Santos');
      final container = await _container(
        auth: auth,
        listings: FakeListingsRepository([
          testListing(id: 'KSN01', title: 'Bunga coastal lot'),
          testListing(id: 'KSN02', slug: 'ksn02', title: 'Bacong farm lot'),
        ]),
        favorites: FakeFavoritesRepository(['KSN01']),
        notifications: FakeNotificationsRepository([
          drop(
            id: 'n-other',
            href: '/property/KSN02',
            title: 'Price drop on unsaved lot',
            body: 'Bacong farm lot reduced.',
          ),
          drop(
            id: 'n-saved',
            href: '/property/KSN01',
            title: 'Price drop on your saved lot',
            body: 'Bunga coastal lot reduced to ₱2,200,000.',
          ),
        ]),
      );
      await container.read(listingsProvider.future);
      await container.read(favoritesProvider.future);
      await container.read(notificationsProvider.future);
      await _pump(tester, container, '/buyer/saved');

      expect(find.text('Price drop on your saved lot'), findsOneWidget);
      expect(find.text('Price drop on unsaved lot'), findsNothing);

      await _tap(tester, find.text('Price drop on your saved lot'));
      expect(find.text('For Sale'), findsOneWidget);
      expect(find.text('Overview'), findsOneWidget);
    });

    testWidgets('hides the banner when no saved listing has a price drop', (
      tester,
    ) async {
      final auth = FakeAuthService()
        ..restoreProfile = testProfile(name: 'Maria Santos');
      final container = await _container(
        auth: auth,
        listings: FakeListingsRepository([
          testListing(id: 'KSN01', title: 'Bunga coastal lot'),
          testListing(id: 'KSN02', slug: 'ksn02', title: 'Bacong farm lot'),
        ]),
        favorites: FakeFavoritesRepository(['KSN01']),
        notifications: FakeNotificationsRepository([
          drop(
            id: 'n-other',
            href: '/property/KSN02',
            title: 'Price drop on unsaved lot',
            body: 'Bacong farm lot reduced.',
          ),
        ]),
      );
      await container.read(listingsProvider.future);
      await container.read(favoritesProvider.future);
      await container.read(notificationsProvider.future);
      await _pump(tester, container, '/buyer/saved');

      expect(find.text('Price drop on unsaved lot'), findsNothing);
      expect(find.byIcon(Icons.trending_down), findsNothing);
    });
  });
}
