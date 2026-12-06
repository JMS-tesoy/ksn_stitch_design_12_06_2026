import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ksn_stitch_design_12_06_2026/data/mock_data.dart';
import 'package:ksn_stitch_design_12_06_2026/main.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/buyer/buyer_account.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_widgets.dart';

void main() {
  testWidgets('app boots to the splash screen', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    // The test font (Ahem) is much wider than Inter, so ignore overflow reports.
    final original = FlutterError.onError;
    FlutterError.onError = (d) {
      if (!d.exceptionAsString().contains('overflowed')) original?.call(d);
    };
    addTearDown(() => FlutterError.onError = original);

    await tester.pumpWidget(const ProviderScope(child: KsnApp()));
    expect(find.text('Find your land in Negros.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('buyer messages use the buyer-side conversation layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: MessagesScreen())),
    );

    expect(find.text('Clarisse S.'), findsOneWidget);
    expect(find.text('Message Clarisse…'), findsOneWidget);
    expect(find.textContaining('Hi Clarisse,'), findsOneWidget);
    expect(find.textContaining('Yes! It\'s still available.'), findsOneWidget);
  });

  testWidgets('agent messages use the agent-side conversation layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(324 * 3, 700 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: MessagesScreen(isAgent: true))),
    );

    expect(find.text('Agent'), findsOneWidget);
    expect(find.text('Juan D.'), findsOneWidget);
    expect(find.text('Reply to Juan…'), findsOneWidget);
    expect(find.textContaining('Hi Clarisse,'), findsOneWidget);
    expect(
      find.textContaining('Hi Juan! Yes, it\'s available.'),
      findsOneWidget,
    );
  });

  testWidgets('featured lot cards fit when system text is enlarged', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    const textScaler = TextScaler.linear(1.3);
    final cardHeight =
        252 + textScaler.scale(26) - 26 + textScaler.scale(20) - 20;

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: textScaler),
          child: Scaffold(
            body: SizedBox(
              height: cardHeight,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  KsnLotCard(
                    lot: lots.first,
                    saved: false,
                    width: 280,
                    aspect: 16 / 10,
                    onTap: () {},
                    onToggleSaved: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('₱2,800,000'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
