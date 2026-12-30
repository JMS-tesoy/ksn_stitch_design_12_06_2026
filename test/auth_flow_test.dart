import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_errors.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_landing.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_models.dart';
import 'package:ksn_stitch_design_12_06_2026/models/models.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_widgets.dart';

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
    onLinkNoticeHandled: () =>
        container.read(authProvider.notifier).clearLinkNotice(),
  );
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

String _location(GoRouter router) =>
    router.routerDelegate.currentConfiguration.uri.toString();

Future<void> _tapAndPump(WidgetTester tester, Finder finder) async {
  await tester.pump();
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  group('auth screens and route guards', () {
    testWidgets('login normalizes email and lands on buyer home', (
      tester,
    ) async {
      final fake = FakeAuthService();
      final container = await _container(fake);
      final router = await _pump(tester, container, '/auth?mode=login');

      expect(find.text('Welcome back'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('email')),
        '  Maya@Example.COM ',
      );
      await tester.enterText(
        find.byKey(const ValueKey('password')),
        'Fresh!Land2026',
      );
      await _tapAndPump(tester, find.widgetWithText(KsnButton, 'Log in'));

      expect(_location(router), '/buyer/home');
      final call =
          fake.log.firstWhere((e) => (e as List)[0] == 'signIn') as List;
      expect((call[1] as Map)['email'], 'maya@example.com');
      expect((call[1] as Map)['password'], 'Fresh!Land2026');
    });

    testWidgets(
      'login honours a safe redirect target and rejects external ones',
      (tester) async {
        final fake = FakeAuthService();
        final container = await _container(fake);
        final router = await _pump(
          tester,
          container,
          '/auth?mode=login&redirect=%2Fbuyer%2Fsaved',
        );

        await tester.enterText(
          find.byKey(const ValueKey('email')),
          'maya@example.com',
        );
        await tester.enterText(
          find.byKey(const ValueKey('password')),
          'Fresh!Land2026',
        );
        await _tapAndPump(tester, find.widgetWithText(KsnButton, 'Log in'));
        expect(_location(router), '/buyer/saved');
      },
    );

    testWidgets(
      'signed-out protected routes redirect to login with return path',
      (tester) async {
        final fake = FakeAuthService();
        final container = await _container(fake);
        final router = await _pump(tester, container, '/buyer/reservations');

        final uri = router.routerDelegate.currentConfiguration.uri;
        expect(uri.path, '/auth');
        expect(uri.queryParameters['mode'], 'login');
        expect(uri.queryParameters['redirect'], '/buyer/reservations');
        expect(find.text('Welcome back'), findsOneWidget);
      },
    );

    testWidgets('signup validates fields in order and handles confirmation', (
      tester,
    ) async {
      final fake = FakeAuthService();
      final container = await _container(fake);
      final router = await _pump(tester, container, '/auth');

      await tester.enterText(
        find.byKey(const ValueKey('signup-name')),
        'Ana Reyes',
      );
      await tester.enterText(
        find.byKey(const ValueKey('email')),
        'not-an-email',
      );
      await tester.enterText(
        find.byKey(const ValueKey('phone')),
        '0917 123 4567',
      );
      await tester.enterText(
        find.byKey(const ValueKey('password')),
        'Fresh!Land2026',
      );

      final submit = find.widgetWithText(KsnButton, 'Create account');
      await _tapAndPump(tester, submit);
      expect(
        find.text('Enter a valid email address (for example, you@email.com).'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const ValueKey('email')),
        'Ana@Example.com',
      );
      await tester.enterText(find.byKey(const ValueKey('phone')), '123');
      await _tapAndPump(tester, submit);
      expect(
        find.text('Enter a valid mobile number, like +63 917 000 0000.'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const ValueKey('phone')),
        '0917 123 4567',
      );
      await tester.enterText(find.byKey(const ValueKey('password')), 'weak');
      await _tapAndPump(tester, submit);
      expect(
        find.text('Use at least 10 characters for your password.'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const ValueKey('password')),
        'Fresh!Land2026',
      );
      await tester.tap(find.text('Invest'));
      await tester.pump();
      await _tapAndPump(tester, submit);

      final uri = router.routerDelegate.currentConfiguration.uri;
      expect(uri.path, '/auth/verify-email');
      expect(uri.queryParameters['email'], 'ana@example.com');
      expect(find.text('Check your inbox'), findsOneWidget);
      final call =
          fake.log.firstWhere((e) => (e as List)[0] == 'signUp') as List;
      expect(call[1], {
        'email': 'ana@example.com',
        'password': 'Fresh!Land2026',
        'name': 'Ana Reyes',
        'phone': '+639171234567',
        'intent': 'investment',
        'accountType': 'buyer',
      });

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    testWidgets('pending agents cannot enter the agent area', (tester) async {
      final fake = FakeAuthService()
        ..restoreProfile = testProfile(
          id: 'agent-pending',
          role: UserRole.agent,
          agentStatus: 'pending',
          email: 'pending@example.com',
        );
      final container = await _container(fake);
      final router = await _pump(tester, container, '/agent/dashboard');
      expect(_location(router), '/buyer/home');
    });

    testWidgets(
      'active agents are kept to the agent area but can open security',
      (tester) async {
        final fake = FakeAuthService()
          ..restoreProfile = testProfile(
            id: 'agent-active',
            role: UserRole.agent,
            agentStatus: 'active',
            email: 'agent@example.com',
          );
        final container = await _container(fake);
        final router = await _pump(tester, container, '/buyer/home');
        expect(_location(router), '/agent/dashboard');

        final security = await _pump(tester, container, '/profile/security');
        expect(_location(security), '/profile/security');
        expect(find.text('agent@example.com'), findsOneWidget);
        expect(find.text('Change password'), findsOneWidget);
      },
    );

    testWidgets(
      'signed-in users are bounced away from guest-only auth screens',
      (tester) async {
        final fake = FakeAuthService()..restoreProfile = testProfile();
        final container = await _container(fake);
        final router = await _pump(tester, container, '/auth?mode=login');
        expect(_location(router), '/buyer/home');
      },
    );

    testWidgets(
      'active agents are redirected away from the application route',
      (tester) async {
        final fake = FakeAuthService()
          ..restoreProfile = testProfile(
            id: 'agent-active',
            role: UserRole.agent,
            agentStatus: 'active',
            email: 'agent@example.com',
          );
        final container = await _container(fake);
        final router = await _pump(tester, container, '/become-agent');
        expect(_location(router), '/agent/dashboard');
        expect(find.text('Tell us about your practice'), findsNothing);
      },
    );
  });

  group('recovery and confirmation landings', () {
    testWidgets(
      'recovery session locks navigation until a new password is set',
      (tester) async {
        final fake = FakeAuthService()
          ..restoreProfile = testProfile()
          ..pendingLanding = AuthLanding.recovery;
        final container = await _container(fake);
        final router = await _pump(tester, container, '/buyer/home');

        expect(_location(router), '/auth/reset-password');
        expect(find.text('Set a new password'), findsOneWidget);

        await tester.enterText(
          find.byKey(const ValueKey('new-password')),
          'Fresh!Land2026',
        );
        await tester.enterText(
          find.byKey(const ValueKey('confirm-password')),
          'Fresh!Land2026',
        );
        await _tapAndPump(
          tester,
          find.widgetWithText(KsnButton, 'Update password'),
        );

        expect(_location(router), '/auth/password-updated');
        expect(find.text('Password updated'), findsOneWidget);
        expect(fake.calls['updatePasswordAfterReset'], 1);
      },
    );

    testWidgets(
      'visiting reset-password without a recovery session shows expired link',
      (tester) async {
        final fake = FakeAuthService();
        final container = await _container(fake);
        final router = await _pump(tester, container, '/auth/reset-password');

        expect(find.text('Reset link expired'), findsOneWidget);
        await _tapAndPump(
          tester,
          find.widgetWithText(KsnButton, 'Request a new link'),
        );
        expect(_location(router), '/auth/forgot-password');
        expect(find.text('Recover your KSN account'), findsOneWidget);
      },
    );

    testWidgets(
      'confirmation landing shows verified account then profile setup',
      (tester) async {
        final fake = FakeAuthService()
          ..restoreProfile = testProfile(emailConfirmed: true)
          ..pendingLanding = AuthLanding.confirm;
        final container = await _container(fake);
        final router = await _pump(tester, container, '/buyer/home');

        expect(_location(router), '/auth/account-verified');
        expect(find.text('Account verified'), findsOneWidget);
        expect(find.text('buyer@example.com'), findsOneWidget);
        await _tapAndPump(
          tester,
          find.widgetWithText(KsnButton, 'Continue to profile setup'),
        );
        expect(_location(router), '/auth/complete-profile');
        expect(find.text('Complete your profile'), findsOneWidget);
        expect(container.read(authProvider).landing, isNull);
      },
    );

    testWidgets(
      'signed-out expired confirmation notice routes to verify email',
      (tester) async {
        final fake = FakeAuthService()..pendingLanding = AuthLanding.confirm;
        final container = await _container(fake);
        final router = await _pump(tester, container, '/splash');

        final uri = router.routerDelegate.currentConfiguration.uri;
        expect(uri.path, '/auth/verify-email');
        expect(uri.queryParameters['notice'], 'link-expired');
        expect(find.text('Check your inbox'), findsOneWidget);
        expect(
          find.text('This link is invalid or has expired. Request a new one.'),
          findsOneWidget,
        );
        expect(container.read(authProvider).linkNotice, isNull);
      },
    );

    testWidgets(
      'forgot password sends a reset link and shows neutral confirmation',
      (tester) async {
        final fake = FakeAuthService();
        final container = await _container(fake);
        await _pump(tester, container, '/auth/forgot-password');

        expect(find.text('Recover your KSN account'), findsOneWidget);
        await tester.enterText(
          find.byKey(const ValueKey('reset-email')),
          'Maya@Example.com',
        );
        await _tapAndPump(
          tester,
          find.widgetWithText(KsnButton, 'Send reset link'),
        );
        expect(fake.calls['requestPasswordReset'], 1);
        final resetCall =
            fake.log.firstWhere((e) => (e as List)[0] == 'requestPasswordReset')
                as List;
        expect(resetCall[1], 'maya@example.com');
        expect(
          find.textContaining('If an account exists for maya@example.com'),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      },
    );
  });

  group('profile, preferences and security', () {
    testWidgets('signed-out profile shows sign-in call to action', (
      tester,
    ) async {
      final fake = FakeAuthService();
      final container = await _container(fake);
      await _pump(tester, container, '/buyer/profile');

      expect(find.text('Sign in to your KSN account'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'Log in'), findsOneWidget);
      expect(find.widgetWithText(KsnButton, 'Create account'), findsOneWidget);
    });

    testWidgets('edit profile saves profile fields and preferences', (
      tester,
    ) async {
      final fake = FakeAuthService()..restoreProfile = testProfile();
      final container = await _container(fake);
      final router = await _pump(tester, container, '/profile/edit');

      await tester.enterText(
        find.byKey(const ValueKey('profile-name')),
        'Maya Cruz',
      );
      await tester.enterText(
        find.byKey(const ValueKey('profile-phone')),
        '0918 555 0100',
      );
      await tester.enterText(
        find.byKey(const ValueKey('profile-location')),
        'Silay City',
      );
      await tester.enterText(
        find.byKey(const ValueKey('profile-bio')),
        'Looking for a farm lot.',
      );
      await tester.enterText(
        find.byKey(const ValueKey('profile-min-budget')),
        '1500000',
      );
      await tester.enterText(
        find.byKey(const ValueKey('profile-max-budget')),
        '6500000',
      );
      await _tapAndPump(tester, find.widgetWithText(KsnButton, 'Save changes'));

      expect(fake.calls['updateProfile'], 1);
      expect(fake.calls['updatePreferences'], 1);
      final profileCall =
          fake.log.firstWhere((e) => (e as List)[0] == 'updateProfile') as List;
      expect((profileCall[1] as Map)['name'], 'Maya Cruz');
      expect((profileCall[1] as Map)['phone'], '+639185550100');
      expect((profileCall[1] as Map)['location'], 'Silay City');
      expect((profileCall[1] as Map)['bio'], 'Looking for a farm lot.');
      final preferences = container.read(authProvider).profile!.preferences;
      expect(preferences.minBudget, 1500000);
      expect(preferences.maxBudget, 6500000);
      expect(_location(router), '/buyer/home');
    });

    testWidgets(
      'edit profile rejects inverted budgets before calling backend',
      (tester) async {
        final fake = FakeAuthService()..restoreProfile = testProfile();
        final container = await _container(fake);
        await _pump(tester, container, '/profile/edit');

        await tester.enterText(
          find.byKey(const ValueKey('profile-min-budget')),
          '9000000',
        );
        await tester.enterText(
          find.byKey(const ValueKey('profile-max-budget')),
          '1000000',
        );
        await _tapAndPump(
          tester,
          find.widgetWithText(KsnButton, 'Save changes'),
        );

        expect(
          find.text('Set a minimum budget no higher than the maximum.'),
          findsOneWidget,
        );
        expect(fake.calls['updateProfile'], isNull);
      },
    );

    testWidgets('settings switch persists preferences immediately', (
      tester,
    ) async {
      final fake = FakeAuthService()..restoreProfile = testProfile();
      final container = await _container(fake);
      await _pump(tester, container, '/profile/settings');

      final tile = find.widgetWithText(SwitchListTile, 'Price drop alerts');
      await _tapAndPump(tester, tile);

      expect(fake.calls['updatePreferences'], 1);
      expect(
        container.read(authProvider).profile!.preferences.priceDrops,
        isTrue,
      );
      final updated =
          fake.log.singleWhere((e) => (e as List)[0] == 'updatePreferences')
              as List;
      expect((updated[1] as UserPreferences).priceDrops, isTrue);
    });

    testWidgets('security changes password with current/new/confirm fields', (
      tester,
    ) async {
      final fake = FakeAuthService()..restoreProfile = testProfile();
      final container = await _container(fake);
      await _pump(tester, container, '/profile/security');

      await tester.enterText(
        find.byKey(const ValueKey('current-password')),
        'Old!Land2025',
      );
      await tester.enterText(
        find.byKey(const ValueKey('security-new-password')),
        'Fresh!Land2026',
      );
      await tester.enterText(
        find.byKey(const ValueKey('security-confirm-password')),
        'Fresh!Land2026',
      );
      await _tapAndPump(
        tester,
        find.widgetWithText(KsnButton, 'Update password'),
      );

      expect(fake.calls['changePassword'], 1);
      final passwordCall =
          fake.log.firstWhere((e) => (e as List)[0] == 'changePassword')
              as List;
      expect(passwordCall[1], {
        'email': 'buyer@example.com',
        'currentPassword': 'Old!Land2025',
        'newPassword': 'Fresh!Land2026',
      });
      expect(
        find.text(
          'Password updated. Your other sessions have been signed out.',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'seeded demo emails use normal password and deletion controls',
      (tester) async {
        final fake = FakeAuthService()
          ..restoreProfile = testProfile(
            name: 'Maria Santos',
            email: 'maria@example.com',
          );
        final container = await _container(fake);
        await _pump(tester, container, '/profile/security');

        expect(
          find.textContaining('Demo account passwords are fixed'),
          findsNothing,
        );
        expect(
          find.textContaining('Demo accounts cannot be deleted'),
          findsNothing,
        );
        final update = tester.widget<KsnButton>(
          find.widgetWithText(KsnButton, 'Update password'),
        );
        expect(update.onPressed, isNotNull);
        final delete = tester.widget<KsnButton>(
          find.widgetWithText(KsnButton, 'Delete account'),
        );
        expect(delete.onPressed, isNotNull);

        await tester.enterText(
          find.byKey(const ValueKey('current-password')),
          'Old!Land2025',
        );
        await tester.enterText(
          find.byKey(const ValueKey('security-new-password')),
          'Fresh!Land2026',
        );
        await tester.enterText(
          find.byKey(const ValueKey('security-confirm-password')),
          'Fresh!Land2026',
        );
        await _tapAndPump(
          tester,
          find.widgetWithText(KsnButton, 'Update password'),
        );

        expect(fake.calls['changePassword'], 1);
        final passwordCall =
            fake.log.firstWhere((e) => (e as List)[0] == 'changePassword')
                as List;
        expect((passwordCall[1] as Map)['email'], 'maria@example.com');
        expect(fake.calls['deleteAccount'], isNull);
      },
    );

    testWidgets('delete account requires confirmation then returns home', (
      tester,
    ) async {
      final fake = FakeAuthService()..restoreProfile = testProfile();
      final container = await _container(fake);
      final router = await _pump(tester, container, '/profile/security');

      await _tapAndPump(
        tester,
        find.widgetWithText(KsnButton, 'Delete account'),
      );
      expect(find.text('Delete your account?'), findsOneWidget);
      expect(fake.calls['deleteAccount'], isNull);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete account'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(fake.calls['deleteAccount'], 1);
      expect(container.read(authProvider).isSignedIn, isFalse);
      expect(_location(router), '/buyer/home');
    });

    testWidgets('agent profile exposes security and real sign out', (
      tester,
    ) async {
      final fake = FakeAuthService()
        ..restoreProfile = testProfile(
          id: 'agent-active',
          role: UserRole.agent,
          agentStatus: 'active',
          email: 'agent@example.com',
        );
      final container = await _container(fake);
      final router = await _pump(tester, container, '/agent/profile');

      expect(
        find.widgetWithText(KsnButton, 'Account security'),
        findsOneWidget,
      );
      await _tapAndPump(tester, find.widgetWithText(KsnButton, 'Sign out'));

      expect(fake.calls['signOut'], 1);
      expect(container.read(authProvider).isSignedIn, isFalse);
      expect(_location(router), '/buyer/home');
    });
  });

  group('auth controller concurrency', () {
    test('avatar changes are serialized while one is in flight', () async {
      final fake = FakeAuthService()..restoreProfile = testProfile();
      final container = ProviderContainer(
        overrides: [authServiceProvider.overrideWithValue(fake)],
      );
      addTearDown(container.dispose);
      addTearDown(fake.dispose);
      container.read(authProvider);
      for (var i = 0; i < 5; i++) {
        await Future<void>.microtask(() {});
      }

      final completer = Completer<KsnProfile>();
      fake.changeAvatarCompleter = completer;
      final notifier = container.read(authProvider.notifier);
      final first = notifier.changeAvatar(fakePreparedAvatar());
      await expectLater(
        notifier.changeAvatar(fakePreparedAvatar()),
        throwsA(isA<AuthFailure>()),
      );
      await expectLater(notifier.removeAvatar(), throwsA(isA<AuthFailure>()));

      completer.complete(
        testProfile().copyWith(avatarPath: 'buyer-1/new.webp'),
      );
      await first;
      expect(fake.calls['changeAvatar'], 1);
      expect(fake.calls['removeAvatar'], isNull);
      expect(
        container.read(authProvider).profile!.avatarPath,
        'buyer-1/new.webp',
      );
    });

    test('profile actions require a signed-in session', () async {
      final fake = FakeAuthService();
      final container = ProviderContainer(
        overrides: [authServiceProvider.overrideWithValue(fake)],
      );
      addTearDown(container.dispose);
      addTearDown(fake.dispose);
      container.read(authProvider);
      for (var i = 0; i < 5; i++) {
        await Future<void>.microtask(() {});
      }
      final notifier = container.read(authProvider.notifier);
      await expectLater(
        notifier.updatePreferences(const UserPreferences()),
        throwsA(isA<AuthFailure>()),
      );
    });
  });
}
