import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/buyer/buyer_account.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/property/property_screens.dart';

void main() {
  for (final (width, scale) in [(390.0, 1.0), (320.0, 1.0), (320.0, 1.3)]) {
    testWidgets('site visit cards fit at $width, text scale $scale', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: const MySiteVisitsScreen(),
          ),
        ),
      );

      for (final label in [
        'Confirmed',
        '#KSN-8492',
        'Wed, Dec 9 · 10:30 AM',
        'Pending',
        '#KSN-8510',
        'Sat, Dec 12 · 2:00 PM',
      ]) {
        expect(find.text(label), findsOneWidget);
        final rect = tester.getRect(find.text(label));
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(width));
      }
      final id = tester.getRect(find.text('#KSN-8492'));
      final date = tester.getRect(find.text('Wed, Dec 9 · 10:30 AM'));
      expect(id.overlaps(date), isFalse);
      await tester.tap(find.text('Past (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Completed'), findsOneWidget);
      expect(find.text('#KSN-8314'), findsOneWidget);
      expect(find.text('Nov 24 · 9:30 AM'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('visit date stays right aligned when there is room', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: MySiteVisitsScreen()));
    final id = tester.getRect(find.text('#KSN-8492'));
    final date = tester.getRect(find.text('Wed, Dec 9 · 10:30 AM'));
    expect(date.right, 800 - 20 - 17);
    expect(date.center.dy, closeTo(id.center.dy, 1));
    expect(tester.takeException(), isNull);
  });

  GoRouter makeRouter(String initialLocation) => GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: '/buyer/profile',
        builder: (_, _) => const Scaffold(body: Text('Buyer profile')),
      ),
      GoRoute(
        path: '/buyer/messages',
        builder: (_, _) => const Scaffold(body: Text('Buyer messages')),
      ),
      GoRoute(
        path: '/buyer/saved',
        builder: (_, _) => const Scaffold(body: SavedLotsScreen()),
      ),
      GoRoute(
        path: '/profile/visits',
        builder: (_, _) => const MySiteVisitsScreen(),
      ),
      GoRoute(
        path: '/booking-confirmation',
        builder: (_, _) => const BookingConfirmationScreen(
          lotId: 'silay-500',
          date: '2026-12-9',
          time: '10:30 AM',
        ),
      ),
      GoRoute(
        path: '/inquiry-direct',
        builder: (_, _) => const SendInquiryScreen(lotId: 'silay-500'),
      ),
      GoRoute(
        path: '/property/:id',
        builder: (_, state) => Scaffold(
          body: Text('Property overview ${state.pathParameters['id']}'),
        ),
        routes: [
          GoRoute(
            path: 'inquiry',
            builder: (_, state) =>
                SendInquiryScreen(lotId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: 'schedule-visit',
            builder: (_, state) =>
                ScheduleVisitScreen(lotId: state.pathParameters['id']!),
          ),
        ],
      ),
    ],
  );

  Future<GoRouter> showRoute(WidgetTester tester, String path) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = makeRouter(path);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)),
    );
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets('visits back returns to booking confirmation', (tester) async {
    await showRoute(tester, '/booking-confirmation');
    await tester.tap(find.text('My Site Visits'));
    await tester.pumpAndSettle();
    expect(find.text('My site visits'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('Site visit confirmed!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('direct visits back falls back to profile', (tester) async {
    await showRoute(tester, '/profile/visits');
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('Buyer profile'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('new visit opens saved lots and schedules the chosen lot', (
    tester,
  ) async {
    await showRoute(tester, '/profile/visits');
    await tester.tap(find.text('+ New visit'));
    await tester.pumpAndSettle();
    expect(find.text('Saved lots'), findsOneWidget);
    await tester.ensureVisible(find.text('Schedule visit').first);
    await tester.tap(find.text('Schedule visit').first);
    await tester.pumpAndSettle();
    expect(find.text('Schedule site visit'), findsOneWidget);
    expect(find.text('Brgy. Guinhalaran, Silay City'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('inquiry back returns to previous screen when pushed', (
    tester,
  ) async {
    final router = await showRoute(tester, '/profile/visits');
    router.push('/property/silay-500/inquiry');
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('My site visits'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('direct inquiry back goes to its property overview', (
    tester,
  ) async {
    await showRoute(tester, '/inquiry-direct');
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('Property overview silay-500'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('inquiry submission continues to buyer messages', (tester) async {
    await showRoute(tester, '/property/silay-500/inquiry');
    await tester.tap(find.text('Send inquiry').last);
    await tester.pumpAndSettle();
    expect(find.text('Buyer messages'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('app routes retain confirmation history and open saved lots', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    appRouter.go('/booking-confirmation');
    await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: appRouter)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('My Site Visits'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('Site visit confirmed!'), findsOneWidget);
    await tester.tap(find.text('My Site Visits'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ New visit'));
    await tester.pumpAndSettle();
    expect(find.text('Saved lots'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('app direct inquiry back opens its property details', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    appRouter.go('/property/silay-500/inquiry');
    await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: appRouter)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.byType(PropertyDetailsScreen), findsOneWidget);
    expect(find.text('Overview'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
