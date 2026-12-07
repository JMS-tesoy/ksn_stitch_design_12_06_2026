import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/property/property_screens.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_widgets.dart';

void main() {
  for (final (lotId, width, topInset) in [
    ('bacolod-1200', 390.0, 24.0),
    ('silay-500', 320.0, 0.0),
    ('silay-500', 320.0, 30.0),
  ]) {
    testWidgets('property photo controls stay below safe area: $lotId', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 400);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = FakeViewPadding(top: topInset);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(home: PropertyDetailsScreen(lotId: lotId)),
        ),
      );

      Finder button(IconData icon) => find.byWidgetPredicate(
        (widget) => widget is KsnIconButton && widget.icon == icon,
      );

      final back = tester.getRect(button(Icons.arrow_back));
      final share = tester.getRect(button(Icons.share_outlined));
      final favorite = tester.getRect(
        find.byWidgetPredicate(
          (widget) =>
              widget is KsnIconButton &&
              (widget.icon == Icons.favorite ||
                  widget.icon == Icons.favorite_border),
        ),
      );
      expect(back.top, topInset + 8);
      expect(share.top, back.top);
      expect(favorite.top, back.top);
      expect(back.left, 16);
      expect(favorite.right, width - 16);
      expect(back.right, lessThan(share.left));
      expect(share.right, lessThan(favorite.left));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('property photo share and back buttons remain usable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: TextButton(
              onPressed: () => context.push('/property'),
              child: const Text('Open property'),
            ),
          ),
        ),
        GoRoute(
          path: '/property',
          builder: (context, state) =>
              const PropertyDetailsScreen(lotId: 'bacolod-1200'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)),
    );
    await tester.tap(find.text('Open property'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.share_outlined));
    await tester.pump();
    expect(find.text('Link copied'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('Open property'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final tab in [0, 1]) {
    testWidgets('property header $tab uses green for saved lots', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: PropertyDetailsScreen(lotId: 'silay-500', initialTab: tab),
          ),
        ),
      );

      expect(
        tester.widget<Icon>(find.byIcon(Icons.favorite)).color,
        KsnColors.primary,
      );
      await tester.tap(find.byIcon(Icons.favorite));
      await tester.pump();
      expect(find.byIcon(Icons.favorite_border), findsOneWidget);
      await tester.tap(find.byIcon(Icons.favorite_border));
      await tester.pump();
      expect(
        tester.widget<Icon>(find.byIcon(Icons.favorite)).color,
        KsnColors.primary,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
