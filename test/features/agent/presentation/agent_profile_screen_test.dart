import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_screens.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_widgets.dart';

void main() {
  Finder chip(String label) => find.byWidgetPredicate(
    (widget) => widget is KsnChip && widget.label == label,
  );
  Finder field(String label) => find.byWidgetPredicate(
    (widget) => widget is KsnTextField && widget.label == label,
  );
  Finder input(String label) =>
      find.descendant(of: field(label), matching: find.byType(TextFormField));

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  for (final (width, scale) in [(390.0, 1.0), (320.0, 1.5)]) {
    testWidgets('profile summary fits at width $width, scale $scale', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      Widget screen({required bool verified, required String description}) =>
          MaterialApp(
            theme: buildKsnTheme(),
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: AgentProfileSummary(
                      verified: verified,
                      description: description,
                    ),
                  ),
                ),
              ),
            ),
          );

      await tester.pumpWidget(
        screen(
          verified: true,
          description: 'Licensed Real Estate Broker · Silay Realty',
        ),
      );
      final card = find.byType(KsnCard);
      expect(tester.widget<KsnCard>(card).color, KsnColors.surfaceLow);
      expect(
        tester.getRect(find.byType(KsnAvatar)).right,
        lessThan(tester.getRect(find.text('Clarisse Santos')).left),
      );
      expect(find.byIcon(Icons.verified), findsOneWidget);
      expect(
        find.text('Licensed Real Estate Broker · Silay Realty'),
        findsOneWidget,
      );
      expect(find.text('4.9 ★ (28 buyer reviews)'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        screen(
          verified: false,
          description: 'Direct Owner · Independent Seller',
        ),
      );
      expect(find.text('Direct Owner · Independent Seller'), findsOneWidget);
      expect(find.byIcon(Icons.verified), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (width, scale) in [(390.0, 1.0), (320.0, 1.3)]) {
    testWidgets('profile preview states adapt at $width, scale $scale', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: buildKsnTheme(),
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: const AgentProfileScreen(),
            ),
          ),
        ),
      );

      expect(find.text('0024819'), findsOneWidget);
      expect(find.byIcon(Icons.camera_alt_outlined), findsNothing);
      expect(field('PRC License No.'), findsNothing);
      expect(find.text('PRC ID / Certificate'), findsNothing);
      await tapVisible(tester, find.text('Renew or update'));
      expect(field('PRC License No.'), findsOneWidget);
      expect(find.text('DHSUD Registration'), findsOneWidget);

      await tapVisible(tester, chip('Direct Owner').first);
      expect(find.text('PhilSys Verified'), findsOneWidget);
      expect(find.byIcon(Icons.camera_alt_outlined), findsNothing);
      expect(field('PRC License No.'), findsNothing);
      expect(field('Agency / Brokerage name'), findsNothing);
      expect(field('Property location(s)'), findsOneWidget);
      expect(find.text('Gov’t ID'), findsNothing);
      await tapVisible(tester, find.text('Update owner proof'));
      expect(find.text('Gov’t ID'), findsOneWidget);
      expect(find.text('Transfer Certificate of Title (TCT)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('unverified seller paths show their own fields and uploads', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: buildKsnTheme(),
          home: const MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: AgentProfileScreen(),
          ),
        ),
      ),
    );
    await tapVisible(tester, chip('Unverified'));
    expect(find.text('Verification required'), findsOneWidget);
    expect(find.byIcon(Icons.camera_alt_outlined), findsNothing);
    expect(find.text('Broker · Verification needed'), findsOneWidget);
    expect(field('PRC License No.'), findsOneWidget);
    expect(
      tester.widget<TextFormField>(input('PRC License No.')).controller!.text,
      isEmpty,
    );
    expect(find.text('PRC ID / Certificate'), findsOneWidget);

    await tapVisible(tester, chip('Salesperson'));
    expect(find.text('Salesperson · Verification needed'), findsOneWidget);
    expect(field('PRC License No.'), findsNothing);
    expect(field('PRC Accreditation No.'), findsOneWidget);
    expect(field('Supervising Broker PRC No.'), findsOneWidget);
    expect(find.text('PRC Accreditation ID / Resolution'), findsOneWidget);

    await tapVisible(tester, chip('Direct Owner').last);
    expect(field('PRC Accreditation No.'), findsNothing);
    expect(field('DHSUD Registration No.'), findsNothing);
    expect(find.text('Gov’t ID'), findsOneWidget);
    expect(find.text('Latest Tax Declaration / RPT'), findsOneWidget);
    expect(field('Agency / Brokerage name'), findsNothing);
    expect(find.text('Save owner profile'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('profile names stay synchronized in both directions', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: buildKsnTheme(),
          home: const AgentProfileScreen(),
        ),
      ),
    );
    final summaryInput = find.descendant(
      of: find.byType(AgentProfileSummary),
      matching: find.byType(TextField),
    );
    await tester.enterText(summaryInput, 'Maria Santos');
    expect(
      tester
          .widget<TextFormField>(input('Full name (as shown on ID)'))
          .controller!
          .text,
      'Maria Santos',
    );
    await tester.ensureVisible(input('Full name (as shown on ID)'));
    await tester.enterText(input('Full name (as shown on ID)'), 'Ana Cruz');
    expect(tester.widget<TextField>(summaryInput).controller!.text, 'Ana Cruz');
  });

  testWidgets(
    'preview actions report that saving and uploads are unavailable',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: buildKsnTheme(),
            home: const AgentProfileScreen(),
          ),
        ),
      );
      await tapVisible(tester, find.text('Renew or update'));
      await tapVisible(tester, find.text('Upload').first);
      expect(
        find.text('Document upload is not available in this preview'),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Save agent profile'));
      expect(
        find.text('Profile saving is not available in this preview'),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.byType(Switch));
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      expect(tester.takeException(), isNull);
    },
  );
}
