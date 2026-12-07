import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_screens.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_widgets.dart';

void main() {
  Finder field(String label) => find.byWidgetPredicate(
    (widget) => widget is KsnTextField && widget.label == label,
  );
  Finder input(String label) =>
      find.descendant(of: field(label), matching: find.byType(TextFormField));

  bool? selected(WidgetTester tester, String label) {
    final option = find.ancestor(
      of: find.text(label),
      matching: find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.selected != null,
      ),
    );
    return tester.widget<Semantics>(option.first).properties.selected;
  }

  Future<void> showRoute(WidgetTester tester, String path) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    appRouter.go(path);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(
          theme: buildKsnTheme(),
          routerConfig: appRouter,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('dashboard edit uses the selected listing and returns back', (
    tester,
  ) async {
    await showRoute(tester, '/agent/dashboard');
    await tester.drag(find.byType(ListView).first, const Offset(0, -500));
    await tester.pumpAndSettle();
    final card = find
        .ancestor(
          of: find.text('Brgy. Mandalagan, Bacolod City'),
          matching: find.byType(KsnCard),
        )
        .first;
    final edit = find.descendant(
      of: card,
      matching: find.widgetWithText(KsnButton, 'Edit'),
    );
    await tester.tap(edit);
    await tester.pumpAndSettle();

    expect(find.text('Edit listing'), findsOneWidget);
    expect(
      tester.widget<TextFormField>(input('City / Town')).controller?.text,
      'Bacolod City',
    );
    expect(
      tester.widget<TextFormField>(input('Barangay')).controller?.text,
      'Brgy. Mandalagan',
    );
    expect(
      tester.widget<TextFormField>(input('Total price (₱)')).controller?.text,
      '5400000',
    );
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.byType(AgentDashboardScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('manage listings edit opens the correct listing', (tester) async {
    await showRoute(tester, '/agent/listings');
    final edit = find.widgetWithText(KsnButton, 'Edit').first;
    await tester.ensureVisible(edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();

    expect(
      tester.widget<TextFormField>(input('City / Town')).controller?.text,
      'Silay City',
    );
    expect(
      tester.widget<TextFormField>(input('Lot area (sqm)')).controller?.text,
      '500',
    );
    expect(selected(tester, 'Residential Lot'), isTrue);
    expect(selected(tester, 'Negros Occidental'), isTrue);
    expect(selected(tester, 'Clean Title (TCT)'), isTrue);
    expect(selected(tester, 'Spot Cash'), isFalse);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.byType(ManageListingsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Valencia edit matches the dashboard, not conflicting fixture', (
    tester,
  ) async {
    await showRoute(tester, '/agent/dashboard');
    await tester.drag(find.byType(ListView).first, const Offset(0, -750));
    await tester.pumpAndSettle();
    final card = find
        .ancestor(
          of: find.text('Brgy. Bong-ao, Valencia'),
          matching: find.byType(KsnCard),
        )
        .first;
    expect(
      find.descendant(of: card, matching: find.text('₱3,200,000 · 800 sqm')),
      findsOneWidget,
    );
    final edit = find.descendant(
      of: card,
      matching: find.widgetWithText(KsnButton, 'Edit'),
    );
    await tester.tap(edit);
    await tester.pumpAndSettle();

    expect(
      tester.widget<TextFormField>(input('City / Town')).controller?.text,
      'Valencia',
    );
    expect(
      tester.widget<TextFormField>(input('Barangay')).controller?.text,
      'Brgy. Bong-ao',
    );
    expect(
      tester.widget<TextFormField>(input('Lot area (sqm)')).controller?.text,
      '800',
    );
    expect(
      tester.widget<TextFormField>(input('Total price (₱)')).controller?.text,
      '3200000',
    );
    expect(
      tester.widget<TextFormField>(input('Listing headline')).controller?.text,
      isEmpty,
    );
    for (final label in [
      'Residential Lot',
      'Agricultural',
      'Commercial',
      'Beachfront',
      'Negros Occidental',
      'Negros Oriental',
      'Clean Title (TCT)',
      'OCT',
      'Tax Dec Only',
      'DAR Cleared',
      'Spot Cash',
      'Bank Financing',
      'Pag-IBIG',
      'In-house Installment',
    ]) {
      expect(selected(tester, label), isFalse, reason: label);
    }
    expect(tester.takeException(), isNull);
  });

  for (final (width, scale) in [(390.0, 1.0), (320.0, 1.5)]) {
    testWidgets('edit preview fits at $width, text scale $scale', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildKsnTheme(),
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: const EditListingScreen(lotId: 'silay-500'),
          ),
        ),
      );
      expect(find.text('Preview only. Changes are not saved.'), findsOneWidget);
      await tester.ensureVisible(input('Lot area (sqm)'));
      await tester.enterText(input('Lot area (sqm)'), '1000');
      await tester.pump();
      expect(find.text('₱2,800 / sqm'), findsOneWidget);
      await tester.ensureVisible(find.text('Save changes'));
      await tester.tap(find.text('Save changes'));
      await tester.pump();
      expect(
        find.text('Preview only. Changes are not saved.'),
        findsNWidgets(2),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('preview edits are discarded when the screen is reopened', (
    tester,
  ) async {
    await showRoute(tester, '/agent/listings');
    final edit = find.widgetWithText(KsnButton, 'Edit').first;
    await tester.ensureVisible(edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    await tester.enterText(input('City / Town'), 'Temporary change');
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pump();
    expect(find.text('Preview only. Changes are not saved.'), findsNWidgets(2));
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(KsnButton, 'Edit').first);
    await tester.tap(find.widgetWithText(KsnButton, 'Edit').first);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextFormField>(input('City / Town')).controller?.text,
      'Silay City',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('direct edit back falls back to manage listings', (tester) async {
    await showRoute(tester, '/agent/listings/silay-500/edit');
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.byType(ManageListingsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unknown listing shows an error instead of another lot', (
    tester,
  ) async {
    await showRoute(tester, '/agent/listings/unknown/edit');
    expect(
      find.text('Listing not found. Return to your listings.'),
      findsOneWidget,
    );
    expect(find.text('Lot area (sqm)'), findsNothing);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.byType(ManageListingsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
