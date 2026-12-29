import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/repo_errors.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/viewings_repository.dart';
import 'package:ksn_stitch_design_12_06_2026/data/schedule.dart';
import 'package:ksn_stitch_design_12_06_2026/data/visits.dart';
import 'package:ksn_stitch_design_12_06_2026/models/listing.dart';
import 'package:ksn_stitch_design_12_06_2026/models/models.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_visits_screen.dart';
import 'package:ksn_stitch_design_12_06_2026/state/agent_leads_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/agent_listings_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/agent_services_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/listings_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/notifications_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/offers_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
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

Future<ProviderContainer> _container({
  bool signedIn = true,
  bool agent = true,
  FakeViewingsRepository? viewings,
  FakeNotificationsRepository? notifications,
}) async {
  final auth = FakeAuthService();
  if (signedIn) {
    auth.restoreProfile = agent
        ? testProfile(
            id: 'agent-1',
            name: 'Maya Cruz',
            email: 'maya@ksnland.ph',
            role: UserRole.agent,
            agentStatus: 'active',
          )
        : testProfile();
  }
  final catalog = [
    testListing(),
    testListing(
      id: 'KSN02',
      slug: 'ksn02',
      title: 'Sunrise Ridge Estate Lot',
      barangay: 'Alangilan',
      city: 'Bacong',
    ),
  ];
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      listingsRepositoryProvider.overrideWithValue(
        FakeListingsRepository(catalog),
      ),
      favoritesRepositoryProvider.overrideWithValue(FakeFavoritesRepository()),
      viewingsRepositoryProvider.overrideWithValue(
        viewings ?? FakeViewingsRepository(),
      ),
      messagesRepositoryProvider.overrideWithValue(FakeMessagesRepository()),
      notificationsRepositoryProvider.overrideWithValue(
        notifications ?? FakeNotificationsRepository(),
      ),
      offersRepositoryProvider.overrideWithValue(FakeOffersRepository()),
      reservationsRepositoryProvider.overrideWithValue(
        FakeReservationsRepository(),
      ),
      agentListingsRepositoryProvider.overrideWithValue(
        FakeAgentListingsRepository(catalog),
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
  addTearDown(auth.dispose);
  container.read(authProvider);
  for (var i = 0; i < 5; i++) {
    await Future<void>.microtask(() {});
  }
  return container;
}

Future<void> _preload(ProviderContainer container, {bool agent = true}) async {
  await container.read(notificationsProvider.future);
  await container.read(offersProvider.future);
  await container.read(listingsProvider.future);
  await container.read(visitsProvider.future);
  if (!agent) return;
  await container.read(agentListingsProvider.future);
  await container.read(agentLeadsStoreProvider.future);
  await container.read(agentOffersProvider.future);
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

Uri _uri(GoRouter router) => router.state.uri;

Finder _visitCard(String reference) => find
    .ancestor(
      of: find.text(reference.toUpperCase()),
      matching: find.byType(KsnCard),
    )
    .first;

bool _buttonEnabled(WidgetTester tester, String label, {Finder? within}) {
  final finder = within == null
      ? find.widgetWithText(KsnButton, label)
      : find.descendant(
          of: within,
          matching: find.widgetWithText(KsnButton, label),
        );
  return tester.widget<KsnButton>(finder).onPressed != null;
}

DateTime _nextBookableDay() {
  var day = minBookableDate(DateTime.now());
  if (isSunday(day)) day = addDays(day, 1);
  return day;
}

void main() {
  group('visit rules and labels', () {
    test('status flags and labels follow the web contract', () {
      final requested = testViewing(status: 'requested');
      final confirmed = testViewing(status: 'confirmed');
      final completed = testViewing(status: 'completed');
      final cancelled = testViewing(status: 'cancelled');

      expect(canConfirmViewing(requested), isTrue);
      expect(canConfirmViewing(confirmed), isFalse);
      expect(canCompleteViewing(confirmed), isTrue);
      expect(canCompleteViewing(requested), isFalse);
      expect(canRescheduleViewing(requested), isTrue);
      expect(canRescheduleViewing(confirmed), isTrue);
      expect(canRescheduleViewing(completed), isFalse);
      expect(canCancelViewing(requested), isTrue);
      expect(canCancelViewing(confirmed), isTrue);
      expect(canCancelViewing(cancelled), isFalse);

      expect(viewingStatusLabel(requested), 'Awaiting confirmation');
      expect(viewingStatusLabel(confirmed), 'Confirmed');
      expect(viewingStatusLabel(completed), 'Completed');
      expect(viewingStatusLabel(cancelled), 'Cancelled');
      expect(
        viewingStatusLabel(
          testViewing(status: 'requested', rescheduledBy: 'advisor'),
        ),
        'New time proposed',
      );
      expect(
        viewingStatusLabel(
          testViewing(status: 'confirmed', rescheduledBy: 'advisor'),
        ),
        'Time updated',
      );
      expect(
        viewingStatusLabel(
          testViewing(status: 'requested', rescheduledBy: 'buyer'),
        ),
        'Awaiting confirmation',
      );
      expect(
        viewingStatusLabel(
          testViewing(status: 'completed', rescheduledBy: 'advisor'),
        ),
        'Completed',
      );
    });

    test('agent visits filter and sort by status then date and time', () {
      final rows = [
        testViewing(
          id: 'c1',
          reference: 'C1',
          status: 'cancelled',
          dateKey: '2027-01-01',
        ),
        testViewing(
          id: 'done',
          reference: 'DONE',
          status: 'completed',
          dateKey: '2027-01-01',
        ),
        testViewing(
          id: 'conf',
          reference: 'CONF',
          status: 'confirmed',
          dateKey: '2027-01-09',
        ),
        testViewing(
          id: 'req-late',
          reference: 'REQ-LATE',
          status: 'requested',
          dateKey: '2027-01-08',
          time: '10:30',
        ),
        testViewing(
          id: 'req-early',
          reference: 'REQ-EARLY',
          status: 'requested',
          dateKey: '2027-01-08',
          time: '09:00',
        ),
        testViewing(
          id: 'other',
          reference: 'OTHER',
          agentId: 'agent-2',
          status: 'requested',
        ),
      ];
      final owned = agentViewingsFor(rows, 'agent-1');
      expect(owned.map((v) => v.id), isNot(contains('other')));
      expect(sortViewingsForAgent(owned).map((v) => v.reference), [
        'REQ-EARLY',
        'REQ-LATE',
        'CONF',
        'DONE',
        'C1',
      ]);
    });

    test('visit server error codes map to readable copy', () {
      expect(
        viewingErrorMessage(StateError('SLOT_TAKEN')),
        'That time was just taken. Please pick another slot.',
      );
      expect(
        viewingErrorMessage(StateError('INVALID_SLOT')),
        'Pick one of the available visit times.',
      );
      expect(
        viewingErrorMessage(StateError('LISTING_NOT_FOUND')),
        'This listing is no longer available.',
      );
      expect(
        viewingErrorMessage(StateError('INVALID_STATE')),
        'This visit can no longer be changed.',
      );
      expect(
        viewingErrorMessage(StateError('VIEWING_NOT_FOUND')),
        'We could not find that visit.',
      );
      expect(
        viewingErrorMessage(StateError('violates row-level security')),
        'Something went wrong with your visit. Please try again.',
      );
    });
  });

  group('visits notifier', () {
    test(
      'confirm, advisor reschedule, complete and cancel refresh state',
      () async {
        final repo = FakeViewingsRepository(
          viewings: [
            testViewing(status: 'requested'),
            testViewing(
              id: 'v2',
              reference: 'KSN-V-2',
              status: 'confirmed',
              dateKey: '2027-01-07',
              time: '10:30',
            ),
          ],
          rescheduleActor: 'advisor',
        );
        final container = await _container(viewings: repo);
        await container.read(visitsProvider.future);
        final notifier = container.read(visitsProvider.notifier);

        await notifier.confirm('KSN-V-1');
        expect(repo.log, contains('status:KSN-V-1:confirmed'));
        expect(
          container
              .read(visitsProvider)
              .valueOrNull!
              .firstWhere((v) => v.reference == 'KSN-V-1')
              .status,
          'confirmed',
        );

        await notifier.reschedule(
          reference: 'KSN-V-1',
          request: const ViewingRequest(
            dateKey: '2027-01-10',
            time: '10:30',
            contactName: '',
            contactEmail: '',
            contactPhone: '',
            note: 'Call on arrival.',
          ),
        );
        final moved = container
            .read(visitsProvider)
            .valueOrNull!
            .firstWhere((v) => v.reference == 'KSN-V-1');
        expect(moved.dateKey, '2027-01-10');
        expect(moved.time, '10:30');
        expect(moved.status, 'confirmed');
        expect(moved.rescheduledBy, 'advisor');
        expect(moved.note, 'Call on arrival.');
        expect(moved.contactEmail, 'maria@example.com');
        expect(repo.log, contains('reschedule:KSN-V-1:2027-01-10:10:30'));

        await notifier.complete('KSN-V-1');
        expect(repo.log, contains('status:KSN-V-1:completed'));
        expect(
          container
              .read(visitsProvider)
              .valueOrNull!
              .firstWhere((v) => v.reference == 'KSN-V-1')
              .status,
          'completed',
        );

        await notifier.cancel('KSN-V-2');
        expect(repo.log, contains('cancel:KSN-V-2'));
        expect(
          container
              .read(visitsProvider)
              .valueOrNull!
              .firstWhere((v) => v.reference == 'KSN-V-2')
              .status,
          'cancelled',
        );
      },
    );

    test('visit actions map repository errors to action exceptions', () async {
      final repo = FakeViewingsRepository(
        viewings: [testViewing(status: 'requested')],
      );
      final container = await _container(viewings: repo);
      await container.read(visitsProvider.future);
      final notifier = container.read(visitsProvider.notifier);

      repo.updateError = StateError('INVALID_STATE');
      await expectLater(
        notifier.confirm('KSN-V-1'),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'This visit can no longer be changed.',
          ),
        ),
      );

      repo.updateError = StateError('VIEWING_NOT_FOUND');
      await expectLater(
        notifier.complete('KSN-V-1'),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'We could not find that visit.',
          ),
        ),
      );

      repo.updateError = null;
      repo.rescheduleError = StateError('SLOT_TAKEN');
      await expectLater(
        notifier.reschedule(
          reference: 'KSN-V-1',
          request: const ViewingRequest(
            dateKey: '2027-01-10',
            time: '10:30',
            contactName: 'Maria Santos',
            contactEmail: 'maria@example.com',
            contactPhone: '+639171234567',
          ),
        ),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'That time was just taken. Please pick another slot.',
          ),
        ),
      );

      repo.rescheduleError = null;
      repo.cancelError = StateError('INVALID_STATE');
      await expectLater(
        notifier.cancel('KSN-V-1'),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'This visit can no longer be changed.',
          ),
        ),
      );
    });
  });

  group('agent visits screen', () {
    testWidgets(
      'lists own visits, filters, confirms, completes and copies contact',
      (tester) async {
        final viewings = FakeViewingsRepository(
          viewings: [
            testViewing(
              id: 'v1',
              reference: 'KSN-V-1',
              status: 'requested',
              note: 'Please meet at the gate.',
            ),
            testViewing(
              id: 'v2',
              reference: 'KSN-V-2',
              status: 'confirmed',
              dateKey: '2027-01-07',
              time: '10:30',
              contactName: 'Carlo Reyes',
              contactEmail: 'carlo@example.com',
              contactPhone: '+639171111111',
            ),
            testViewing(
              id: 'v3',
              reference: 'KSN-V-3',
              listingId: 'KSN02',
              status: 'completed',
              dateKey: '2027-01-08',
              time: '13:00',
            ),
            testViewing(
              id: 'v4',
              reference: 'KSN-V-4',
              status: 'cancelled',
              dateKey: '2027-01-09',
              time: '14:30',
            ),
            testViewing(
              id: 'v5',
              reference: 'KSN-V-5',
              agentId: 'agent-2',
              status: 'requested',
              dateKey: '2027-01-10',
              time: '16:00',
            ),
            testViewing(
              id: 'v6',
              reference: 'KSN-V-6',
              listingId: 'KSN99',
              status: 'requested',
              dateKey: '2027-01-11',
              time: '09:00',
              contactName: 'Nora Lim',
              contactEmail: 'nora@example.com',
              contactPhone: '+639172222222',
            ),
          ],
        );
        final container = await _container(viewings: viewings);
        await _preload(container);
        final router = await _pump(tester, container, '/agent/visits');

        expect(_uri(router).path, '/agent/visits');
        expect(find.text('AGENT WORKSPACE · VISIT REQUESTS'), findsOneWidget);
        expect(find.text('2 awaiting confirmation'), findsOneWidget);
        expect(find.text('All (5)'), findsOneWidget);
        expect(find.text('Requested (2)'), findsOneWidget);
        expect(find.text('Confirmed (1)'), findsOneWidget);
        expect(find.text('Completed (1)'), findsOneWidget);
        expect(find.text('Cancelled (1)'), findsOneWidget);
        expect(find.text('5 visits · All'), findsOneWidget);
        expect(find.text('KSN-V-5'), findsNothing);
        expect(find.text('Please meet at the gate.'), findsOneWidget);
        expect(find.text('Listing unavailable'), findsOneWidget);
        expect(
          _buttonEnabled(tester, 'Reschedule', within: _visitCard('KSN-V-6')),
          isFalse,
        );

        await _tap(
          tester,
          find.descendant(
            of: _visitCard('KSN-V-1'),
            matching: find.byTooltip('Copy email for Maria Santos'),
          ),
        );
        expect(
          find.text('Email for Maria Santos copied: maria@example.com'),
          findsOneWidget,
        );

        await _tap(
          tester,
          find.descendant(
            of: _visitCard('KSN-V-1'),
            matching: find.widgetWithText(KsnButton, 'Confirm'),
          ),
        );
        expect(viewings.log, contains('status:KSN-V-1:confirmed'));
        expect(
          find.text('Visit confirmed. The buyer has been notified in KSN.'),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: _visitCard('KSN-V-1'),
            matching: find.text('CONFIRMED'),
          ),
          findsOneWidget,
        );
        expect(find.text('Requested (1)'), findsOneWidget);
        expect(find.text('Confirmed (2)'), findsOneWidget);

        await _tap(
          tester,
          find.descendant(
            of: _visitCard('KSN-V-1'),
            matching: find.widgetWithText(KsnButton, 'Mark completed'),
          ),
        );
        expect(find.text('COMPLETE VISIT'), findsOneWidget);
        expect(find.text('Mark this walk as done?'), findsOneWidget);
        expect(
          find.textContaining('The buyer will see it under Past visits.'),
          findsOneWidget,
        );
        await _tap(
          tester,
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.widgetWithText(KsnButton, 'Mark completed'),
          ),
        );
        expect(viewings.log, contains('status:KSN-V-1:completed'));
        expect(
          find.text(
            'Visit marked completed. The buyer has been notified in KSN.',
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: _visitCard('KSN-V-1'),
            matching: find.text('COMPLETED'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: _visitCard('KSN-V-1'),
            matching: find.widgetWithText(KsnButton, 'Mark completed'),
          ),
          findsNothing,
        );

        await _tap(tester, find.text('Cancelled (1)'));
        expect(find.text('KSN-V-4'), findsOneWidget);
        expect(find.text('KSN-V-1'), findsNothing);
        expect(find.text('1 visit · Cancelled'), findsOneWidget);

        await _tap(tester, find.text('All (5)'));
        expect(find.text('KSN-V-1'), findsOneWidget);
        expect(find.text('5 visits · All'), findsOneWidget);
      },
    );

    testWidgets('reschedule sheet proposes an advisor time and saves it', (
      tester,
    ) async {
      final day = _nextBookableDay();
      final dateKey = toDateKey(day);
      final viewings = FakeViewingsRepository(
        viewings: [
          testViewing(
            id: 'v1',
            reference: 'KSN-V-1',
            status: 'requested',
            dateKey: dateKey,
            time: '09:00',
            note: 'Call on arrival.',
          ),
        ],
        slots: {
          dateKey: ['10:30'],
        },
        rescheduleActor: 'advisor',
      );
      final container = await _container(viewings: viewings);
      await _preload(container);
      await _pump(tester, container, '/agent/visits');

      await _tap(
        tester,
        find.descendant(
          of: _visitCard('KSN-V-1'),
          matching: find.widgetWithText(KsnButton, 'Reschedule'),
        ),
      );
      expect(find.text('AGENT WORKSPACE · VISIT REQUEST'), findsOneWidget);
      expect(find.text('Propose a new time.'), findsOneWidget);
      expect(
        find.textContaining(
          'Current: ${formatViewingDate(dateKey)} at 9:00 AM',
        ),
        findsOneWidget,
      );
      expect(find.text('Current · Selected'), findsOneWidget);
      expect(find.text('Available'), findsOneWidget);
      expect(find.text('Taken'), findsNWidgets(3));
      expect(
        find.textContaining('The buyer gets a KSN notification'),
        findsOneWidget,
      );
      expect(_buttonEnabled(tester, 'Save new time'), isFalse);

      await _tap(tester, find.byKey(const Key('agent-reschedule-slot-10:30')));
      expect(find.text('Current'), findsOneWidget);
      expect(find.text('Selected'), findsOneWidget);
      expect(_buttonEnabled(tester, 'Save new time'), isTrue);

      await _tap(tester, find.widgetWithText(KsnButton, 'Save new time'));
      expect(viewings.log, contains('reschedule:KSN-V-1:$dateKey:10:30'));
      expect(
        find.text('New time saved. The buyer has been notified in KSN.'),
        findsOneWidget,
      );
      expect(find.text('Propose a new time.'), findsNothing);
      expect(find.text('NEW TIME PROPOSED'), findsOneWidget);

      final updated = viewings.viewings.single;
      expect(updated.time, '10:30');
      expect(updated.status, 'requested');
      expect(updated.rescheduledBy, 'advisor');
      expect(updated.note, 'Call on arrival.');
    });

    testWidgets('cancel asks for confirmation and filtered empty state resets', (
      tester,
    ) async {
      final viewings = FakeViewingsRepository(
        viewings: [
          testViewing(id: 'v1', reference: 'KSN-V-1', status: 'requested'),
          testViewing(
            id: 'v2',
            reference: 'KSN-V-2',
            status: 'confirmed',
            dateKey: '2027-01-07',
            time: '10:30',
          ),
        ],
      );
      final container = await _container(viewings: viewings);
      await _preload(container);
      await _pump(tester, container, '/agent/visits');

      await _tap(tester, find.byTooltip('Cancel visit KSN-V-1'));
      expect(find.text('CANCEL VISIT'), findsOneWidget);
      expect(find.text('Cancel this visit?'), findsOneWidget);
      expect(
        find.textContaining(
          'The buyer will see it under Cancelled and can request another time.',
        ),
        findsOneWidget,
      );
      expect(find.widgetWithText(KsnButton, 'Keep as is'), findsOneWidget);
      await _tap(
        tester,
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(KsnButton, 'Cancel visit'),
        ),
      );
      expect(viewings.log, contains('cancel:KSN-V-1'));
      expect(
        find.text('Visit cancelled. The buyer has been notified in KSN.'),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _visitCard('KSN-V-1'),
          matching: find.text('CANCELLED'),
        ),
        findsOneWidget,
      );
      expect(find.text('Requested (0)'), findsOneWidget);
      expect(find.text('Cancelled (1)'), findsOneWidget);

      await _tap(tester, find.text('Requested (0)'));
      expect(find.text('No visit requests here.'), findsOneWidget);
      expect(
        find.text(
          'No visits match this status. Show all visits to see the rest.',
        ),
        findsOneWidget,
      );
      await _tap(tester, find.widgetWithText(KsnButton, 'Show all visits'));
      expect(find.text('KSN-V-1'), findsOneWidget);
      expect(find.text('KSN-V-2'), findsOneWidget);
    });
  });

  group('agent visits routing', () {
    testWidgets('dashboard visit tool opens the dedicated visits screen', (
      tester,
    ) async {
      final container = await _container(
        viewings: FakeViewingsRepository(
          viewings: [testViewing(status: 'requested')],
        ),
      );
      await _preload(container);
      final router = await _pump(tester, container, '/agent/dashboard');

      expect(find.text('Confirm, reschedule, or complete'), findsOneWidget);
      await _tap(tester, find.text('VISIT REQUESTS'));
      expect(_uri(router).path, '/agent/visits');
      expect(find.text('AGENT WORKSPACE · VISIT REQUESTS'), findsOneWidget);
    });

    testWidgets('agent visit notification opens the visits screen', (
      tester,
    ) async {
      final notifications = FakeNotificationsRepository([
        const AppNotification(
          id: 'n3',
          type: 'viewing',
          title: 'New visit request',
          body: 'A buyer requested a walk-through.',
          createdAt: '2026-12-23T01:00:00Z',
          read: false,
          href: '/agent/visits',
        ),
      ]);
      final container = await _container(
        viewings: FakeViewingsRepository(
          viewings: [testViewing(status: 'requested')],
        ),
        notifications: notifications,
      );
      await _preload(container);
      final router = await _pump(tester, container, '/notifications');

      await _tap(tester, find.text('New visit request'));
      expect(notifications.log, contains('read:n3:agent-1'));
      expect(_uri(router).path, '/agent/visits');
      expect(find.text('AGENT WORKSPACE · VISIT REQUESTS'), findsOneWidget);
    });

    testWidgets('signed-out deep link asks for sign in with a return path', (
      tester,
    ) async {
      final container = await _container(signedIn: false, agent: false);
      final router = await _pump(tester, container, '/agent/visits');
      expect(_uri(router).path, '/auth');
      expect(_uri(router).queryParameters['redirect'], '/agent/visits');
    });

    testWidgets('buyers are redirected home from agent visits', (tester) async {
      final container = await _container(agent: false);
      await _preload(container, agent: false);
      final router = await _pump(tester, container, '/agent/visits');
      expect(_uri(router).path, '/buyer/home');
    });
  });

  group('agent visits narrow layout', () {
    testWidgets(
      'screen and reschedule sheet fit narrow screens with larger text',
      (tester) async {
        final day = _nextBookableDay();
        final dateKey = toDateKey(day);
        final viewings = FakeViewingsRepository(
          viewings: [
            testViewing(
              id: 'v1',
              reference: 'KSN-V-1',
              status: 'requested',
              dateKey: dateKey,
              time: '09:00',
              contactName: 'Maria Isabella Santos-Delgado',
              contactEmail: 'maria.isabella.santos.delgado@example.com',
              contactPhone: '+639171234567',
              note:
                  'Please meet at the main gate near the barangay hall and call when you arrive so we can walk the lot together.',
            ),
            testViewing(
              id: 'v2',
              reference: 'KSN-V-2',
              listingId: 'KSN02',
              status: 'confirmed',
              dateKey: '2027-01-07',
              time: '10:30',
            ),
            testViewing(
              id: 'v3',
              reference: 'KSN-V-3',
              listingId: 'KSN99',
              status: 'completed',
              dateKey: '2027-01-08',
              time: '13:00',
            ),
          ],
          slots: {
            dateKey: ['10:30'],
          },
        );
        final container = await _container(viewings: viewings);
        await _preload(container);

        await _pumpScreen(tester, container, const AgentVisitsScreen());
        expect(tester.takeException(), isNull);
        expect(find.text('AGENT WORKSPACE · VISIT REQUESTS'), findsOneWidget);

        await _tap(
          tester,
          find.descendant(
            of: _visitCard('KSN-V-1'),
            matching: find.widgetWithText(KsnButton, 'Reschedule'),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Propose a new time.'), findsOneWidget);
        expect(
          find.byKey(const Key('agent-reschedule-slot-10:30')),
          findsOneWidget,
        );
      },
    );
  });
}
