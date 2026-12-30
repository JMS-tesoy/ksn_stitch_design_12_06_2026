import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_models.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_service.dart';
import 'package:ksn_stitch_design_12_06_2026/models/models.dart';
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

String _location(GoRouter router) => router.state.uri.toString();

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _enter(WidgetTester tester, Finder finder, String text) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.enterText(finder, text);
  await tester.pump();
}

void main() {
  group('sign-up persona and guest entry', () {
    testWidgets('password guide only shows while typing in the field', (
      tester,
    ) async {
      final fake = FakeAuthService();
      final container = await _container(fake);
      await _pump(tester, container, '/auth');

      const firstRule = 'At least 10 characters';
      final passwordField = find.descendant(
        of: find.byKey(const ValueKey('password')),
        matching: find.byType(TextFormField),
      );

      expect(find.text(firstRule), findsNothing);

      await tester.ensureVisible(passwordField);
      await tester.pump();
      await tester.tap(passwordField);
      await tester.pump();
      expect(find.text(firstRule), findsNothing);

      await tester.enterText(passwordField, 'Fresh!Land2026');
      await tester.pump();
      expect(find.text(firstRule), findsOneWidget);

      final emailField = find.descendant(
        of: find.byKey(const ValueKey('email')),
        matching: find.byType(TextFormField),
      );
      await tester.ensureVisible(emailField);
      await tester.pump();
      await tester.tap(emailField);
      await tester.pump();
      expect(find.text(firstRule), findsNothing);

      await tester.enterText(passwordField, '');
      await tester.pump();
      expect(find.text(firstRule), findsNothing);

      await tester.enterText(passwordField, 'Fresh!Land2026');
      await tester.pump();
      expect(find.text(firstRule), findsOneWidget);
      await tester.enterText(passwordField, '');
      await tester.pump();
      expect(find.text(firstRule), findsNothing);
    });

    testWidgets('login mode never shows the password guide', (tester) async {
      final fake = FakeAuthService();
      final container = await _container(fake);
      await _pump(tester, container, '/auth?mode=login');

      final passwordField = find.descendant(
        of: find.byKey(const ValueKey('password')),
        matching: find.byType(TextFormField),
      );
      await _enter(tester, passwordField, 'Fresh!Land2026');
      expect(find.text('At least 10 characters'), findsNothing);
    });

    testWidgets('shows buyer and agent persona cards and guest browse link', (
      tester,
    ) async {
      final fake = FakeAuthService();
      final container = await _container(fake);
      final router = await _pump(tester, container, '/auth');

      expect(find.text('I am joining as'), findsOneWidget);
      expect(find.text("I'm looking for land / property"), findsOneWidget);
      expect(find.text("I'm an agent / owner"), findsOneWidget);
      expect(
        find.byKey(const ValueKey('signup-account-buyer')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('signup-account-agent')),
        findsOneWidget,
      );

      await _tap(tester, find.byKey(const ValueKey('browse-as-guest')));
      expect(_location(router), '/buyer/home');
      expect(container.read(authProvider).isSignedIn, isFalse);
    });

    testWidgets(
      'signs up with the selected agent persona and routes to profile setup',
      (tester) async {
        final fake = FakeAuthService()
          ..signUpResult = SignUpResult(
            confirmationRequired: false,
            snapshot: AuthSnapshot(
              profile: testProfile(
                name: 'Ana Reyes',
                email: 'ana@example.com',
                phone: '',
              ),
            ),
          );
        final container = await _container(fake);
        final router = await _pump(tester, container, '/auth');

        await _enter(
          tester,
          find.byKey(const ValueKey('signup-name')),
          'Ana Reyes',
        );
        await _enter(
          tester,
          find.byKey(const ValueKey('email')),
          'Ana@Example.com',
        );
        await _enter(
          tester,
          find.byKey(const ValueKey('phone')),
          '0917 123 4567',
        );
        await _enter(
          tester,
          find.byKey(const ValueKey('password')),
          'Fresh!Land2026',
        );
        await _tap(tester, find.byKey(const ValueKey('signup-account-agent')));
        await _tap(tester, find.widgetWithText(KsnButton, 'Create account'));

        final signUpCall =
            fake.log.firstWhere((e) => (e as List)[0] == 'signUp') as List;
        expect((signUpCall[1] as Map)['accountType'], 'agent');
        expect((signUpCall[1] as Map)['email'], 'ana@example.com');
        expect(_location(router), '/auth/complete-profile');
        expect(find.text('Complete your profile'), findsOneWidget);
        expect(find.text('What type of seller are you?'), findsOneWidget);
        expect(find.text('Broker'), findsOneWidget);
        expect(find.text('Salesperson'), findsOneWidget);
        expect(find.text('Direct Owner'), findsOneWidget);
        expect(
          find.text(
            'You can upload your PRC license or TCT later from Agent profile.',
          ),
          findsOneWidget,
        );
      },
    );
  });

  group('complete profile', () {
    testWidgets('buyer saves a normalized mobile number and lands home', (
      tester,
    ) async {
      final fake = FakeAuthService()
        ..restoreProfile = testProfile(name: 'Maya Santos', phone: '');
      final container = await _container(fake);
      final router = await _pump(tester, container, '/auth/complete-profile');

      expect(find.text('Complete your profile'), findsOneWidget);
      expect(
        find.text(
          'Confirm your role and add a mobile number so agents can coordinate site visits.',
        ),
        findsOneWidget,
      );
      expect(find.text('Maya Santos'), findsOneWidget);
      expect(find.text('buyer@example.com'), findsOneWidget);
      expect(find.text('How will you use Kogihan Sa Negros?'), findsOneWidget);
      expect(find.text('What type of seller are you?'), findsNothing);
      expect(
        find.text(
          'Used for site-visit confirmations and direct agent updates in Negros.',
        ),
        findsOneWidget,
      );

      await _enter(
        tester,
        find.byKey(const ValueKey('complete-profile-phone')),
        '0917 555 0148',
      );
      await _tap(tester, find.widgetWithText(KsnButton, 'Finish & Continue'));

      final call =
          fake.log.firstWhere((e) => (e as List)[0] == 'completeProfile')
              as List;
      expect(call[1], {
        'accountType': 'buyer',
        'sellerType': '',
        'phone': '+639175550148',
      });
      expect(_location(router), '/buyer/home');
      final profile = container.read(authProvider).profile!;
      expect(profile.accountType, kAccountTypeBuyer);
      expect(profile.sellerType, '');
      expect(profile.phone, '+639175550148');
    });

    testWidgets(
      'agent persona saves seller type and enters the application workflow',
      (tester) async {
        final fake = FakeAuthService()..restoreProfile = testProfile(phone: '');
        final container = await _container(fake);
        final router = await _pump(tester, container, '/auth/complete-profile');

        await _tap(tester, find.byKey(const ValueKey('profile-account-agent')));
        expect(find.text('What type of seller are you?'), findsOneWidget);
        expect(
          find.text(
            'Used for buyer inquiries and site-visit coordination across Negros.',
          ),
          findsOneWidget,
        );
        await _tap(tester, find.byKey(const ValueKey('seller-type-owner')));
        await _enter(
          tester,
          find.byKey(const ValueKey('complete-profile-phone')),
          '0918 222 3333',
        );
        await _tap(tester, find.widgetWithText(KsnButton, 'Finish & Continue'));

        final call =
            fake.log.firstWhere((e) => (e as List)[0] == 'completeProfile')
                as List;
        expect(call[1], {
          'accountType': 'agent',
          'sellerType': 'owner',
          'phone': '+639182223333',
        });
        expect(_location(router), '/become-agent');
        final auth = container.read(authProvider);
        expect(auth.profile!.accountType, kAccountTypeAgent);
        expect(auth.profile!.sellerType, kSellerTypeOwner);
        expect(auth.profile!.role, UserRole.buyer);
        expect(auth.isActiveAgent, isFalse);
        expect(auth.role, UserRole.buyer);
      },
    );

    testWidgets('rejects an invalid mobile number without calling backend', (
      tester,
    ) async {
      final fake = FakeAuthService()..restoreProfile = testProfile(phone: '');
      final container = await _container(fake);
      final router = await _pump(tester, container, '/auth/complete-profile');

      await _enter(
        tester,
        find.byKey(const ValueKey('complete-profile-phone')),
        '123',
      );
      await _tap(tester, find.widgetWithText(KsnButton, 'Finish & Continue'));

      expect(
        find.text('Enter a valid mobile number, like +63 917 000 0000.'),
        findsOneWidget,
      );
      expect(fake.calls['completeProfile'], isNull);
      expect(_location(router), '/auth/complete-profile');
    });

    testWidgets('skip leaves the profile untouched and lands buyer home', (
      tester,
    ) async {
      final fake = FakeAuthService()
        ..restoreProfile = testProfile(phone: '+639171234567');
      final container = await _container(fake);
      final router = await _pump(tester, container, '/auth/complete-profile');

      await _enter(
        tester,
        find.byKey(const ValueKey('complete-profile-phone')),
        '0918 999 0000',
      );
      await _tap(tester, find.byKey(const ValueKey('complete-profile-skip')));

      expect(fake.calls['completeProfile'], isNull);
      expect(_location(router), '/buyer/home');
      final profile = container.read(authProvider).profile!;
      expect(profile.phone, '+639171234567');
      expect(profile.accountType, kAccountTypeBuyer);
    });

    testWidgets('active agent skip lands on the agent dashboard', (
      tester,
    ) async {
      final fake = FakeAuthService()
        ..restoreProfile = testProfile(
          id: 'agent-active',
          role: UserRole.agent,
          agentStatus: 'active',
          accountType: kAccountTypeAgent,
          sellerType: kSellerTypeSalesperson,
          email: 'agent@example.com',
        );
      final container = await _container(fake);
      final router = await _pump(tester, container, '/auth/complete-profile');

      expect(find.text('What type of seller are you?'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('complete-profile-skip')));
      expect(fake.calls['completeProfile'], isNull);
      expect(_location(router), '/agent/dashboard');
    });

    testWidgets('pending agent persona skip goes to the application route', (
      tester,
    ) async {
      final fake = FakeAuthService()
        ..restoreProfile = testProfile(
          id: 'agent-pending',
          role: UserRole.agent,
          agentStatus: 'pending',
          accountType: kAccountTypeAgent,
          email: 'pending@example.com',
        );
      final container = await _container(fake);
      final router = await _pump(tester, container, '/auth/complete-profile');

      await _tap(tester, find.byKey(const ValueKey('complete-profile-skip')));
      expect(fake.calls['completeProfile'], isNull);
      expect(_location(router), '/become-agent');
    });
  });

  group('profile persona parsing', () {
    test('reads valid persona fields and enforces agent-only seller type', () {
      final agent = KsnProfile.fromRow({
        'id': 'u1',
        'name': 'Seller',
        'role': 'buyer',
        'account_type': 'agent',
        'seller_type': 'owner',
      }, email: 'seller@example.com');
      expect(agent.accountType, kAccountTypeAgent);
      expect(agent.sellerType, kSellerTypeOwner);
      expect(agent.isAgentAccount, isTrue);
      expect(agent.isActiveAgent, isFalse);

      final clearedBuyer = KsnProfile.fromRow({
        'id': 'u2',
        'name': 'Buyer',
        'role': 'buyer',
        'account_type': 'buyer',
        'seller_type': 'broker',
      }, email: 'buyer@example.com');
      expect(clearedBuyer.accountType, kAccountTypeBuyer);
      expect(clearedBuyer.sellerType, '');
    });

    test('falls back to role persona and rejects unknown seller types', () {
      final legacyAgent = KsnProfile.fromRow({
        'id': 'u3',
        'name': 'Advisor',
        'role': 'agent',
      }, email: 'advisor@example.com');
      expect(legacyAgent.accountType, kAccountTypeAgent);
      expect(legacyAgent.sellerType, '');

      final invalid = KsnProfile.fromRow({
        'id': 'u4',
        'name': 'Member',
        'account_type': 'unknown',
        'seller_type': 'landlord',
      }, email: 'member@example.com');
      expect(invalid.accountType, kAccountTypeBuyer);
      expect(invalid.sellerType, '');
    });
  });
}
