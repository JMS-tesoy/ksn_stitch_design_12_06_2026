import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_landing.dart';
import 'package:ksn_stitch_design_12_06_2026/models/listing.dart';
import 'package:ksn_stitch_design_12_06_2026/models/models.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/state/listings_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/notifications_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_overlay.dart';

import 'support/fake_auth_service.dart';
import 'support/fake_repositories.dart';

void _ignoreOverflows() {
  final original = FlutterError.onError;
  FlutterError.onError = (d) {
    if (!d.exceptionAsString().contains('overflowed')) original?.call(d);
  };
  addTearDown(() => FlutterError.onError = original);
}

enum _Persona { signedOut, buyer, activeAgent }

FakeAuthService _authFor(_Persona persona) {
  final auth = FakeAuthService();
  switch (persona) {
    case _Persona.signedOut:
      break;
    case _Persona.buyer:
      auth.restoreProfile = testProfile(id: 'buyer-1');
    case _Persona.activeAgent:
      auth.restoreProfile = testProfile(
        id: 'agent-1',
        role: UserRole.agent,
        agentStatus: 'active',
        email: 'agent@example.com',
      );
  }
  return auth;
}

Future<
  ({
    ProviderContainer container,
    FakeNotificationsRepository notifications,
    FakeMessagesRepository messages,
  })
>
_container({
  FakeAuthService? auth,
  _Persona persona = _Persona.buyer,
  List<AppNotification> notifications = const [],
  List<InquiryThread> threads = const [],
}) async {
  final service = auth ?? _authFor(persona);
  final catalog = [testListing()];
  final notificationsRepo = FakeNotificationsRepository(notifications);
  final messagesRepo = FakeMessagesRepository(threads);
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(service),
      listingsRepositoryProvider.overrideWithValue(
        FakeListingsRepository(catalog),
      ),
      favoritesRepositoryProvider.overrideWithValue(FakeFavoritesRepository()),
      viewingsRepositoryProvider.overrideWithValue(FakeViewingsRepository()),
      messagesRepositoryProvider.overrideWithValue(messagesRepo),
      notificationsRepositoryProvider.overrideWithValue(notificationsRepo),
      offersRepositoryProvider.overrideWithValue(FakeOffersRepository()),
      reservationsRepositoryProvider.overrideWithValue(
        FakeReservationsRepository(),
      ),
      agentApplicationsRepositoryProvider.overrideWithValue(
        FakeAgentApplicationsRepository(),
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
  addTearDown(service.dispose);
  container.read(authProvider);
  for (var i = 0; i < 5; i++) {
    await Future<void>.microtask(() {});
  }
  return (
    container: container,
    notifications: notificationsRepo,
    messages: messagesRepo,
  );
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
    onLinkNoticeHandled: () =>
        container.read(authProvider.notifier).clearLinkNotice(),
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(theme: buildKsnTheme(), routerConfig: router),
    ),
  );
  await _pumpTransition(tester);
  return router;
}

Future<void> _pumpTransition(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _systemBack(WidgetTester tester) async {
  final message = const JSONMethodCodec().encodeMethodCall(
    const MethodCall('popRoute'),
  );
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/navigation',
    message,
    (_) {},
  );
  await _pumpTransition(tester);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await _pumpTransition(tester);
}

class _TrackerAuthService extends FakeAuthService {
  @override
  Stream<AuthLinkNotice> get linkNotices =>
      AuthLandingTracker.instance.linkNotices;

  @override
  AuthLanding? consumePendingLanding() =>
      AuthLandingTracker.instance.consumeLanding();

  @override
  AuthLinkNotice? takePendingLinkNotice() =>
      AuthLandingTracker.instance.takeLatestNotice();
}

void main() {
  group('system back and overlays', () {
    testWidgets('system back closes an overlay then pops the route beneath', (
      tester,
    ) async {
      final setup = await _container();
      await setup.container.read(listingsProvider.future);
      final router = await _pump(tester, setup.container, '/buyer/home');

      unawaited(router.push('/search'));
      await _pumpTransition(tester);
      expect(router.state.uri.path, '/search');

      unawaited(router.push('/filter-sheet'));
      await _pumpTransition(tester);
      expect(router.state.uri.path, '/filter-sheet');
      expect(find.text('Filters'), findsOneWidget);

      await _systemBack(tester);
      expect(router.state.uri.path, '/search');
      expect(find.text('Filters'), findsNothing);

      await _systemBack(tester);
      expect(router.state.uri.path, '/buyer/home');
      expect(tester.takeException(), isNull);
    });

    testWidgets('tapping the scrim dismisses the map filter overlay', (
      tester,
    ) async {
      final setup = await _container();
      final router = await _pump(tester, setup.container, '/search');
      unawaited(router.push('/map-filter-overlay'));
      await _pumpTransition(tester);

      expect(router.state.uri.path, '/map-filter-overlay');
      expect(find.text('Map display & pins'), findsOneWidget);

      final scrim = find
          .descendant(
            of: find.byType(KsnOverlay),
            matching: find.byType(GestureDetector),
          )
          .first;
      await tester.tapAt(tester.getTopLeft(scrim) + const Offset(8, 8));
      await _pumpTransition(tester);

      expect(router.state.uri.path, '/search');
      expect(find.text('Map display & pins'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('system back on a first-route deep link does not crash', (
      tester,
    ) async {
      final setup = await _container();
      final router = await _pump(tester, setup.container, '/search');

      await _systemBack(tester);

      expect(router.state.uri.path, '/search');
      expect(tester.takeException(), isNull);
    });

    testWidgets('deep-linked overlay dismiss falls back to the role home', (
      tester,
    ) async {
      final buyer = await _container();
      final buyerRouter = await _pump(tester, buyer.container, '/filter-sheet');
      expect(find.text('Filters'), findsOneWidget);

      await _tap(tester, find.byIcon(Icons.close));
      expect(buyerRouter.state.uri.path, '/buyer/home');
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Filters'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      final agent = await _container(persona: _Persona.activeAgent);
      final agentRouter = await _pump(
        tester,
        agent.container,
        '/map-filter-overlay',
      );
      expect(find.text('Map display & pins'), findsOneWidget);

      await _tap(tester, find.byIcon(Icons.close));
      expect(agentRouter.state.uri.path, '/agent/dashboard');
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Map display & pins'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('deep links and notification links', () {
    testWidgets('signed-out legacy chat link keeps its thread through login', (
      tester,
    ) async {
      final setup = await _container(persona: _Persona.signedOut);
      final router = await _pump(
        tester,
        setup.container,
        '/agent/messages?thread=t1',
      );

      final uri = router.state.uri;
      expect(uri.path, '/auth');
      expect(uri.queryParameters['mode'], 'login');
      expect(uri.queryParameters['redirect'], '/messages?thread=t1');
    });

    testWidgets('legacy buyer chat link lands on the requested thread', (
      tester,
    ) async {
      final setup = await _container(
        threads: [
          testThread(
            id: 't1',
            messages: [testMessage(body: 'Is the title clean?')],
          ),
        ],
      );
      final router = await _pump(
        tester,
        setup.container,
        '/buyer/messages?thread=t1',
      );

      expect(router.state.uri.toString(), '/messages?thread=t1');
      expect(find.text('Is the title clean?'), findsOneWidget);
    });

    testWidgets('notification chat link opens that thread and marks it read', (
      tester,
    ) async {
      final setup = await _container(
        persona: _Persona.activeAgent,
        notifications: const [
          AppNotification(
            id: 'n4',
            type: 'message',
            title: 'New buyer inquiry',
            body: 'Open the conversation from your listing.',
            createdAt: '2026-12-23T01:00:00Z',
            read: false,
            href: '/agent/messages?thread=t1',
          ),
        ],
        threads: [
          testThread(
            id: 't1',
            messages: [testMessage(body: 'Is the title clean?')],
          ),
        ],
      );
      await setup.container.read(notificationsProvider.future);
      await setup.container.read(listingsProvider.future);
      final router = await _pump(tester, setup.container, '/notifications');

      await _tap(tester, find.text('New buyer inquiry'));

      expect(setup.notifications.log, contains('read:n4:agent-1'));
      expect(router.state.uri.toString(), '/agent/inbox?thread=t1');
      expect(find.text('Is the title clean?'), findsOneWidget);
    });
  });

  group('auth callbacks', () {
    setUp(() => AuthLandingTracker.instance.resetForTest());
    tearDown(() => AuthLandingTracker.instance.resetForTest());

    testWidgets('recovery callback opens the reset-password landing', (
      tester,
    ) async {
      expect(
        authDeepLinkPredicate(
          Uri.parse('ksnpropertyfinder://auth-callback/recovery?code=abc'),
        ),
        isTrue,
      );
      final auth = _TrackerAuthService()..restoreProfile = testProfile();
      final setup = await _container(auth: auth);
      final router = await _pump(tester, setup.container, '/buyer/home');

      expect(router.state.uri.path, '/auth/reset-password');
      expect(find.text('Set a new password'), findsOneWidget);
    });

    testWidgets('confirmation callback opens the verified landing', (
      tester,
    ) async {
      expect(
        authDeepLinkPredicate(
          Uri.parse('ksnpropertyfinder://auth-callback/confirm?code=abc'),
        ),
        isTrue,
      );
      final auth = _TrackerAuthService()
        ..restoreProfile = testProfile(emailConfirmed: true);
      final setup = await _container(auth: auth);
      final router = await _pump(tester, setup.container, '/buyer/home');

      expect(router.state.uri.path, '/auth/account-verified');
      expect(find.text('Account verified'), findsOneWidget);
    });

    testWidgets('expired callback error routes to the verify-email notice', (
      tester,
    ) async {
      expect(
        authDeepLinkPredicate(
          Uri.parse(
            'ksnpropertyfinder://auth-callback/confirm?error=access_denied',
          ),
        ),
        isTrue,
      );
      final auth = _TrackerAuthService();
      final setup = await _container(auth: auth);
      final router = await _pump(tester, setup.container, '/buyer/home');

      final uri = router.state.uri;
      expect(uri.path, '/auth/verify-email');
      expect(uri.queryParameters['notice'], 'link-expired');
      expect(
        find.text('This link is invalid or has expired. Request a new one.'),
        findsOneWidget,
      );
    });

    testWidgets('custom-scheme callback never renders as an app route', (
      tester,
    ) async {
      final setup = await _container();
      final router = await _pump(
        tester,
        setup.container,
        'ksnpropertyfinder://auth-callback/confirm?code=abc',
      );

      expect(router.state.uri.path, '/splash');
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });
  });
}
