import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_models.dart';
import 'package:ksn_stitch_design_12_06_2026/data/verification_docs.dart';
import 'package:ksn_stitch_design_12_06_2026/models/agent_services.dart';
import 'package:ksn_stitch_design_12_06_2026/models/models.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/router/navigation.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_verification_screen.dart';
import 'package:ksn_stitch_design_12_06_2026/state/agent_services_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_widgets.dart';

import 'support/fake_auth_service.dart';
import 'support/fake_repositories.dart';

typedef _Harness = ({
  FakeAuthService auth,
  ProviderContainer container,
  FakeAgentServicesRepository services,
});

Future<_Harness> _harness({
  required KsnProfile profile,
  FakeAgentServicesRepository? services,
}) async {
  final auth = FakeAuthService()..restoreProfile = profile;
  final agentServices = services ?? FakeAgentServicesRepository();
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      listingsRepositoryProvider.overrideWithValue(
        FakeListingsRepository([testListing()]),
      ),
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
      agentListingsRepositoryProvider.overrideWithValue(
        FakeAgentListingsRepository(),
      ),
      agentLeadsRepositoryProvider.overrideWithValue(
        FakeAgentLeadsRepository(),
      ),
      agentServicesRepositoryProvider.overrideWithValue(agentServices),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(auth.dispose);
  container.read(authProvider);
  for (var i = 0; i < 5; i++) {
    await Future<void>.microtask(() {});
  }
  await container.read(agentServicesProvider.future);
  return (auth: auth, container: container, services: agentServices);
}

Future<GoRouter> _pumpRouter(
  WidgetTester tester,
  ProviderContainer container,
  String initialLocation,
) async {
  tester.view.physicalSize = const Size(390 * 3, 2600 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final router = createAppRouter(
    () => container.read(authProvider),
    initialLocation: initialLocation,
  );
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

Future<void> _pumpScreen(
  WidgetTester tester,
  ProviderContainer container,
  Widget home,
) async {
  tester.view.physicalSize = const Size(390 * 3, 2600 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildKsnTheme(),
        home: Scaffold(body: home),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _enter(WidgetTester tester, Key key, String text) async {
  final finder = find.byKey(key);
  await tester.ensureVisible(finder);
  await tester.enterText(finder, text);
  await tester.pump();
}

Map<String, dynamic> _agentRow({
  String accountType = 'agent',
  String sellerType = 'owner',
}) => {
  'id': 'agent-1',
  'name': 'Elena Reyes',
  'phone': '+639171234567',
  'location': 'Dauin, Negros Oriental',
  'bio': 'Owns a coastal lot in Dauin.',
  'role': 'agent',
  'agent_status': 'active',
  'account_type': accountType,
  'seller_type': sellerType,
  'agency_name': 'Reyes Land Holdings',
  'prc_license_no': '0012345',
  'dhsud_reg_no': 'DH-7788',
  'supervising_broker_prc': '0098765',
  'license_valid_until': '2027-12-31T00:00:00+08:00',
  'lead_sms_alerts': false,
  'intent': 'home',
  'member_since': '2026-01-15',
};

void main() {
  group('T13 profile and account-type models', () {
    test('profile parses credential columns and hides seller type for buyers', () {
      final profile = KsnProfile.fromRow(
        _agentRow(),
        email: 'elena@example.com',
      );
      expect(profile.agencyName, 'Reyes Land Holdings');
      expect(profile.prcLicenseNo, '0012345');
      expect(profile.dhsudRegNo, 'DH-7788');
      expect(profile.supervisingBrokerPrc, '0098765');
      expect(profile.licenseValidUntil, '2027-12-31');
      expect(profile.leadSmsAlerts, isFalse);
      expect(profile.sellerType, kSellerTypeOwner);
      expect(sellerTypeOrDefault(profile.sellerType), kSellerTypeOwner);

      final buyerPersona = KsnProfile.fromRow(
        _agentRow(accountType: 'buyer'),
        email: 'elena@example.com',
      );
      expect(buyerPersona.sellerType, '');
      expect(buyerPersona.isActiveAgent, isTrue);
      expect(buyerPersona.isAgentAccount, isFalse);
      expect(sellerTypeOrDefault(buyerPersona.sellerType), kSellerTypeBroker);
    });

    test('license dates, seller type docs and missing counts follow account type', () {
      expect(formatLicenseValidUntil('2027-12-31'), 'Dec 2027');
      expect(formatLicenseValidUntil(''), '');
      expect(
        verificationDocsForSellerType(kSellerTypeBroker).map((d) => d.id),
        ['identity', 'license', 'authority'],
      );
      expect(
        verificationDocsForSellerType(kSellerTypeSalesperson).map((d) => d.id),
        ['identity', 'license', 'authority'],
      );
      final ownerDocs = verificationDocsForSellerType(kSellerTypeOwner);
      expect(ownerDocs.map((d) => d.id), ['identity', 'authority']);
      expect(ownerDocs[1].label, 'Transfer Certificate of Title (TCT)');
      expect(kOptionalVerificationDocs.single.id, 'tax_dec');

      final broker = AgentServicesState.initial();
      expect(broker.missingDocCount, 3);
      final owner = AgentServicesState.initial(sellerType: kSellerTypeOwner);
      expect(owner.missingDocCount, 2);
      final withId = owner.copyWith(
        verification: testVerification(
          documents: const {'identity': true, 'authority': false},
          files: testVerificationFiles(const ['identity']),
        ),
      );
      expect(withId.missingDocCount, 1);
    });

    test('active advisors in buyer persona leave agent mode only', () {
      final buyerPersona = testAuthState(
        testProfile(
          role: UserRole.agent,
          agentStatus: 'active',
          accountType: kAccountTypeBuyer,
        ),
      );
      expect(buyerPersona.isActiveAgent, isTrue);
      expect(buyerPersona.isAgentMode, isFalse);
      expect(buyerPersona.role, UserRole.buyer);

      final agentPersona = testAuthState(
        testProfile(
          role: UserRole.agent,
          agentStatus: 'active',
          accountType: kAccountTypeAgent,
        ),
      );
      expect(agentPersona.isActiveAgent, isTrue);
      expect(agentPersona.isAgentMode, isTrue);
      expect(agentPersona.role, UserRole.agent);
    });

    test('profile setup destination respects the chosen persona', () {
      expect(
        profileSetupDestination(
          testProfile(role: UserRole.agent, agentStatus: 'active'),
        ),
        kAgentHome,
      );
      expect(
        profileSetupDestination(
          testProfile(
            role: UserRole.agent,
            agentStatus: 'active',
            accountType: kAccountTypeBuyer,
          ),
        ),
        kBuyerHome,
      );
      expect(
        profileSetupDestination(
          testProfile(
            role: UserRole.buyer,
            agentStatus: 'pending',
            accountType: kAccountTypeAgent,
          ),
        ),
        '/become-agent',
      );
    });
  });

  group('T13 agent profile edit', () {
    testWidgets(
      'salesperson path requires supervisor, validates licence date and saves profile',
      (tester) async {
        final h = await _harness(
          profile: testProfile(
            id: 'agent-1',
            name: 'Maya Cruz',
            role: UserRole.agent,
            agentStatus: 'active',
            sellerType: kSellerTypeBroker,
          ),
        );
        await _pumpRouter(tester, h.container, '/agent/profile');

        expect(find.text('Seller verification'), findsOneWidget);
        expect(find.text('Save agent profile'), findsOneWidget);
        await _tap(tester, find.byKey(const Key('seller-type-salesperson')));
        expect(find.byKey(const Key('agent-profile-supervisor')), findsOneWidget);

        await _tap(tester, find.byKey(const Key('agent-profile-save')));
        expect(
          find.text('Add your supervising broker’s PRC number.'),
          findsOneWidget,
        );
        expect(h.auth.calls['updateAgentProfile'], isNull);

        await _enter(
          tester,
          const Key('agent-profile-agency'),
          'Negros Land Realty',
        );
        await _enter(
          tester,
          const Key('agent-profile-supervisor'),
          '0098765',
        );
        await _enter(
          tester,
          const Key('agent-profile-license-date'),
          'next year',
        );
        await _tap(tester, find.byKey(const Key('agent-profile-save')));
        expect(
          find.text('Enter the licence expiry date as YYYY-MM-DD.'),
          findsOneWidget,
        );
        expect(h.auth.calls['updateAgentProfile'], isNull);

        await _enter(
          tester,
          const Key('agent-profile-license-date'),
          '2027-06-30',
        );
        await tester.ensureVisible(find.byKey(const Key('agent-profile-sms')));
        await tester.tap(find.byKey(const Key('agent-profile-sms')));
        await tester.pump();
        await _tap(tester, find.byKey(const Key('agent-profile-save')));

        expect(h.auth.calls['updateAgentProfile'], 1);
        final call = h.auth.log.lastWhere(
          (entry) => entry is List && entry.first == 'updateAgentProfile',
        ) as List;
        final payload = call[1] as Map;
        expect(payload['sellerType'], kSellerTypeSalesperson);
        expect(payload['agencyName'], 'Negros Land Realty');
        expect(payload['supervisingBrokerPrc'], '0098765');
        expect(payload['licenseValidUntil'], '2027-06-30');
        expect(payload['leadSmsAlerts'], isFalse);
        final saved = h.container.read(authProvider).profile!;
        expect(saved.sellerType, kSellerTypeSalesperson);
        expect(saved.agencyName, 'Negros Land Realty');
        expect(saved.leadSmsAlerts, isFalse);
      },
    );

    testWidgets(
      'direct owner sees owner fields, verified trust and saves owner profile',
      (tester) async {
        final services = FakeAgentServicesRepository(
          verification: testVerification(
            status: 'verified',
            documents: const {
              'identity': true,
              'license': false,
              'authority': true,
            },
            files: testVerificationFiles(const ['identity', 'authority']),
          ),
          requiredDocIds: const ['identity', 'authority'],
        );
        final h = await _harness(
          profile: testProfile(
            id: 'agent-1',
            name: 'Elena Reyes',
            role: UserRole.agent,
            agentStatus: 'active',
            sellerType: kSellerTypeOwner,
          ),
          services: services,
        );
        await _pumpRouter(tester, h.container, '/agent/profile');

        expect(find.text('Owner profile'), findsOneWidget);
        expect(find.text('Direct Owner'), findsWidgets);
        expect(find.text('Save owner profile'), findsOneWidget);
        expect(find.text('Matches TCT'), findsOneWidget);
        expect(find.byKey(const Key('agent-profile-prc')), findsNothing);
        expect(find.byKey(const Key('agent-profile-supervisor')), findsNothing);
        expect(find.byKey(const Key('agent-profile-agency')), findsNothing);
        expect(
          find.text('Transfer Certificate of Title (TCT): On file'),
          findsOneWidget,
        );

        await _enter(
          tester,
          const Key('agent-profile-location'),
          'Dauin, Negros Oriental',
        );
        await _enter(
          tester,
          const Key('agent-profile-bio'),
          'Direct owner of a titled coastal lot.',
        );
        await _tap(tester, find.byKey(const Key('agent-profile-save')));

        expect(h.auth.calls['updateAgentProfile'], 1);
        final call = h.auth.log.lastWhere(
          (entry) => entry is List && entry.first == 'updateAgentProfile',
        ) as List;
        final payload = call[1] as Map;
        expect(payload['sellerType'], kSellerTypeOwner);
        expect(payload['location'], 'Dauin, Negros Oriental');
        expect(payload['bio'], 'Direct owner of a titled coastal lot.');
        expect(payload['agencyName'], '');
        expect(payload['prcLicenseNo'], '');
        expect(payload['supervisingBrokerPrc'], '');
        expect(payload['licenseValidUntil'], '');
        final saved = h.container.read(authProvider).profile!;
        expect(saved.sellerType, kSellerTypeOwner);
        expect(saved.location, 'Dauin, Negros Oriental');
      },
    );
  });

  group('T13 owner verification and persona switch', () {
    testWidgets(
      'direct owner uploads ID and TCT, optional tax declaration stays optional',
      (tester) async {
        final services = FakeAgentServicesRepository(
          requiredDocIds: const ['identity', 'authority'],
        );
        final h = await _harness(
          profile: testProfile(
            id: 'agent-1',
            name: 'Elena Reyes',
            role: UserRole.agent,
            agentStatus: 'active',
            sellerType: kSellerTypeOwner,
          ),
          services: services,
        );
        final pdf = Uint8List.fromList(const [0x25, 0x50, 0x44, 0x46, 0x2D]);
        final picks = <VerificationDocPick?>[];
        await _pumpScreen(
          tester,
          h.container,
          AgentVerificationScreen(
            pickDocument: () async => picks.isEmpty ? null : picks.removeAt(0),
          ),
        );

        expect(find.text('0 of 2 uploaded'), findsOneWidget);
        expect(find.text('Government ID'), findsOneWidget);
        expect(
          find.text('Transfer Certificate of Title (TCT)'),
          findsOneWidget,
        );
        expect(find.text('PRC broker licence'), findsNothing);
        expect(find.text('Latest Tax Declaration / RPT'), findsOneWidget);
        expect(find.text('Upload 2 more documents to submit for review.'), findsOneWidget);
        expect(find.widgetWithText(KsnButton, 'Upload'), findsNWidgets(2));
        expect(find.widgetWithText(KsnButton, 'Attach'), findsOneWidget);
        expect(
          tester
              .widget<KsnButton>(find.widgetWithText(KsnButton, 'Submit for review'))
              .onPressed,
          isNull,
        );

        picks.add(VerificationDocPick(bytes: pdf, name: 'tax-dec.pdf'));
        await _tap(tester, find.widgetWithText(KsnButton, 'Attach'));
        expect(h.services.log, contains('upload:tax_dec'));
        expect(find.text('0 of 2 uploaded'), findsOneWidget);
        expect(find.widgetWithText(KsnButton, 'Attach'), findsNothing);

        picks.add(VerificationDocPick(bytes: pdf, name: 'philsys.pdf'));
        await _tap(tester, find.widgetWithText(KsnButton, 'Upload').first);
        expect(h.services.log, contains('upload:identity'));
        expect(find.text('1 of 2 uploaded'), findsOneWidget);

        picks.add(VerificationDocPick(bytes: pdf, name: 'tct-dauin.pdf'));
        await _tap(tester, find.widgetWithText(KsnButton, 'Upload'));
        expect(h.services.log, contains('upload:authority'));
        expect(find.text('2 of 2 uploaded'), findsOneWidget);
        expect(
          find.text('All documents are uploaded. Ready to submit for review.'),
          findsOneWidget,
        );
        expect(find.widgetWithText(KsnButton, 'Upload'), findsNothing);

        await _tap(tester, find.widgetWithText(KsnButton, 'Submit for review'));
        expect(h.services.log, contains('submit'));
        expect(h.services.verification.status, 'in_review');
        expect(find.text('Submitted for review'), findsOneWidget);
        expect(find.widgetWithText(KsnButton, 'Upload'), findsNothing);
        expect(find.widgetWithText(KsnButton, 'Attach'), findsNothing);
        expect(find.text('Submitted'), findsNWidgets(3));
      },
    );

    testWidgets(
      'switch to buyer keeps buyer routes, and profile card switches back to agent',
      (tester) async {
        final h = await _harness(
          profile: testProfile(
            id: 'agent-1',
            name: 'Elena Reyes',
            role: UserRole.agent,
            agentStatus: 'active',
            sellerType: kSellerTypeOwner,
          ),
        );
        final router = await _pumpRouter(tester, h.container, '/agent/profile');

        await _tap(tester, find.byKey(const Key('agent-profile-switch-buyer')));
        expect(h.auth.calls['setPersona'], 1);
        expect(router.state.uri.path, '/buyer/home');
        final auth = h.container.read(authProvider);
        expect(auth.isActiveAgent, isTrue);
        expect(auth.isAgentMode, isFalse);
        expect(auth.profile!.accountType, kAccountTypeBuyer);
        expect(auth.profile!.sellerType, '');

        router.go('/agent/dashboard');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(router.state.uri.path, '/buyer/home');

        router.go('/buyer/profile');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.textContaining('Buyer ·'), findsOneWidget);
        expect(find.text('Open agent workspace'), findsOneWidget);

        await _tap(
          tester,
          find.widgetWithText(KsnButton, 'Open agent workspace'),
        );
        expect(h.auth.calls['setPersona'], 2);
        expect(router.state.uri.path, '/agent/dashboard');
        final switched = h.container.read(authProvider);
        expect(switched.isAgentMode, isTrue);
        expect(switched.profile!.accountType, kAccountTypeAgent);
        expect(switched.profile!.sellerType, kSellerTypeOwner);
      },
    );
  });
}
