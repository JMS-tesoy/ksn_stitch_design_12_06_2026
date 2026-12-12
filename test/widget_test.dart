import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ksn_stitch_design_12_06_2026/main.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/buyer/buyer_account.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/buyer/buyer_discovery.dart'
    as discovery;
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';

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

  // Regression: the Home "Featured lots" carousel used to sit inside a
  // SizedBox sized by a hand-computed text-scale formula, so it overflowed by
  // a fraction of a pixel whenever the system text scale differed. The cards
  // must size to their own content instead.
  for (final (width, scale) in [(390.0, 1.0), (434.0, 1.15), (390.0, 1.3)]) {
    testWidgets(
      'home screen fits at ${width.toInt()}dp with ${scale}x text',
      (tester) async {
        tester.view.physicalSize = Size(width * 3, 900 * 3);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);

        final overflows = <String>[];
        final original = FlutterError.onError;
        FlutterError.onError = (details) {
          final message = details.exceptionAsString();
          if (message.contains('overflowed')) {
            overflows.add(message);
          } else {
            original?.call(details);
          }
        };
        addTearDown(() => FlutterError.onError = original);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: buildKsnTheme(),
              home: Builder(
                builder: (context) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(scale)),
                  child: const Scaffold(body: discovery.HomeScreen()),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Featured lots'), findsOneWidget);
        expect(overflows, isEmpty, reason: overflows.join('\n'));

        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
