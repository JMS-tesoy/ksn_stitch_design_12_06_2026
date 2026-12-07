import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_screens.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_widgets.dart';

void main() {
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
}
