import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_screens.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_widgets.dart';

void main() {
  Finder field(String label) => find.byWidgetPredicate(
    (widget) => widget is KsnTextField && widget.label == label,
  );

  for (final (width, scale) in [(390.0, 1.0), (320.0, 1.5)]) {
    testWidgets('post listing form works at width $width, scale $scale', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        initialLocation: '/agent/post-listing',
        routes: [
          GoRoute(
            path: '/agent/post-listing',
            builder: (_, _) => MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: const PostListingDetailsScreen(),
            ),
          ),
          GoRoute(
            path: '/agent/post-listing/media',
            builder: (_, _) => const Scaffold(body: Text('Photos and pin')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            theme: buildKsnTheme(),
            routerConfig: router,
          ),
        ),
      );

      expect(find.text('Post a lot'), findsOneWidget);
      expect(find.text('Step 1 of 2'), findsOneWidget);
      expect(find.text('Brgy. Guinhalaran'), findsOneWidget);
      expect(find.text('₱5,600 / sqm'), findsOneWidget);
      final city = tester.getTopLeft(field('City / Town'));
      final barangay = tester.getTopLeft(field('Barangay'));
      if (scale == 1) {
        expect(city.dy, barangay.dy);
        expect(barangay.dx, greaterThan(city.dx));
      } else {
        expect(barangay.dy, greaterThan(city.dy));
      }
      if (scale == 1) {
        await tester.enterText(
          find.descendant(
            of: field('City / Town'),
            matching: find.byType(TextFormField),
          ),
          'Bacolod City',
        );
        tester.view.physicalSize = const Size(300, 844);
        await tester.pump();
        expect(find.text('Bacolod City'), findsOneWidget);
        tester.view.physicalSize = const Size(390, 844);
        await tester.pump();
        expect(find.text('Bacolod City'), findsOneWidget);
      }

      await tester.ensureVisible(find.text('Agricultural'));
      await tester.tap(find.text('Agricultural'));
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(find.text('Agricultural')),
        matchesSemantics(
          label: 'Agricultural',
          isButton: true,
          isSelected: true,
          hasSelectedState: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );

      await tester.ensureVisible(field('Lot area (sqm)'));
      await tester.enterText(
        find.descendant(
          of: field('Lot area (sqm)'),
          matching: find.byType(TextFormField),
        ),
        '1000',
      );
      await tester.pump();
      expect(find.text('₱2,800 / sqm'), findsOneWidget);
      await tester.enterText(
        find.descendant(
          of: field('Lot area (sqm)'),
          matching: find.byType(TextFormField),
        ),
        '0',
      );
      await tester.pump();
      expect(find.text('₱0 / sqm'), findsOneWidget);

      await tester.ensureVisible(find.text('Pag-IBIG'));
      await tester.tap(find.text('Pag-IBIG'));
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(find.text('Pag-IBIG')),
        matchesSemantics(
          label: 'Pag-IBIG',
          isButton: true,
          isSelected: true,
          hasSelectedState: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );

      final continueButton = find.text('Continue to photos & pin');
      await tester.ensureVisible(continueButton);
      await tester.tap(continueButton);
      await tester.pumpAndSettle();
      expect(find.text('Photos and pin'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('₱0 / sqm'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
