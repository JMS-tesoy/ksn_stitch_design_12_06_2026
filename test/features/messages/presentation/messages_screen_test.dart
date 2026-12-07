import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ksn_stitch_design_12_06_2026/data/mock_data.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/buyer/buyer_account.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_dock.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_widgets.dart';

void main() {
  for (final (width, scale) in [(390.0, 1.0), (320.0, 1.0), (320.0, 1.3)]) {
    testWidgets('buyer and agent headers share left alignment at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      for (final isAgent in [true, false]) {
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: buildKsnTheme(),
              home: MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                child: Scaffold(body: MessagesScreen(isAgent: isAgent)),
              ),
            ),
          ),
        );
        final backButton = find
            .ancestor(
              of: find.byIcon(Icons.arrow_back),
              matching: find.byType(InkWell),
            )
            .first;
        expect(tester.getTopLeft(backButton).dx, 16);
        expect(tester.getTopLeft(backButton).dy, 10);
        expect(find.text('Chats (3)'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('inbox previews match replies and visit details stay relevant', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: buildKsnTheme(),
          home: const Scaffold(body: MessagesScreen()),
        ),
      ),
    );

    expect(find.text(threads.first.lastMessage), findsOneWidget);
    await tester.tap(find.text('Chats (3)'));
    await tester.pumpAndSettle();
    expect(find.text(threads.first.lastMessage), findsOneWidget);

    for (final name in ['Marco Villanueva', 'Rafael Lim']) {
      await tester.tap(find.widgetWithText(ListTile, name));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Could you share more details'),
        findsOneWidget,
      );
      expect(find.textContaining('Dec 9'), findsNothing);
      await tester.tap(find.text('Chats (3)'));
      await tester.pumpAndSettle();
    }
  });

  for (final isAgent in [true, false]) {
    testWidgets('inbox shows timestamps, isAgent=$isAgent', (tester) async {
      tester.view.physicalSize = const Size(320, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: buildKsnTheme(),
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
              child: Scaffold(body: MessagesScreen(isAgent: isAgent)),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Chats (3)'));
      await tester.pumpAndSettle();

      for (final (index, thread) in threads.indexed) {
        final name = isAgent
            ? 'Juan D. · ${lotById(thread.lotId).cityShort}'
            : agentById(thread.agentId).name;
        final row = find.widgetWithText(ListTile, name);
        expect(
          find.descendant(of: row, matching: find.text(thread.time)),
          findsOneWidget,
          reason: 'thread $index should show its timestamp',
        );
      }

      await tester.tap(
        find.widgetWithText(
          ListTile,
          isAgent ? 'Juan D. · Bago' : 'Marco Villanueva',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(threads[1].lastMessage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (width, scale) in [(390.0, 1.0), (320.0, 1.0), (320.0, 1.3)]) {
    testWidgets('agent chat selector is readable at $width, scale $scale', (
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
              child: const Scaffold(body: MessagesScreen(isAgent: true)),
            ),
          ),
        ),
      );

      for (final label in ['Chats (3)', 'Juan D.']) {
        final finder = find.text(label);
        final text = tester.widget<Text>(finder);
        final painter = TextPainter(
          text: TextSpan(text: label, style: text.style),
          textDirection: TextDirection.ltr,
          textScaler: TextScaler.linear(scale),
        )..layout();
        expect(
          tester.getSize(finder).width,
          greaterThanOrEqualTo(painter.width - 0.1),
          reason: '$label must not be truncated',
        );
        painter.dispose();
      }

      await tester.tap(find.text('Chats (3)'));
      await tester.pumpAndSettle();
      expect(find.text('Juan D. · Bago'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (isAgent, width) in [
    (true, 390.0),
    (false, 390.0),
    (true, 320.0),
    (false, 320.0),
  ]) {
    testWidgets('messages match sender, agent=$isAgent, width=$width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: buildKsnTheme(),
            home: Scaffold(body: MessagesScreen(isAgent: isAgent)),
          ),
        ),
      );

      final buyerMessage = find.textContaining('Hi Clarisse,');
      final agentMessage = find.textContaining("Hi Juan! Yes, it's available.");
      Finder bubbleRow(Finder text) =>
          find.ancestor(of: text, matching: find.byType(Row)).first;
      Finder avatar(Finder text) => find.descendant(
        of: bubbleRow(text),
        matching: find.byType(KsnAvatar),
      );
      Finder bubble(Finder text) =>
          find.ancestor(of: text, matching: find.byType(Container)).first;

      expect(buyerMessage, findsOneWidget);
      expect(agentMessage, findsOneWidget);
      expect(
        tester.widget<Row>(bubbleRow(buyerMessage)).mainAxisAlignment,
        isAgent ? MainAxisAlignment.start : MainAxisAlignment.end,
      );
      expect(
        tester.widget<Row>(bubbleRow(agentMessage)).mainAxisAlignment,
        isAgent ? MainAxisAlignment.end : MainAxisAlignment.start,
      );
      if (isAgent) {
        expect(tester.widget<KsnAvatar>(avatar(buyerMessage)).initials, 'JD');
        expect(
          tester.widget<KsnAvatar>(avatar(agentMessage)).asset,
          Assets.clarisse,
        );
      } else {
        expect(tester.widget<KsnAvatar>(avatar(buyerMessage)).initials, 'JD');
        expect(
          tester.widget<KsnAvatar>(avatar(agentMessage)).asset,
          Assets.clarisse,
        );
      }
      final incoming = isAgent ? buyerMessage : agentMessage;
      final outgoing = isAgent ? agentMessage : buyerMessage;
      expect(tester.getRect(bubble(incoming)).left, closeTo(52, 1));
      expect(tester.getRect(bubble(outgoing)).right, closeTo(width - 52, 1));
      expect(
        find.descendant(
          of: bubble(incoming),
          matching: find.text(isAgent ? '10:12 AM' : '10:15 AM'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: bubble(outgoing),
          matching: find.text(isAgent ? '10:15 AM' : '10:12 AM'),
        ),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextField), 'Thanks for the update');
      await tester.tap(find.byTooltip('Send message'));
      await tester.pumpAndSettle();
      final sent = find.text('Thanks for the update');
      expect(sent, findsOneWidget);
      expect(
        tester.widget<Row>(bubbleRow(sent)).mainAxisAlignment,
        MainAxisAlignment.end,
      );
      if (isAgent) {
        expect(tester.widget<KsnAvatar>(avatar(sent)).asset, Assets.clarisse);
      } else {
        expect(tester.widget<KsnAvatar>(avatar(sent)).initials, 'JD');
      }
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );

      await tester.tap(find.text('Chats (3)').first);
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(
          ListTile,
          isAgent ? 'Juan D. · Bago' : 'Marco Villanueva',
        ),
      );
      await tester.pumpAndSettle();
      final reply = find.text(threads[1].lastMessage);
      expect(reply, findsOneWidget);
      expect(
        tester.widget<Row>(bubbleRow(reply)).mainAxisAlignment,
        isAgent ? MainAxisAlignment.end : MainAxisAlignment.start,
      );
      if (!isAgent) {
        expect(tester.widget<KsnAvatar>(avatar(reply)).asset, Assets.marco);
      }
    });
  }

  for (final isAgent in [false, true]) {
    testWidgets('inbox and thread switch dock visibility, agent=$isAgent', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      appRouter.go(isAgent ? '/agent/messages' : '/buyer/messages');
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            theme: buildKsnTheme(),
            routerConfig: appRouter,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsOneWidget);
      expect(find.byType(KsnFloatingDock), findsNothing);
      await tester.enterText(find.byType(TextField), 'Draft message');
      await tester.tap(find.text('Chats (3)'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(KsnFloatingDock), findsOneWidget);
      expect(find.byType(ListTile), findsNWidgets(3));

      await tester.tap(find.text(isAgent ? 'Juan D.' : 'Clarisse S.'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      expect(find.byType(KsnFloatingDock), findsNothing);
      expect(find.text('Draft message'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      expect(find.byType(KsnFloatingDock), findsOneWidget);
      await tester.tap(
        find.widgetWithText(
          ListTile,
          isAgent ? 'Juan D. · Bago' : 'Marco Villanueva',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(threads[1].lastMessage), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.byType(KsnFloatingDock), findsNothing);
    });
  }
}
