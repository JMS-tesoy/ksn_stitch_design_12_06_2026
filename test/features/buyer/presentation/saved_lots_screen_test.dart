import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/data/mock_data.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/buyer/buyer_account.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_widgets.dart';

void main() {
  testWidgets('price drop notice shows its circular trend icon', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(480, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: SavedLotsScreen())),
      ),
    );

    expect(find.text('1 price drop this week'), findsOneWidget);
    expect(
      find.text('Valencia Highland Lot reduced by ₱150,000'),
      findsOneWidget,
    );
    final icon = find.byIcon(Icons.trending_down);
    final circle = tester.widget<Container>(
      find.ancestor(of: icon, matching: find.byType(Container)).first,
    );
    final decoration = circle.decoration! as BoxDecoration;
    expect(decoration.shape, BoxShape.circle);
    expect(decoration.color, KsnColors.primary);
    expect(tester.widget<Icon>(icon).color, KsnColors.onPrimary);
  });

  for (final (width, scale) in [(390.0, 1.0), (320.0, 1.3), (390.0, 1.5)]) {
    testWidgets('saved lots fits at width $width and text scale $scale', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: const Scaffold(body: SavedLotsScreen()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Saved lots'), findsOneWidget);
      expect(find.text('All (4)'), findsOneWidget);
      final list = find.byType(ListView).first;
      await tester.drag(list, const Offset(0, -700));
      await tester.pumpAndSettle();
      await tester.drag(list, const Offset(0, -700));
      await tester.pumpAndSettle();
      await tester.drag(list, const Offset(0, -700));
      await tester.pumpAndSettle();
      expect(find.textContaining('Masaplod Norte, Dauin'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('province chips filter saved lots and update after unsaving', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: SavedLotsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Oriental (2)'));
    await tester.tap(find.text('Oriental (2)'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<KsnChip>(find.widgetWithText(KsnChip, 'Oriental (2)'))
          .selected,
      isTrue,
    );
    expect(find.textContaining('Palinpinon, Valencia'), findsOneWidget);
    expect(find.textContaining('Guinhalaran, Silay'), findsNothing);
    await tester.tap(find.byType(KsnFavoriteButton).first);
    await tester.pumpAndSettle();
    expect(find.text('All (3)'), findsOneWidget);
    expect(find.text('Oriental (1)'), findsOneWidget);
    expect(find.textContaining('Masaplod Norte, Dauin'), findsOneWidget);
  });

  testWidgets('saved lot photos keep their natural proportions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: SavedLotsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    final silay = find.image(const AssetImage(Assets.silay));
    final silaySize = tester.getSize(silay);
    expect(silaySize.width / silaySize.height, closeTo(1376 / 768, 0.01));

    await tester.scrollUntilVisible(
      find.image(const AssetImage(Assets.valencia)),
      300,
      scrollable: find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    final valenciaSize = tester.getSize(
      find.image(const AssetImage(Assets.valencia)),
    );
    expect(valenciaSize.width / valenciaSize.height, closeTo(1200 / 896, 0.01));
  });

  testWidgets('saved lot actions retain their destinations', (tester) async {
    final router = GoRouter(
      initialLocation: '/saved',
      routes: [
        GoRoute(
          path: '/saved',
          builder: (_, _) => const Scaffold(body: SavedLotsScreen()),
        ),
        for (final path in [
          '/buyer/map',
          '/compare-lots',
          '/property/:id',
          '/property/:id/schedule-visit',
        ])
          GoRoute(
            path: path,
            builder: (_, state) => Scaffold(body: Text(state.uri.path)),
          ),
      ],
    );
    addTearDown(router.dispose);
    tester.view.physicalSize = const Size(480, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Compare lots side-by-side'));
    await tester.pumpAndSettle();
    expect(find.text('/compare-lots'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('View details').first);
    await tester.pumpAndSettle();
    expect(find.text('/property/silay-500'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Schedule visit').first);
    await tester.pumpAndSettle();
    expect(find.text('/property/silay-500/schedule-visit'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Map view'));
    await tester.pumpAndSettle();
    expect(find.text('/buyer/map'), findsOneWidget);
  });
}
