import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/data/verification_docs.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_models.dart';
import 'package:ksn_stitch_design_12_06_2026/models/negotiation.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/buyer/buyer_account.dart';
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

final _validId = VerificationDocPick(
  name: 'valid-id.png',
  bytes: Uint8List.fromList(const [
    0x89,
    0x50,
    0x4E,
    0x47,
    0x0D,
    0x0A,
    0x1A,
    0x0A,
  ]),
);

Future<ProviderContainer> _container({
  bool signedIn = true,
  FakeListingsRepository? listings,
  FakeOffersRepository? offers,
  FakeReservationsRepository? reservations,
  FakeMessagesRepository? messages,
  KycDocPicker? kycPicker,
  KsnProfile? profile,
}) async {
  final auth = FakeAuthService();
  if (signedIn) auth.restoreProfile = profile ?? testProfile();
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      listingsRepositoryProvider.overrideWithValue(
        listings ?? FakeListingsRepository([testListing()]),
      ),
      favoritesRepositoryProvider.overrideWithValue(FakeFavoritesRepository()),
      viewingsRepositoryProvider.overrideWithValue(FakeViewingsRepository()),
      messagesRepositoryProvider.overrideWithValue(
        messages ?? FakeMessagesRepository(),
      ),
      notificationsRepositoryProvider.overrideWithValue(
        FakeNotificationsRepository(),
      ),
      offersRepositoryProvider.overrideWithValue(
        offers ?? FakeOffersRepository(),
      ),
      reservationsRepositoryProvider.overrideWithValue(
        reservations ?? FakeReservationsRepository(),
      ),
      kycDocPickerProvider.overrideWithValue(kycPicker ?? () async => _validId),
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
      child: MaterialApp.router(theme: buildKsnTheme(), routerConfig: router),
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

    testWidgets(
      'make offer submits the suggested figure and waits for the advisor',
      (tester) async {
        final offers = FakeOffersRepository();
        final container = await _container(offers: offers);
        final router = await _pump(tester, container, '/property/KSN01/offer');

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
        expect(
          find.widgetWithText(KsnButton, 'Simulate seller response'),
          findsNothing,
        );
        expect(find.widgetWithText(KsnButton, 'Accept counter'), findsNothing);
        expect(
          find.widgetWithText(KsnButton, 'Withdraw this offer'),
          findsOneWidget,
        );
      },
    );

    testWidgets('accepted offer can start a reservation', (tester) async {
      final offers = FakeOffersRepository([
        testOffer(reference: 'KSN-O-1', status: 'accepted'),
      ]);
      final container = await _container(offers: offers);
      final router = await _pump(tester, container, '/buyer/offers/KSN-O-1');

      expect(find.text('Offer accepted.'), findsOneWidget);
      await _tap(tester, find.widgetWithText(KsnButton, 'Reserve this lot'));
      expect(_uri(router).path, '/property/KSN01/reserve');
      expect(find.textContaining('Lot held for you:'), findsOneWidget);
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
      expect(find.text('Enter an offer of at least ₱100,000.'), findsOneWidget);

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
      final router = await _pump(tester, container, '/buyer/offers');

      expect(find.text('Offers & counters'), findsOneWidget);
      expect(find.text('All (1)'), findsOneWidget);
      expect(find.text('Counter Received (1)'), findsOneWidget);
      expect(find.text('Pending (0)'), findsOneWidget);
      expect(find.text('Counter Received'), findsOneWidget);
      expect(find.text('Your offer'), findsOneWidget);
      expect(find.text('Seller counter'), findsOneWidget);
      expect(find.text('₱2,600,000'), findsOneWidget);
      expect(find.text('“Counter at ₱2,600,000”'), findsOneWidget);

      router.push('/buyer/offers/KSN-O-1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Offer KSN-O-1'), findsOneWidget);
      expect(find.text("ADVISOR'S COUNTER"), findsOneWidget);
      expect(find.text('YOUR NOTE TO THE ADVISOR'), findsOneWidget);
      expect(find.text('Counter at ₱2,600,000'), findsOneWidget);

      await _tap(tester, find.widgetWithText(KsnButton, 'Decline'));
      expect(offers.log, contains('respond:KSN-O-1:false'));
      expect(find.text('Declined'), findsOneWidget);
      expect(find.text('Withdraw this offer'), findsNothing);
    });

    testWidgets('buyer counter round-trip validates and sends a revision', (
      tester,
    ) async {
      final expiresAt = DateTime.now()
          .toUtc()
          .add(const Duration(hours: 47, minutes: 30))
          .toIso8601String();
      final offers = FakeOffersRepository([
        testOffer(
          status: 'countered',
          counterAmount: 2600000,
          expiresAt: expiresAt,
        ),
      ]);
      final container = await _container(offers: offers);
      await _pump(tester, container, '/buyer/offers');

      expect(find.textContaining('Expires in '), findsOneWidget);
      await _tap(tester, find.widgetWithText(KsnButton, 'Counter'));

      final field = tester.widget<KsnTextField>(
        find.byType(KsnTextField).first,
      );
      expect(field.controller?.text, '2450000');

      await tester.enterText(find.byType(KsnTextField).first, '2700000');
      await tester.pump();
      await _tap(tester, find.widgetWithText(KsnButton, 'Send counter'));
      expect(
        find.text('Enter no more than the seller’s counter of ₱2,600,000.'),
        findsOneWidget,
      );
      expect(offers.log, isEmpty);

      await tester.enterText(find.byType(KsnTextField).first, '2450000');
      await tester.pump();
      await _tap(tester, find.widgetWithText(KsnButton, 'Send counter'));
      expect(offers.log, ['counter:KSN-O-1:2450000']);
      expect(
        find.text('Sent revised offer ₱2,450,000 to your advisor'),
        findsOneWidget,
      );
      expect(find.text('Counter Sent'), findsOneWidget);
      expect(find.text('Pending (1)'), findsOneWidget);
      expect(find.text('Counter Received (0)'), findsOneWidget);
      expect(find.text('Your offer (Negotiable)'), findsOneWidget);
      expect(find.text('₱2,450,000'), findsOneWidget);
    });

    testWidgets('buyer counter failure shows the inline backend message', (
      tester,
    ) async {
      final offers = FakeOffersRepository([
        testOffer(status: 'countered', counterAmount: 2600000),
      ])..buyerCounterError = StateError('OFFER_EXPIRED');
      final container = await _container(offers: offers);
      await _pump(tester, container, '/buyer/offers');

      await _tap(tester, find.widgetWithText(KsnButton, 'Counter'));
      await _tap(tester, find.widgetWithText(KsnButton, 'Send counter'));

      expect(offers.log, ['counter:KSN-O-1:2450000']);
      expect(
        find.text(
          'This counteroffer has expired. Make a new offer to continue.',
        ),
        findsOneWidget,
      );
      expect(find.widgetWithText(KsnButton, 'Send counter'), findsOneWidget);
    });

    testWidgets('offer detail supports buyer counter revision', (tester) async {
      final offers = FakeOffersRepository([
        testOffer(status: 'countered', counterAmount: 2600000),
      ]);
      final container = await _container(offers: offers);
      await _pump(tester, container, '/buyer/offers/KSN-O-1');

      await _tap(tester, find.widgetWithText(KsnButton, 'Counter offer'));
      final field = tester.widget<KsnTextField>(
        find.byType(KsnTextField).first,
      );
      expect(field.controller?.text, '2450000');
      await tester.enterText(find.byType(KsnTextField).first, '2500000');
      await tester.pump();
      await _tap(tester, find.widgetWithText(KsnButton, 'Send counter'));

      expect(offers.log, ['counter:KSN-O-1:2500000']);
      expect(
        find.text('Sent revised offer ₱2,500,000 to your advisor'),
        findsOneWidget,
      );
      expect(find.text('Counter Sent'), findsOneWidget);
      expect(find.text('₱2,500,000'), findsWidgets);
    });

    testWidgets('expired counter hides response actions on list and detail', (
      tester,
    ) async {
      final expiredAt = DateTime.now()
          .toUtc()
          .subtract(const Duration(hours: 1))
          .toIso8601String();
      final offers = FakeOffersRepository([
        testOffer(
          status: 'countered',
          counterAmount: 2600000,
          expiresAt: expiredAt,
        ),
      ]);
      final container = await _container(offers: offers);
      final router = await _pump(tester, container, '/buyer/offers');

      expect(find.text('Counter Expired'), findsOneWidget);
      expect(find.text('Expired'), findsOneWidget);
      expect(
        find.text(
          'This counteroffer has expired. Make a new offer to continue.',
        ),
        findsOneWidget,
      );
      expect(find.widgetWithText(KsnButton, 'Accept'), findsNothing);
      expect(find.widgetWithText(KsnButton, 'Counter'), findsNothing);
      expect(find.widgetWithText(KsnButton, 'Decline'), findsNothing);

      router.push('/buyer/offers/KSN-O-1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.text(
          'This counteroffer has expired. Make a new offer to continue.',
        ),
        findsOneWidget,
      );
      expect(find.widgetWithText(KsnButton, 'Accept counter'), findsNothing);
      expect(find.widgetWithText(KsnButton, 'Counter offer'), findsNothing);
      expect(find.widgetWithText(KsnButton, 'Decline'), findsNothing);
    });

    testWidgets('accepted counter can proceed to the reservation hold', (
      tester,
    ) async {
      final offers = FakeOffersRepository([
        testOffer(status: 'countered', counterAmount: 2600000),
      ]);
      final container = await _container(offers: offers);
      final router = await _pump(tester, container, '/buyer/offers');

      await _tap(tester, find.widgetWithText(KsnButton, 'Accept'));
      expect(offers.log, ['respond:KSN-O-1:true']);
      expect(
        find.text('Counteroffer accepted! Proceed to lock ₱20k GCash hold.'),
        findsOneWidget,
      );
      expect(find.text('Accepted'), findsOneWidget);
      final proceed = find.widgetWithText(
        KsnButton,
        'Proceed to ₱20k GCash Hold',
      );
      expect(proceed, findsOneWidget);
      await _tap(tester, proceed);
      expect(_uri(router).path, '/property/KSN01/reserve');
    });

    testWidgets('pending offer links to the agent thread and lot', (
      tester,
    ) async {
      final messages = FakeMessagesRepository([
        testThread(
          id: 't1',
          listingId: 'KSN01',
          messages: [testMessage(body: 'Is this still available?')],
        ),
      ]);
      final container = await _container(
        offers: FakeOffersRepository([
          testOffer(status: 'submitted', amount: 2300000),
        ]),
        messages: messages,
      );
      final router = await _pump(tester, container, '/buyer/offers');

      expect(find.text('Awaiting Seller'), findsOneWidget);
      expect(find.text('Your offer (Negotiable)'), findsOneWidget);
      expect(find.text('₱2,300,000'), findsOneWidget);
      await _tap(tester, find.widgetWithText(KsnButton, 'Message agent'));
      expect(_uri(router).path, '/messages');
      expect(_uri(router).queryParameters['thread'], 't1');

      router.go('/buyer/offers');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await _tap(tester, find.widgetWithText(KsnButton, 'View lot'));
      expect(_uri(router).path, '/property/KSN01');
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
        find.textContaining('A reservation holds this parcel for 7 days'),
        findsOneWidget,
      );
    });

    testWidgets(
      'buyer offers and reservations redirect to login when signed out',
      (tester) async {
        for (final path in ['/buyer/offers', '/buyer/reservations']) {
          final container = await _container(signedIn: false);
          final router = await _pump(tester, container, path);
          final uri = _uri(router);
          expect(uri.path, '/auth');
          expect(uri.queryParameters['mode'], 'login');
          expect(uri.queryParameters['redirect'], path);
        }
      },
    );

    testWidgets('reserve checkout holds a lot and confirms the escrow receipt', (
      tester,
    ) async {
      final reservations = FakeReservationsRepository();
      final container = await _container(reservations: reservations);
      final router = await _pump(tester, container, '/property/KSN01/reserve');

      expect(find.text('Lot held for you: 15:00'), findsOneWidget);
      expect(find.text('KSN Escrow Hold'), findsOneWidget);
      expect(find.text('7-Day Hold'), findsOneWidget);
      expect(find.text('Refundable reservation fee'), findsOneWidget);
      expect(find.text('Platform escrow fee'), findsOneWidget);
      expect(find.text('₱0 (Free)'), findsOneWidget);
      expect(
        find.text(
          'I agree to the 7-day KSN Escrow Hold terms and 100% refundable verification policy.',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'Please attach your Gov’t ID and accept the escrow terms to proceed.',
        ),
        findsOneWidget,
      );

      KsnButton pay() => tester.widget<KsnButton>(
        find.widgetWithText(KsnButton, 'Pay ₱20,000 via GCash'),
      );
      expect(pay().onPressed, isNull);

      await _tap(tester, find.widgetWithText(KsnButton, 'Attach ID'));
      expect(find.text('valid-id.png'), findsOneWidget);
      expect(find.text('Replace'), findsOneWidget);
      expect(pay().onPressed, isNull);

      await _tap(tester, find.byType(Checkbox));
      expect(pay().onPressed, isNotNull);
      await _tap(
        tester,
        find.widgetWithText(KsnButton, 'Pay ₱20,000 via GCash'),
      );

      expect(reservations.log, ['create:KSN01:gcash']);
      expect(_uri(router).path, '/reservation-confirmed');
      expect(_uri(router).queryParameters['ref'], 'KSN-R-1');
      expect(find.text('Lot reserved for 7 days'), findsOneWidget);
      expect(find.text('Ref #KSN-R-1'), findsOneWidget);
      expect(
        find.textContaining('reservation fee is safely held in KSN Escrow'),
        findsOneWidget,
      );
      expect(find.text('Amount held'), findsOneWidget);
      expect(find.text('₱20,000 · GCash'), findsOneWidget);
      expect(find.text('Hold expires'), findsOneWidget);

      await _tap(
        tester,
        find.widgetWithText(KsnButton, 'Track My Reservation'),
      );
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

      await _tap(tester, find.widgetWithText(KsnButton, 'Cancel reservation'));
      expect(find.text('Cancel reservation?'), findsOneWidget);
      await _tap(tester, find.text('Yes, cancel'));
      expect(reservations.log, contains('cancel:KSN-R-1'));
      expect(find.text('This reservation was released.'), findsOneWidget);
      expect(find.text('Released'), findsWidgets);
    });

    testWidgets('reserve checkout handles conflict and KYC cancellation', (
      tester,
    ) async {
      final reservations = FakeReservationsRepository();
      final container = await _container(
        reservations: reservations,
        kycPicker: () async => null,
      );
      await _pump(tester, container, '/property/KSN01/reserve');

      await _tap(tester, find.widgetWithText(KsnButton, 'Attach ID'));
      expect(find.text('Attach ID'), findsOneWidget);
      expect(find.text('Required'), findsOneWidget);

      await _tap(tester, find.text('Simulate conflict'));
      expect(find.text('This lot was just reserved'), findsOneWidget);
      expect(
        find.text(
          'Another buyer completed a reservation hold seconds ago. You have not been charged.',
        ),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(KsnButton, 'Browse similar lots'),
        findsOneWidget,
      );
      final blocked = tester.widget<KsnButton>(
        find.widgetWithText(KsnButton, 'Pay ₱20,000 via GCash'),
      );
      expect(blocked.onPressed, isNull);

      await _tap(tester, find.widgetWithText(KsnButton, 'Resume checkout'));
      expect(find.text('This lot was just reserved'), findsNothing);
      expect(reservations.log, isEmpty);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('reserve checkout validates incomplete profile details', (
      tester,
    ) async {
      final reservations = FakeReservationsRepository();
      final container = await _container(
        reservations: reservations,
        profile: testProfile(phone: ''),
      );
      await _pump(tester, container, '/property/KSN01/reserve');

      expect(find.text('Reservation contact'), findsOneWidget);
      final fields = find.byType(KsnTextField);
      expect(fields, findsNWidgets(3));
      await tester.enterText(fields.at(0), '');
      await tester.enterText(fields.at(1), 'not-an-email');
      await tester.pump();
      expect(
        find.text('Enter a valid email address (for example, you@email.com).'),
        findsOneWidget,
      );

      final payButton = tester.widget<KsnButton>(
        find.widgetWithText(KsnButton, 'Pay ₱20,000 via GCash'),
      );
      expect(payButton.onPressed, isNull);
      expect(reservations.log, isEmpty);

      await tester.pumpWidget(const SizedBox());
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
      await _tap(tester, find.widgetWithText(KsnButton, 'View reservation'));
      expect(_uri(router).path, '/buyer/reservations/KSN-R-1');
    });

    testWidgets('my reservations splits active and history and opens tracker', (
      tester,
    ) async {
      final container = await _container(
        reservations: FakeReservationsRepository(
          reservations: [
            testReservation(id: 'r1', reference: 'KSN-R-1', status: 'payments'),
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
    testWidgets(
      'listing actions switch to management buttons for active deals',
      (tester) async {
        final container = await _container(
          offers: FakeOffersRepository([
            testOffer(
              reference: 'KSN-O-1',
              status: 'countered',
              counterAmount: 2600000,
            ),
          ]),
          reservations: FakeReservationsRepository(
            reservations: [testReservation(reference: 'KSN-R-1')],
          ),
        );
        final router = await _pump(tester, container, '/property/KSN01');

        expect(
          find.widgetWithText(KsnButton, 'View reservation'),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(KsnButton, 'View your offer'),
          findsOneWidget,
        );

        await _tap(tester, find.widgetWithText(KsnButton, 'View reservation'));
        expect(_uri(router).path, '/buyer/reservations/KSN-R-1');

        await _tap(tester, find.widgetWithText(KsnButton, 'View parcel'));
        expect(_uri(router).path, '/property/KSN01');
        await _tap(tester, find.widgetWithText(KsnButton, 'View your offer'));
        expect(_uri(router).path, '/buyer/offers/KSN-O-1');
      },
    );

    testWidgets('listing actions start offers and reservations when idle', (
      tester,
    ) async {
      final container = await _container();
      final router = await _pump(tester, container, '/property/KSN01');

      expect(
        find.widgetWithText(KsnButton, 'Reserve this lot'),
        findsOneWidget,
      );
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

      await tester.scrollUntilVisible(
        find.text('My reservations'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('My offers'), findsOneWidget);
      expect(find.text('1 active offer'), findsOneWidget);
      expect(find.text('My reservations'), findsOneWidget);
      expect(find.text('1 active hold'), findsOneWidget);

      await _tap(tester, find.text('My offers'));
      expect(_uri(router).path, '/buyer/offers');
      expect(find.text('Offers & counters'), findsOneWidget);
    });
  });

  group('inquiries flow', () {
    testWidgets('inquiries tabs split replies, sent notes and active offers', (
      tester,
    ) async {
      final messages = FakeMessagesRepository([
        testThread(
          id: 't1',
          listingId: 'KSN01',
          messages: [
            testMessage(
              id: 'm1',
              fromBuyer: true,
              body: 'Is this still available?',
              sentAt: '2026-12-20T01:00:00Z',
            ),
            testMessage(
              id: 'm2',
              fromBuyer: false,
              body: 'Yes, we can arrange a visit this weekend.',
              sentAt: '2026-12-21T05:00:00Z',
            ),
          ],
        ),
        testThread(
          id: 't2',
          listingId: 'KSN02',
          messages: [
            testMessage(
              id: 'm3',
              fromBuyer: true,
              body: 'Please share the survey plan.',
              sentAt: '2026-12-20T02:00:00Z',
            ),
          ],
        ),
      ]);
      final container = await _container(
        listings: FakeListingsRepository([
          testListing(),
          testListing(
            id: 'KSN02',
            slug: 'ksn02',
            title: 'Dumaguete corner lot',
          ),
        ]),
        messages: messages,
        offers: FakeOffersRepository([
          testOffer(status: 'submitted', amount: 2300000),
        ]),
      );
      final router = await _pump(tester, container, '/buyer/inquiries');

      expect(find.text('Inquiries & offers'), findsOneWidget);
      expect(find.text('3 active'), findsOneWidget);
      expect(find.text('All (3)'), findsOneWidget);
      expect(find.text('Replied (1)'), findsOneWidget);
      expect(find.text('Offers (1)'), findsOneWidget);
      expect(find.text('Agent Replied'), findsOneWidget);
      expect(find.text('Latest reply'), findsOneWidget);
      expect(
        find.text('“Yes, we can arrange a visit this weekend.”'),
        findsOneWidget,
      );
      expect(find.text('Follow up in chat'), findsOneWidget);
      expect(find.text('Offer Pending'), findsOneWidget);
      expect(find.text('Your offer (Negotiable)'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'Message agent'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'Review counter'), findsOneWidget);

      await _tap(tester, find.text('Replied (1)'));
      expect(find.text('Agent Replied'), findsOneWidget);
      expect(find.text('Offer Pending'), findsNothing);
      expect(find.text('Follow up in chat'), findsNothing);
      await _tap(tester, find.widgetWithText(KsnButton, 'Chat'));
      expect(_uri(router).path, '/messages');
      expect(_uri(router).queryParameters['thread'], 't1');

      router.go('/buyer/inquiries');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await _tap(tester, find.text('Replied (1)'));
      await _tap(tester, find.widgetWithText(KsnButton, 'Visit'));
      expect(_uri(router).path, '/property/KSN01/schedule-visit');

      router.go('/buyer/inquiries');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await _tap(tester, find.text('Replied (1)'));
      await _tap(tester, find.widgetWithText(KsnButton, 'Reserve'));
      expect(_uri(router).path, '/property/KSN01/reserve');

      router.go('/buyer/inquiries');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await _tap(tester, find.text('Offers (1)'));
      expect(find.text('Agent Replied'), findsNothing);
      expect(find.text('Offer Pending'), findsOneWidget);
      await _tap(tester, find.widgetWithText(KsnButton, 'Message agent'));
      expect(_uri(router).path, '/messages');
      expect(_uri(router).queryParameters['thread'], 't1');

      router.go('/buyer/inquiries');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await _tap(tester, find.text('Offers (1)'));
      await _tap(tester, find.widgetWithText(KsnButton, 'Review counter'));
      expect(_uri(router).path, '/buyer/offers/KSN-O-1');

      router.go('/buyer/inquiries');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await _tap(tester, find.text('All (3)'));
      await _tap(tester, find.widgetWithText(KsnButton, 'Follow up in chat'));
      expect(_uri(router).path, '/messages');
      expect(_uri(router).queryParameters['thread'], 't2');
    });
  });

  group('narrow layout', () {
    testWidgets('offer and reservation screens fit 320px at 1.3 text scale', (
      tester,
    ) async {
      final container = await _container(
        offers: FakeOffersRepository([
          testOffer(
            reference: 'KSN-O-1',
            status: 'countered',
            counterAmount: 2600000,
          ),
        ]),
        reservations: FakeReservationsRepository(
          reservations: [
            testReservation(id: 'r1', reference: 'KSN-R-1', status: 'payments'),
          ],
        ),
        messages: FakeMessagesRepository([
          testThread(
            id: 't1',
            listingId: 'KSN01',
            messages: [
              testMessage(
                id: 'm1',
                fromBuyer: false,
                body: 'Yes, we can arrange a visit this weekend.',
              ),
            ],
          ),
        ]),
      );
      await container.read(offersProvider.future);
      await container.read(reservationsProvider.future);

      await _pumpScreen(tester, container, const MyOffersScreen());
      expect(tester.takeException(), isNull);

      await _pumpScreen(tester, container, const MyInquiriesScreen());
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
