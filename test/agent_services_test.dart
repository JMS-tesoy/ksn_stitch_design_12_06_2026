import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/agent_listings_repository.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/repo_errors.dart';
import 'package:ksn_stitch_design_12_06_2026/data/schedule.dart';
import 'package:ksn_stitch_design_12_06_2026/data/verification_docs.dart';
import 'package:ksn_stitch_design_12_06_2026/models/agent_services.dart';
import 'package:ksn_stitch_design_12_06_2026/models/listing.dart';
import 'package:ksn_stitch_design_12_06_2026/models/models.dart';
import 'package:ksn_stitch_design_12_06_2026/models/negotiation.dart';
import 'package:ksn_stitch_design_12_06_2026/router/navigation.dart';
import 'package:ksn_stitch_design_12_06_2026/state/agent_leads_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/agent_listings_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/agent_services_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/visits_providers.dart';

import 'support/fake_auth_service.dart';
import 'support/fake_repositories.dart';

typedef _Setup = ({
  ProviderContainer container,
  FakeAuthService auth,
  FakeAgentListingsRepository listings,
  FakeAgentLeadsRepository leads,
  FakeAgentServicesRepository services,
});

Future<_Setup> _setup({
  bool signedIn = true,
  bool agent = true,
  List<Listing> listings = const [],
  List<AgentLead> storedLeads = const [],
  List<AgentLeadOverride> overrides = const [],
  AgentVerification? verification,
  AgentBilling? billing,
  List<AgentBillingInvoice> invoices = const [],
  List<AgentBoost> boosts = const [],
  List<AgentBoostRequest> boostRequests = const [],
  List<Viewing> viewings = const [],
  List<Offer> offers = const [],
}) async {
  final auth = FakeAuthService();
  if (signedIn) {
    auth.restoreProfile = testProfile(
      id: agent ? 'agent-1' : 'buyer-1',
      role: agent ? UserRole.agent : UserRole.buyer,
      agentStatus: agent ? 'active' : 'none',
    );
  }
  final listingsRepo = FakeAgentListingsRepository(listings);
  final leadsRepo = FakeAgentLeadsRepository(
    stored: storedLeads,
    overrides: overrides,
  );
  final servicesRepo = FakeAgentServicesRepository(
    verification: verification,
    billing: billing,
    invoices: invoices,
    boosts: boosts,
    boostRequests: boostRequests,
  );
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      listingsRepositoryProvider.overrideWithValue(
        FakeListingsRepository(listings),
      ),
      favoritesRepositoryProvider.overrideWithValue(FakeFavoritesRepository()),
      viewingsRepositoryProvider.overrideWithValue(
        FakeViewingsRepository(viewings: viewings),
      ),
      messagesRepositoryProvider.overrideWithValue(FakeMessagesRepository()),
      notificationsRepositoryProvider.overrideWithValue(
        FakeNotificationsRepository(),
      ),
      offersRepositoryProvider.overrideWithValue(FakeOffersRepository(offers)),
      reservationsRepositoryProvider.overrideWithValue(
        FakeReservationsRepository(),
      ),
      agentListingsRepositoryProvider.overrideWithValue(listingsRepo),
      agentLeadsRepositoryProvider.overrideWithValue(leadsRepo),
      agentServicesRepositoryProvider.overrideWithValue(servicesRepo),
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
    listings: listingsRepo,
    leads: leadsRepo,
    services: servicesRepo,
  );
}

void main() {
  group('agent lead models', () {
    test('AgentLead.fromRow parses fields and defaults', () {
      final lead = AgentLead.fromRow({
        'id': 'lead-1',
        'name': 'Paolo Benitez',
        'email': 'paolo@example.com',
        'phone': '+639171234567',
        'listing_id': 'KSN01',
        'created_at': '2026-12-22T01:00:00Z',
        'updated_at': '2026-12-23T02:00:00Z',
        'reference': 'KSN-L-1',
      });
      expect(lead.source, 'direct');
      expect(lead.status, 'new');
      expect(lead.nextStatus, 'contacted');
      expect(lead.canAdvance, isTrue);
      expect(lead.lastTouchAt, '2026-12-23T02:00:00Z');

      final fresh = AgentLead.fromRow({
        'id': 'lead-2',
        'status': 'closed',
        'created_at': '2026-12-22T01:00:00Z',
        'updated_at': '2026-12-22T01:00:00Z',
      });
      expect(fresh.lastTouchAt, isNull);
      expect(fresh.nextStatus, isNull);
      expect(fresh.canAdvance, isFalse);
      expect(leadStatusLabel('qualified'), 'Qualified');
      expect(leadStatusLabel('unknown'), 'unknown');
      expect(leadSourceLabel('offer'), 'Offer');
      expect(leadSourceLabel('other'), 'other');
    });

    test('viewings and offers derive leads with web copy', () {
      final requested = leadFromViewing(
        testViewing(id: 'v1', reference: 'KSN-V-1', status: 'requested'),
      );
      expect(requested.id, 'lead-v1');
      expect(requested.source, 'viewing');
      expect(requested.status, 'new');
      expect(requested.reference, 'KSN-V-1');
      expect(requested.note, startsWith('Requested a walk-through on '));

      final confirmed = leadFromViewing(
        testViewing(
          id: 'v2',
          status: 'confirmed',
          note: 'Bring the survey plan.',
        ),
      );
      expect(confirmed.status, 'contacted');
      expect(confirmed.note, 'Bring the survey plan.');

      final completed = leadFromViewing(
        testViewing(id: 'v3', status: 'completed'),
      );
      expect(completed.status, 'qualified');

      final submitted = leadFromOffer(
        testOffer(id: 'o1', reference: 'KSN-O-1', amount: 2300000),
      );
      expect(submitted.id, 'lead-o1');
      expect(submitted.source, 'offer');
      expect(submitted.status, 'new');
      expect(submitted.note, contains('\u20b12,300,000'));

      final countered = leadFromOffer(
        testOffer(status: 'countered', counterAmount: 2600000),
      );
      expect(countered.status, 'new');
      expect(countered.note, contains('advisor countered at \u20b12,600,000'));

      final accepted = leadFromOffer(testOffer(status: 'accepted'));
      expect(accepted.status, 'qualified');
      expect(accepted.note, contains('Offer accepted'));

      final declined = leadFromOffer(testOffer(status: 'declined'));
      expect(declined.status, 'closed');
      expect(declined.note, contains('declined'));
    });

    test(
      'derive skips cancelled viewings, withdrawn offers and other agents',
      () {
        final derived = deriveAgentLeads(
          userId: 'agent-1',
          viewings: [
            testViewing(id: 'v1', listingId: 'KSN01'),
            testViewing(id: 'v2', listingId: 'KSN01', status: 'cancelled'),
            Viewing(
              id: 'v3',
              reference: 'KSN-V-3',
              listingId: 'KSN01',
              buyerId: 'buyer-2',
              agentId: 'agent-2',
              dateKey: '2027-01-06',
              time: '09:00',
              status: 'requested',
              contactName: 'Other Buyer',
              contactEmail: 'other@example.com',
              contactPhone: '+639171234567',
              note: '',
              createdAt: '2026-12-20T01:00:00Z',
            ),
          ],
          offers: [
            testOffer(id: 'o1', listingId: 'KSN01'),
            testOffer(id: 'o2', listingId: 'KSN02', status: 'withdrawn'),
            testOffer(id: 'o3', listingId: 'KSN03', agentId: 'agent-2'),
          ],
        );
        expect(derived.map((lead) => lead.id), ['lead-v1', 'lead-o1']);
      },
    );

    test('merge applies overrides forward only and counts stages', () {
      final stored = [
        testAgentLead(id: 's1', status: 'new'),
        testAgentLead(id: 's2', status: 'qualified'),
      ];
      final derived = [
        testAgentLead(
          id: 'lead-o1',
          status: 'new',
          reference: 'KSN-O-1',
          source: 'offer',
        ),
      ];
      final merged = mergeLeads(
        stored: stored,
        derived: derived,
        overrides: {
          's1': AgentLeadOverride(
            leadKey: 's1',
            status: 'closed',
            lastTouchAt: '2026-12-23T05:00:00Z',
          ),
          's2': AgentLeadOverride(
            leadKey: 's2',
            status: 'contacted',
            lastTouchAt: '2026-12-23T05:00:00Z',
          ),
          'lead-o1': AgentLeadOverride(
            leadKey: 'lead-o1',
            status: 'contacted',
            lastTouchAt: '2026-12-23T05:00:00Z',
          ),
        },
      );
      expect(merged.firstWhere((l) => l.id == 's1').status, 'closed');
      expect(merged.firstWhere((l) => l.id == 's1').lastTouchAt, isNotNull);
      expect(merged.firstWhere((l) => l.id == 's2').status, 'qualified');
      expect(merged.last.status, 'contacted');

      final counts = leadStatusCounts(merged);
      expect(counts, {'new': 0, 'contacted': 1, 'qualified': 1, 'closed': 1});

      final override = AgentLeadOverride.fromRow({
        'lead_key': 'lead-o1',
        'status': 'qualified',
        'last_touch_at': '2026-12-23T05:00:00Z',
      });
      expect(override.leadKey, 'lead-o1');
      expect(AgentLeadOverride.fromRow({}).status, 'new');
    });

    test('lead status flow stays aligned', () {
      expect(kLeadStatusFlow.keys, ['new', 'contacted', 'qualified', 'closed']);
      expect(kLeadStatusFlow['closed'], isNull);
    });
  });

  group('verification, billing and boost models', () {
    test('verification defaults, parsing and metadata', () {
      final initial = AgentVerification.initial();
      expect(initial.status, 'action_required');
      expect(initial.attached('identity'), isFalse);
      expect(
        kVerificationDocs.every((doc) => initial.attached(doc.id)),
        isFalse,
      );

      final row = AgentVerification.fromRow({
        'status': 'in_review',
        'doc_identity': true,
        'doc_license': 'true',
        'doc_authority': true,
        'submitted_at': '2026-12-23T06:00:00Z',
        'reviewed_at': '  ',
      });
      expect(row.attached('identity'), isTrue);
      expect(row.attached('license'), isFalse);
      expect(row.attached('authority'), isTrue);
      expect(row.submittedAt, '2026-12-23T06:00:00Z');
      expect(row.reviewedAt, isNull);

      expect(
        kVerificationStatusMeta['action_required']!.label,
        'Action needed',
      );
      expect(kVerificationStatusMeta['in_review']!.label, 'In review');
      expect(kVerificationStatusMeta['verified']!.label, 'Verified');

      final withDocs = AgentVerification.fromRow(
        {
          'status': 'action_required',
          'doc_identity': true,
          'doc_license': false,
          'doc_authority': false,
          'review_note': '  Upload a clearer ID photo.  ',
        },
        docs: const [
          {
            'doc': 'identity',
            'storage_path': 'agent-1/11111111-1111-4111-8111-111111111111.jpg',
            'original_name': 'passport.jpg',
            'uploaded_at': '2026-12-23T06:00:00Z',
          },
          {
            'doc': 'license',
            'storage_path': '',
            'original_name': 'ignored.pdf',
          },
        ],
      );
      expect(withDocs.hasFile('identity'), isTrue);
      expect(withDocs.hasFile('license'), isFalse);
      expect(withDocs.fileFor('identity')?.name, 'passport.jpg');
      expect(
        withDocs.fileFor('identity')?.path,
        'agent-1/11111111-1111-4111-8111-111111111111.jpg',
      );
      expect(withDocs.reviewNote, 'Upload a clearer ID photo.');

      final fallback = AgentVerificationFile.fromRow({
        'storage_path': 'agent-1/x.pdf',
        'original_name': '   ',
      });
      expect(fallback.name, 'Uploaded document');
      expect(fallback.uploadedAt, isNull);
    });

    test('verification document sniffing and validation', () {
      ({String mime, String extension})? sniff(List<int> bytes) =>
          detectVerificationDocMime(Uint8List.fromList(bytes));

      expect(sniff([0xFF, 0xD8, 0xFF, 0xE0])?.mime, 'image/jpeg');
      expect(sniff([0xFF, 0xD8, 0xFF, 0xE0])?.extension, 'jpg');
      expect(
        sniff([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])?.mime,
        'image/png',
      );
      expect(
        sniff([
          0x52, 0x49, 0x46, 0x46, 0x10, 0x00, 0x00, 0x00, 0x57, 0x45, 0x42,
          0x50,
        ])?.mime,
        'image/webp',
      );
      expect(sniff([0x25, 0x50, 0x44, 0x46, 0x2D])?.mime, 'application/pdf');
      expect(sniff([0x25, 0x50, 0x44, 0x46, 0x2D])?.extension, 'pdf');
      expect(sniff([0x00, 0x01, 0x02]), isNull);

      expect(
        verificationDocPickError(
          VerificationDocPick(bytes: Uint8List(0), name: 'empty.pdf'),
        ),
        'That file is empty. Choose a JPEG, PNG, WebP, or PDF document.',
      );
      expect(
        verificationDocPickError(
          VerificationDocPick(
            bytes: Uint8List(kVerificationDocMaxBytes + 1)..[0] = 0x25,
            name: 'huge.pdf',
          ),
        ),
        'That file is larger than 5 MB. Choose a smaller document.',
      );
      expect(
        verificationDocPickError(
          VerificationDocPick(
            bytes: Uint8List.fromList(const [0x00, 0x01]),
            name: 'notes.txt',
          ),
        ),
        'Choose a JPEG, PNG, WebP, or PDF document.',
      );
      expect(
        verificationDocPickError(
          VerificationDocPick(
            bytes: Uint8List.fromList(const [0x25, 0x50, 0x44, 0x46]),
            name: 'authority.pdf',
          ),
        ),
        isNull,
      );

      const owner = '11111111-1111-4111-8111-111111111111';
      final path = newVerificationDocPath(owner.toUpperCase(), 'pdf');
      expect(path, startsWith('$owner/'));
      expect(path, endsWith('.pdf'));
      expect(isOwnVerificationDocPath(path, owner), isTrue);
      expect(
        isOwnVerificationDocPath(
          path,
          '22222222-2222-4222-8222-222222222222',
        ),
        isFalse,
      );
      expect(
        isOwnVerificationDocPath('$owner/not-a-uuid.pdf', owner),
        isFalse,
      );
    });

    test('billing plans price monthly and annual (10 months)', () {
      final starter = planById('starter');
      final pro = planById('pro');
      expect(starter.name, 'Free');
      expect(starter.priceMonthly, 0);
      expect(starter.listingLimit, 3);
      expect(pro.name, 'Pro');
      expect(pro.priceMonthly, 499);
      expect(pro.isUnlimited, isTrue);
      expect(pro.allowsLiveCount(99), isTrue);
      expect(starter.allowsLiveCount(3), isTrue);
      expect(starter.allowsLiveCount(4), isFalse);
      expect(planPrice(pro, 'monthly'), 499);
      expect(planPrice(pro, 'annual'), 4990);
      expect(planPrice(starter, 'annual'), 0);
      expect(planById('missing').id, 'starter');
      expect(planById('brokerage').id, 'starter');
      expect(kBillingPlans.map((p) => p.id), ['starter', 'pro']);
      expect(billingCycleLabel('monthly'), 'Monthly');
      expect(billingCycleLabel('annual'), 'Annual');
      expect(paymentMethodLabel('gcash'), 'GCash');
      expect(paymentMethodLabel('card'), 'Card');
      expect(paymentMethodLabel('bank'), 'Bank transfer');
      expect(paymentMethodLabel('crypto'), 'Payment method');
    });

    test(
      'SavedPaymentMethod masks the reference and billing parses nullable payment fields',
      () {
        final method = SavedPaymentMethod.fromBilling(
          testBilling(
            paymentKind: 'gcash',
            paymentDetail: 'GCash 0917 123 0142',
          ),
        );
        expect(method, isNotNull);
        expect(method!.id, 'pm-gcash-0142');
        expect(method.label, 'GCash');
        expect(method.detail, 'GCash 0917 123 0142');

        expect(
          SavedPaymentMethod.fromBilling(testBilling(paymentDetail: '')),
          isNull,
        );
        expect(
          SavedPaymentMethod.fromBilling(
            testBilling(paymentKind: null, paymentDetail: null),
          ),
          isNull,
        );

        final defaults = AgentBilling.fromRow({});
        expect(defaults.planId, 'starter');
        expect(defaults.cycle, 'monthly');
        expect(defaults.paymentKind, isNull);
        expect(defaults.paymentDetail, isNull);

        final parsed = AgentBilling.fromRow({
          'plan_id': 'brokerage',
          'billing_cycle': 'annual',
          'renewal_on': '2027-01-23',
          'payment_kind': 'bank',
          'payment_detail': '•••• 8888',
        });
        expect(parsed.planId, 'brokerage');
        expect(parsed.cycle, 'annual');
        expect(parsed.paymentKind, 'bank');
        expect(parsed.paymentDetail, '•••• 8888');
      },
    );

    test('invoices, boosts, boost requests and packages parse and classify', () {
      final due = AgentBillingInvoice.fromRow({
        'id': 'INV-1',
        'issued_at': '2026-12-20T00:00:00Z',
        'description': 'Pro plan',
        'amount': '1499',
      });
      expect(due.amount, 1499);
      expect(due.status, 'due');
      expect(due.isPaid, isFalse);
      expect(due.paidAt, isNull);
      expect(due.awaitingVerification, isFalse);
      expect(due.paymentReference, isNull);
      expect(due.submittedAt, isNull);

      final awaiting = AgentBillingInvoice.fromRow({
        'id': 'INV-3',
        'amount': 1499,
        'status': 'due',
        'payment_reference': '  GCASH-7788  ',
        'submitted_at': '2026-12-22T00:00:00Z',
        'plan_id': 'pro',
        'billing_cycle': 'monthly',
      });
      expect(awaiting.isPaid, isFalse);
      expect(awaiting.awaitingVerification, isTrue);
      expect(awaiting.paymentReference, 'GCASH-7788');
      expect(awaiting.submittedAt, '2026-12-22T00:00:00Z');
      expect(awaiting.planId, 'pro');
      expect(awaiting.billingCycle, 'monthly');

      final paid = AgentBillingInvoice.fromRow({
        'id': 'INV-2',
        'amount': 2499,
        'status': 'paid',
        'paid_at': '2026-12-21T00:00:00Z',
        'payment_reference': 'REF-2499',
        'submitted_at': '2026-12-20T00:00:00Z',
      });
      expect(paid.amount, 2499);
      expect(paid.isPaid, isTrue);
      expect(paid.paidAt, '2026-12-21T00:00:00Z');
      expect(paid.awaitingVerification, isFalse);

      final boost = AgentBoost.fromRow({
        'id': 'BST-1',
        'listing_id': 'KSN01',
        'expires_at': '2026-12-30',
      });
      expect(boost.packageId, 'spotlight');
      expect(boost.status, 'active');
      expect(boost.isActive, isTrue);
      expect(AgentBoost.fromRow({'status': 'ended'}).isActive, isFalse);

      final request = AgentBoostRequest.fromRow({
        'id': 'BR-1',
        'listing_id': 'KSN01',
        'package_id': 'top',
        'status': 'awaiting_verification',
        'payment_reference': ' REF-2499 ',
        'submitted_at': '2026-12-23T01:00:00Z',
        'created_at': '2026-12-22T01:00:00Z',
      });
      expect(request.amount, 990);
      expect(request.status, 'awaiting_verification');
      expect(request.isAwaitingVerification, isTrue);
      expect(request.isOpen, isTrue);
      expect(request.paymentReference, 'REF-2499');
      expect(request.submittedAt, '2026-12-23T01:00:00Z');
      expect(request.createdAt, '2026-12-22T01:00:00Z');

      final freshRequest = AgentBoostRequest.fromRow({'id': 'BR-2'});
      expect(freshRequest.status, 'pending_payment');
      expect(freshRequest.packageId, 'spotlight');
      expect(freshRequest.amount, 299);
      expect(freshRequest.isPendingPayment, isTrue);
      expect(
        AgentBoostRequest.fromRow({'status': 'cancelled'}).isClosed,
        isTrue,
      );
      expect(boostRequestStatusLabel('pending_payment'), 'Payment needed');
      expect(boostRequestStatusLabel('approved'), 'Approved');

      expect(boostPackageById('spotlight').days, 7);
      expect(boostPackageById('spotlight').name, '7-Day Spotlight');
      expect(boostPackageById('spotlight').price, 299);
      expect(boostPackageById('featured').days, 14);
      expect(boostPackageById('featured').name, '14-Day Featured');
      expect(boostPackageById('featured').price, 549);
      expect(boostPackageById('featured').badge, 'Popular');
      expect(boostPackageById('top').days, 30);
      expect(boostPackageById('top').name, '30-Day Negros Wide');
      expect(boostPackageById('top').price, 990);
      expect(boostPackageById('unknown').id, 'spotlight');
      expect(kBoostPackages.map((p) => p.id), ['spotlight', 'featured', 'top']);
      expect(kBoostPaymentOptions.map((o) => o.value), ['gcash', 'maya', 'card']);
      expect(boostPaymentLabel('maya'), 'Maya');
      expect(boostPaymentLabel('unknown'), 'GCash');
    });

    test('AgentServicesState derives counts and active boosts', () {
      final state = AgentServicesState.initial();
      expect(state.plan.id, 'starter');
      expect(state.planId, 'starter');
      expect(state.cycle, 'monthly');
      expect(state.paymentMethod, isNull);
      expect(state.boostRequests, isEmpty);
      expect(state.missingDocCount, 3);
      expect(state.activeBoostCount, 0);
      expect(state.dueInvoiceCount, 0);
      expect(state.awaitingInvoiceCount, 0);

      final next = state.copyWith(
        verification: testVerification(
          documents: const {
            'identity': true,
            'license': true,
            'authority': false,
          },
          files: testVerificationFiles(const ['identity', 'license']),
        ),
        boosts: [
          testBoost(id: 'BST-2001', listingId: 'KSN01', status: 'active'),
          testBoost(id: 'BST-2002', listingId: 'KSN02', status: 'ended'),
          testBoost(id: 'BST-2003', listingId: 'KSN03', status: 'active'),
        ],
        boostRequests: [
          testBoostRequest(id: 'BR-1', listingId: 'KSN04'),
          testBoostRequest(id: 'BR-2', listingId: 'KSN05', status: 'cancelled'),
          testBoostRequest(
            id: 'BR-3',
            listingId: 'KSN06',
            status: 'awaiting_verification',
            paymentReference: 'REF-1',
            submittedAt: '2026-12-23T00:00:00Z',
          ),
        ],
        invoices: [
          testInvoice(id: 'INV-1', status: 'due'),
          testInvoice(id: 'INV-2', status: 'paid', paidAt: '2026-12-21'),
          testInvoice(
            id: 'INV-3',
            status: 'due',
            paymentReference: 'REF-3',
            submittedAt: '2026-12-22T00:00:00Z',
          ),
        ],
      );
      expect(next.missingDocCount, 1);
      expect(next.activeBoostCount, 2);
      expect(next.boostedListingIds, {'KSN01', 'KSN03'});
      expect(next.isListingBoosted('KSN01'), isTrue);
      expect(next.isListingBoosted('KSN02'), isFalse);
      expect(next.activeBoostFor('KSN03')?.id, 'BST-2003');
      expect(next.activeBoostFor('KSN02'), isNull);
      expect(next.dueInvoiceCount, 1);
      expect(next.awaitingInvoiceCount, 1);
      expect(next.openBoostRequestCount, 2);
      expect(next.openBoostRequestFor('KSN04')?.id, 'BR-1');
      expect(next.openBoostRequestFor('KSN05'), isNull);
      expect(next.copyWith(paymentMethod: null).paymentMethod, isNull);
    });
  });

  group('agent error mapping, dates and notification routing', () {
    test('agent error codes map to readable copy', () {
      expect(
        agentListingErrorMessage(StateError('INVALID_PRICE')),
        'Enter an asking price of at least ₱500,000.',
      );
      expect(
        agentListingErrorMessage(StateError('INVALID_STATUS_TRANSITION')),
        'That status change is not allowed.',
      );
      expect(
        agentListingErrorMessage(StateError('LISTING_CREATE_CONFLICT')),
        'We could not create your listing because of a title conflict. Please try again.',
      );
      expect(
        agentListingErrorMessage(StateError('something odd')),
        'Bad state: something odd',
      );
      expect(
        agentListingErrorMessage(StateError('row-level security violates')),
        'Something went wrong with your listing. Please try again.',
      );
      expect(
        leadErrorMessage(StateError('LEAD_STATUS_REGRESSION')),
        'Leads move forward only — choose a later stage.',
      );
      expect(
        agentServicesErrorMessage(StateError('VERIFICATION_INCOMPLETE')),
        'Upload all three documents before submitting for review.',
      );
      expect(
        agentServicesErrorMessage(const KsnActionException('shown as is')),
        'shown as is',
      );
      expect(
        agentServicesErrorMessage(StateError('row-level security violates')),
        'Something went wrong with agent services. Please try again.',
      );
      expect(
        agentServicesErrorMessage(StateError('BOOST_REQUEST_OPEN')),
        'This listing already has a payment request awaiting confirmation. Complete or cancel it first.',
      );
      expect(
        agentServicesErrorMessage(StateError('INVALID_RESPONSE')),
        'Choose whether to approve or reject.',
      );
      expect(
        agentServicesErrorMessage(StateError('ADMIN_REQUIRED')),
        'Only KSN admins can review this.',
      );
      expect(
        agentServicesErrorMessage(StateError('INVALID_REFERENCE')),
        'Enter a payment reference between 4 and 64 characters.',
      );
    });

    test('formatShortDate handles dates, timestamps and blanks', () {
      expect(formatShortDate('2026-12-24'), 'Dec 24, 2026');
      expect(formatShortDate('2026-12-24T10:00:00Z'), 'Dec 24, 2026');
      expect(formatShortDate('  '), '—');
      expect(formatShortDate(null), '—');
      expect(formatShortDate('not-a-date'), 'not-a-date');
    });

    test('notificationRoute maps web hrefs onto Flutter routes', () {
      expect(notificationRoute('/offers/KSN-O-1'), '/buyer/offers/KSN-O-1');
      expect(notificationRoute('/offers'), '/buyer/offers');
      expect(
        notificationRoute('/reservations/KSN-R-1'),
        '/buyer/reservations/KSN-R-1',
      );
      expect(notificationRoute('/reservations'), '/buyer/reservations');
      expect(notificationRoute('/visits'), '/profile/visits');
      expect(notificationRoute('/messages'), '/messages');
      expect(notificationRoute('/messages?thread=t1'), '/messages?thread=t1');
      expect(
        notificationRoute('/agent/messages?thread=t1'),
        '/agent/inbox?thread=t1',
      );
      expect(notificationRoute('/agent/inbox'), '/agent/inbox');
      expect(
        notificationRoute('/agent/inbox?thread=t1'),
        '/agent/inbox?thread=t1',
      );
      expect(notificationRoute('/agent/leads'), '/agent/leads');
      expect(notificationRoute('/agent/dashboard'), '/agent/dashboard');
      expect(notificationRoute('/agent'), '/agent/dashboard');
      expect(notificationRoute('/agent/verification'), '/agent/verification');
      expect(notificationRoute('/agent/listings'), '/agent/listings');
      expect(notificationRoute('/agent/billing'), '/agent/billing');
      expect(notificationRoute('/agent/profile'), '/agent/profile');
      expect(notificationRoute('/become-agent'), '/become-agent');
      expect(notificationRoute('/agent/visits'), '/agent/visits');
      expect(notificationRoute('/agent/offers'), '/agent/offers');
      expect(
        notificationRoute('/agent/reservations'),
        '/agent/reservations',
      );
      expect(notificationRoute('/agent/leads/'), '/agent/leads');
    });

    test('notificationRoute ignores foreign or unknown targets', () {
      expect(notificationRoute(null), isNull);
      expect(notificationRoute(''), isNull);
      expect(notificationRoute('https://evil.example/agent/leads'), isNull);
      expect(notificationRoute('//evil.example/agent/leads'), isNull);
      expect(notificationRoute('javascript:alert(1)'), isNull);
      expect(notificationRoute('/become-agent/extra'), isNull);
      expect(notificationRoute('/listings/KSN01'), isNull);
      expect(notificationRoute('/agent/leads/extra'), isNull);
      expect(notificationRoute('/agent/visits/extra'), isNull);
      expect(notificationRoute('/agent/offers/extra'), isNull);
      expect(notificationRoute('/agent/reservations/extra'), isNull);
      expect(notificationRoute('/offers/a/b'), isNull);
      expect(notificationRoute('/'), isNull);
    });
  });

  group('agent listings provider', () {
    test('signed-out or non-agent users get an empty list', () async {
      final out = await _setup(signedIn: false, listings: [testListing()]);
      expect(await out.container.read(agentListingsProvider.future), isEmpty);
      expect(out.listings.log, isEmpty);

      final buyer = await _setup(agent: false, listings: [testListing()]);
      expect(await buyer.container.read(agentListingsProvider.future), isEmpty);
      expect(buyer.container.read(liveAgentListingsCountProvider), 0);
    });

    test('loads listings and exposes live counts', () async {
      final s = await _setup(
        listings: [
          testListing(id: 'KSN01', status: 'active'),
          testListing(id: 'KSN02', status: 'draft'),
          testListing(id: 'KSN03', status: 'paused'),
        ],
      );
      final items = await s.container.read(agentListingsProvider.future);
      expect(items.length, 3);
      expect(s.container.read(liveAgentListingsCountProvider), 1);
      expect(s.container.read(liveAgentListingsProvider).first.id, 'KSN01');
      expect(
        s.container.read(agentListingByIdProvider('KSN02'))?.status,
        'draft',
      );
      expect(s.container.read(agentListingByIdProvider('missing')), isNull);
    });

    test('create, update, status changes and remove mutate state', () async {
      final s = await _setup();
      await s.container.read(agentListingsProvider.future);
      final notifier = s.container.read(agentListingsProvider.notifier);
      final input = AgentListingInput(
        title: 'Sunrise Ridge Estate Lot',
        city: 'Dumaguete City',
        barangay: 'Alangilan',
        propertyType: 'Residential Lot',
        price: 4200000,
        areaSqm: 1050,
        description: 'Quiet corner lot.',
        titleStatus: 'Clean title · TCT',
        image: 'https://example.test/cover.jpg',
      );

      final draft = await notifier.create(input, status: 'draft');
      expect(draft.status, 'draft');
      expect(s.listings.log, ['create:Sunrise Ridge Estate Lot:draft']);
      expect(s.container.read(liveAgentListingsCountProvider), 0);

      final published = await notifier.setStatus(draft.id, 'active');
      expect(published.status, 'active');
      expect(s.container.read(liveAgentListingsCountProvider), 1);

      final renamed = await notifier.updateListing(
        draft.id,
        AgentListingInput(
          title: 'Sunrise Ridge Corner Lot',
          city: input.city,
          barangay: input.barangay,
          propertyType: input.propertyType,
          price: input.price,
          areaSqm: input.areaSqm,
          description: input.description,
          titleStatus: input.titleStatus,
          image: input.image,
        ),
      );
      expect(renamed.title, 'Sunrise Ridge Corner Lot');
      expect(
        s.container.read(agentListingByIdProvider(draft.id))?.title,
        'Sunrise Ridge Corner Lot',
      );

      await notifier.remove(draft.id);
      expect(s.listings.log.last, 'remove:${draft.id}');
      expect(s.container.read(agentListingsProvider).valueOrNull, isEmpty);
    });

    test('maps repository failures to KsnActionException', () async {
      final s = await _setup(listings: [testListing()]);
      await s.container.read(agentListingsProvider.future);
      final notifier = s.container.read(agentListingsProvider.notifier);
      final input = AgentListingInput(
        title: 'Sunrise Ridge Estate Lot',
        city: 'Dumaguete City',
        barangay: 'Alangilan',
        propertyType: 'Residential Lot',
        price: 4200000,
        areaSqm: 1050,
        description: '',
        titleStatus: 'Clean title · TCT',
        image: 'https://example.test/cover.jpg',
      );

      s.listings.createError = StateError('INVALID_PRICE');
      await expectLater(
        notifier.create(input),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'Enter an asking price of at least ₱500,000.',
          ),
        ),
      );

      s.listings.statusError = StateError('INVALID_STATUS_TRANSITION');
      await expectLater(
        notifier.setStatus('KSN01', 'sold'),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'That status change is not allowed.',
          ),
        ),
      );

      s.listings.removeError = StateError('LISTING_NOT_DRAFT');
      await expectLater(
        notifier.remove('KSN01'),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'Only drafts can be deleted. Pause or mark the listing sold instead.',
          ),
        ),
      );
      expect(s.listings.listings.length, 1);
    });
  });

  group('agent leads provider', () {
    test('signed-out users get an empty inbox', () async {
      final s = await _setup(signedIn: false, storedLeads: [testAgentLead()]);
      expect(
        (await s.container.read(agentLeadsStoreProvider.future)).stored,
        isEmpty,
      );
      expect(s.container.read(agentLeadsProvider), isEmpty);
      expect(s.leads.log, isEmpty);
    });

    test(
      'merges stored and derived leads with forward-only overrides',
      () async {
        final s = await _setup(
          storedLeads: [
            testAgentLead(id: '11111111-1111-4111-8111-111111111111'),
          ],
          overrides: [
            AgentLeadOverride(
              leadKey: 'lead-v1',
              status: 'qualified',
              lastTouchAt: '2026-12-23T05:00:00Z',
            ),
          ],
          viewings: [testViewing(id: 'v1', reference: 'KSN-V-1')],
          offers: [
            testOffer(id: 'o1', reference: 'KSN-O-1', status: 'submitted'),
          ],
        );
        await s.container.read(agentLeadsStoreProvider.future);
        await s.container.read(visitsProvider.future);
        await s.container.read(agentOffersProvider.future);
        final leads = s.container.read(agentLeadsProvider);
        expect(leads.map((lead) => lead.id).toSet(), {
          '11111111-1111-4111-8111-111111111111',
          'lead-v1',
          'lead-o1',
        });
        expect(leads.firstWhere((l) => l.id == 'lead-v1').status, 'qualified');
        expect(s.container.read(leadStatusCountsProvider), {
          'new': 2,
          'contacted': 0,
          'qualified': 1,
          'closed': 0,
        });
        expect(s.container.read(newLeadsCountProvider), 2);
      },
    );

    test('updates stored UUID leads and overrides derived leads', () async {
      final s = await _setup(
        storedLeads: [
          testAgentLead(id: '11111111-1111-4111-8111-111111111111'),
        ],
        viewings: [testViewing(id: 'v1', reference: 'KSN-V-1')],
      );
      await s.container.read(agentLeadsStoreProvider.future);
      await s.container.read(visitsProvider.future);
      await s.container.read(agentOffersProvider.future);
      final notifier = s.container.read(agentLeadsStoreProvider.notifier);

      await notifier.updateStatus(
        '11111111-1111-4111-8111-111111111111',
        'contacted',
      );
      expect(s.leads.log, [
        'status:11111111-1111-4111-8111-111111111111:contacted',
      ]);
      expect(
        s.container
            .read(agentLeadsStoreProvider)
            .valueOrNull!
            .stored
            .first
            .status,
        'contacted',
      );

      await notifier.updateStatus('lead-v1', 'contacted');
      expect(s.leads.log.last, 'override:lead-v1:contacted');
      for (var i = 0; i < 5; i++) {
        await Future<void>.microtask(() {});
      }
      expect(
        s.container
            .read(agentLeadsProvider)
            .firstWhere((l) => l.id == 'lead-v1')
            .status,
        'contacted',
      );
    });

    test('updateStatus maps failures', () async {
      final s = await _setup(listings: [testListing(id: 'KSN01')]);
      await s.container.read(agentLeadsStoreProvider.future);
      final notifier = s.container.read(agentLeadsStoreProvider.notifier);

      s.leads.statusError = StateError('LEAD_STATUS_REGRESSION');
      await expectLater(
        notifier.updateStatus('11111111-1111-4111-8111-111111111111', 'new'),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'Leads move forward only — choose a later stage.',
          ),
        ),
      );

      s.leads.overrideError = StateError('INVALID_LEAD_KEY');
      await expectLater(
        notifier.updateStatus('lead-v1', 'contacted'),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'That lead status is not allowed.',
          ),
        ),
      );
    });
  });

  group('agent services provider', () {
    test('signed-out users get the initial services state', () async {
      final s = await _setup(signedIn: false);
      final state = await s.container.read(agentServicesProvider.future);
      expect(state.verification.status, 'action_required');
      expect(state.planId, 'starter');
      expect(s.services.log, isEmpty);
    });

    test(
      'loads verification, billing, invoices, boosts and boost requests',
      () async {
        final s = await _setup(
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
          billing: testBilling(planId: 'pro', cycle: 'annual'),
          invoices: [testInvoice(id: 'INV-1')],
          boosts: [testBoost(id: 'BST-2001')],
          boostRequests: [
            testBoostRequest(id: 'BR-4001', status: 'awaiting_verification'),
          ],
        );
        final state = await s.container.read(agentServicesProvider.future);
        expect(s.services.log, ['ensure']);
        expect(state.verification.status, 'in_review');
        expect(state.plan.id, 'pro');
        expect(state.cycle, 'annual');
        expect(state.invoices.single.id, 'INV-1');
        expect(state.activeBoostCount, 1);
        expect(state.boostRequests.single.id, 'BR-4001');
        expect(state.openBoostRequestCount, 1);
        expect(state.missingDocCount, 0);
      },
    );

    test(
      'billing without a saved payment method leaves paymentMethod null',
      () async {
        final s = await _setup(
          billing: testBilling(paymentKind: null, paymentDetail: null),
        );
        final state = await s.container.read(agentServicesProvider.future);
        expect(state.paymentMethod, isNull);
        expect(state.planId, 'pro');
      },
    );

    test('ensure failure falls back to the initial state', () async {
      final s = await _setup();
      s.services.ensureError = StateError('offline');
      final state = await s.container.read(agentServicesProvider.future);
      expect(state.verification.status, 'action_required');
      expect(state.planId, 'starter');
    });

    test('uploads documents, removes one, and submits complete verification', () async {
      final s = await _setup();
      await s.container.read(agentServicesProvider.future);
      final notifier = s.container.read(agentServicesProvider.notifier);

      await expectLater(
        notifier.submitVerification(),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'Upload all three documents before submitting for review.',
          ),
        ),
      );

      final bytes = Uint8List.fromList(const [0x25, 0x50, 0x44, 0x46, 0x2D]);
      for (final doc in kVerificationDocs) {
        await notifier.uploadDocument(
          doc.id,
          bytes: bytes,
          fileName: '${doc.id}.pdf',
          mime: 'application/pdf',
          extension: 'pdf',
        );
      }
      expect(
        s.container.read(agentServicesProvider).valueOrNull!.missingDocCount,
        0,
      );
      final uploaded = s.container
          .read(agentServicesProvider)
          .valueOrNull!
          .verification
          .fileFor('identity');
      expect(uploaded?.name, 'identity.pdf');
      expect(uploaded?.path, startsWith('agent-1/'));

      await notifier.removeDocument('authority');
      expect(
        s.container.read(agentServicesProvider).valueOrNull!.missingDocCount,
        1,
      );
      await notifier.uploadDocument(
        'authority',
        bytes: bytes,
        fileName: 'seller-authority.pdf',
        mime: 'application/pdf',
        extension: 'pdf',
      );
      final submitted = await notifier.submitVerification();
      expect(submitted.status, 'in_review');
      expect(submitted.submittedAt, isNotNull);
      expect(submitted.files.keys, containsAll(['identity', 'license', 'authority']));
      expect(s.services.log, [
        'ensure',
        'submit',
        'upload:identity',
        'upload:license',
        'upload:authority',
        'remove:authority',
        'upload:authority',
        'submit',
      ]);
    });

    test('upload and remove failures surface mapped messages', () async {
      final s = await _setup();
      await s.container.read(agentServicesProvider.future);
      final notifier = s.container.read(agentServicesProvider.notifier);
      final bytes = Uint8List.fromList(const [0x25, 0x50, 0x44, 0x46]);

      s.services.uploadError = StateError('VERIFICATION_LOCKED');
      await expectLater(
        notifier.uploadDocument(
          'identity',
          bytes: bytes,
          fileName: 'id.pdf',
          mime: 'application/pdf',
          extension: 'pdf',
        ),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'Your verification is locked while it is under review.',
          ),
        ),
      );

      s.services.uploadError = null;
      s.services.removeError = StateError('VERIFICATION_LOCKED');
      await expectLater(
        notifier.removeDocument('identity'),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'Your verification is locked while it is under review.',
          ),
        ),
      );
    });

    test(
      'changes plan and cycle, submits invoice references, updates payment method',
      () async {
        final s = await _setup(
          billing: testBilling(planId: 'starter', cycle: 'monthly'),
          invoices: [testInvoice(id: 'INV-1')],
        );
        await s.container.read(agentServicesProvider.future);
        final notifier = s.container.read(agentServicesProvider.notifier);

        await notifier.changePlan('pro');
        var state = s.container.read(agentServicesProvider).valueOrNull!;
        expect(state.planId, 'pro');
        expect(state.cycle, 'monthly');

        await notifier.changeCycle('annual');
        state = s.container.read(agentServicesProvider).valueOrNull!;
        expect(state.planId, 'pro');
        expect(state.cycle, 'annual');
        expect(s.services.log, [
          'ensure',
          'plan:pro:',
          'plan:pro:annual',
        ]);

        final submitted = await notifier.submitInvoicePayment(
          'INV-1',
          '  GCASH-7788  ',
        );
        expect(submitted.isPaid, isFalse);
        expect(submitted.awaitingVerification, isTrue);
        expect(submitted.paymentReference, 'GCASH-7788');
        expect(submitted.submittedAt, isNotNull);
        state = s.container.read(agentServicesProvider).valueOrNull!;
        expect(state.dueInvoiceCount, 0);
        expect(state.awaitingInvoiceCount, 1);
        expect(s.services.log.last, 'submitInvoice:INV-1:GCASH-7788');

        final method = await notifier.updatePaymentMethod('bank', '8888');
        expect(method, isNotNull);
        expect(method!.kind, 'bank');
        expect(method.detail, '•••• 8888');
        expect(
          s.container
              .read(agentServicesProvider)
              .valueOrNull!
              .paymentMethod!
              .label,
          'Bank transfer',
        );

        s.services.submitInvoiceError = StateError('INVOICE_NOT_FOUND');
        await expectLater(
          notifier.submitInvoicePayment('INV-1', 'REF-1234'),
          throwsA(
            isA<KsnActionException>().having(
              (e) => e.message,
              'message',
              'We could not find that invoice.',
            ),
          ),
        );
      },
    );

    test('requests, submits, cancels boosts and ends active boosts', () async {
      final s = await _setup(
        boosts: [
          testBoost(id: 'BST-2001', listingId: 'KSN01', status: 'active'),
        ],
        boostRequests: [testBoostRequest(id: 'BR-4001', listingId: 'KSN03')],
      );
      await s.container.read(agentServicesProvider.future);
      final notifier = s.container.read(agentServicesProvider.notifier);
      expect(
        s.container.read(agentServicesProvider).valueOrNull!.activeBoostCount,
        1,
      );
      expect(
        s.container
            .read(agentServicesProvider)
            .valueOrNull!
            .openBoostRequestCount,
        1,
      );

      final requested = await notifier.requestBoost('KSN02', 'top');
      expect(requested.listingId, 'KSN02');
      expect(requested.packageId, 'top');
      expect(requested.amount, 990);
      expect(requested.status, 'pending_payment');
      // A request does not activate a boost until a KSN admin approves it.
      expect(
        s.container.read(agentServicesProvider).valueOrNull!.activeBoostCount,
        1,
      );
      expect(
        s.container
            .read(agentServicesProvider)
            .valueOrNull!
            .openBoostRequestCount,
        2,
      );

      final paid = await notifier.submitBoostPayment(
        requested.id,
        '  REF-2499  ',
      );
      expect(paid.status, 'awaiting_verification');
      expect(paid.paymentReference, 'REF-2499');
      expect(paid.submittedAt, isNotNull);
      expect(
        s.container.read(agentServicesProvider).valueOrNull!.activeBoostCount,
        1,
      );

      final cancelled = await notifier.cancelBoostRequest('BR-4001');
      expect(cancelled.status, 'cancelled');
      expect(
        s.container
            .read(agentServicesProvider)
            .valueOrNull!
            .openBoostRequestCount,
        1,
      );

      final ended = await notifier.endBoost('BST-2001');
      expect(ended.isActive, isFalse);
      expect(
        s.container.read(agentServicesProvider).valueOrNull!.activeBoostCount,
        0,
      );
      expect(s.services.log, [
        'ensure',
        'requestBoost:KSN02:top',
        'submitBoostPayment:${requested.id}:REF-2499',
        'cancelBoostRequest:BR-4001',
        'endBoost:BST-2001',
      ]);

      s.services.requestBoostError = StateError('BOOST_REQUEST_OPEN');
      await expectLater(
        notifier.requestBoost('KSN01', 'spotlight'),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'This listing already has a payment request awaiting confirmation. Complete or cancel it first.',
          ),
        ),
      );

      s.services.requestBoostError = StateError('BOOST_ALREADY_ACTIVE');
      await expectLater(
        notifier.requestBoost('KSN01', 'spotlight'),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'This listing already has an active boost.',
          ),
        ),
      );
    });

    test('refresh picks up admin-approved invoices and boosts', () async {
      final s = await _setup(invoices: [testInvoice(id: 'INV-1')]);
      await s.container.read(agentServicesProvider.future);
      s.services.invoices = [
        testInvoice(
          id: 'INV-1',
          status: 'paid',
          paidAt: '2026-12-23T06:00:00Z',
          paymentReference: 'REF-1',
          submittedAt: '2026-12-22T06:00:00Z',
        ),
      ];
      s.services.boosts = [
        testBoost(id: 'BST-9', listingId: 'KSN01', status: 'active'),
      ];
      await s.container.read(agentServicesProvider.notifier).refresh();
      final state = s.container.read(agentServicesProvider).valueOrNull!;
      expect(state.invoices.single.isPaid, isTrue);
      expect(state.awaitingInvoiceCount, 0);
      expect(state.activeBoostCount, 1);
    });
  });
}
