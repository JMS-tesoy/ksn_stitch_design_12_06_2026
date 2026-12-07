import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/buyer/buyer_discovery.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_widgets.dart';

void main() {
  for (final (width, scale) in [(390.0, 1.0), (320.0, 1.3), (390.0, 1.5)]) {
    testWidgets('buyer home fits at width $width and text scale $scale', (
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
              child: const Scaffold(body: HomeScreen()),
            ),
          ),
        ),
      );

      expect(find.text('Featured lots'), findsOneWidget);
      expect(find.text('₱2,800,000'), findsOneWidget);

      await tester.drag(find.byType(ListView).first, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(find.text('Newly listed'), findsOneWidget);
      await tester.drag(find.byType(ListView).first, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(find.text('Map pins nearby'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('featured carousel scrolls and keeps save interaction', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: HomeScreen())),
      ),
    );

    final cards = find.byType(KsnLotCard);
    final carousel = find
        .ancestor(of: cards.first, matching: find.byType(SingleChildScrollView))
        .first;
    final initialLeft = tester.getTopLeft(cards.at(1)).dx;
    await tester.drag(carousel, const Offset(-240, 0));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(cards.at(1)).dx, lessThan(initialLeft));

    await tester.drag(carousel, const Offset(240, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<KsnLotCard>(cards.first).saved, isTrue);
    final favorite = find.descendant(
      of: cards.first,
      matching: find.byType(KsnFavoriteButton),
    );
    expect(
      tester
          .widget<Icon>(
            find.descendant(
              of: favorite,
              matching: find.byIcon(Icons.favorite),
            ),
          )
          .color,
      KsnColors.primary,
    );
    await tester.tap(favorite);
    await tester.pump();
    expect(tester.widget<KsnLotCard>(cards.first).saved, isFalse);
    expect(
      find.descendant(
        of: favorite,
        matching: find.byIcon(Icons.favorite_border),
      ),
      findsOneWidget,
    );
    await tester.tap(favorite);
    await tester.pump();
    expect(tester.widget<KsnLotCard>(cards.first).saved, isTrue);
    expect(tester.takeException(), isNull);
  });
}
