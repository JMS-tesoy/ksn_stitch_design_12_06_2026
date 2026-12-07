import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/auth/auth_screens.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_widgets.dart';

void main() {
  for (final login in [false, true]) {
    testWidgets('Google button has an icon and opens picker, login=$login', (
      tester,
    ) async {
      final router = GoRouter(
        initialLocation: '/auth',
        routes: [
          GoRoute(
            path: '/auth',
            builder: (_, _) => AuthScreen(login: login),
          ),
          GoRoute(
            path: '/auth/google-picker',
            builder: (_, _) => const Scaffold(body: Text('Google picker')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(child: MaterialApp.router(routerConfig: router)),
      );

      final button = find.widgetWithText(KsnButton, 'Continue with Google');
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: button, matching: find.byIcon(Icons.g_mobiledata)),
        findsOneWidget,
      );

      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text('Google picker'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
