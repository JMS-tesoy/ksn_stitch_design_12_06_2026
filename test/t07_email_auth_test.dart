import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_landing.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';

import 'support/fake_auth_service.dart';

void _ignoreOverflows() {
  final original = FlutterError.onError;
  FlutterError.onError = (d) {
    if (!d.exceptionAsString().contains('overflowed')) original?.call(d);
  };
  addTearDown(() => FlutterError.onError = original);
}

Future<ProviderContainer> _container(FakeAuthService fake) async {
  final container = ProviderContainer(
    overrides: [authServiceProvider.overrideWithValue(fake)],
  );
  addTearDown(container.dispose);
  addTearDown(fake.dispose);
  container.read(authProvider);
  for (var i = 0; i < 5; i++) {
    await Future<void>.microtask(() {});
  }
  return container;
}

Future<GoRouter> _pump(
  WidgetTester tester,
  ProviderContainer container,
  String initialLocation,
) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  _ignoreOverflows();
  final router = createAppRouter(
    () => container.read(authProvider),
    initialLocation: initialLocation,
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(theme: buildKsnTheme(), routerConfig: router),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  return router;
}

Future<void> _tapAndPump(WidgetTester tester, Finder finder) async {
  await tester.pump();
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

String _location(GoRouter router) =>
    router.routerDelegate.currentConfiguration.uri.toString();

Future<void> _disposeTree(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
}

void main() {
  group('email verification and password reset parity', () {
    testWidgets('verify email stays link-only and resends on a 59s cooldown', (
      tester,
    ) async {
      final fake = FakeAuthService();
      final container = await _container(fake);
      await _pump(
        tester,
        container,
        '/auth/verify-email?email=ana%40example.com',
      );

      expect(find.text('Check your inbox'), findsOneWidget);
      expect(find.text('Or tap the link in your email'), findsOneWidget);
      expect(find.textContaining('confirmation link'), findsWidgets);
      expect(find.textContaining('6-digit'), findsNothing);
      expect(find.text('Enter 6-digit code'), findsNothing);
      expect(find.text('Resend (59s)'), findsOneWidget);

      await tester.pump(const Duration(seconds: 59));
      expect(find.text('Resend email'), findsOneWidget);

      await _tapAndPump(
        tester,
        find.byKey(const ValueKey('verify-resend-email')),
      );
      expect(fake.calls['resendConfirmation'], 1);
      final call =
          fake.log.firstWhere((e) => (e as List)[0] == 'resendConfirmation')
              as List;
      expect(call[1], 'ana@example.com');
      expect(
        find.textContaining('Verification email sent to ana@example.com'),
        findsOneWidget,
      );
      expect(find.text('Resend (59s)'), findsOneWidget);
      await _disposeTree(tester);
    });

    testWidgets(
      'resend overlay shows sent state, countdown, and resend again',
      (tester) async {
        final fake = FakeAuthService();
        final container = await _container(fake);
        await _pump(
          tester,
          container,
          '/auth/verify-email?email=ana%40example.com',
        );

        await _tapAndPump(
          tester,
          find.byKey(const ValueKey('verify-resend-options')),
        );
        expect(find.text('Resend confirmation'), findsOneWidget);
        expect(find.text('Check your inbox'), findsNothing);

        await tester.enterText(
          find.byKey(const ValueKey('resend-email')),
          'Ana@Example.com',
        );
        await _tapAndPump(tester, find.byKey(const ValueKey('resend-send')));

        expect(fake.calls['resendConfirmation'], 1);
        expect(find.text('Verification email sent'), findsOneWidget);
        expect(
          find.textContaining('fresh confirmation link to ana@example.com'),
          findsOneWidget,
        );
        expect(find.text('Next resend available in'), findsOneWidget);
        expect(find.text('00:59'), findsOneWidget);
        expect(find.text('Resend again (59s)'), findsOneWidget);

        await tester.pump(const Duration(seconds: 59));
        expect(find.text('00:00'), findsOneWidget);
        expect(find.text('Ready to resend'), findsOneWidget);
        expect(find.text('Resend verification email'), findsOneWidget);

        await _tapAndPump(tester, find.byKey(const ValueKey('resend-again')));
        expect(fake.calls['resendConfirmation'], 2);
        expect(find.text('00:59'), findsOneWidget);
        expect(find.text('Resend again (59s)'), findsOneWidget);

        await _tapAndPump(
          tester,
          find.byKey(const ValueKey('resend-back-to-verify')),
        );
        expect(find.text('Check your inbox'), findsOneWidget);
        expect(find.text('Resend confirmation'), findsNothing);
        await _disposeTree(tester);
      },
    );

    testWidgets('reset request link confirms neutrally with a 59s cooldown', (
      tester,
    ) async {
      final fake = FakeAuthService();
      final container = await _container(fake);
      await _pump(tester, container, '/auth/forgot-password');

      expect(find.text('Recover your KSN account'), findsOneWidget);
      expect(find.textContaining('6-digit'), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('reset-email')),
        'Maya@Example.com',
      );
      await _tapAndPump(tester, find.byKey(const ValueKey('reset-send')));

      expect(fake.calls['requestPasswordReset'], 1);
      final call =
          fake.log.firstWhere((e) => (e as List)[0] == 'requestPasswordReset')
              as List;
      expect(call[1], 'maya@example.com');
      expect(
        find.textContaining('If an account exists for maya@example.com'),
        findsOneWidget,
      );
      expect(find.text('00:59'), findsOneWidget);
      expect(find.text('Send another link (59s)'), findsOneWidget);

      await tester.pump(const Duration(seconds: 59));
      expect(find.text('Send another link'), findsOneWidget);
      await _tapAndPump(
        tester,
        find.byKey(const ValueKey('reset-send-another')),
      );
      expect(fake.calls['requestPasswordReset'], 2);
      expect(find.text('00:59'), findsOneWidget);
      await _disposeTree(tester);
    });

    testWidgets(
      'recovery link screen shows verified summary and resends link',
      (tester) async {
        final fake = FakeAuthService()
          ..restoreProfile = testProfile(
            email: 'maya@example.com',
            name: 'Maya Santos',
          )
          ..pendingLanding = AuthLanding.recovery;
        final container = await _container(fake);
        final router = await _pump(tester, container, '/buyer/home');

        expect(_location(router), '/auth/reset-password');
        expect(find.text('Verify & set password'), findsOneWidget);
        expect(find.text('Step 2 of 2'), findsOneWidget);
        expect(find.text('Recovery link verified'), findsOneWidget);
        expect(find.text('maya@example.com'), findsOneWidget);
        expect(find.text('Set a new password'), findsOneWidget);
        expect(find.textContaining('OTP'), findsNothing);
        expect(find.text('00:59'), findsOneWidget);
        expect(find.text('Resend link (59s)'), findsOneWidget);

        await tester.pump(const Duration(seconds: 59));
        expect(find.text('Resend reset link'), findsOneWidget);
        await _tapAndPump(
          tester,
          find.byKey(const ValueKey('reset-resend-link')),
        );

        expect(fake.calls['requestPasswordReset'], 1);
        final call =
            fake.log.firstWhere((e) => (e as List)[0] == 'requestPasswordReset')
                as List;
        expect(call[1], 'maya@example.com');
        expect(
          find.textContaining('Password reset link sent to maya@example.com'),
          findsOneWidget,
        );
        expect(find.text('00:59'), findsOneWidget);

        await _tapAndPump(
          tester,
          find.byKey(const ValueKey('reset-change-email')),
        );
        expect(_location(router), '/auth/forgot-password');
        expect(fake.calls['cancelPasswordReset'], 1);
        expect(container.read(authProvider).isRecovery, isFalse);
        await _disposeTree(tester);
      },
    );
  });
}
