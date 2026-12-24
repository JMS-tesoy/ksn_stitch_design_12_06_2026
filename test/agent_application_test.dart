import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/repo_errors.dart';
import 'package:ksn_stitch_design_12_06_2026/models/agent_application.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/buyer/agent_application_screen.dart';
import 'package:ksn_stitch_design_12_06_2026/state/agent_application_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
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

Future<ProviderContainer> _providerContainer({
  bool signedIn = true,
  AgentApplication? application,
  Object? fetchError,
  Object? submitError,
}) async {
  final auth = FakeAuthService();
  if (signedIn) auth.restoreProfile = testProfile();
  final repo = FakeAgentApplicationsRepository(application: application)
    ..fetchError = fetchError
    ..submitError = submitError;
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      agentApplicationsRepositoryProvider.overrideWithValue(repo),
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

Future<
  ({
    ProviderContainer container,
    FakeAuthService auth,
    FakeAgentApplicationsRepository applications,
  })
>
_container({
  bool signedIn = true,
  FakeAgentApplicationsRepository? applications,
}) async {
  final auth = FakeAuthService();
  if (signedIn) auth.restoreProfile = testProfile();
  final repo = applications ?? FakeAgentApplicationsRepository();
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      agentApplicationsRepositoryProvider.overrideWithValue(repo),
      listingsRepositoryProvider.overrideWithValue(
        FakeListingsRepository([testListing()]),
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
    ],
  );
  addTearDown(container.dispose);
  addTearDown(auth.dispose);
  container.read(authProvider);
  for (var i = 0; i < 5; i++) {
    await Future<void>.microtask(() {});
  }
  return (container: container, auth: auth, applications: repo);
}

Future<GoRouter> _pump(
  WidgetTester tester,
  ProviderContainer container,
  String initialLocation, {
  Size size = const Size(390 * 3, 2400 * 3),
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

Future<void> _enter(WidgetTester tester, String key, String text) async {
  final field = find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.byType(TextFormField),
  );
  await tester.ensureVisible(field);
  await tester.pump();
  await tester.enterText(field, text);
  await tester.pump();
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

void main() {
  group('agent application model and error mapping', () {
    test('fromRow parses fields and sorts event history', () {
      final app = AgentApplication.fromRow({
        'id': 'app-1',
        'user_id': 'buyer-1',
        'full_name': 'Maria Santos',
        'email': 'maria@example.com',
        'phone': '+639171234567',
        'service_area': 'Bacolod City',
        'agency_name': 'Negros Land Partners',
        'license_number': 'PRC-12345',
        'experience_years': '4',
        'specialties': ['Residential Lot', 'Farm Lot'],
        'motivation': 'I have walked buyers through land titles for years.',
        'status': 'rejected',
        'decision_note': 'Add your PRC licence details.',
        'submitted_at': '2026-12-23T01:00:00Z',
        'created_at': '2026-12-23T01:00:00Z',
        'updated_at': '2026-12-23T03:00:00Z',
        'agent_application_events': [
          {
            'id': 'e2',
            'action': 'rejected',
            'note': 'Add your PRC licence details.',
            'created_at': '2026-12-23T03:00:00Z',
          },
          {
            'id': 'e1',
            'action': 'submitted',
            'note': '',
            'created_at': '2026-12-23T01:00:00Z',
          },
        ],
      });

      expect(app.id, 'app-1');
      expect(app.experienceYears, 4);
      expect(app.specialties, ['Residential Lot', 'Farm Lot']);
      expect(app.status, 'rejected');
      expect(app.isRejected, isTrue);
      expect(app.events.map((e) => e.action), ['submitted', 'rejected']);
      expect(app.events.first.label, 'Application submitted');
      expect(app.events.last.label, 'Changes requested');
      expect(app.events.last.note, 'Add your PRC licence details.');
    });

    test('status meta, headings and timestamps match the web copy', () {
      expect(agentApplicationStatusMeta('none'), isNull);
      expect(agentApplicationStatusMeta('pending')!.label, 'Under review');
      expect(
        agentApplicationStatusMeta('revoked')!.description,
        'This agent account is closed and cannot reapply from this page.',
      );
      expect(
        kAgentApplicationHeadings['rejected'],
        'Let’s refine your application.',
      );
      expect(
        formatApplicationTimestamp('2026-12-23T13:05:00'),
        'Dec 23, 2026, 1:05 PM',
      );
      expect(formatApplicationTimestamp(''), '—');
      expect(formatApplicationTimestamp(null), '—');
    });

    test('agent application error codes map to readable copy', () {
      expect(
        agentApplicationErrorMessage(StateError('APPLICATION_PENDING')),
        'Your application is already under review.',
      );
      expect(
        agentApplicationErrorMessage(StateError('ALREADY_AGENT')),
        'Your account already has agent access.',
      );
      expect(
        agentApplicationErrorMessage(StateError('APPLICATION_LOCKED')),
        'This account cannot submit a new application. Contact the KSN review team.',
      );
      expect(
        agentApplicationErrorMessage(StateError('INVALID_SPECIALTIES')),
        'Choose at least one valid property specialty.',
      );
      expect(
        agentApplicationErrorMessage(StateError('INVALID_MOTIVATION')),
        'Write a little more about why you want to join KSN.',
      );
      expect(
        agentApplicationErrorMessage(StateError('row-level security violates')),
        'Something went wrong. Please try again.',
      );
      expect(
        agentApplicationErrorMessage(const KsnActionException('shown as is')),
        'shown as is',
      );
    });
  });

  group('agent application provider', () {
    test('signed-out users load no application', () async {
      final container = await _providerContainer(signedIn: false);
      expect(await container.read(agentApplicationProvider.future), isNull);
    });

    test('signed-in users load their existing application', () async {
      final existing = testAgentApplication(status: 'pending');
      final container = await _providerContainer(application: existing);
      final loaded = await container.read(agentApplicationProvider.future);
      expect(loaded?.id, 'app-1');
      expect(loaded?.isPending, isTrue);
    });

    test('submit updates state and refreshes the profile', () async {
      final container = await _providerContainer();
      final repo =
          container.read(agentApplicationsRepositoryProvider)
              as FakeAgentApplicationsRepository;
      final created = await container
          .read(agentApplicationProvider.notifier)
          .submit(
            fullName: 'Maya Santos',
            phone: '+639171234567',
            serviceArea: 'Bacolod City',
            agencyName: '',
            licenseNumber: '',
            experienceYears: 2,
            specialties: const ['Residential Lot'],
            motivation: 'I have helped buyers find land across Negros.',
          );
      expect(created.status, 'pending');
      expect(container.read(agentApplicationProvider).valueOrNull?.id, 'app-1');
      expect(repo.log, hasLength(1));
    });

    test('submit maps server errors to an action exception', () async {
      final container = await _providerContainer(
        submitError: StateError('APPLICATION_PENDING'),
      );
      await expectLater(
        container
            .read(agentApplicationProvider.notifier)
            .submit(
              fullName: 'Maya Santos',
              phone: '+639171234567',
              serviceArea: 'Bacolod City',
              agencyName: '',
              licenseNumber: '',
              experienceYears: 2,
              specialties: const ['Residential Lot'],
              motivation: 'I have helped buyers find land across Negros.',
            ),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'Your application is already under review.',
          ),
        ),
      );
    });

    test('refresh recovers after a load failure', () async {
      final container = await _providerContainer(
        fetchError: StateError('offline'),
      );
      await container
          .read(agentApplicationProvider.future)
          .catchError((_) => null);
      expect(container.read(agentApplicationProvider).hasError, isTrue);
      final repo =
          container.read(agentApplicationsRepositoryProvider)
              as FakeAgentApplicationsRepository;
      repo.fetchError = null;
      await container.read(agentApplicationProvider.notifier).refresh();
      expect(container.read(agentApplicationProvider).valueOrNull, isNull);
    });
  });

  group('agent application screens', () {
    testWidgets('signed-out route redirects to sign in with a return path', (
      tester,
    ) async {
      final setup = await _container(signedIn: false);
      final router = await _pump(tester, setup.container, '/become-agent');
      expect(_uri(router).path, '/auth');
      expect(_uri(router).queryParameters['redirect'], '/become-agent');
    });

    testWidgets('buyer submits an application and sees pending status', (
      tester,
    ) async {
      final setup = await _container();
      final router = await _pump(tester, setup.container, '/become-agent');

      expect(_uri(router).path, '/become-agent');
      expect(find.text('Tell us about your practice'), findsOneWidget);
      expect(find.text('ADVISOR APPLICATION'), findsOneWidget);

      await _tap(tester, find.widgetWithText(KsnButton, 'Submit application'));
      expect(
        find.text('Choose at least one property specialty.'),
        findsOneWidget,
      );
      expect(setup.applications.log, isEmpty);

      await _enter(tester, 'agent-app-experience', '5');
      await _tap(
        tester,
        find.byKey(const ValueKey('agent-app-specialty-Residential Lot')),
      );
      await _enter(
        tester,
        'agent-app-motivation',
        'I have helped buyers find land across Negros for many years.',
      );
      await _tap(tester, find.byKey(const ValueKey('agent-app-consent')));
      await _tap(tester, find.widgetWithText(KsnButton, 'Submit application'));

      expect(setup.applications.log, hasLength(1));
      final payload = setup.applications.log.single;
      expect(payload['fullName'], 'Maya Santos');
      expect(payload['phone'], '+639171234567');
      expect(payload['serviceArea'], 'Bacolod City');
      expect(payload['experienceYears'], 5);
      expect(payload['specialties'], ['Residential Lot']);
      expect(
        payload['motivation'],
        'I have helped buyers find land across Negros for many years.',
      );

      expect(find.text('Under review'), findsWidgets);
      expect(find.text('Your application is in review.'), findsOneWidget);
      expect(find.text('Your application record'), findsOneWidget);
      expect(find.text('Application submitted'), findsOneWidget);
      expect(find.text('Tell us about your practice'), findsNothing);
      expect(
        find.widgetWithText(KsnButton, 'Submit application'),
        findsNothing,
      );
    });

    testWidgets(
      'form validation rejects bad phone, short motivation and consent',
      (tester) async {
        final setup = await _container();
        await _pump(tester, setup.container, '/become-agent');

        await _enter(tester, 'agent-app-phone', '123');
        await _tap(
          tester,
          find.widgetWithText(KsnButton, 'Submit application'),
        );
        expect(
          find.text('Enter a valid mobile number, like +63 917 000 0000.'),
          findsOneWidget,
        );

        await _enter(tester, 'agent-app-phone', '0918 555 0100');
        await _enter(tester, 'agent-app-motivation', 'Too short');
        await _tap(
          tester,
          find.widgetWithText(KsnButton, 'Submit application'),
        );
        expect(
          find.text('Choose at least one property specialty.'),
          findsOneWidget,
        );

        await _tap(
          tester,
          find.byKey(const ValueKey('agent-app-specialty-Farm Lot')),
        );
        await _tap(
          tester,
          find.widgetWithText(KsnButton, 'Submit application'),
        );
        expect(
          find.text(
            'Write at least 20 characters about why you want to join KSN.',
          ),
          findsOneWidget,
        );

        await _enter(
          tester,
          'agent-app-motivation',
          'I grew up on a farm and know every barangay road on the island.',
        );
        await _tap(
          tester,
          find.widgetWithText(KsnButton, 'Submit application'),
        );
        expect(
          find.text(
            'Confirm that these details are accurate before submitting.',
          ),
          findsOneWidget,
        );
        expect(setup.applications.log, isEmpty);
      },
    );

    testWidgets('server submit errors appear inline', (tester) async {
      final apps = FakeAgentApplicationsRepository()
        ..submitError = StateError('INVALID_MOTIVATION');
      final setup = await _container(applications: apps);
      await _pump(tester, setup.container, '/become-agent');

      await _tap(
        tester,
        find.byKey(const ValueKey('agent-app-specialty-Residential Lot')),
      );
      await _enter(
        tester,
        'agent-app-motivation',
        'I have helped buyers find land across Negros for many years.',
      );
      await _tap(tester, find.byKey(const ValueKey('agent-app-consent')));
      await _tap(tester, find.widgetWithText(KsnButton, 'Submit application'));

      expect(apps.log, hasLength(1));
      expect(
        find.text('Write a little more about why you want to join KSN.'),
        findsOneWidget,
      );
      expect(find.text('Tell us about your practice'), findsOneWidget);
    });

    testWidgets('rejected application shows feedback and can be resubmitted', (
      tester,
    ) async {
      final rejected = testAgentApplication(
        status: 'rejected',
        decisionNote: 'Please add your PRC licence number.',
        events: const [
          AgentApplicationEvent(
            id: 'e1',
            action: 'submitted',
            note: '',
            createdAt: '2026-12-23T01:00:00Z',
          ),
          AgentApplicationEvent(
            id: 'e2',
            action: 'rejected',
            note: 'Please add your PRC licence number.',
            createdAt: '2026-12-23T02:00:00Z',
          ),
        ],
      );
      final suite = await _container(
        applications: FakeAgentApplicationsRepository(application: rejected),
      );
      await _pump(tester, suite.container, '/become-agent');

      expect(find.text('Changes requested'), findsWidgets);
      expect(find.text('Let’s refine your application.'), findsOneWidget);
      expect(find.text('REAPPLY AFTER CHANGES'), findsOneWidget);
      expect(find.text('Update your details'), findsOneWidget);
      expect(
        find.text('Reviewer feedback: Please add your PRC licence number.'),
        findsOneWidget,
      );

      await _tap(tester, find.byKey(const ValueKey('agent-app-consent')));
      await _tap(tester, find.widgetWithText(KsnButton, 'Resubmit for review'));

      expect(suite.applications.log, hasLength(1));
      final payload = suite.applications.log.single;
      expect(payload['fullName'], 'Maria Santos');
      expect(payload['phone'], '+639171234567');
      expect(payload['specialties'], ['Residential Lot']);
      expect(payload['experienceYears'], 3);
      expect(find.text('Your application is in review.'), findsOneWidget);
      expect(find.text('Application resubmitted'), findsOneWidget);
      expect(find.text('REAPPLY AFTER CHANGES'), findsNothing);
    });

    testWidgets('active and revoked records hide the form', (tester) async {
      final activeSuite = await _container(
        applications: FakeAgentApplicationsRepository(
          application: testAgentApplication(
            status: 'active',
            events: const [
              AgentApplicationEvent(
                id: 'e1',
                action: 'submitted',
                note: '',
                createdAt: '2026-12-23T01:00:00Z',
              ),
              AgentApplicationEvent(
                id: 'e2',
                action: 'approved',
                note: '',
                createdAt: '2026-12-23T02:00:00Z',
              ),
            ],
          ),
        ),
      );
      await _pump(tester, activeSuite.container, '/become-agent');
      expect(find.text('Your advisor workspace is ready.'), findsOneWidget);
      expect(find.text('Active advisor'), findsWidgets);
      expect(find.text('Application approved'), findsOneWidget);
      expect(
        find.widgetWithText(KsnButton, 'Open agent workspace'),
        findsOneWidget,
      );
      expect(find.text('Tell us about your practice'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      final revokedSuite = await _container(
        applications: FakeAgentApplicationsRepository(
          application: testAgentApplication(
            status: 'revoked',
            decisionNote: 'Repeated marketplace policy violations.',
            events: const [
              AgentApplicationEvent(
                id: 'e1',
                action: 'submitted',
                note: '',
                createdAt: '2026-12-23T01:00:00Z',
              ),
              AgentApplicationEvent(
                id: 'e2',
                action: 'approved',
                note: '',
                createdAt: '2026-12-23T02:00:00Z',
              ),
              AgentApplicationEvent(
                id: 'e3',
                action: 'revoked',
                note: 'Repeated marketplace policy violations.',
                createdAt: '2026-12-23T03:00:00Z',
              ),
            ],
          ),
        ),
      );
      await _pump(tester, revokedSuite.container, '/become-agent');
      expect(find.text('Your agent access is closed.'), findsOneWidget);
      expect(find.text('Access revoked'), findsWidgets);
      expect(
        find.textContaining('Repeated marketplace policy violations.'),
        findsWidgets,
      );
      expect(find.text('Tell us about your practice'), findsNothing);
      expect(
        find.widgetWithText(KsnButton, 'Submit application'),
        findsNothing,
      );
    });

    testWidgets('load failure shows retry and recovers', (tester) async {
      final apps = FakeAgentApplicationsRepository()
        ..fetchError = StateError('offline');
      final setup = await _container(applications: apps);
      await _pump(tester, setup.container, '/become-agent');

      expect(find.text('We couldn’t load your application.'), findsOneWidget);
      expect(find.text('Bad state: offline'), findsOneWidget);

      apps.fetchError = null;
      await _tap(tester, find.widgetWithText(KsnButton, 'Try again'));
      expect(find.text('Tell us about your practice'), findsOneWidget);
    });

    testWidgets('profile entry card reflects advisor application status', (
      tester,
    ) async {
      final suite = await _container();
      final router = await _pump(tester, suite.container, '/buyer/profile');
      expect(find.text('Want to advise KSN buyers?'), findsOneWidget);
      await _tap(tester, find.widgetWithText(KsnButton, 'Become an agent'));
      expect(_uri(router).path, '/become-agent');
      expect(find.text('Tell us about your practice'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      final pendingSuite = await _container(
        applications: FakeAgentApplicationsRepository(
          application: testAgentApplication(status: 'pending'),
        ),
      );
      final pendingRouter = await _pump(
        tester,
        pendingSuite.container,
        '/buyer/profile',
      );
      expect(find.text('Under review'), findsOneWidget);
      await _tap(
        tester,
        find.widgetWithText(KsnButton, 'View application status'),
      );
      expect(_uri(pendingRouter).path, '/become-agent');
      expect(find.text('Your application is in review.'), findsOneWidget);
    });

    testWidgets('agent application screen fits 320px at 1.3 text scale', (
      tester,
    ) async {
      final formSuite = await _container();
      await formSuite.container.read(agentApplicationProvider.future);
      await _pumpScreen(
        tester,
        formSuite.container,
        const AgentApplicationScreen(),
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      final pendingSuite = await _container(
        applications: FakeAgentApplicationsRepository(
          application: testAgentApplication(status: 'pending'),
        ),
      );
      await pendingSuite.container.read(agentApplicationProvider.future);
      await _pumpScreen(
        tester,
        pendingSuite.container,
        const AgentApplicationScreen(),
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      final rejectedSuite = await _container(
        applications: FakeAgentApplicationsRepository(
          application: testAgentApplication(
            status: 'rejected',
            decisionNote:
                'Please attach a clearer copy of your PRC licence and confirm your service area.',
          ),
        ),
      );
      await rejectedSuite.container.read(agentApplicationProvider.future);
      await _pumpScreen(
        tester,
        rejectedSuite.container,
        const AgentApplicationScreen(),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
