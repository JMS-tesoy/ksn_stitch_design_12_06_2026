import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/repo_errors.dart';
import 'package:ksn_stitch_design_12_06_2026/data/schedule.dart';
import 'package:ksn_stitch_design_12_06_2026/models/agent_availability.dart';
import 'package:ksn_stitch_design_12_06_2026/models/agent_services.dart';
import 'package:ksn_stitch_design_12_06_2026/models/listing.dart';
import 'package:ksn_stitch_design_12_06_2026/models/models.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/state/agent_leads_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/agent_listings_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/agent_services_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/listings_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/messages_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/notifications_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/offers_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/reservations_providers.dart';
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
  Map<String, ListingDocumentRef> documents = const {},
  bool roadRightOfWayVerified = false,
  bool floodFreeElevated = false,
}) => testListing(
  id: id,
  slug: id.toLowerCase(),
  title: title,
  status: status,
  documents: documents,
  roadRightOfWayVerified: roadRightOfWayVerified,
  floodFreeElevated: floodFreeElevated,
);

Future<ProviderContainer> _container({
  FakeAgentListingsRepository? agentListings,
  FakeAgentLeadsRepository? agentLeads,
  FakeAgentServicesRepository? agentServices,
  FakeListingsRepository? listings,
  FakeOffersRepository? offers,
  FakeReservationsRepository? reservations,
  FakeViewingsRepository? viewings,
  FakeMessagesRepository? messages,
  FakeNotificationsRepository? notifications,
}) async {
  final auth = FakeAuthService()
    ..restoreProfile = testProfile(
      id: 'agent-1',
      name: 'Maya Cruz',
      role: UserRole.agent,
      agentStatus: 'active',
    );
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
  addTearDown(auth.dispose);
  container.read(authProvider);
  for (var i = 0; i < 5; i++) {
    await Future<void>.microtask(() {});
  }
  return container;
}

Future<void> _preload(ProviderContainer container) async {
  await container.read(notificationsProvider.future);
  await container.read(offersProvider.future);
  await container.read(listingsProvider.future);
  await container.read(visitsProvider.future);
  await container.read(messagesProvider.future);
  await container.read(agentListingsProvider.future);
  await container.read(agentLeadsStoreProvider.future);
  await container.read(agentOffersProvider.future);
  await container.read(agentReservationsProvider.future);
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

Future<void> _back(WidgetTester tester) async {
  await _tap(tester, find.byIcon(Icons.arrow_back).last);
}

Uri _uri(GoRouter router) => router.state.uri;

Finder _leadCard(String name) =>
    find.ancestor(of: find.text(name), matching: find.byType(KsnCard)).last;

Finder _visitCard(String reference) => find
    .ancestor(
      of: find.text(reference.toUpperCase()),
      matching: find.byType(KsnCard),
    )
    .first;

DateTime _utc(int year, int month, int day, [int hour = 0]) =>
    DateTime.utc(year, month, day, hour);

String _iso(DateTime stamp) => stamp.toUtc().toIso8601String();

Future<({ProviderContainer container, FakeAgentServicesRepository services})>
_servicesProvider({
  bool signedIn = true,
  bool agent = true,
  AgentAvailability? availability,
}) async {
  final auth = FakeAuthService();
  if (signedIn) {
    auth.restoreProfile = testProfile(
      id: agent ? 'agent-1' : 'buyer-1',
      role: agent ? UserRole.agent : UserRole.buyer,
      agentStatus: agent ? 'active' : 'none',
    );
  }
  final services = FakeAgentServicesRepository(availability: availability);
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      agentServicesRepositoryProvider.overrideWithValue(services),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(auth.dispose);
  container.read(authProvider);
  for (var i = 0; i < 5; i++) {
    await Future<void>.microtask(() {});
  }
  return (container: container, services: services);
}

void main() {
  group('T17 agent helpers', () {
    test('lead follow-up needs 48h since the last recorded touch', () {
      final now = _utc(2026, 12, 30, 12);
      AgentLead lead({
        required String id,
        String status = 'new',
        required String createdAt,
        String? lastTouchAt,
      }) => testAgentLead(
        id: id,
        status: status,
        createdAt: createdAt,
        lastTouchAt: lastTouchAt,
      );

      expect(
        leadNeedsFollowUp(
          lead(
            id: 'closed',
            status: 'closed',
            createdAt: _iso(_utc(2026, 12, 1)),
          ),
          now: now,
        ),
        isFalse,
      );
      expect(
        leadNeedsFollowUp(
          lead(
            id: 'recent',
            createdAt: _iso(now.subtract(const Duration(hours: 47))),
          ),
          now: now,
        ),
        isFalse,
      );
      expect(
        leadNeedsFollowUp(
          lead(
            id: 'exact',
            createdAt: _iso(now.subtract(const Duration(hours: 48))),
          ),
          now: now,
        ),
        isTrue,
      );
      expect(
        leadNeedsFollowUp(
          lead(
            id: 'touched-recently',
            createdAt: _iso(_utc(2026, 12, 1)),
            lastTouchAt: _iso(now.subtract(const Duration(hours: 2))),
          ),
          now: now,
        ),
        isFalse,
      );
      expect(
        leadNeedsFollowUp(
          lead(
            id: 'touched-old',
            createdAt: _iso(now.subtract(const Duration(hours: 2))),
            lastTouchAt: _iso(_utc(2026, 12, 20)),
          ),
          now: now,
        ),
        isTrue,
      );
      expect(
        leadNeedsFollowUp(
          lead(id: 'invalid', createdAt: 'not-a-date'),
          now: now,
        ),
        isFalse,
      );

      final queue = leadFollowUpQueue([
        lead(
          id: 'closed-old',
          status: 'closed',
          createdAt: _iso(_utc(2026, 12, 10)),
        ),
        lead(
          id: 'recent',
          createdAt: _iso(now.subtract(const Duration(hours: 1))),
        ),
        lead(id: 'old-1', createdAt: _iso(_utc(2026, 12, 20))),
        lead(
          id: 'old-2',
          createdAt: _iso(_utc(2026, 12, 18)),
          lastTouchAt: _iso(_utc(2026, 12, 19)),
        ),
        lead(
          id: 'touched-yesterday',
          createdAt: _iso(_utc(2026, 12, 10)),
          lastTouchAt: _iso(_utc(2026, 12, 29, 12)),
        ),
      ], now: now);
      expect(queue.map((lead) => lead.id), ['old-2', 'old-1']);
    });

    test('listing readiness counts documents and verification checks', () {
      const doc = ListingDocumentRef(path: 'seed/tct.pdf', name: 'tct.pdf');
      final year = DateTime.now().year;

      final empty = listingReadiness(_lot());
      expect(empty.percent, 0);
      expect(empty.label, '0% Ready · Pending TCT PDF');
      expect(empty.missing, ['tct', 'rpt', 'road_access', 'flood_free']);

      final partial = listingReadiness(_lot(documents: const {'tct': doc}));
      expect(partial.percent, 25);
      expect(partial.label, '25% Ready · Add $year RPT');
      expect(partial.missing, ['rpt', 'road_access', 'flood_free']);

      final half = listingReadiness(
        _lot(documents: const {'tct': doc}, roadRightOfWayVerified: true),
      );
      expect(half.percent, 50);
      expect(half.label, '50% Ready · Add $year RPT');
      expect(half.missing, ['rpt', 'flood_free']);

      final almost = listingReadiness(
        _lot(
          documents: const {'tct': doc, 'rpt': doc},
          roadRightOfWayVerified: true,
        ),
      );
      expect(almost.percent, 75);
      expect(almost.label, '75% Ready · Add flood-free check');
      expect(almost.missing, ['flood_free']);

      final ready = listingReadiness(
        _lot(
          documents: const {'tct': doc, 'rpt': doc},
          roadRightOfWayVerified: true,
          floodFreeElevated: true,
        ),
      );
      expect(ready.percent, 100);
      expect(ready.label, '100% Verified Ready');
      expect(ready.missing, isEmpty);
    });

    test('AgentAvailability defaults, toggles and labels', () {
      const availability = AgentAvailability();
      expect(availability.openWeekdays, {2, 3, 4, 5, 6, 7});
      expect(availability.morning, isTrue);
      expect(availability.afternoon, isTrue);
      expect(availability.liveVideoWalkthroughs, isTrue);
      expect(availability.hasTimeWindow, isTrue);
      expect(availability.isValid, isTrue);
      expect(availability.openDaysLabel, 'Tue–Sun');
      expect(
        availability.timeWindowsLabel,
        '$kMorningWindowLabel, $kAfternoonWindowLabel',
      );
      expect(availability.isOpenOn(DateTime(2026, 12, 28)), isFalse);
      expect(availability.isOpenOn(DateTime(2026, 12, 29)), isTrue);
      expect(weekdayLabel(1), 'Mon');
      expect(weekdayLabel(7), 'Sun');
      expect(weekdayLabel(0), '');
      expect(weekdayLabel(8), '');

      final everyDay = availability.toggleWeekday(1);
      expect(everyDay.openWeekdays, {1, 2, 3, 4, 5, 6, 7});
      expect(everyDay.openDaysLabel, 'Every day');
      expect(everyDay.isOpenOn(DateTime(2026, 12, 28)), isTrue);

      final shorter = everyDay.toggleWeekday(1).toggleWeekday(2);
      expect(shorter.openWeekdays, {3, 4, 5, 6, 7});
      expect(shorter.openDaysLabel, 'Wed–Sun');

      final twoDays = shorter.copyWith(openWeekdays: {5, 2}).toggleWeekday(3);
      expect(twoDays.openWeekdays, {2, 3, 5});
      expect(twoDays.openDaysLabel, 'Tue, Wed, Fri');

      final sparse = const AgentAvailability(openWeekdays: {4, 2});
      expect(sparse.openDaysLabel, 'Tue, Thu');

      final none = const AgentAvailability(openWeekdays: {});
      expect(none.openDaysLabel, 'No viewing days selected');
      expect(none.isValid, isFalse);

      expect(
        availability.copyWith(morning: false).timeWindowsLabel,
        kAfternoonWindowLabel,
      );
      expect(
        availability.copyWith(afternoon: false).timeWindowsLabel,
        kMorningWindowLabel,
      );
      final noWindows = availability.copyWith(morning: false, afternoon: false);
      expect(noWindows.timeWindowsLabel, 'No time windows selected');
      expect(noWindows.hasTimeWindow, isFalse);
      expect(noWindows.isValid, isFalse);
    });

    test('AgentAvailability parses camel/snake JSON and serializes sorted', () {
      final snake = AgentAvailability.fromJson({
        'open_weekdays': [3, 1, 3, 9, 0],
        'morning': false,
        'afternoon': true,
        'live_video_walkthroughs': false,
        'updated_at': '2026-12-30T00:00:00Z',
      });
      expect(snake.openWeekdays, {1, 3});
      expect(snake.morning, isFalse);
      expect(snake.afternoon, isTrue);
      expect(snake.liveVideoWalkthroughs, isFalse);
      expect(snake.updatedAt, '2026-12-30T00:00:00Z');

      final camel = AgentAvailability.fromJson({
        'openWeekdays': [5, 2, 6],
        'morning': true,
        'afternoon': false,
        'liveVideoWalkthroughs': true,
        'updatedAt': '2026-12-29T00:00:00Z',
      });
      expect(camel.openWeekdays, {2, 5, 6});
      expect(camel.morning, isTrue);
      expect(camel.afternoon, isFalse);
      expect(camel.liveVideoWalkthroughs, isTrue);
      expect(camel.updatedAt, '2026-12-29T00:00:00Z');

      final defaults = AgentAvailability.fromJson({'morning': false});
      expect(defaults.openWeekdays, kDefaultOpenWeekdays);
      expect(defaults.morning, isFalse);
      expect(defaults.afternoon, isTrue);
      expect(defaults.liveVideoWalkthroughs, isTrue);
      expect(defaults.updatedAt, '');

      expect(
        AgentAvailability.fromJson(null).openWeekdays,
        kDefaultOpenWeekdays,
      );
      expect(
        AgentAvailability.fromJson('bad').openWeekdays,
        kDefaultOpenWeekdays,
      );

      expect(camel.toJson(), {
        'openWeekdays': [2, 5, 6],
        'morning': true,
        'afternoon': false,
        'liveVideoWalkthroughs': true,
      });

      final copied = camel.copyWith(
        afternoon: true,
        updatedAt: '2026-12-30T06:00:00Z',
      );
      expect(copied.openWeekdays, camel.openWeekdays);
      expect(copied.morning, isTrue);
      expect(copied.afternoon, isTrue);
      expect(copied.liveVideoWalkthroughs, isTrue);
      expect(copied.updatedAt, '2026-12-30T06:00:00Z');
    });

    test('week helpers start on Monday and format ranges', () {
      final wednesday = DateTime(2026, 12, 30, 15, 45);
      final monday = startOfWeek(wednesday);
      expect(monday, DateTime(2026, 12, 28));
      expect(monday.weekday, DateTime.monday);
      expect(
        startOfWeek(DateTime(2026, 12, 28, 23, 59)),
        DateTime(2026, 12, 28),
      );

      expect(formatWeekRange(DateTime(2026, 12, 7)), 'Dec 7 – 13');
      expect(formatWeekRange(DateTime(2026, 12, 29)), 'Dec 29 – Jan 4');
      expect(formatWeekRange(DateTime(2026, 12, 28)), 'Dec 28 – Jan 3');
    });
  });

  group('T17 availability provider', () {
    test(
      'signed out and non-agent viewers get defaults without loading',
      () async {
        final signedOut = await _servicesProvider(signedIn: false);
        final result = await signedOut.container.read(
          agentAvailabilityProvider.future,
        );
        expect(result.openWeekdays, kDefaultOpenWeekdays);
        expect(signedOut.services.log, isNot(contains('fetchAvailability')));

        final buyer = await _servicesProvider(agent: false);
        final buyerResult = await buyer.container.read(
          agentAvailabilityProvider.future,
        );
        expect(buyerResult.openDaysLabel, 'Tue–Sun');
        expect(buyer.services.log, isNot(contains('fetchAvailability')));
      },
    );

    test(
      'loads saved availability and falls back to defaults on errors',
      () async {
        const saved = AgentAvailability(
          openWeekdays: {1, 3, 5},
          morning: true,
          afternoon: false,
          liveVideoWalkthroughs: false,
          updatedAt: '2026-12-29T08:00:00Z',
        );
        final setup = await _servicesProvider(availability: saved);
        final loaded = await setup.container.read(
          agentAvailabilityProvider.future,
        );
        expect(loaded.openWeekdays, {1, 3, 5});
        expect(loaded.morning, isTrue);
        expect(loaded.afternoon, isFalse);
        expect(loaded.liveVideoWalkthroughs, isFalse);
        expect(loaded.updatedAt, '2026-12-29T08:00:00Z');
        expect(setup.services.log, ['fetchAvailability']);

        final failing = await _servicesProvider();
        failing.services.availabilityError = StateError('offline');
        final fallback = await failing.container.read(
          agentAvailabilityProvider.future,
        );
        expect(fallback.openWeekdays, kDefaultOpenWeekdays);
        expect(fallback.morning, isTrue);
        expect(fallback.afternoon, isTrue);
        expect(fallback.liveVideoWalkthroughs, isTrue);
        expect(failing.services.log, ['fetchAvailability']);
      },
    );

    test(
      'save validates, persists to the repository and updates state',
      () async {
        final setup = await _servicesProvider();
        await setup.container.read(agentAvailabilityProvider.future);
        final notifier = setup.container.read(
          agentAvailabilityProvider.notifier,
        );

        await expectLater(
          notifier.save(const AgentAvailability(openWeekdays: {})),
          throwsA(
            isA<KsnActionException>().having(
              (error) => error.message,
              'message',
              'Choose at least one viewing day.',
            ),
          ),
        );
        await expectLater(
          notifier.save(
            const AgentAvailability(morning: false, afternoon: false),
          ),
          throwsA(
            isA<KsnActionException>().having(
              (error) => error.message,
              'message',
              'Choose at least one time window.',
            ),
          ),
        );
        expect(
          setup.services.log.where(
            (entry) => entry.startsWith('saveAvailability'),
          ),
          isEmpty,
        );

        const next = AgentAvailability(
          openWeekdays: {1, 2, 3, 4, 5, 6, 7},
          morning: true,
          afternoon: false,
          liveVideoWalkthroughs: false,
        );
        final saved = await notifier.save(next);
        expect(
          setup.services.log,
          contains('saveAvailability:1,2,3,4,5,6,7:true:false:false'),
        );
        expect(saved.openWeekdays, {1, 2, 3, 4, 5, 6, 7});
        expect(saved.morning, isTrue);
        expect(saved.afternoon, isFalse);
        expect(saved.liveVideoWalkthroughs, isFalse);
        expect(saved.updatedAt, '2026-12-30T06:00:00Z');
        expect(setup.services.availability?.openWeekdays, {
          1,
          2,
          3,
          4,
          5,
          6,
          7,
        });
        final state = setup.container
            .read(agentAvailabilityProvider)
            .requireValue;
        expect(state.updatedAt, '2026-12-30T06:00:00Z');
        expect(state.afternoon, isFalse);
        expect(state.liveVideoWalkthroughs, isFalse);
      },
    );

    test('save requires sign-in and maps backend errors', () async {
      final signedOut = await _servicesProvider(signedIn: false);
      await signedOut.container.read(agentAvailabilityProvider.future);
      await expectLater(
        signedOut.container
            .read(agentAvailabilityProvider.notifier)
            .save(const AgentAvailability()),
        throwsA(
          isA<KsnActionException>().having(
            (error) => error.message,
            'message',
            'Please sign in to manage viewing hours.',
          ),
        ),
      );

      final failing = await _servicesProvider();
      await failing.container.read(agentAvailabilityProvider.future);
      failing.services.saveAvailabilityError = StateError(
        'AVAILABILITY_WINDOWS_REQUIRED',
      );
      await expectLater(
        failing.container
            .read(agentAvailabilityProvider.notifier)
            .save(const AgentAvailability()),
        throwsA(
          isA<KsnActionException>().having(
            (error) => error.message,
            'message',
            'Choose at least one time window.',
          ),
        ),
      );
      expect(failing.services.availability, isNull);
      expect(
        failing.container
            .read(agentAvailabilityProvider)
            .requireValue
            .openWeekdays,
        kDefaultOpenWeekdays,
      );
    });
  });

  group('T17 agent leads polish', () {
    testWidgets(
      'follow-up queue sends financing samples through the chat thread',
      (tester) async {
        final recent = DateTime.now().toUtc().subtract(
          const Duration(hours: 1),
        );
        final leads = FakeAgentLeadsRepository(
          stored: [
            testAgentLead(id: 'old-lead', name: 'Paolo Benitez'),
            testAgentLead(
              id: 'recent-lead',
              name: 'Nadia Recent',
              createdAt: recent.toIso8601String(),
            ),
          ],
        );
        final messages = FakeMessagesRepository([
          testThread(
            id: 't-paolo',
            listingId: 'KSN01',
            agentId: 'agent-1',
            buyerName: 'Paolo Benitez',
            advisorUnread: 1,
          ),
        ])..sendAs = 'advisor';
        final container = await _container(
          agentListings: FakeAgentListingsRepository([_lot()]),
          agentLeads: leads,
          messages: messages,
        );
        await _preload(container);
        await _pump(tester, container, '/agent/leads');

        expect(find.text('Follow-up queue · 1 waiting 48h+'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('follow-up-old-lead')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('follow-up-recent-lead')),
          findsNothing,
        );
        expect(
          find.text('Tap to send financing sample or video tour'),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(KsnButton, 'Send Financing Sample'),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(KsnButton, 'Offer Video Tour'),
          findsOneWidget,
        );

        await _tap(
          tester,
          find.widgetWithText(KsnButton, 'Send Financing Sample'),
        );
        expect(find.text('FOLLOW-UP · FINANCING SAMPLE'), findsOneWidget);
        expect(find.text('Send financing sample'), findsOneWidget);
        expect(
          find.text(
            'Sending adds this to your KSN chat with Paolo Benitez and notifies them.',
          ),
          findsOneWidget,
        );
        expect(find.textContaining('20% down payment'), findsOneWidget);
        expect(find.widgetWithText(KsnButton, 'Send in chat'), findsOneWidget);
        expect(find.widgetWithText(KsnButton, 'Copy instead'), findsOneWidget);

        await _tap(tester, find.widgetWithText(KsnButton, 'Send in chat'));
        expect(
          messages.log.any(
            (entry) =>
                entry.startsWith('message:t-paolo:') &&
                entry.contains('20% down payment'),
          ),
          isTrue,
        );
        expect(find.text('Message sent to Paolo Benitez.'), findsOneWidget);
        expect(find.text('Send financing sample'), findsNothing);
      },
    );

    testWidgets('lead toolbar, map pin, TCT, viewing confirm and shortcuts work', (
      tester,
    ) async {
      final leads = FakeAgentLeadsRepository(
        stored: [
          testAgentLead(id: 'paolo-lead', name: 'Paolo Benitez'),
          testAgentLead(
            id: 'carlo-lead',
            name: 'Carlo Reyes',
            source: 'offer',
            reference: 'KSN-O-2',
          ),
        ],
      );
      final viewings = FakeViewingsRepository(
        viewings: [
          testViewing(
            id: 'v1',
            reference: 'KSN-V-1',
            listingId: 'KSN01',
            status: 'requested',
            contactName: 'Maria Santos',
          ),
        ],
      );
      final offers = FakeOffersRepository([
        testOffer(
          id: 'o2',
          reference: 'KSN-O-2',
          listingId: 'KSN01',
          buyerName: 'Carlo Reyes',
          status: 'submitted',
        ),
      ]);
      final reservations = FakeReservationsRepository(
        reservations: [
          testReservation(
            id: 'r1',
            reference: 'KSN-R-1',
            listingId: 'KSN01',
            status: 'reserved',
          ),
        ],
      );
      final messages = FakeMessagesRepository([
        testThread(
          id: 't-maria',
          listingId: 'KSN01',
          agentId: 'agent-1',
          buyerName: 'Maria Santos',
        ),
      ]);
      final container = await _container(
        agentListings: FakeAgentListingsRepository([_lot()]),
        agentLeads: leads,
        viewings: viewings,
        offers: offers,
        reservations: reservations,
        messages: messages,
      );
      await _preload(container);
      final router = await _pump(tester, container, '/agent/leads');

      expect(find.widgetWithText(KsnButton, 'Calendar'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'Offers (1)'), findsOneWidget);

      await _tap(tester, find.widgetWithText(KsnButton, 'Calendar'));
      expect(_uri(router).path, '/agent/visits');
      await _back(tester);
      expect(_uri(router).path, '/agent/leads');

      await _tap(tester, find.widgetWithText(KsnButton, 'Offers (1)'));
      expect(_uri(router).path, '/agent/offers');
      await _back(tester);
      expect(_uri(router).path, '/agent/leads');

      await _tap(
        tester,
        find.descendant(
          of: _leadCard('Carlo Reyes'),
          matching: find.widgetWithText(KsnButton, 'Review offer'),
        ),
      );
      expect(_uri(router).path, '/agent/offers');
      await _back(tester);
      expect(_uri(router).path, '/agent/leads');

      await _tap(
        tester,
        find.descendant(
          of: _leadCard('Paolo Benitez'),
          matching: find.widgetWithText(KsnButton, 'Track hold'),
        ),
      );
      expect(_uri(router).path, '/agent/reservations');
      await _back(tester);
      expect(_uri(router).path, '/agent/leads');

      await _tap(
        tester,
        find.descendant(
          of: _leadCard('Maria Santos'),
          matching: find.widgetWithText(KsnButton, 'Confirm Viewing'),
        ),
      );
      expect(viewings.log, contains('status:KSN-V-1:confirmed'));
      expect(
        find.text('Visit confirmed. The buyer has been notified in KSN.'),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _leadCard('Maria Santos'),
          matching: find.widgetWithText(KsnButton, 'Confirm Viewing'),
        ),
        findsNothing,
      );

      await _tap(
        tester,
        find.descendant(
          of: _leadCard('Paolo Benitez'),
          matching: find.widgetWithText(KsnButton, 'Send Map Pin'),
        ),
      );
      expect(find.text('BUYER OUTREACH · MAP PIN'), findsOneWidget);
      expect(find.text('Send Map Pin'), findsWidgets);
      expect(
        find.text(
          'No KSN chat thread with Paolo Benitez yet for this listing. Copy the message and send it from your own channel.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('here is the map pin'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'Send in chat'), findsNothing);
      await _tap(tester, find.widgetWithText(KsnButton, 'Copy message'));
      expect(find.text('Message copied for Paolo Benitez.'), findsOneWidget);
      expect(find.text('BUYER OUTREACH · MAP PIN'), findsNothing);

      await _tap(
        tester,
        find.descendant(
          of: _leadCard('Maria Santos'),
          matching: find.widgetWithText(KsnButton, 'Send TCT Summary'),
        ),
      );
      expect(find.text('BUYER OUTREACH · TITLE'), findsOneWidget);
      expect(
        find.text(
          'Sending adds this to your KSN chat with Maria Santos and notifies them.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Title: Residential Lot'), findsOneWidget);
      expect(find.textContaining('Asking: ₱2,500,000'), findsOneWidget);
      await _tap(tester, find.byIcon(Icons.close).last);
      expect(find.text('BUYER OUTREACH · TITLE'), findsNothing);

      await _tap(
        tester,
        find.descendant(
          of: _leadCard('Paolo Benitez'),
          matching: find.widgetWithText(KsnButton, 'Reply in chat'),
        ),
      );
      expect(_uri(router).path, '/agent/inbox');
      expect(_uri(router).queryParameters['thread'], isNull);
      await _back(tester);
      expect(_uri(router).path, '/agent/leads');

      await _tap(
        tester,
        find.descendant(
          of: _leadCard('Maria Santos'),
          matching: find.widgetWithText(KsnButton, 'Reply in chat'),
        ),
      );
      expect(_uri(router).path, '/agent/inbox');
      expect(_uri(router).queryParameters['thread'], 't-maria');
    });

    testWidgets('video tour follow-up offers a live video tour copy', (
      tester,
    ) async {
      final leads = FakeAgentLeadsRepository(
        stored: [testAgentLead(id: 'old-lead', name: 'Paolo Benitez')],
      );
      final messages = FakeMessagesRepository();
      final container = await _container(
        agentListings: FakeAgentListingsRepository([_lot()]),
        agentLeads: leads,
        messages: messages,
      );
      await _preload(container);
      await _pump(tester, container, '/agent/leads');

      await _tap(tester, find.widgetWithText(KsnButton, 'Offer Video Tour'));
      expect(find.text('FOLLOW-UP · VIDEO TOUR'), findsOneWidget);
      expect(find.text('Offer a live video tour'), findsOneWidget);
      expect(
        find.text(
          'No KSN chat thread with Paolo Benitez yet for this listing. Copy the message and send it from your own channel.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('live video walk-through'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'Send in chat'), findsNothing);
      expect(find.widgetWithText(KsnButton, 'Copy message'), findsOneWidget);
    });
  });

  group('T17 agent visits polish', () {
    testWidgets('calendar shows the week range, counts and week navigation', (
      tester,
    ) async {
      final weekStart = startOfWeek(DateTime.now());
      final weekDays = [for (var i = 0; i < 7; i++) addDays(weekStart, i)];
      final target = weekDays.firstWhere((day) => day.day != 2);
      final other = weekDays.firstWhere((day) => day.day != 1 && day != target);
      final viewings = FakeViewingsRepository(
        viewings: [
          testViewing(
            id: 'v1',
            reference: 'KSN-V-1',
            dateKey: toDateKey(target),
            status: 'requested',
          ),
          testViewing(
            id: 'v2',
            reference: 'KSN-V-2',
            dateKey: toDateKey(target),
            status: 'confirmed',
          ),
          testViewing(
            id: 'v3',
            reference: 'KSN-V-3',
            dateKey: toDateKey(other),
            status: 'requested',
          ),
        ],
      );
      final services = FakeAgentServicesRepository();
      final container = await _container(
        agentListings: FakeAgentListingsRepository([_lot()]),
        viewings: viewings,
        agentServices: services,
      );
      await _preload(container);
      await container.read(agentAvailabilityProvider.future);
      await _pump(tester, container, '/agent/visits');

      expect(find.text('Visit calendar'), findsOneWidget);
      expect(
        find.text('${formatWeekRange(weekStart)} · 3 visits'),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(ValueKey('visit-calendar-day-${toDateKey(target)}')),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(ValueKey('visit-calendar-day-${toDateKey(other)}')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );

      await _tap(tester, find.byKey(const Key('visit-calendar-next')));
      expect(
        find.text('${formatWeekRange(addDays(weekStart, 7))} · 0 visits'),
        findsOneWidget,
      );

      await _tap(tester, find.byKey(const Key('visit-calendar-prev')));
      expect(
        find.text('${formatWeekRange(weekStart)} · 3 visits'),
        findsOneWidget,
      );
    });

    testWidgets('availability edits validate and persist viewing hours', (
      tester,
    ) async {
      final services = FakeAgentServicesRepository();
      final container = await _container(
        agentListings: FakeAgentListingsRepository([_lot()]),
        agentServices: services,
      );
      await _preload(container);
      await container.read(agentAvailabilityProvider.future);
      await _pump(tester, container, '/agent/visits');

      expect(find.text('Viewing availability'), findsOneWidget);
      expect(find.text('PHT (UTC+8)'), findsOneWidget);
      expect(find.text('Open viewing days'), findsOneWidget);
      expect(find.text('Tue–Sun'), findsOneWidget);
      expect(find.text('Time windows'), findsOneWidget);
      expect(find.text(kMorningWindowLabel), findsOneWidget);
      expect(find.text(kAfternoonWindowLabel), findsOneWidget);
      expect(find.text('Live video walkthroughs'), findsOneWidget);
      expect(find.text(kLiveVideoNote), findsOneWidget);
      expect(
        tester
            .widget<Switch>(find.byKey(const Key('availability-live-video')))
            .value,
        isTrue,
      );

      await _tap(tester, find.byKey(const ValueKey('availability-day-1')));
      expect(find.text('Every day'), findsOneWidget);
      await _tap(tester, find.byKey(const Key('availability-window-morning')));
      await _tap(
        tester,
        find.byKey(const Key('availability-window-afternoon')),
      );
      await _tap(tester, find.byKey(const Key('availability-live-video')));
      await _tap(tester, find.byKey(const Key('save-availability')));

      expect(find.text('Choose at least one time window.'), findsOneWidget);
      expect(
        services.log.where((entry) => entry.startsWith('saveAvailability')),
        isEmpty,
      );

      await _tap(tester, find.byKey(const Key('availability-window-morning')));
      expect(find.text('Choose at least one time window.'), findsNothing);
      await _tap(tester, find.byKey(const Key('save-availability')));

      expect(
        services.log,
        contains('saveAvailability:1,2,3,4,5,6,7:true:false:false'),
      );
      expect(find.text('Viewing hours saved.'), findsOneWidget);
      expect(find.text('Every day'), findsOneWidget);
      expect(services.availability?.openWeekdays, {1, 2, 3, 4, 5, 6, 7});
      expect(services.availability?.afternoon, isFalse);
      expect(services.availability?.liveVideoWalkthroughs, isFalse);
      final saved = container.read(agentAvailabilityProvider).requireValue;
      expect(saved.openWeekdays, {1, 2, 3, 4, 5, 6, 7});
      expect(saved.morning, isTrue);
      expect(saved.afternoon, isFalse);
      expect(saved.liveVideoWalkthroughs, isFalse);
      expect(saved.updatedAt, '2026-12-30T06:00:00Z');
    });

    testWidgets('confirmed video walks show OFW labels and truthful handoff', (
      tester,
    ) async {
      final viewings = FakeViewingsRepository(
        viewings: [
          testViewing(
            id: 'v1',
            reference: 'KSN-V-1',
            status: 'confirmed',
            contactName: 'Maria Santos',
            visitFormat: kVisitFormatLiveVideo,
          ),
          testViewing(
            id: 'v2',
            reference: 'KSN-V-2',
            status: 'confirmed',
            contactName: 'Ana Lim',
            visitFormat: kVisitFormatLiveVideo,
            localRepresentative: 'Jose Cruz',
          ),
          testViewing(
            id: 'v3',
            reference: 'KSN-V-3',
            status: 'requested',
            contactName: 'Paula Reyes',
            visitFormat: kVisitFormatLiveVideo,
          ),
        ],
      );
      final services = FakeAgentServicesRepository();
      final container = await _container(
        agentListings: FakeAgentListingsRepository([_lot()]),
        viewings: viewings,
        agentServices: services,
      );
      await _preload(container);
      await container.read(agentAvailabilityProvider.future);
      await _pump(tester, container, '/agent/visits');

      expect(find.text('Live video walk · OFW'), findsNWidgets(3));
      expect(find.text('OFW / out-of-province buyer'), findsNWidgets(2));
      expect(find.text('Local representative: Jose Cruz'), findsOneWidget);
      expect(
        find.text('Authorized local representative: Jose Cruz'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(KsnButton, 'Start video walk'),
        findsNWidgets(2),
      );
      expect(
        find.descendant(
          of: _visitCard('KSN-V-3'),
          matching: find.widgetWithText(KsnButton, 'Start video walk'),
        ),
        findsNothing,
      );

      await _tap(
        tester,
        find.descendant(
          of: _visitCard('KSN-V-1'),
          matching: find.widgetWithText(KsnButton, 'Start video walk'),
        ),
      );
      expect(find.text('LIVE VIDEO WALK'), findsOneWidget);
      expect(find.text('Start video walk'), findsWidgets);
      expect(
        find.textContaining('Live video walk · Bunga coastal lot'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Buyer: Maria Santos · +639171234567'),
        findsOneWidget,
      );
      expect(
        find.text(
          'KSN does not host or record the video call. Use your preferred video app, confirm the buyer is ready, then walk the frontage, road access, and boundaries.',
        ),
        findsOneWidget,
      );
      await _tap(tester, find.widgetWithText(KsnButton, 'Copy call details'));
      expect(find.text('Call details copied.'), findsOneWidget);
    });
  });

  group('T17 offers closing shortcut', () {
    testWidgets('Track closing opens the active reservation handover', (
      tester,
    ) async {
      final offers = FakeOffersRepository([
        testOffer(
          id: 'o1',
          reference: 'KSN-O-1',
          listingId: 'KSN01',
          buyerName: 'Maria Santos',
          status: 'accepted',
        ),
      ]);
      final reservations = FakeReservationsRepository(
        reservations: [
          testReservation(
            id: 'r1',
            reference: 'KSN-R-1',
            listingId: 'KSN01',
            status: 'reserved',
          ),
        ],
      );
      final container = await _container(
        agentListings: FakeAgentListingsRepository([_lot()]),
        offers: offers,
        reservations: reservations,
      );
      await _preload(container);
      final router = await _pump(tester, container, '/agent/offers');

      expect(find.text('Track closing'), findsOneWidget);
      await _tap(tester, find.widgetWithText(KsnButton, 'Track closing'));
      expect(_uri(router).path, '/agent/reservations/KSN-R-1/handover');
    });

    testWidgets(
      'Track closing falls back to reservations without an active hold',
      (tester) async {
        final offers = FakeOffersRepository([
          testOffer(
            id: 'o1',
            reference: 'KSN-O-1',
            listingId: 'KSN01',
            buyerName: 'Maria Santos',
            status: 'accepted',
          ),
        ]);
        final reservations = FakeReservationsRepository(
          reservations: [
            testReservation(
              id: 'r1',
              reference: 'KSN-R-1',
              listingId: 'KSN01',
              status: 'cancelled',
            ),
          ],
        );
        final container = await _container(
          agentListings: FakeAgentListingsRepository([_lot()]),
          offers: offers,
          reservations: reservations,
        );
        await _preload(container);
        final router = await _pump(tester, container, '/agent/offers');

        await _tap(tester, find.widgetWithText(KsnButton, 'Track closing'));
        expect(_uri(router).path, '/agent/reservations');
      },
    );
  });

  group('T17 dashboard, manage actions and billing display', () {
    testWidgets('dashboard shows follow-up, free plan and reserved hold card', (
      tester,
    ) async {
      const doc = ListingDocumentRef(path: 'seed/tct.pdf', name: 'tct.pdf');
      final listing = _lot(documents: const {'tct': doc});
      final container = await _container(
        agentListings: FakeAgentListingsRepository([listing]),
        listings: FakeListingsRepository([listing]),
        agentLeads: FakeAgentLeadsRepository(
          stored: [testAgentLead(id: 'old-lead', name: 'Paolo Benitez')],
        ),
        reservations: FakeReservationsRepository(
          reservations: [
            testReservation(
              id: 'r1',
              reference: 'KSN-R-1',
              listingId: 'KSN01',
              status: 'reserved',
              contactName: 'Maria Santos',
            ),
          ],
        ),
        agentServices: FakeAgentServicesRepository(
          billing: testBilling(
            planId: 'starter',
            paymentKind: null,
            paymentDetail: null,
          ),
        ),
      );
      await _preload(container);
      final router = await _pump(tester, container, '/agent/dashboard');

      expect(find.text('NEEDS ATTENTION'), findsOneWidget);
      expect(find.text('1 lead waiting 48h+'), findsOneWidget);
      expect(find.text('Follow-up queue · 1 waiting 48h+'), findsOneWidget);
      expect(
        find.text('Tap to send financing sample or video tour'),
        findsOneWidget,
      );
      expect(find.text('Free plan'), findsOneWidget);
      expect(find.text('Reserved (1)'), findsOneWidget);

      await _tap(tester, find.text('Reserved (1)'));
      expect(find.text('Reserved · ₱20k Hold'), findsOneWidget);
      expect(find.text('Buyer: Maria Santos'), findsOneWidget);
      expect(
        find.text(
          '7-day hold · expires ${formatShortDate('2026-12-29T01:00:00Z')}',
        ),
        findsOneWidget,
      );
      expect(
        find.text('25% Ready · Add ${DateTime.now().year} RPT'),
        findsOneWidget,
      );

      await _tap(tester, find.text('Follow-up queue · 1 waiting 48h+'));
      expect(_uri(router).path, '/agent/leads');
      expect(find.text('AGENT WORKSPACE · LEADS INBOX'), findsOneWidget);
    });

    testWidgets('manage listing cards expose buyer, closing and docs actions', (
      tester,
    ) async {
      const doc = ListingDocumentRef(path: 'seed/tct.pdf', name: 'tct.pdf');
      final listing = _lot(documents: const {'tct': doc});
      final container = await _container(
        agentListings: FakeAgentListingsRepository([listing]),
        listings: FakeListingsRepository([listing]),
        reservations: FakeReservationsRepository(
          reservations: [
            testReservation(
              id: 'r1',
              reference: 'KSN-R-1',
              listingId: 'KSN01',
              status: 'reserved',
              contactName: 'Maria Santos',
            ),
          ],
        ),
      );
      await _preload(container);
      final router = await _pump(tester, container, '/agent/listings');

      expect(find.text('Reserved (1)'), findsOneWidget);
      expect(find.text('Reserved · ₱20k Hold'), findsOneWidget);
      expect(find.text('Buyer: Maria Santos'), findsOneWidget);
      expect(
        find.text('25% Ready · Add ${DateTime.now().year} RPT'),
        findsOneWidget,
      );
      expect(
        find.byTooltip('Message buyer for Bunga coastal lot'),
        findsOneWidget,
      );
      expect(
        find.byTooltip('Track closing for Bunga coastal lot'),
        findsOneWidget,
      );
      expect(
        find.byTooltip('Complete docs for Bunga coastal lot'),
        findsOneWidget,
      );

      await _tap(tester, find.byTooltip('Track closing for Bunga coastal lot'));
      expect(_uri(router).path, '/agent/reservations/KSN-R-1/handover');
      await _back(tester);
      expect(_uri(router).path, '/agent/listings');

      await _tap(tester, find.byTooltip('Complete docs for Bunga coastal lot'));
      expect(_uri(router).path, '/agent/post-listing');
      expect(_uri(router).queryParameters['id'], 'KSN01');
      await _back(tester);
      expect(_uri(router).path, '/agent/listings');

      await _tap(tester, find.byTooltip('Message buyer for Bunga coastal lot'));
      expect(_uri(router).path, '/agent/inbox');
    });

    testWidgets('free billing displays approved plans, limits and payout copy', (
      tester,
    ) async {
      final services = FakeAgentServicesRepository(
        billing: testBilling(
          planId: 'starter',
          cycle: 'monthly',
          paymentKind: null,
          paymentDetail: null,
        ),
      );
      final container = await _container(agentServices: services);
      await _preload(container);
      await _pump(tester, container, '/agent/billing');

      expect(find.text('CURRENT PLAN'), findsOneWidget);
      expect(find.text('Free'), findsWidgets);
      expect(find.text('₱0 · Monthly'), findsOneWidget);
      expect(find.text('0 / 3'), findsOneWidget);
      expect(find.text('3 slots remaining on Free'), findsOneWidget);
      expect(find.text('Free forever'), findsOneWidget);
      expect(find.text('Up to 3 live listings'), findsOneWidget);
      expect(find.text('Standard listing placement'), findsOneWidget);
      expect(find.text('Buyer inquiry inbox'), findsOneWidget);
      expect(find.text('Unlimited active lot listings'), findsOneWidget);
      expect(find.text('20% off Featured listing boosts'), findsOneWidget);
      expect(
        find.text('Priority PRC Verified badge in search'),
        findsOneWidget,
      );
      expect(find.text('₱499'), findsOneWidget);
      expect(find.text('Billed monthly'), findsOneWidget);
      expect(find.text('Your current plan'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'Switch to Pro'), findsOneWidget);
      expect(find.text('No linked payout method yet'), findsOneWidget);
      expect(
        find.text(
          'Add a payment method reminder below so your billing and payout reference stays consistent.',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'boost packages show approved prices, reach and payment choice',
      (tester) async {
        final services = FakeAgentServicesRepository();
        final container = await _container(
          agentListings: FakeAgentListingsRepository([_lot()]),
          agentServices: services,
        );
        await _preload(container);
        await _pump(tester, container, '/agent/boost-listing');

        expect(find.text('7-Day Spotlight'), findsOneWidget);
        expect(find.text('14-Day Featured'), findsOneWidget);
        expect(find.text('30-Day Negros Wide'), findsOneWidget);
        expect(find.text('Popular'), findsOneWidget);
        expect(find.text('₱299'), findsOneWidget);
        expect(find.text('₱549'), findsWidgets);
        expect(find.text('₱990'), findsOneWidget);
        expect(find.text('Estimated reach'), findsOneWidget);
        expect(find.text('4x views (~3,200 buyers)'), findsOneWidget);
        expect(find.byKey(const Key('boost-payment-gcash')), findsOneWidget);
        expect(find.byKey(const Key('boost-payment-maya')), findsOneWidget);
        expect(find.byKey(const Key('boost-payment-card')), findsOneWidget);

        await _tap(tester, find.byKey(const Key('boost-payment-maya')));
        expect(
          find.widgetWithText(KsnButton, 'Promote lot for ₱549'),
          findsOneWidget,
        );
        await _tap(
          tester,
          find.widgetWithText(KsnButton, 'Promote lot for ₱549'),
        );
        expect(find.text('Boost Bunga coastal lot?'), findsOneWidget);
        expect(
          find.textContaining('14-Day Featured for 14 days'),
          findsOneWidget,
        );
        expect(find.textContaining('Pay via Maya.'), findsOneWidget);
        await _tap(tester, find.widgetWithText(KsnButton, 'Not now'));

        await _tap(tester, find.text('30-Day Negros Wide'));
        expect(find.text('₱990'), findsWidgets);
        expect(find.text('6x views (~6,500 buyers)'), findsOneWidget);
        await _tap(
          tester,
          find.widgetWithText(KsnButton, 'Promote lot for ₱990'),
        );
        expect(
          find.textContaining('30-Day Negros Wide for 30 days'),
          findsOneWidget,
        );
        expect(find.textContaining('Pay via Maya.'), findsOneWidget);
        expect(
          services.log.where((entry) => entry.startsWith('requestBoost:')),
          isEmpty,
        );
      },
    );
  });
}
