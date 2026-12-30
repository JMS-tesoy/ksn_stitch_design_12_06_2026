import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_errors.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_landing.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_models.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_service.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_widgets.dart';

import 'support/fake_auth_service.dart';
import 'support/fake_repositories.dart';

void _ignoreOverflows() {
  final original = FlutterError.onError;
  FlutterError.onError = (d) {
    if (!d.exceptionAsString().contains('overflowed')) original?.call(d);
  };
  addTearDown(() => FlutterError.onError = original);
}

Future<ProviderContainer> _container(FakeAuthService fake) async {
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(fake),
      listingsRepositoryProvider.overrideWithValue(FakeListingsRepository()),
      favoritesRepositoryProvider.overrideWithValue(FakeFavoritesRepository()),
      viewingsRepositoryProvider.overrideWithValue(FakeViewingsRepository()),
      messagesRepositoryProvider.overrideWithValue(FakeMessagesRepository()),
      notificationsRepositoryProvider.overrideWithValue(
        FakeNotificationsRepository(),
      ),
      offersRepositoryProvider.overrideWithValue(FakeOffersRepository()),
      reservationsRepositoryProvider.overrideWithValue(
        FakeReservationsRepository(),
      ),
      agentApplicationsRepositoryProvider.overrideWithValue(
        FakeAgentApplicationsRepository(),
      ),
      agentListingsRepositoryProvider.overrideWithValue(
        FakeAgentListingsRepository(),
      ),
      agentLeadsRepositoryProvider.overrideWithValue(
        FakeAgentLeadsRepository(),
      ),
      agentServicesRepositoryProvider.overrideWithValue(
        FakeAgentServicesRepository(),
      ),
    ],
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
  _ignoreOverflows();
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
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
  await tester.pump(const Duration(milliseconds: 50));
  return router;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 50));
}

String _location(GoRouter router) => router.state.uri.toString();

void main() {
  group('Google sign-in picker', () {
    testWidgets('login opens the picker, waits, and lands on the redirect', (
      tester,
    ) async {
      final fake = FakeAuthService();
      final container = await _container(fake);
      final router = await _pump(
        tester,
        container,
        '/auth?mode=login&redirect=%2Fbuyer%2Fsaved',
      );

      await _tap(tester, find.byKey(const ValueKey('continue-with-google')));

      expect(
        find.byKey(const ValueKey('google-account-picker')),
        findsOneWidget,
      );
      expect(find.text('Choose an account'), findsOneWidget);
      expect(find.text('to continue to Kogihan Sa Negros'), findsOneWidget);
      expect(
        find.text(
          'To continue, Google will share your name, email address, and profile picture with Kogihan Sa Negros.',
        ),
        findsOneWidget,
      );
      expect(find.text('Waiting for Google sign-in…'), findsOneWidget);
      expect(fake.calls['signInWithGoogle'], 1);

      fake.restoreProfile = testProfile(name: 'Maya Santos');
      fake.emitEvent(AuthEventKind.signedIn);
      await _settle(tester);

      expect(find.byKey(const ValueKey('google-account-picker')), findsNothing);
      expect(_location(router), '/buyer/saved');
      expect(container.read(authProvider).isSignedIn, isTrue);
      expect(container.read(authProvider).pendingProfileSetup, isFalse);
    });

    testWidgets(
      'new Google account routes through profile setup and preserves redirect',
      (tester) async {
        final fake = FakeAuthService();
        final container = await _container(fake);
        final router = await _pump(
          tester,
          container,
          '/auth?redirect=%2Fbuyer%2Fsaved',
        );

        await _tap(tester, find.byKey(const ValueKey('signup-account-agent')));
        await _tap(tester, find.byKey(const ValueKey('continue-with-google')));
        fake.restoreProfile = testProfile(name: 'Juan Dela Cruz', phone: '');
        fake.emitEvent(AuthEventKind.signedIn);
        await _settle(tester);

        expect(
          _location(router),
          '/auth/complete-profile?redirect=%2Fbuyer%2Fsaved',
        );
        expect(find.text('Complete your profile'), findsOneWidget);
        expect(find.text('What type of seller are you?'), findsOneWidget);
        expect(container.read(authProvider).pendingProfileSetup, isTrue);
        expect(
          container.read(authProvider).pendingProfileAccountType,
          kAccountTypeAgent,
        );
        expect(
          find.byKey(const ValueKey('google-account-picker')),
          findsNothing,
        );

        await _tap(tester, find.byKey(const ValueKey('complete-profile-skip')));
        expect(_location(router), '/buyer/saved');
        expect(container.read(authProvider).pendingProfileSetup, isFalse);
      },
    );

    testWidgets('profile setup completion clears the forced setup gate', (
      tester,
    ) async {
      final fake = FakeAuthService();
      final container = await _container(fake);
      final router = await _pump(tester, container, '/auth');

      await _tap(tester, find.byKey(const ValueKey('continue-with-google')));
      fake.restoreProfile = testProfile(name: 'Juan Dela Cruz', phone: '');
      fake.emitEvent(AuthEventKind.signedIn);
      await _settle(tester);
      expect(_location(router), '/auth/complete-profile');

      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.enterText(
        find.byKey(const ValueKey('complete-profile-phone')),
        '0917 555 0148',
      );
      await tester.pump();
      await _tap(tester, find.widgetWithText(KsnButton, 'Finish & Continue'));

      expect(_location(router), '/buyer/home');
      expect(container.read(authProvider).pendingProfileSetup, isFalse);
      expect(container.read(authProvider).profile!.phone, '+639175550148');
    });

    testWidgets('launch failure shows an error and retry relaunches', (
      tester,
    ) async {
      final fake = FakeAuthService()
        ..googleError = const AuthFailure(
          'We could not open Google sign-in. Check that a browser is available and try again.',
        );
      final container = await _container(fake);
      final router = await _pump(tester, container, '/auth?mode=login');

      await _tap(tester, find.byKey(const ValueKey('continue-with-google')));
      expect(find.byKey(const ValueKey('google-picker-error')), findsOneWidget);
      expect(
        find.text(
          'We could not open Google sign-in. Check that a browser is available and try again.',
        ),
        findsOneWidget,
      );
      expect(find.text('Try again'), findsOneWidget);
      expect(container.read(authProvider).isSignedIn, isFalse);

      fake.googleError = null;
      await _tap(tester, find.byKey(const ValueKey('google-picker-retry')));
      expect(find.text('Waiting for Google sign-in…'), findsOneWidget);
      expect(fake.calls['signInWithGoogle'], 2);

      await _tap(tester, find.byKey(const ValueKey('google-picker-cancel')));
      expect(find.byKey(const ValueKey('google-account-picker')), findsNothing);
      expect(router.state.uri.path, '/auth');
      expect(container.read(authProvider).isSignedIn, isFalse);
    });

    testWidgets('browser unavailable result stays inside the picker', (
      tester,
    ) async {
      final fake = FakeAuthService()..googleResult = false;
      final container = await _container(fake);
      await _pump(tester, container, '/auth?mode=login');

      await _tap(tester, find.byKey(const ValueKey('continue-with-google')));
      expect(
        find.text(
          'We could not open Google sign-in. Check that a browser is available and try again.',
        ),
        findsOneWidget,
      );
      await _tap(tester, find.byKey(const ValueKey('google-picker-close')));
      expect(find.byKey(const ValueKey('google-account-picker')), findsNothing);
      expect(container.read(authProvider).isSignedIn, isFalse);
    });

    testWidgets('oauth callback cancel is shown in the picker and cleared', (
      tester,
    ) async {
      final fake = FakeAuthService();
      final container = await _container(fake);
      final router = await _pump(tester, container, '/auth?mode=login');

      await _tap(tester, find.byKey(const ValueKey('continue-with-google')));
      fake.emitNotice(
        const AuthLinkNotice(
          landing: null,
          oauthFailure: OAuthCallbackFailure(OAuthCallbackIssue.cancelled),
        ),
      );
      await _settle(tester);

      expect(find.text(googleSignInCancelledMessage), findsOneWidget);
      expect(container.read(authProvider).oauthFailure, isNull);
      expect(container.read(authProvider).isSignedIn, isFalse);
      expect(_location(router), '/auth?mode=login');

      await _tap(tester, find.byKey(const ValueKey('google-picker-cancel')));
      expect(find.byKey(const ValueKey('google-account-picker')), findsNothing);
    });

    testWidgets('oauth callback error after closing shows inline notice', (
      tester,
    ) async {
      final fake = FakeAuthService();
      final container = await _container(fake);
      await _pump(tester, container, '/auth?mode=login');

      await _tap(tester, find.byKey(const ValueKey('continue-with-google')));
      await _tap(tester, find.byKey(const ValueKey('google-picker-cancel')));
      expect(find.byKey(const ValueKey('google-account-picker')), findsNothing);

      fake.emitNotice(
        const AuthLinkNotice(
          landing: null,
          oauthFailure: OAuthCallbackFailure(OAuthCallbackIssue.failed),
        ),
      );
      await _settle(tester);

      expect(find.text(googleSignInFailedMessage), findsOneWidget);
      expect(container.read(authProvider).oauthFailure, isNull);
      expect(container.read(authProvider).isSignedIn, isFalse);
    });

    testWidgets('cancel while awaiting closes the picker and signs out', (
      tester,
    ) async {
      final fake = FakeAuthService();
      final container = await _container(fake);
      final router = await _pump(tester, container, '/auth?mode=login');

      await _tap(tester, find.byKey(const ValueKey('continue-with-google')));
      expect(find.text('Waiting for Google sign-in…'), findsOneWidget);

      await _tap(tester, find.byKey(const ValueKey('google-picker-cancel')));
      expect(find.byKey(const ValueKey('google-account-picker')), findsNothing);
      expect(container.read(authProvider).isSignedIn, isFalse);
      expect(_location(router), '/auth?mode=login');
    });

    testWidgets('returning from the browser without a callback cancels', (
      tester,
    ) async {
      final fake = FakeAuthService();
      final container = await _container(fake);
      await _pump(tester, container, '/auth?mode=login');

      await _tap(tester, find.byKey(const ValueKey('continue-with-google')));
      expect(find.text('Waiting for Google sign-in…'), findsOneWidget);

      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 1600));
      await tester.pump();

      expect(find.text(googleSignInCancelledMessage), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(container.read(authProvider).isSignedIn, isFalse);
    });
  });
}
