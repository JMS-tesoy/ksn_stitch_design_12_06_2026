import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/models/listing.dart';
import 'package:ksn_stitch_design_12_06_2026/models/models.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/state/messages_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';

import 'support/fake_auth_service.dart';
import 'support/fake_repositories.dart';

FakeAuthService _agentAuth() => FakeAuthService()
  ..restoreProfile = testProfile(
    id: 'agent-1',
    name: 'Maya Cruz',
    role: UserRole.agent,
    agentStatus: 'active',
    email: 'agent@example.com',
  );

void _ignoreOverflows() {
  final original = FlutterError.onError;
  FlutterError.onError = (d) {
    if (!d.exceptionAsString().contains('overflowed')) original?.call(d);
  };
  addTearDown(() => FlutterError.onError = original);
}

Future<ProviderContainer> _appContainer({
  required FakeMessagesRepository messages,
  List<Listing> catalog = const [],
}) async {
  final auth = _agentAuth();
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      listingsRepositoryProvider.overrideWithValue(
        FakeListingsRepository(catalog),
      ),
      favoritesRepositoryProvider.overrideWithValue(FakeFavoritesRepository()),
      viewingsRepositoryProvider.overrideWithValue(FakeViewingsRepository()),
      messagesRepositoryProvider.overrideWithValue(messages),
      notificationsRepositoryProvider.overrideWithValue(
        FakeNotificationsRepository(),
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

Future<GoRouter> _pump(
  WidgetTester tester,
  ProviderContainer container,
  String initialLocation,
) async {
  _ignoreOverflows();
  tester.view.physicalSize = const Size(390 * 3, 1600 * 3);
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
  testWidgets('agent inbox lists threads, opens one, marks it read and replies', (
    tester,
  ) async {
    final fake = FakeMessagesRepository([
      testThread(
        id: 't1',
        buyerName: 'Maria Santos',
        advisorUnread: 1,
        messages: [
          testMessage(
            id: 'm1',
            body: 'Is the title clean?',
            sentAt: '2026-12-20T01:05:00Z',
          ),
        ],
      ),
      testThread(
        id: 't2',
        listingId: 'KSN99',
        buyerName: 'Jose Rivera',
        messages: [
          testMessage(
            id: 'm2',
            body: 'Thanks, noted.',
            fromBuyer: false,
            sentAt: '2026-12-21T02:00:00Z',
          ),
        ],
      ),
    ])..sendAs = 'advisor';
    final container = await _appContainer(
      messages: fake,
      catalog: [
        testListing(id: 'KSN01', title: 'Bunga coastal lot'),
        testListing(
          id: 'KSN99',
          slug: 'ksn99',
          title: 'Sunrise Ridge Estate Lot',
        ),
      ],
    );
    await _pump(tester, container, '/agent/inbox');

    expect(find.text('Inquiries'), findsOneWidget);
    expect(find.text('1 unread'), findsOneWidget);
    expect(find.text('Jose Rivera'), findsOneWidget);
    expect(find.text('Maria Santos'), findsOneWidget);
    expect(find.text('SUNRISE RIDGE ESTATE LOT'), findsOneWidget);
    expect(find.text('BUNGA COASTAL LOT'), findsOneWidget);
    expect(find.text('You: Thanks, noted.'), findsOneWidget);
    expect(find.text('Is the title clean?'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Jose Rivera')).dy,
      lessThan(tester.getTopLeft(find.text('Maria Santos')).dy),
    );

    await tester.tap(find.byKey(const ValueKey('inbox-thread-t1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Buyer inquiry'), findsOneWidget);
    expect(find.text('Bunga coastal lot'), findsOneWidget);
    expect(find.text('Reply to Maria Santos…'), findsOneWidget);
    expect(fake.log, contains('read:t1'));
    expect(container.read(advisorUnreadMessagesProvider), 0);

    await tester.enterText(find.byType(TextField), 'Yes, clean title.');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('inbox-send')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(fake.log, contains('message:t1:Yes, clean title.'));
    expect(find.text('Yes, clean title.'), findsOneWidget);
    expect(
      find.text('Reply sent. The buyer has been notified in KSN.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('inbox-back-to-list')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('You: Yes, clean title.'), findsOneWidget);
  });

  test('advisor unread count sums only the agent threads', () async {
    final auth = _agentAuth();
    final fake = FakeMessagesRepository([
      testThread(
        id: 't1',
        buyerName: 'Maria Santos',
        advisorUnread: 2,
        unread: 4,
        messages: [testMessage(id: 'm1', body: 'Hello')],
      ),
      testThread(
        id: 't2',
        agentId: 'agent-2',
        advisorUnread: 1,
        messages: [testMessage(id: 'm2', body: 'Other')],
      ),
      testThread(
        id: 't3',
        advisorUnread: 3,
        messages: [testMessage(id: 'm3', body: 'Latest')],
      ),
    ]);
    final container = ProviderContainer(
      overrides: [
        authServiceProvider.overrideWithValue(auth),
        messagesRepositoryProvider.overrideWithValue(fake),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(auth.dispose);
    container.read(authProvider);
    for (var i = 0; i < 5; i++) {
      await Future<void>.microtask(() {});
    }
    await container.read(messagesProvider.future);

    expect(
      container.read(agentThreadsProvider).map((t) => t.id).toList(),
      ['t1', 't3'],
    );
    expect(container.read(advisorUnreadMessagesProvider), 5);

    await container.read(messagesProvider.notifier).markRead('t1', advisor: true);
    expect(container.read(advisorUnreadMessagesProvider), 3);
    expect(fake.log, contains('read:t1'));
    final t1 = container
        .read(agentThreadsProvider)
        .firstWhere((t) => t.id == 't1');
    expect(t1.advisorUnread, 0);
    expect(t1.unread, 4);
  });

  testWidgets('agent dashboard card and dock both open the inbox', (
    tester,
  ) async {
    final fake = FakeMessagesRepository([
      testThread(
        id: 't1',
        buyerName: 'Maria Santos',
        advisorUnread: 2,
        messages: [testMessage(id: 'm1', body: 'Hello')],
      ),
    ]);
    final container = await _appContainer(
      messages: fake,
      catalog: [testListing()],
    );
    final router = await _pump(tester, container, '/agent/dashboard');

    expect(find.text('2 unread'), findsOneWidget);
    await tester.tap(find.text('Buyer conversations in KSN'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(router.state.uri.toString(), '/agent/inbox');
    expect(find.text('Inquiries'), findsOneWidget);

    router.go('/agent/dashboard');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Messages'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(router.state.uri.path, '/agent/inbox');
  });
}
