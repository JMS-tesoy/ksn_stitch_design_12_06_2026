import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/models/models.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';

import 'support/fake_auth_service.dart';
import 'support/fake_repositories.dart';

void _ignoreOverflows() {
  final original = FlutterError.onError;
  FlutterError.onError = (d) {
    if (!d.exceptionAsString().contains('overflowed')) original?.call(d);
  };
  addTearDown(() => FlutterError.onError = original);
}

enum _Persona { signedOut, buyer, pendingAgent, activeAgent }

enum _Outcome { stay, login, buyerHome, agentHome, agentInbox }

class _MatrixEntry {
  const _MatrixEntry(this.location, this.expected);

  final String location;
  final Map<_Persona, _Outcome> expected;
}

// Each route starts from that location directly, which is the same entry path
// used by a cold start, a deep link, or a restored first route.
const _matrix = <_MatrixEntry>[
  _MatrixEntry('/buyer/home', {
    _Persona.signedOut: _Outcome.stay,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/buyer/map', {
    _Persona.signedOut: _Outcome.stay,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/buyer/saved', {
    _Persona.signedOut: _Outcome.stay,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/buyer/profile', {
    _Persona.signedOut: _Outcome.stay,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/messages', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentInbox,
  }),
  _MatrixEntry('/agent/inbox', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.buyerHome,
    _Persona.pendingAgent: _Outcome.buyerHome,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/compare-lots', {
    _Persona.signedOut: _Outcome.stay,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/filter-sheet', {
    _Persona.signedOut: _Outcome.stay,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/results', {
    _Persona.signedOut: _Outcome.stay,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/buying-guide', {
    _Persona.signedOut: _Outcome.stay,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/loan-calculator?lot=KSN01', {
    _Persona.signedOut: _Outcome.stay,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/map-filter-overlay', {
    _Persona.signedOut: _Outcome.stay,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/reservation-confirmed?ref=KSN-R-1', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/buyer/inquiries', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/buyer/offers', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/buyer/offers/KSN-O-1', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/buyer/reservations', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/buyer/reservations/KSN-R-1', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/buyer/reservations/KSN-R-1/handover', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/buyer/workspace', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/buyer/workspace/evaluations', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/buyer/workspace/evaluate?listing=KSN01', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/buyer/workspace/evaluations/eval-1', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/buyer/workspace/evaluations/eval-1/edit', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/buyer/workspace/board', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/buyer/workspace/compare', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/buyer/workspace/checklist?listing=KSN01', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/buyer/workspace/visit-notes?listing=KSN01', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/buyer/workspace/affordability?listing=KSN01', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/buyer/workspace/preferences', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/buyer/workspace/questions?listing=KSN01', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/buyer/workspace/location?listing=KSN01', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/buyer/workspace/next-steps', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/profile/edit', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/profile/security', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/profile/settings', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/profile/visits', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/become-agent', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/booking-confirmation?ref=KSN-V-1', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/property/KSN01', {
    _Persona.signedOut: _Outcome.stay,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/property/KSN01/gallery', {
    _Persona.signedOut: _Outcome.stay,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/property/KSN01/inquiry', {
    _Persona.signedOut: _Outcome.stay,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/property/KSN01/offer', {
    _Persona.signedOut: _Outcome.stay,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/property/KSN01/reserve', {
    _Persona.signedOut: _Outcome.stay,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/property/KSN01/schedule-visit', {
    _Persona.signedOut: _Outcome.stay,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/search', {
    _Persona.signedOut: _Outcome.stay,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/notifications', {
    _Persona.signedOut: _Outcome.stay,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/auth/complete-profile', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.stay,
    _Persona.pendingAgent: _Outcome.stay,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/auth?mode=login', {
    _Persona.signedOut: _Outcome.stay,
    _Persona.buyer: _Outcome.buyerHome,
    _Persona.pendingAgent: _Outcome.buyerHome,
    _Persona.activeAgent: _Outcome.agentHome,
  }),
  _MatrixEntry('/agent/dashboard', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.buyerHome,
    _Persona.pendingAgent: _Outcome.buyerHome,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/agent/leads', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.buyerHome,
    _Persona.pendingAgent: _Outcome.buyerHome,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/agent/listings', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.buyerHome,
    _Persona.pendingAgent: _Outcome.buyerHome,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/agent/post-listing', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.buyerHome,
    _Persona.pendingAgent: _Outcome.buyerHome,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/agent/visits', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.buyerHome,
    _Persona.pendingAgent: _Outcome.buyerHome,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/agent/offers', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.buyerHome,
    _Persona.pendingAgent: _Outcome.buyerHome,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/agent/reservations', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.buyerHome,
    _Persona.pendingAgent: _Outcome.buyerHome,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/agent/reservations/KSN-R-1/handover', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.buyerHome,
    _Persona.pendingAgent: _Outcome.buyerHome,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/agent/verification', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.buyerHome,
    _Persona.pendingAgent: _Outcome.buyerHome,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/agent/billing', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.buyerHome,
    _Persona.pendingAgent: _Outcome.buyerHome,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/agent/profile', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.buyerHome,
    _Persona.pendingAgent: _Outcome.buyerHome,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/agent/co-broke', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.buyerHome,
    _Persona.pendingAgent: _Outcome.buyerHome,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/agent/post-listing?id=KSN01', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.buyerHome,
    _Persona.pendingAgent: _Outcome.buyerHome,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/agent/listing-published', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.buyerHome,
    _Persona.pendingAgent: _Outcome.buyerHome,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/agent/listing-published?lot=KSN01', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.buyerHome,
    _Persona.pendingAgent: _Outcome.buyerHome,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/agent/boost-listing', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.buyerHome,
    _Persona.pendingAgent: _Outcome.buyerHome,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/agent/boost-listing?lot=KSN01', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.buyerHome,
    _Persona.pendingAgent: _Outcome.buyerHome,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/agent/inbox?thread=t1', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.buyerHome,
    _Persona.pendingAgent: _Outcome.buyerHome,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/agent/flyer', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.buyerHome,
    _Persona.pendingAgent: _Outcome.buyerHome,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/agent/analytics', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.buyerHome,
    _Persona.pendingAgent: _Outcome.buyerHome,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/agent/flyer?lot=KSN01', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.buyerHome,
    _Persona.pendingAgent: _Outcome.buyerHome,
    _Persona.activeAgent: _Outcome.stay,
  }),
  _MatrixEntry('/agent/analytics?lot=KSN01', {
    _Persona.signedOut: _Outcome.login,
    _Persona.buyer: _Outcome.buyerHome,
    _Persona.pendingAgent: _Outcome.buyerHome,
    _Persona.activeAgent: _Outcome.stay,
  }),
];

FakeAuthService _authFor(_Persona persona) {
  final auth = FakeAuthService();
  switch (persona) {
    case _Persona.signedOut:
      break;
    case _Persona.buyer:
      auth.restoreProfile = testProfile(id: 'buyer-1');
    case _Persona.pendingAgent:
      auth.restoreProfile = testProfile(
        id: 'agent-pending',
        role: UserRole.agent,
        agentStatus: 'pending',
        email: 'pending@example.com',
      );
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

Future<ProviderContainer> _container(_Persona persona) async {
  final auth = _authFor(persona);
  final catalog = [
    testListing(),
    testListing(id: 'KSN99', slug: 'ksn99', title: 'Sunrise Ridge Estate Lot'),
  ];
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      listingsRepositoryProvider.overrideWithValue(
        FakeListingsRepository(catalog),
      ),
      favoritesRepositoryProvider.overrideWithValue(FakeFavoritesRepository()),
      viewingsRepositoryProvider.overrideWithValue(
        FakeViewingsRepository(
          viewings: [testViewing(reference: 'KSN-V-1', listingId: 'KSN01')],
        ),
      ),
      messagesRepositoryProvider.overrideWithValue(
        FakeMessagesRepository([
          testThread(
            id: 't1',
            messages: [testMessage(body: 'Hello advisor')],
          ),
        ]),
      ),
      notificationsRepositoryProvider.overrideWithValue(
        FakeNotificationsRepository(),
      ),
      offersRepositoryProvider.overrideWithValue(
        FakeOffersRepository([testOffer(reference: 'KSN-O-1')]),
      ),
      reservationsRepositoryProvider.overrideWithValue(
        FakeReservationsRepository(
          reservations: [testReservation(reference: 'KSN-R-1')],
        ),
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
      workspaceRepositoryProvider.overrideWithValue(FakeWorkspaceRepository()),
      agentGrowthRepositoryProvider.overrideWithValue(
        FakeAgentGrowthRepository(),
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
  tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final router = createAppRouter(
    () => container.read(authProvider),
    initialLocation: initialLocation,
  );
  addTearDown(router.dispose);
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

void main() {
  group('route matrix', () {
    for (final entry in _matrix) {
      for (final persona in _Persona.values) {
        final outcome = entry.expected[persona]!;
        testWidgets('${entry.location} as ${persona.name} -> ${outcome.name}', (
          tester,
        ) async {
          final container = await _container(persona);
          final router = await _pump(tester, container, entry.location);
          final uri = router.state.uri;

          switch (outcome) {
            case _Outcome.stay:
              expect(uri.toString(), entry.location);
            case _Outcome.login:
              expect(uri.path, '/auth');
              expect(uri.queryParameters['mode'], 'login');
              expect(uri.queryParameters['redirect'], entry.location);
            case _Outcome.buyerHome:
              expect(uri.toString(), '/buyer/home');
            case _Outcome.agentHome:
              expect(uri.toString(), '/agent/dashboard');
            case _Outcome.agentInbox:
              expect(uri.toString(), '/agent/inbox');
          }
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group('legacy agent chat links', () {
    testWidgets('active agent lands on the agent inbox with its thread', (
      tester,
    ) async {
      final container = await _container(_Persona.activeAgent);
      final router = await _pump(
        tester,
        container,
        '/agent/messages?thread=t1',
      );
      expect(router.state.uri.toString(), '/agent/inbox?thread=t1');
      expect(tester.takeException(), isNull);
    });

    testWidgets('buyer falls back to buyer messages', (tester) async {
      final container = await _container(_Persona.buyer);
      final router = await _pump(
        tester,
        container,
        '/agent/messages?thread=t1',
      );
      expect(router.state.uri.toString(), '/messages?thread=t1');
      expect(tester.takeException(), isNull);
    });

    testWidgets('signed-out link keeps the thread through login', (
      tester,
    ) async {
      final container = await _container(_Persona.signedOut);
      final router = await _pump(
        tester,
        container,
        '/agent/messages?thread=t1',
      );
      final uri = router.state.uri;
      expect(uri.path, '/auth');
      expect(uri.queryParameters['mode'], 'login');
      expect(uri.queryParameters['redirect'], '/messages?thread=t1');
      expect(tester.takeException(), isNull);
    });
  });
}
