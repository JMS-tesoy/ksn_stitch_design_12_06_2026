import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/main.dart';
import 'package:ksn_stitch_design_12_06_2026/models/models.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/router/navigation.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/buyer/buyer_account.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/buyer/buyer_discovery.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_widgets.dart';

class _FixedRole extends RoleNotifier {
  _FixedRole(this.role);
  final UserRole role;

  @override
  UserRole build() => role;
}

Future<void> _pumpRouter(
  WidgetTester tester,
  GoRouter router, {
  UserRole role = UserRole.buyer,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [roleProvider.overrideWith(() => _FixedRole(role))],
      child: MaterialApp.router(
        theme: buildKsnTheme(),
        routerConfig: router,
      ),
    ),
  );
  await tester.pump();
}

void _ignoreOverflows() {
  final original = FlutterError.onError;
  FlutterError.onError = (d) {
    if (!d.exceptionAsString().contains('overflowed')) original?.call(d);
  };
  addTearDown(() => FlutterError.onError = original);
}

void main() {
  testWidgets('app boots to the splash screen', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    // The test font (Ahem) is much wider than Inter, so ignore overflow reports.
    final original = FlutterError.onError;
    FlutterError.onError = (d) {
      if (!d.exceptionAsString().contains('overflowed')) original?.call(d);
    };
    addTearDown(() => FlutterError.onError = original);

    await tester.pumpWidget(const ProviderScope(child: KsnApp()));
    expect(find.text('Find your land in Negros.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('buyer messages use the buyer-side conversation layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: MessagesScreen())),
    );

    expect(find.text('Clarisse S.'), findsOneWidget);
    expect(find.text('Message Clarisse…'), findsOneWidget);
    expect(find.textContaining('Hi Clarisse,'), findsOneWidget);
    expect(find.textContaining('Yes! It\'s still available.'), findsOneWidget);
  });

  testWidgets('agent messages use the agent-side conversation layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(324 * 3, 700 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: MessagesScreen(isAgent: true))),
    );

    expect(find.text('Agent'), findsOneWidget);
    expect(find.text('Juan D.'), findsOneWidget);
    expect(find.text('Reply to Juan…'), findsOneWidget);
    expect(find.textContaining('Hi Clarisse,'), findsOneWidget);
    expect(
      find.textContaining('Hi Juan! Yes, it\'s available.'),
      findsOneWidget,
    );
  });

  testWidgets('site visits fit narrow screens with larger text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320 * 3, 700 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildKsnTheme(),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: const MySiteVisitsScreen(),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });

  // Regression: Home's carousel and chip rows used to sit in height-clamped
  // boxes that overflowed or clipped as text scaled. Pump the real HomeScreen
  // and require the cards and chips to grow with text; a hardcoded height
  // clamp reintroduced in production code fails this test.
  testWidgets('HomeScreen lots and chips size to content as text scales', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    // The Ahem test font is much wider than Inter, so unrelated rows overflow.
    _ignoreOverflows();

    Future<({double chip, double card})> pumpAt(double scale) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: buildKsnTheme(),
            home: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: const Scaffold(body: HomeScreen()),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      return (
        chip: tester.getSize(find.byType(KsnChip).first).height,
        card: tester.getSize(find.byType(KsnLotCard).first).height,
      );
    }

    final base = await pumpAt(1.0);
    expect(find.text('Featured lots'), findsOneWidget);
    expect(base.chip, greaterThanOrEqualTo(36.0));

    final scaled = await pumpAt(1.3);
    expect(scaled.chip, greaterThan(base.chip));
    expect(scaled.card, greaterThan(base.card));
  });

  testWidgets('legacy /auth/login URL opens the Log in form', (tester) async {
    _ignoreOverflows();
    final router = createAppRouter(
      () => UserRole.buyer,
      initialLocation: '/auth/login',
    );
    await _pumpRouter(tester, router);
    await tester.pump();
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Create your account'), findsNothing);
    expect(
      router.routerDelegate.currentConfiguration.uri.toString(),
      '/auth?mode=login',
    );
  });

  testWidgets('agent chat layout comes from role, not the URL', (tester) async {
    _ignoreOverflows();
    final router = createAppRouter(
      () => UserRole.buyer,
      initialLocation: '/messages?as=agent',
    );
    await _pumpRouter(tester, router, role: UserRole.buyer);
    await tester.pump();
    expect(find.text('Message Clarisse…'), findsOneWidget);
    expect(find.text('Juan D.'), findsNothing);
  });

  testWidgets('legacy message URLs redirect to the pushed chat route', (
    tester,
  ) async {
    _ignoreOverflows();
    final router = createAppRouter(
      () => UserRole.agent,
      initialLocation: '/agent/messages',
    );
    await _pumpRouter(tester, router, role: UserRole.agent);
    await tester.pump();
    expect(
      router.routerDelegate.currentConfiguration.uri.toString(),
      '/messages',
    );
    expect(find.text('Juan D.'), findsOneWidget);
  });

  testWidgets('buyers deep-linking the agent area land on buyer home', (
    tester,
  ) async {
    _ignoreOverflows();
    final router = createAppRouter(
      () => UserRole.buyer,
      initialLocation: '/agent/dashboard',
    );
    await _pumpRouter(tester, router);
    await tester.pump();
    expect(
      router.routerDelegate.currentConfiguration.uri.path,
      '/buyer/home',
    );
  });

  testWidgets('unknown routes show NotFound without echoing the URL', (
    tester,
  ) async {
    _ignoreOverflows();
    final router = createAppRouter(
      () => UserRole.buyer,
      initialLocation: '/nope?token=secret',
    );
    await _pumpRouter(tester, router);
    expect(find.text('We could not find that page'), findsOneWidget);
    expect(find.textContaining('/nope'), findsNothing);
    expect(find.textContaining('secret'), findsNothing);
  });

  testWidgets('ksnPop on a first-route screen falls back to the role home', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/detail',
      routes: [
        GoRoute(
          path: '/detail',
          builder: (c, s) => Scaffold(
            body: TextButton(
              onPressed: () => ksnPop(c),
              child: const Text('back'),
            ),
          ),
        ),
        GoRoute(
          path: '/buyer/home',
          builder: (c, s) => const Scaffold(body: Text('buyer home')),
        ),
        GoRoute(
          path: '/agent/dashboard',
          builder: (c, s) => const Scaffold(body: Text('agent home')),
        ),
      ],
    );
    await _pumpRouter(tester, router, role: UserRole.agent);
    await tester.tap(find.text('back'));
    await tester.pumpAndSettle();
    expect(find.text('agent home'), findsOneWidget);
  });
}
