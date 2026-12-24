import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/repo_errors.dart';
import 'package:ksn_stitch_design_12_06_2026/models/negotiation.dart';
import 'package:ksn_stitch_design_12_06_2026/state/offers_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/reservations_providers.dart';

import 'support/fake_auth_service.dart';
import 'support/fake_repositories.dart';

typedef _Setup = ({
  ProviderContainer container,
  FakeAuthService auth,
  FakeOffersRepository offers,
  FakeReservationsRepository reservations,
});

Future<_Setup> _setup({
  bool signedIn = true,
  List<Offer> offers = const [],
  List<Reservation> reservations = const [],
}) async {
  final auth = FakeAuthService();
  if (signedIn) auth.restoreProfile = testProfile();
  final offersRepo = FakeOffersRepository(offers);
  final reservationsRepo = FakeReservationsRepository(
    reservations: reservations,
  );
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      offersRepositoryProvider.overrideWithValue(offersRepo),
      reservationsRepositoryProvider.overrideWithValue(reservationsRepo),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(auth.dispose);
  container.read(authProvider);
  for (var i = 0; i < 5; i++) {
    await Future<void>.microtask(() {});
  }
  return (
    container: container,
    auth: auth,
    offers: offersRepo,
    reservations: reservationsRepo,
  );
}

void main() {
  group('negotiation models', () {
    test('Offer.fromRow sorts history and defaults missing fields', () {
      final offer = Offer.fromRow({
        'id': 'o1',
        'reference': 'KSN-O-1',
        'listing_id': 'KSN01',
        'buyer_id': 'buyer-1',
        'agent_id': 'agent-1',
        'amount': '2300000',
        'terms': 'bank',
        'message': 'Ready to close quickly.',
        'buyer_name': 'Maria Santos',
        'buyer_email': 'maria@example.com',
        'buyer_phone': '+639171234567',
        'created_at': '2026-12-22T01:00:00Z',
        'offer_events': [
          {
            'id': 2,
            'at': '2026-12-22T02:00:00Z',
            'label': 'Seller countered',
            'note': 'Counter at 2600000',
          },
          {
            'id': 1,
            'at': '2026-12-22T01:00:00Z',
            'label': 'Offer submitted',
            'note': '   ',
          },
        ],
      });
      expect(offer.amount, 2300000);
      expect(offer.status, 'submitted');
      expect(offer.counterAmount, isNull);
      expect(offer.history.map((e) => e.label), [
        'Offer submitted',
        'Seller countered',
      ]);
      expect(offer.history.first.note, isNull);
      expect(offer.history.last.note, 'Counter at 2600000');
      expect(offer.isActive, isTrue);
      expect(offer.isSubmitted, isTrue);
      expect(offer.isAccepted, isFalse);
    });

    test('Reservation.fromRow parses fields and computes hold window', () {
      final row = Reservation.fromRow({
        'id': 'r1',
        'reference': 'KSN-R-1',
        'listing_id': 'KSN01',
        'buyer_id': 'buyer-1',
        'agent_id': 'agent-1',
        'fee': '50000',
        'method': 'gcash',
        'contact_name': 'Maria Santos',
        'contact_email': 'maria@example.com',
        'contact_phone': '+639171234567',
        'reserved_at': '2026-12-22T01:00:00Z',
        'hold_expires_at': '2027-01-21T01:00:00Z',
      });
      expect(row.fee, 50000);
      expect(row.method, 'gcash');
      expect(row.status, 'reserved');
      expect(row.isActive, isTrue);
      expect(row.isClosed, isFalse);
      expect(row.holdUntil, DateTime.parse('2027-01-21T01:00:00Z').toLocal());

      final fallback = Reservation.fromRow({
        'id': 'r2',
        'reference': 'KSN-R-2',
        'reserved_at': '2026-12-22T01:00:00Z',
        'status': 'cancelled',
      });
      expect(fallback.isCancelled, isTrue);
      expect(fallback.isActive, isFalse);
      expect(
        fallback.holdUntil,
        DateTime.parse('2026-12-22T01:00:00Z')
            .toLocal()
            .add(const Duration(days: 30)),
      );
    });

    test('labels, stages and money helpers match the web copy', () {
      expect(offerStatusLabel('submitted'), 'Submitted');
      expect(offerStatusLabel('countered'), 'Countered');
      expect(offerStatusLabel('accepted'), 'Accepted');
      expect(offerStatusLabel('declined'), 'Declined');
      expect(offerStatusLabel('withdrawn'), 'Withdrawn');
      expect(offerTermsLabel('cash'), 'Cash');
      expect(offerTermsLabel('bank'), 'Bank loan');
      expect(offerTermsLabel('installment'), 'Installments');

      expect(reservationStatusLabel('reserved'), 'Reserved');
      expect(reservationStatusLabel('due-diligence'), 'Verifying documents');
      expect(reservationStatusLabel('payments'), 'Down payment');
      expect(reservationStatusLabel('completed'), 'Turned over');
      expect(reservationStatusLabel('cancelled'), 'Released');
      expect(reservationMethodLabel('bank'), 'Bank transfer');
      expect(reservationMethodLabel('gcash'), 'GCash');
      expect(reservationMethodLabel('card'), 'Card');
      expect(reservationStageIndex('reserved'), 0);
      expect(reservationStageIndex('payments'), 2);
      expect(reservationStageIndex('unknown'), -1);

      expect(kReservationFee, 50000);
      expect(downPaymentFor(2500000), 250000);
      expect(downPaymentFor(1234000), 123000);
      expect(downPaymentFor(1236000), 124000);

      expect(negotiationDateLabel('2026-12-23T10:00:00'), 'Dec 23, 2026');
      expect(negotiationDateLabel('not-a-date'), 'not-a-date');
    });

    test('action errors map backend codes to buyer copy', () {
      expect(
        offerErrorMessage(StateError('OFFER_TOO_HIGH')),
        'Your offer cannot exceed 120% of the asking price.',
      );
      expect(
        offerErrorMessage(StateError('OFFER_ALREADY_ACTIVE')),
        'This parcel already has an active offer from another buyer.',
      );
      expect(
        offerErrorMessage(StateError('something exploded')),
        'Bad state: something exploded',
      );
      expect(
        offerErrorMessage(StateError('row-level security violates')),
        'Something went wrong with your offer. Please try again.',
      );
      expect(
        reservationErrorMessage(StateError('RESERVATION_ALREADY_ACTIVE')),
        'This parcel already has an active reservation.',
      );
      expect(
        reservationErrorMessage(const KsnActionException('shown as is')),
        'shown as is',
      );
    });
  });

  group('offers provider', () {
    test('signed-out users get an empty list and no fetch', () async {
      final s = await _setup(
        signedIn: false,
        offers: [testOffer()],
      );
      final items = await s.container.read(offersProvider.future);
      expect(items, isEmpty);
      expect(s.container.read(activeOffersCountProvider), 0);
      expect(s.offers.log, isEmpty);
    });

    test('loads offers and exposes active/listing helpers', () async {
      final s = await _setup(
        offers: [
          testOffer(
            id: 'o1',
            reference: 'KSN-O-1',
            listingId: 'KSN01',
            status: 'countered',
            counterAmount: 2600000,
          ),
          testOffer(
            id: 'o2',
            reference: 'KSN-O-2',
            listingId: 'KSN02',
            status: 'declined',
          ),
        ],
      );
      final items = await s.container.read(offersProvider.future);
      expect(items.length, 2);
      expect(s.container.read(activeOffersCountProvider), 1);
      expect(
        s.container.read(offerByReferenceProvider('KSN-O-2'))?.status,
        'declined',
      );
      expect(
        s.container.read(activeOfferForListingProvider('KSN01'))?.reference,
        'KSN-O-1',
      );
      expect(
        s.container.read(activeOfferForListingProvider('KSN02')),
        isNull,
      );
    });

    test('create, simulate, accept and withdraw update state', () async {
      final s = await _setup();
      await s.container.read(offersProvider.future);
      final notifier = s.container.read(offersProvider.notifier);

      final created = await notifier.create(
        listingId: 'KSN01',
        amount: 2380000,
        terms: 'bank',
        message: 'Ready to close.',
        name: 'Maria Santos',
        email: 'maria@example.com',
        phone: '+639171234567',
      );
      expect(created.status, 'submitted');
      expect(s.offers.log, ['submit:KSN01:2380000:bank']);

      final countered = await notifier.simulateReview(created.reference);
      expect(countered.status, 'countered');
      expect(countered.counterAmount, 2600000);
      expect(s.container.read(activeOffersCountProvider), 1);

      final accepted = await notifier.respond(created.reference, accept: true);
      expect(accepted.status, 'accepted');
      expect(accepted.isAccepted, isTrue);
      expect(s.container.read(activeOffersCountProvider), 0);
      expect(
        s.container.read(offerByReferenceProvider(created.reference))?.status,
        'accepted',
      );

      final second = await notifier.create(
        listingId: 'KSN02',
        amount: 1000000,
        terms: 'cash',
        message: '',
        name: 'Maria Santos',
        email: 'maria@example.com',
        phone: '+639171234567',
      );
      final withdrawn = await notifier.withdraw(second.reference);
      expect(withdrawn.status, 'withdrawn');
      expect(
        s.offers.log,
        contains('withdraw:${second.reference}'),
      );
    });

    test('maps repository failures to KsnActionException', () async {
      final s = await _setup();
      await s.container.read(offersProvider.future);
      final notifier = s.container.read(offersProvider.notifier);

      s.offers.submitError = StateError('OFFER_TOO_HIGH');
      await expectLater(
        notifier.create(
          listingId: 'KSN01',
          amount: 9999999,
          terms: 'cash',
          message: '',
          name: 'Maria Santos',
          email: 'maria@example.com',
          phone: '+639171234567',
        ),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'Your offer cannot exceed 120% of the asking price.',
          ),
        ),
      );

      s.offers.respondError = StateError('OFFER_ALREADY_ACCEPTED');
      await expectLater(
        notifier.respond('KSN-O-1', accept: true),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'This offer was already accepted and cannot be withdrawn.',
          ),
        ),
      );
    });
  });

  group('reservations provider', () {
    test('signed-out users get an empty list', () async {
      final s = await _setup(
        signedIn: false,
        reservations: [testReservation()],
      );
      expect(await s.container.read(reservationsProvider.future), isEmpty);
      expect(s.container.read(activeReservationsCountProvider), 0);
      expect(s.reservations.log, isEmpty);
    });

    test('create, advance, complete and cancel update state', () async {
      final s = await _setup(
        reservations: [
          testReservation(
            id: 'r-old',
            reference: 'KSN-R-OLD',
            listingId: 'KSN09',
            status: 'completed',
          ),
        ],
      );
      await s.container.read(reservationsProvider.future);
      final notifier = s.container.read(reservationsProvider.notifier);
      expect(s.container.read(activeReservationsCountProvider), 0);

      final created = await notifier.create(
        listingId: 'KSN01',
        method: 'gcash',
        name: 'Maria Santos',
        email: 'maria@example.com',
        phone: '+639171234567',
      );
      expect(created.status, 'reserved');
      expect(created.fee, 50000);
      expect(s.reservations.log, ['create:KSN01:gcash']);
      expect(s.container.read(activeReservationsCountProvider), 1);
      expect(
        s.container.read(activeReservationForListingProvider('KSN01'))
            ?.reference,
        created.reference,
      );

      final stage2 = await notifier.advance(created.reference);
      expect(stage2.status, 'due-diligence');
      final stage3 = await notifier.advance(created.reference);
      expect(stage3.status, 'payments');
      final stage4 = await notifier.advance(created.reference);
      expect(stage4.status, 'completed');
      expect(stage4.isClosed, isTrue);
      expect(s.container.read(activeReservationsCountProvider), 0);

      await expectLater(
        notifier.advance(created.reference),
        throwsA(isA<KsnActionException>()),
      );

      final second = await notifier.create(
        listingId: 'KSN02',
        method: 'bank',
        name: 'Maria Santos',
        email: 'maria@example.com',
        phone: '+639171234567',
      );
      final cancelled = await notifier.cancel(second.reference);
      expect(cancelled.status, 'cancelled');
      expect(cancelled.isCancelled, isTrue);
      expect(s.container.read(activeReservationsCountProvider), 0);
      expect(
        s.container.read(reservationByReferenceProvider(second.reference))
            ?.status,
        'cancelled',
      );
    });

    test('maps repository failures to KsnActionException', () async {
      final s = await _setup();
      await s.container.read(reservationsProvider.future);
      final notifier = s.container.read(reservationsProvider.notifier);

      s.reservations.createError = StateError('RESERVATION_ALREADY_ACTIVE');
      await expectLater(
        notifier.create(
          listingId: 'KSN01',
          method: 'bank',
          name: 'Maria Santos',
          email: 'maria@example.com',
          phone: '+639171234567',
        ),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'This parcel already has an active reservation.',
          ),
        ),
      );

      s.reservations.cancelError = StateError('INVALID_STATE');
      await expectLater(
        notifier.cancel('KSN-R-1'),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'This reservation can no longer be changed.',
          ),
        ),
      );
    });
  });
}
