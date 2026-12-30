import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/repo_errors.dart';
import 'package:ksn_stitch_design_12_06_2026/models/models.dart';
import 'package:ksn_stitch_design_12_06_2026/models/negotiation.dart';
import 'package:ksn_stitch_design_12_06_2026/state/agent_leads_providers.dart';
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
  bool agent = false,
  List<Offer> offers = const [],
  List<Reservation> reservations = const [],
}) async {
  final auth = FakeAuthService();
  if (signedIn) {
    auth.restoreProfile = agent
        ? testProfile(
            id: 'agent-1',
            name: 'Maya Cruz',
            email: 'agent@example.com',
            role: UserRole.agent,
            agentStatus: 'active',
          )
        : testProfile();
  }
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

    test('Offer parses counter expiry and detects buyer counter revisions', () {
      final deadline = DateTime.utc(2026, 12, 24, 12);
      final countered = Offer.fromRow({
        'id': 'o1',
        'reference': 'KSN-O-1',
        'listing_id': 'KSN01',
        'amount': '2300000',
        'status': 'countered',
        'counter_amount': '2600000',
        'expires_at': '2026-12-24T12:00:00Z',
        'offer_events': [
          {'id': 1, 'at': '2026-12-22T01:00:00Z', 'label': 'Offer submitted'},
          {
            'id': 2,
            'at': '2026-12-22T02:00:00Z',
            'label': 'Advisor countered at ₱2,600,000',
          },
        ],
      });
      expect(countered.expiresOn, deadline.toLocal());
      expect(
        countered.isExpired(
          now: deadline.toLocal().subtract(const Duration(hours: 1)),
        ),
        isFalse,
      );
      expect(
        countered.expiryLabel(
          now: deadline.toLocal().subtract(const Duration(hours: 1)),
        ),
        'Expires in 1h',
      );
      expect(countered.isExpired(now: deadline.toLocal()), isTrue);
      expect(countered.expiryLabel(now: deadline.toLocal()), 'Expired');

      final revised = Offer.fromRow({
        'id': 'o1',
        'reference': 'KSN-O-1',
        'listing_id': 'KSN01',
        'amount': '2450000',
        'status': 'submitted',
        'offer_events': [
          {'id': 1, 'at': '2026-12-22T01:00:00Z', 'label': 'Offer submitted'},
          {
            'id': 2,
            'at': '2026-12-22T02:00:00Z',
            'label': 'Advisor countered at ₱2,600,000',
          },
          {
            'id': 3,
            'at': '2026-12-22T03:00:00Z',
            'label': 'Buyer countered at ₱2450000',
          },
        ],
      });
      expect(revised.isCounterSent, isTrue);
      expect(revised.expiresAt, isNull);
      expect(revised.expiryLabel(), isNull);
      expect(countered.isCounterSent, isFalse);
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
        DateTime.parse(
          '2026-12-22T01:00:00Z',
        ).toLocal().add(const Duration(days: 7)),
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
      expect(reservationMethodLabel('bank'), 'InstaPay / Bank');
      expect(reservationMethodLabel('gcash'), 'GCash');
      expect(reservationMethodLabel('card'), 'Debit / Credit Card');
      expect(reservationStageIndex('reserved'), 0);
      expect(reservationStageIndex('payments'), 2);
      expect(reservationStageIndex('unknown'), -1);

      expect(kReservationFee, 20000);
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
        offerErrorMessage(StateError('RESERVATION_ACTIVE')),
        'This listing has an active reservation from another buyer. Resolve it before accepting or releasing this offer.',
      );
      expect(
        offerErrorMessage(StateError('AGENT_ACCESS_REQUIRED')),
        'Only active KSN advisors can respond to offers.',
      );
      expect(
        offerErrorMessage(StateError('INVALID_ACTION')),
        'That offer action is not supported.',
      );
      expect(
        offerErrorMessage(StateError('INVALID_COUNTER')),
        'Enter a counteroffer at or above the buyer’s offer and no more than 120% of the asking price.',
      );
      expect(
        offerErrorMessage(StateError('INVALID_REVISION')),
        'Enter a revised offer at or above your current offer and no more than the seller’s counter.',
      );
      expect(
        offerErrorMessage(StateError('OFFER_EXPIRED')),
        'This counteroffer has expired. Make a new offer to continue.',
      );
      expect(
        offerErrorMessage(StateError('INVALID_MESSAGE')),
        'Keep your note under 400 characters.',
      );
      expect(
        offerErrorMessage(StateError('LISTING_RESERVED')),
        'This parcel is already reserved and is not accepting new offers.',
      );
      expect(
        offerErrorMessage(StateError('LISTING_UNDER_OFFER')),
        'This parcel is already under an accepted offer.',
      );
      expect(
        offerErrorMessage(StateError('INVALID_STATE')),
        'This offer can no longer be changed.',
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
        reservationErrorMessage(StateError('AGENT_ACCESS_REQUIRED')),
        'Only active KSN advisors can manage reservations.',
      );
      expect(
        reservationErrorMessage(StateError('ADVISOR_ONLY')),
        'Only the listing’s advisor can advance a reservation.',
      );
      expect(
        reservationErrorMessage(StateError('INVALID_ACTION')),
        'That reservation action is not supported.',
      );
      expect(
        reservationErrorMessage(StateError('LISTING_RESERVED')),
        'This parcel is already reserved.',
      );
      expect(
        reservationErrorMessage(StateError('LISTING_UNDER_OFFER')),
        'This parcel is already under an accepted offer.',
      );
      expect(
        reservationErrorMessage(StateError('RESERVATION_ACTIVE')),
        'This reservation is still active.',
      );
      expect(
        reservationErrorMessage(const KsnActionException('shown as is')),
        'shown as is',
      );
    });
  });

  group('offers provider', () {
    test('signed-out users get an empty list and no fetch', () async {
      final s = await _setup(signedIn: false, offers: [testOffer()]);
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
      expect(s.container.read(activeOfferForListingProvider('KSN02')), isNull);
    });

    test('create, respond to a counter and withdraw update state', () async {
      final s = await _setup(
        offers: [
          testOffer(
            reference: 'KSN-O-1',
            status: 'countered',
            counterAmount: 2600000,
          ),
        ],
      );
      await s.container.read(offersProvider.future);
      final notifier = s.container.read(offersProvider.notifier);
      expect(s.container.read(activeOffersCountProvider), 1);

      final accepted = await notifier.respond('KSN-O-1', accept: true);
      expect(accepted.status, 'accepted');
      expect(accepted.isAccepted, isTrue);
      expect(s.container.read(activeOffersCountProvider), 0);
      expect(
        s.container.read(offerByReferenceProvider('KSN-O-1'))?.status,
        'accepted',
      );

      final created = await notifier.create(
        listingId: 'KSN02',
        amount: 2380000,
        terms: 'bank',
        message: 'Ready to close.',
        name: 'Maria Santos',
        email: 'maria@example.com',
        phone: '+639171234567',
      );
      expect(created.status, 'submitted');
      expect(s.offers.log, [
        'respond:KSN-O-1:true',
        'submit:KSN02:2380000:bank',
      ]);

      final withdrawn = await notifier.withdraw(created.reference);
      expect(withdrawn.status, 'withdrawn');
      expect(s.offers.log, contains('withdraw:${created.reference}'));
    });

    test('buyer can decline an advisor counteroffer', () async {
      final s = await _setup(
        offers: [
          testOffer(
            reference: 'KSN-O-1',
            status: 'countered',
            counterAmount: 2600000,
          ),
        ],
      );
      await s.container.read(offersProvider.future);
      final declined = await s.container
          .read(offersProvider.notifier)
          .respond('KSN-O-1', accept: false);
      expect(declined.status, 'declined');
      expect(declined.counterAmount, 2600000);
      expect(s.offers.log, ['respond:KSN-O-1:false']);
      expect(s.container.read(activeOffersCountProvider), 0);
    });

    test(
      'buyer can counter an advisor counteroffer and errors map cleanly',
      () async {
        final s = await _setup(
          offers: [
            testOffer(
              reference: 'KSN-O-1',
              status: 'countered',
              counterAmount: 2600000,
            ),
          ],
        );
        await s.container.read(offersProvider.future);
        final notifier = s.container.read(offersProvider.notifier);

        final revised = await notifier.counter('KSN-O-1', amount: 2450000);
        expect(revised.amount, 2450000);
        expect(revised.status, 'submitted');
        expect(revised.counterAmount, isNull);
        expect(revised.isCounterSent, isTrue);
        expect(revised.expiresAt, isNull);
        expect(s.offers.log, contains('counter:KSN-O-1:2450000'));
        expect(
          s.container.read(offerByReferenceProvider('KSN-O-1'))?.amount,
          2450000,
        );
        expect(s.container.read(activeOffersCountProvider), 1);

        s.offers.buyerCounterError = StateError('OFFER_EXPIRED');
        await expectLater(
          notifier.counter('KSN-O-1', amount: 2400000),
          throwsA(
            isA<KsnActionException>().having(
              (e) => e.message,
              'message',
              'This counteroffer has expired. Make a new offer to continue.',
            ),
          ),
        );
      },
    );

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

  group('agent offers provider', () {
    test('signed-out and non-agent users get an empty list', () async {
      final out = await _setup(signedIn: false, offers: [testOffer()]);
      expect(await out.container.read(agentOffersProvider.future), isEmpty);
      expect(out.offers.log, isEmpty);

      final buyer = await _setup(offers: [testOffer()]);
      expect(await buyer.container.read(agentOffersProvider.future), isEmpty);
      expect(buyer.offers.log, isEmpty);
    });

    test('loads only offers assigned to the advisor', () async {
      final s = await _setup(
        agent: true,
        offers: [
          testOffer(id: 'o1', reference: 'KSN-O-1', agentId: 'agent-1'),
          testOffer(id: 'o2', reference: 'KSN-O-2', agentId: 'agent-2'),
        ],
      );
      final items = await s.container.read(agentOffersProvider.future);
      expect(items.map((offer) => offer.reference), ['KSN-O-1']);
    });

    test('agent accepts, counters and declines offers', () async {
      final s = await _setup(
        agent: true,
        offers: [
          testOffer(id: 'o1', reference: 'KSN-O-1'),
          testOffer(id: 'o2', reference: 'KSN-O-2'),
          testOffer(id: 'o3', reference: 'KSN-O-3'),
        ],
      );
      await s.container.read(agentOffersProvider.future);
      final notifier = s.container.read(agentOffersProvider.notifier);

      final accepted = await notifier.agentRespond('KSN-O-1', 'accept');
      expect(accepted.status, 'accepted');
      expect(s.offers.log, contains('agent:KSN-O-1:accept::'));
      expect(
        s.container
            .read(agentOffersProvider)
            .valueOrNull!
            .firstWhere((offer) => offer.reference == 'KSN-O-1')
            .status,
        'accepted',
      );

      final countered = await notifier.agentRespond(
        'KSN-O-2',
        'counter',
        counterAmount: 2600000,
        note: 'Meet in the middle.',
      );
      expect(countered.status, 'countered');
      expect(countered.counterAmount, 2600000);
      expect(
        s.offers.log,
        contains('agent:KSN-O-2:counter:2600000:Meet in the middle.'),
      );
      expect(
        s.container
            .read(agentOffersProvider)
            .valueOrNull!
            .firstWhere((offer) => offer.reference == 'KSN-O-2')
            .history
            .last
            .note,
        'Meet in the middle.',
      );

      final declined = await notifier.agentRespond('KSN-O-3', 'decline');
      expect(declined.status, 'declined');
      expect(declined.history.last.label, 'Offer declined');

      final released = await notifier.agentRespond('KSN-O-1', 'decline');
      expect(released.status, 'declined');
      expect(released.history.last.label, 'Accepted offer released');
      expect(s.container.read(agentOffersProvider).valueOrNull!.length, 3);
    });

    test('agent respond requires an active advisor and maps failures', () async {
      final buyer = await _setup(offers: [testOffer(reference: 'KSN-O-1')]);
      await buyer.container.read(agentOffersProvider.future);
      await expectLater(
        buyer.container
            .read(agentOffersProvider.notifier)
            .agentRespond('KSN-O-1', 'accept'),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'Only active KSN advisors can respond to offers.',
          ),
        ),
      );
      expect(buyer.offers.log, isEmpty);

      final s = await _setup(agent: true, offers: [testOffer()]);
      await s.container.read(agentOffersProvider.future);
      final notifier = s.container.read(agentOffersProvider.notifier);

      s.offers.agentRespondError = StateError('RESERVATION_ACTIVE');
      await expectLater(
        notifier.agentRespond('KSN-O-1', 'decline'),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'This listing has an active reservation from another buyer. Resolve it before accepting or releasing this offer.',
          ),
        ),
      );

      s.offers.agentRespondError = StateError('INVALID_COUNTER');
      await expectLater(
        notifier.agentRespond('KSN-O-1', 'counter', counterAmount: 50000),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'Enter a counteroffer at or above the buyer’s offer and no more than 120% of the asking price.',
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

    test('buyer can create and cancel a reservation', () async {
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
      expect(created.fee, 20000);
      expect(s.reservations.log, ['create:KSN01:gcash']);
      expect(s.container.read(activeReservationsCountProvider), 1);
      expect(
        s.container
            .read(activeReservationForListingProvider('KSN01'))
            ?.reference,
        created.reference,
      );

      final cancelled = await notifier.cancel(created.reference);
      expect(cancelled.status, 'cancelled');
      expect(cancelled.isCancelled, isTrue);
      expect(s.container.read(activeReservationsCountProvider), 0);
      expect(
        s.container
            .read(reservationByReferenceProvider(created.reference))
            ?.status,
        'cancelled',
      );
      expect(s.reservations.log, [
        'create:KSN01:gcash',
        'cancel:${created.reference}',
      ]);

      final again = await notifier.create(
        listingId: 'KSN02',
        method: 'bank',
        name: 'Maria Santos',
        email: 'maria@example.com',
        phone: '+639171234567',
      );
      expect(again.status, 'reserved');
    });

    test(
      'buyers cannot advance or cancel through the agent workspace',
      () async {
        final s = await _setup(
          reservations: [testReservation(reference: 'KSN-R-1')],
        );
        final notifier = s.container.read(agentReservationsProvider.notifier);
        await s.container.read(agentReservationsProvider.future);
        expect(
          s.container.read(agentReservationsProvider).valueOrNull,
          isEmpty,
        );

        await expectLater(
          notifier.advance('KSN-R-1'),
          throwsA(
            isA<KsnActionException>().having(
              (e) => e.message,
              'message',
              'Only the listing’s advisor can advance a reservation.',
            ),
          ),
        );
        await expectLater(
          notifier.cancel('KSN-R-1'),
          throwsA(
            isA<KsnActionException>().having(
              (e) => e.message,
              'message',
              'Only active KSN advisors can manage reservations.',
            ),
          ),
        );
        expect(s.reservations.log, isEmpty);
      },
    );

    test(
      'agent lists, advances and cancels reservations on their listings',
      () async {
        final s = await _setup(
          agent: true,
          reservations: [
            testReservation(id: 'r1', reference: 'KSN-R-1', agentId: 'agent-1'),
            testReservation(
              id: 'r2',
              reference: 'KSN-R-2',
              listingId: 'KSN02',
              agentId: 'agent-2',
            ),
          ],
        );
        final items = await s.container.read(agentReservationsProvider.future);
        expect(items.map((reservation) => reservation.reference), ['KSN-R-1']);
        final notifier = s.container.read(agentReservationsProvider.notifier);

        final stage2 = await notifier.advance('KSN-R-1');
        expect(stage2.status, 'due-diligence');
        expect(
          s.container.read(agentReservationsProvider).valueOrNull!.first.status,
          'due-diligence',
        );
        final stage3 = await notifier.advance('KSN-R-1');
        expect(stage3.status, 'payments');
        final stage4 = await notifier.advance('KSN-R-1');
        expect(stage4.status, 'completed');
        expect(stage4.isClosed, isTrue);

        await expectLater(
          notifier.advance('KSN-R-1'),
          throwsA(isA<KsnActionException>()),
        );
        expect(s.reservations.log, [
          'advance:KSN-R-1',
          'advance:KSN-R-1',
          'advance:KSN-R-1',
          'advance:KSN-R-1',
        ]);

        final cancelled = await notifier.cancel('KSN-R-1');
        expect(cancelled.status, 'cancelled');
        expect(cancelled.isCancelled, isTrue);
        expect(s.reservations.log.last, 'cancel:KSN-R-1');
      },
    );

    test(
      'agent reservation actions require an active advisor and map failures',
      () async {
        final s = await _setup(
          agent: true,
          reservations: [testReservation(reference: 'KSN-R-1')],
        );
        await s.container.read(agentReservationsProvider.future);
        final notifier = s.container.read(agentReservationsProvider.notifier);

        s.reservations.advanceError = StateError('ADVISOR_ONLY');
        await expectLater(
          notifier.advance('KSN-R-1'),
          throwsA(
            isA<KsnActionException>().having(
              (e) => e.message,
              'message',
              'Only the listing’s advisor can advance a reservation.',
            ),
          ),
        );

        s.reservations.cancelError = StateError('INVALID_ACTION');
        await expectLater(
          notifier.cancel('KSN-R-1'),
          throwsA(
            isA<KsnActionException>().having(
              (e) => e.message,
              'message',
              'That reservation action is not supported.',
            ),
          ),
        );
      },
    );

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
