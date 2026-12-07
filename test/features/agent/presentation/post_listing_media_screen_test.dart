import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_screens.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_map.dart';

void main() {
  Finder photo(int number) => find.byWidgetPredicate(
    (widget) =>
        widget is Semantics &&
        widget.properties.label == 'Set photo $number as cover',
  );

  for (final (width, scale) in [(390.0, 1.0), (320.0, 1.5)]) {
    testWidgets('photos and pin works at width $width, scale $scale', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        initialLocation: '/media',
        routes: [
          GoRoute(
            path: '/media',
            builder: (_, _) => MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: const PostListingMediaScreen(),
            ),
          ),
          GoRoute(
            path: '/agent/listing-published',
            builder: (_, _) => const Scaffold(body: Text('Published')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(theme: buildKsnTheme(), routerConfig: router),
      );

      expect(find.text('Photos & pin'), findsOneWidget);
      expect(find.text('Step 2 of 2'), findsOneWidget);
      expect(find.text('Lot photos (3 of 8)'), findsOneWidget);
      expect(tester.getTopLeft(photo(1)).dy, tester.getTopLeft(photo(2)).dy);
      expect(
        tester.getTopLeft(photo(3)).dy,
        greaterThan(tester.getTopLeft(photo(1)).dy),
      );
      expect(tester.widget<Semantics>(photo(1)).properties.selected, isTrue);
      await tester.tap(photo(2));
      await tester.pump();
      expect(tester.widget<Semantics>(photo(1)).properties.selected, isFalse);
      expect(tester.widget<Semantics>(photo(2)).properties.selected, isTrue);
      expect(
        find.descendant(of: photo(2), matching: find.text('Cover')),
        findsOneWidget,
      );

      await tester.tap(find.text('Add photo'));
      await tester.pumpAndSettle();
      expect(find.text('Photo picker opens here'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      final map = find.byType(KsnMapCanvas);
      await tester.ensureVisible(map);
      expect(tester.widget<KsnMapCanvas>(map).showPins, isFalse);
      expect(find.byIcon(Icons.location_on), findsOneWidget);

      await tester.ensureVisible(find.text('Fiber Internet'));
      await tester.tap(find.text('Fiber Internet'));
      await tester.pump();
      final fiber = find.ancestor(
        of: find.text('Fiber Internet'),
        matching: find.byWidgetPredicate(
          (widget) => widget is Semantics && widget.properties.selected != null,
        ),
      );
      expect(tester.widget<Semantics>(fiber.first).properties.selected, isTrue);

      await tester.ensureVisible(find.text('Upload PDF'));
      await tester.tap(find.text('Upload PDF'));
      await tester.pump();
      expect(find.text('tct_copy.pdf attached'), findsOneWidget);
      expect(find.text('Replace'), findsOneWidget);

      await tester.ensureVisible(find.text('Publish lot listing'));
      await tester.tap(find.text('Publish lot listing'));
      await tester.pumpAndSettle();
      expect(find.text('Published'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
