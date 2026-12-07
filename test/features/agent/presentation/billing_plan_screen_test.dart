import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_screens.dart';

void main() {
  testWidgets('plan details match the selected plan', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AgentBillingScreen()));

    expect(find.text('Kogihan Pro Agent'), findsOneWidget);
    expect(find.text('• 20% off Featured listing boosts'), findsOneWidget);
    expect(find.text('• Up to 3 active lot listings'), findsNothing);

    await tester.tap(find.text('Free · ₱0'));
    await tester.pump();

    expect(find.text('Starter Agent Plan'), findsOneWidget);
    expect(find.text('Free tier'), findsOneWidget);
    expect(find.text('Up to 3 active lots'), findsOneWidget);
    expect(find.text('• Up to 3 active lot listings'), findsOneWidget);
    expect(find.text('• Standard listing boost rates'), findsOneWidget);
    expect(find.text('• Standard search placement'), findsOneWidget);
    expect(find.text('• 20% off Featured listing boosts'), findsNothing);

    await tester.tap(find.text('Pro · ₱499/mo'));
    await tester.pump();

    expect(find.text('Kogihan Pro Agent'), findsOneWidget);
    expect(find.text('• 20% off Featured listing boosts'), findsOneWidget);
    expect(find.text('• Up to 3 active lot listings'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
