import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/models/negotiation.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/buyer/offers_screens.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/buyer/reservation_screens.dart';
import 'package:ksn_stitch_design_12_06_2026/state/offers_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/reservations_providers.dart';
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

Future<ProviderContainer> _container({
  bool signedIn = true,
  FakeListingsRepository? listings,
  FakeOffersRepository? offers,
  FakeReservationsRepository? reservations,
}) async {
  final auth = FakeAuthService();
  if (signedIn) auth.restoreProfile = testProfile();
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      listingsRepositoryProvider.overrideWithValue(
        listings ?? FakeListingsRepository([testListing()]),
      ),
      favoritesRepositoryProvider.overrideWithValue(
        FakeFavoritesRepository(),
      ),
      viewingsRepositoryProvider.overrideWithValue(FakeViewingsRepository()),
      messagesRepositoryProvider.overrideWithValue(FakeMessagesRepository()),
      notificationsRepositoryProvider.overrideWithValue(
        FakeNotificationsRepository(),
      ),
      offersRepositoryProvider.overrideWithValue(
        offers ?? FakeOffersRepository(),
      ),
      reservationsRepositoryProvider.overrideWithValue(
        reservations ?? FakeReservationsRepository(),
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

Future<GoRouter> _pump(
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
      child: MaterialApp.router(
        theme: buildKsnTheme(),
        routerConfig: router,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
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

Uri _uri(GoRouter router) => router.state.uri;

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
            child: home,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  group('offers flow', () {
    testWidgets('signed-out offer route shows the sign-in gate', (
      tester,
    ) async {
      final container = await _container(signedIn: false);
      await _pump(tester, container, '/property/KSN01/offer');

      expect(find.text('Sign in to make an offer.'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'Sign in'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'Create account'), findsOneWidget);
    });

    testWidgets('make offer submits the suggested figure and waits for the advisor', (
      tester,
    ) async {
      final offers = FakeOffersRepository();
      final container = await _container(offers: offers);
      final router = await _pump(
        tester,
        container,
        '/property/KSN01/offer',
      );

      expect(find.text('Put your figure on the table.'), findsOneWidget);
      expect(
        find.textContaining('sent to the listing\'s advisor for review'),
        findsOneWidget,
      );
      await _tap(tester, find.widgetWithText(KsnButton, 'Submit offer'));

      expect(offers.log, ['submit:KSN01:2380000:bank']);
      expect(_uri(router).path, '/buyer/offers/KSN-O-1');
      expect(find.text('Offer KSN-O-1'), findsOneWidget);
      expect(find.text('Submitted'), findsOneWidget);
      expect(find.text('Awaiting advisor response'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'Simulate seller response'), findsNothing);
      expect(find.widgetWithText(KsnButton, 'Accept counter'), findsNothing);
      expect(find.widgetWithText(KsnButton, 'Withdraw this offer'), findsOneWidget);
    });

    testWidgets('accepted offer can start a reservation', (tester) async {
      final offers = FakeOffersRepository([
        testOffer(reference: 'KSN-O-1', status: 'accepted'),
      ]);
      final container = await _container(offers: offers);
      final router = await _pump(tester, container, '/buyer/offers/KSN-O-1');

      expect(find.text('Offer accepted.'), findsOneWidget);
      await _tap(tester, find.widgetWithText(KsnButton, 'Reserve this lot'));
      expect(_uri(router).path, '/property/KSN01/reserve');
      expect(
        find.textContaining('Hold Bunga coastal lot for 30 days.'),
        findsOneWidget,
      );
    });

    testWidgets('offer form validates the amount and allows quick chips', (
      tester,
    ) async {
      final offers = FakeOffersRepository();
      final container = await _container(offers: offers);
      await _pump(tester, container, '/property/KSN01/offer');

      final amountField = find.byType(KsnTextField).first;
      await tester.enterText(amountField, '50000');
      await tester.pump();
      expect(
        find.text('Enter an offer of at least ₱100,000.'),
        findsOneWidget,
      );

      await tester.enterText(amountField, '9000000');
      await tester.pump();
      expect(
        find.text('Your offer cannot exceed 120% of the asking price.'),
        findsOneWidget,
      );

      final ninety = find.text('90% · ₱2,250,000');
      await _tap(tester, ninety);
      final field = tester.widget<KsnTextField>(amountField);
      expect(field.controller?.text, '2250000');
      expect(find.text('90% of asking'), findsOneWidget);
      expect(offers.log, isEmpty);
    });

    testWidgets('active listing offer and counter can be declined', (
      tester,
    ) async {
      final offers = FakeOffersRepository([
        testOffer(
          reference: 'KSN-O-1',
          status: 'countered',
          counterAmount: 2600000,
          message: 'Ready to close this month.',
          history: const [
            OfferEvent(at: '2026-12-22T01:00:00Z', label: 'Offer submitted'),
            OfferEvent(
              at: '2026-12-22T02:00:00Z',
              label: 'Advisor countered',
              note: 'Counter at ₱2,600,000',
            ),
          ],
        ),
      ]);
      final container = await _container(offers: offers);
      await _pump(tester, container, '/buyer/offers');

      expect(find.text('Your offers'), findsOneWidget);
      expect(find.text('Active (1)'), findsOneWidget);
      expect(find.text('Advisor countered at ₱2,600,000'), findsOneWidget);

      await _tap(tester, find.text('Advisor countered at ₱2,600,000'));
      expect(find.text('Offer KSN-O-1'), findsOneWidget);
      expect(find.text("ADVISOR'S COUNTER"), findsOneWidget);
      expect(find.text('YOUR NOTE TO THE ADVISOR'), findsOneWidget);
      expect(find.text('Counter at ₱2,600,000'), findsOneWidget);

      await _tap(tester, find.widgetWithText(KsnButton, 'Decline'));
      expect(offers.log, contains('respond:KSN-O-1:false'));
      expect(find.text('Declined'), findsOneWidget);
      expect(find.text('Withdraw this offer'), findsNothing);
    });

    testWidgets('withdraw asks for confirmation and closes the offer', (
      tester,
    ) async {
      final offers = FakeOffersRepository([
        testOffer(reference: 'KSN-O-1', status: 'submitted'),
      ]);
      final container = await _container(offers: offers);
      await _pump(tester, container, '/buyer/offers/KSN-O-1');

      await _tap(tester, find.widgetWithText(KsnButton, 'Withdraw this offer'));
      expect(find.text('Take KSN-O-1 off the table?'), findsOneWidget);
      await _tap(tester, find.text('Withdraw offer'));
      expect(offers.log, ['withdraw:KSN-O-1']);
      expect(find.text('Withdrawn'), findsOneWidget);
      expect(find.text('Withdraw this offer'), findsNothing);
    });

    testWidgets('existing active offer blocks a second offer on the lot', (
      tester,
    ) async {
      final container = await _container(
        offers: FakeOffersRepository([
          testOffer(reference: 'KSN-O-1', status: 'submitted'),
        ]),
      );
      final router = await _pump(tester, container, '/property/KSN01/offer');

      expect(
        find.text('You already have an offer on this lot.'),
        findsOneWidget,
      );
      await _tap(tester, find.widgetWithText(KsnButton, 'View your offer'));
      expect(find.text('Offer KSN-O-1'), findsOneWidget);
      expect(_uri(router).path, '/buyer/offers/KSN-O-1');
    });
  });

  group('reservations flow', () {
    testWidgets('signed-out reserve route shows the sign-in gate', (
      tester,
    ) async {
      final container = await _container(signedIn: false);
      await _pump(tester, container, '/property/KSN01/reserve');

      expect(find.text('Sign in to reserve this lot.'), findsOneWidget);
      expect(
        find.textContaining('A reservation holds this parcel for 30 days'),
        findsOneWidget,
      );
    });

    testWidgets('buyer offers and reservations redirect to login when signed out', (
      tester,
    ) async {
      for (final path in ['/buyer/offers', '/buyer/reservations']) {
        final container = await _container(signedIn: false);
        final router = await _pump(tester, container, path);
        final uri = _uri(router);
        expect(uri.path, '/auth');
        expect(uri.queryParameters['mode'], 'login');
        expect(uri.queryParameters['redirect'], path);
      }
    });

    testWidgets('reserve checkout walks details, payment, review and tracks a hold', (
      tester,
    ) async {
      final reservations = FakeReservationsRepository();
      final container = await _container(reservations: reservations);
      final router = await _pump(tester, container, '/property/KSN01/reserve');

      expect(
        find.textContaining('Hold Bunga coastal lot for 30 days.'),
        findsOneWidget,
      );
      await _tap(tester, find.widgetWithText(KsnButton, 'Continue'));
      expect(find.text('PAYMENT METHOD'), findsOneWidget);
      await _tap(tester, find.text('GCash'));
      await _tap(tester, find.widgetWithText(KsnButton, 'Continue'));

      expect(find.text('Reservation fee'), findsOneWidget);
      expect(find.text('₱50,000 · payable now'), findsOneWidget);
      expect(find.byType(Checkbox), findsOneWidget);
      expect(
        find.text(
          'I understand the reservation fee is arranged with my advisor after confirmation.',
        ),
        findsOneWidget,
      );

      await _tap(tester, find.byType(Checkbox));
      await _tap(
        tester,
        find.widgetWithText(KsnButton, 'Confirm reservation · ₱50,000'),
      );

      expect(reservations.log, ['create:KSN01:gcash']);
      expect(_uri(router).path, '/buyer/reservations/KSN-R-1');
      expect(find.text('Purchase tracker'), findsOneWidget);
      expect(find.text('STEP 1 OF 4'), findsOneWidget);
      expect(
        find.widgetWithText(KsnButton, 'Simulate advisor update'),
        findsNothing,
      );
      expect(find.widgetWithText(KsnButton, 'Advance stage'), findsNothing);
      expect(
        find.textContaining('Stages are updated by your KSN advisor'),
        findsOneWidget,
      );

      await _tap(
        tester,
        find.widgetWithText(KsnButton, 'Cancel reservation'),
      );
      expect(find.text('Cancel reservation?'), findsOneWidget);
      await _tap(tester, find.text('Yes, cancel'));
      expect(reservations.log, contains('cancel:KSN-R-1'));
      expect(find.text('This reservation was released.'), findsOneWidget);
      expect(find.text('Released'), findsWidgets);
    });

    testWidgets('reserve checkout validates details before continuing', (
      tester,
    ) async {
      final reservations = FakeReservationsRepository();
      final container = await _container(reservations: reservations);
      await _pump(tester, container, '/property/KSN01/reserve');

      final fields = find.byType(KsnTextField);
      await tester.enterText(fields.at(0), '');
      await tester.enterText(fields.at(1), 'not-an-email');
      await tester.pump();
      expect(
        find.text(
          'Enter a valid email address (for example, you@email.com).',
        ),
        findsOneWidget,
      );

      final continueButton = tester.widget<KsnButton>(
        find.widgetWithText(KsnButton, 'Continue'),
      );
      expect(continueButton.onPressed, isNull);
      expect(reservations.log, isEmpty);
    });

    testWidgets('existing active reservation blocks a second hold', (
      tester,
    ) async {
      final container = await _container(
        reservations: FakeReservationsRepository(
          reservations: [testReservation(reference: 'KSN-R-1')],
        ),
      );
      final router = await _pump(tester, container, '/property/KSN01/reserve');

      expect(
        find.text('You already have a reservation on this lot.'),
        findsOneWidget,
      );
      await _tap(
        tester,
        find.widgetWithText(KsnButton, 'View reservation'),
      );
      expect(_uri(router).path, '/buyer/reservations/KSN-R-1');
    });

    testWidgets('my reservations splits active and history and opens tracker', (
      tester,
    ) async {
      final container = await _container(
        reservations: FakeReservationsRepository(
          reservations: [
            testReservation(
              id: 'r1',
              reference: 'KSN-R-1',
              status: 'payments',
            ),
            testReservation(
              id: 'r2',
              reference: 'KSN-R-2',
              listingId: 'KSN02',
              status: 'completed',
            ),
          ],
        ),
      );
      final router = await _pump(tester, container, '/buyer/reservations');

      expect(find.text('My reservations'), findsOneWidget);
      expect(find.text('Active (1)'), findsOneWidget);
      expect(find.text('History (1)'), findsOneWidget);
      expect(find.text('Step 3 of 4 · Payments'), findsOneWidget);

      await _tap(tester, find.text('History (1)'));
      expect(find.text('KSN-R-2'), findsOneWidget);
      expect(find.text('KSN-R-1'), findsNothing);

      await _tap(tester, find.text('KSN-R-2'));
      expect(_uri(router).path, '/buyer/reservations/KSN-R-2');
      expect(find.text('Turned over'), findsOneWidget);
      expect(
        find.text('Everything is signed — congratulations on the new lot.'),
        findsOneWidget,
      );
    });
  });

  group('property details and profile integration', () {
    testWidgets('listing actions switch to management buttons for active deals', (
      tester,
    ) async {
      final container = await _container(
        offers: FakeOffersRepository([
          testOffer(reference: 'KSN-O-1', status: 'countered', counterAmount: 2600000),
        ]),
        reservations: FakeReservationsRepository(
          reservations: [testReservation(reference: 'KSN-R-1')],
        ),
      );
      final router = await _pump(tester, container, '/property/KSN01');

      expect(find.widgetWithText(KsnButton, 'View reservation'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'View your offer'), findsOneWidget);

      await _tap(
        tester,
        find.widgetWithText(KsnButton, 'View reservation'),
      );
      expect(_uri(router).path, '/buyer/reservations/KSN-R-1');

      await _tap(
        tester,
        find.widgetWithText(KsnButton, 'View parcel'),
      );
      expect(_uri(router).path, '/property/KSN01');
      await _tap(
        tester,
        find.widgetWithText(KsnButton, 'View your offer'),
      );
      expect(_uri(router).path, '/buyer/offers/KSN-O-1');
    });

    testWidgets('listing actions start offers and reservations when idle', (
      tester,
    ) async {
      final container = await _container();
      final router = await _pump(tester, container, '/property/KSN01');

      expect(find.widgetWithText(KsnButton, 'Reserve this lot'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'Make an offer'), findsOneWidget);
      await _tap(tester, find.widgetWithText(KsnButton, 'Make an offer'));
      expect(_uri(router).path, '/property/KSN01/offer');
    });

    testWidgets('profile shows offer and reservation counts and links', (
      tester,
    ) async {
      final container = await _container(
        offers: FakeOffersRepository([
          testOffer(reference: 'KSN-O-1', status: 'submitted'),
          testOffer(
            id: 'o2',
            reference: 'KSN-O-2',
            listingId: 'KSN02',
            status: 'declined',
          ),
        ]),
        reservations: FakeReservationsRepository(
          reservations: [testReservation(reference: 'KSN-R-1')],
        ),
      );
      final router = await _pump(tester, container, '/buyer/profile');

      expect(find.text('My offers'), findsOneWidget);
      expect(find.text('1 active offer'), findsOneWidget);
      expect(find.text('My reservations'), findsOneWidget);
      expect(find.text('1 active hold'), findsOneWidget);

      await _tap(tester, find.text('My offers'));
      expect(_uri(router).path, '/buyer/offers');
      expect(find.text('Your offers'), findsOneWidget);
    });
  });

  group('narrow layout', () {
    testWidgets('offer and reservation screens fit 320px at 1.3 text scale', (
      tester,
    ) async {
      final container = await _container(
        offers: FakeOffersRepository([
          testOffer(reference: 'KSN-O-1', status: 'countered', counterAmount: 2600000),
        ]),
        reservations: FakeReservationsRepository(
          reservations: [
            testReservation(
              id: 'r1',
              reference: 'KSN-R-1',
              status: 'payments',
            ),
          ],
        ),
      );
      await container.read(offersProvider.future);
      await container.read(reservationsProvider.future);

      await _pumpScreen(tester, container, const MyOffersScreen());
      expect(tester.takeException(), isNull);

      await _pumpScreen(tester, container, const MyReservationsScreen());
      expect(tester.takeException(), isNull);

      await _pumpScreen(
        tester,
        container,
        const OfferDetailScreen(reference: 'KSN-O-1'),
      );
      expect(tester.takeException(), isNull);

      await _pumpScreen(
        tester,
        container,
        const ReservationDetailScreen(reference: 'KSN-R-1'),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
