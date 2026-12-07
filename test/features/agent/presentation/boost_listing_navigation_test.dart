import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_screens.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_overlay.dart';

void main() {
  GoRouter makeRouter(String initialLocation) => GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: '/agent/dashboard',
        builder: (_, _) => const Scaffold(body: Text('Agent dashboard')),
      ),
      GoRoute(
        path: '/source',
        builder: (context, _) => Scaffold(
          body: TextButton(
            onPressed: () => context.push('/agent/boost-listing?lot=silay-500'),
            child: const Text('Open boost'),
          ),
        ),
      ),
      GoRoute(
        path: '/agent/listing-published',
        pageBuilder: (_, state) => KsnOverlayPage<void>(
          key: state.pageKey,
          child: const KsnOverlay(child: ListingPublishedScreen()),
        ),
      ),
      GoRoute(
        path: '/agent/boost-listing',
        builder: (_, state) => BoostListingScreen(
          lotId: state.uri.queryParameters['lot'] ?? 'silay-500',
        ),
      ),
    ],
  );

  Future<GoRouter> showScreen(WidgetTester tester, String path) async {
    tester.view.physicalSize = const Size(1024, 1024);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = makeRouter(path);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(theme: buildKsnTheme(), routerConfig: router),
    );
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets('back returns to the previous screen when boost is pushed', (
    tester,
  ) async {
    await showScreen(tester, '/source');
    await tester.tap(find.text('Open boost'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('Open boost'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('back goes to dashboard after the publication replacement', (
    tester,
  ) async {
    final router = await showScreen(tester, '/agent/listing-published');
    await tester.tap(find.text('Boost Listing'));
    await tester.pumpAndSettle();
    expect(router.canPop(), isFalse);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('Agent dashboard'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('back goes to dashboard for a direct boost link', (tester) async {
    await showScreen(tester, '/agent/boost-listing?lot=silay-500');
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('Agent dashboard'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
