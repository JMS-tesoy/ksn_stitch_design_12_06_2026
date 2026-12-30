import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/data/schedule.dart';
import 'package:ksn_stitch_design_12_06_2026/models/listing.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/property/property_screens.dart';
import 'package:ksn_stitch_design_12_06_2026/state/listings_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_widgets.dart';

import 'support/fake_auth_service.dart';
import 'support/fake_repositories.dart';

Future<ProviderContainer> _container({
  FakeAuthService? auth,
  FakeListingsRepository? listings,
  FakeViewingsRepository? viewings,
  FakeMessagesRepository? messages,
}) async {
  final fakeAuth = auth ?? FakeAuthService();
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(fakeAuth),
      listingsRepositoryProvider.overrideWithValue(
        listings ?? FakeListingsRepository(),
      ),
      favoritesRepositoryProvider.overrideWithValue(FakeFavoritesRepository()),
      viewingsRepositoryProvider.overrideWithValue(
        viewings ?? FakeViewingsRepository(),
      ),
      messagesRepositoryProvider.overrideWithValue(
        messages ?? FakeMessagesRepository(),
      ),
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
      agentServicesRepositoryProvider.overrideWithValue(
        FakeAgentServicesRepository(),
      ),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(fakeAuth.dispose);
  container.read(authProvider);
  for (var i = 0; i < 5; i++) {
    await Future<void>.microtask(() {});
  }
  return container;
}

void _ignoreOverflows() {
  final original = FlutterError.onError;
  FlutterError.onError = (d) {
    if (!d.exceptionAsString().contains('overflowed')) original?.call(d);
  };
  addTearDown(() => FlutterError.onError = original);
}

Future<GoRouter> _pumpApp(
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
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(theme: buildKsnTheme(), routerConfig: router),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
  return router;
}

String _location(GoRouter router) => router.state.uri.toString();

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

DateTime _firstOpenTestDay() {
  final now = DateTime.now();
  var day = minBookableDate(now);
  while (day.weekday == DateTime.sunday) {
    day = addDays(day, 1);
  }
  return day;
}

Future<void> _pickDay(WidgetTester tester, DateTime day) async {
  final initial = DateTime.now();
  final monthDiff =
      (day.year - initial.year) * 12 + (day.month - initial.month);
  for (var i = 0; i < monthDiff; i++) {
    await _tapVisible(tester, find.byIcon(Icons.chevron_right));
  }
  await _tapVisible(tester, find.text('${day.day}').first);
}

void main() {
  group('loan calculator presets', () {
    testWidgets(
      'offers financing, downpayment and term presets with live math',
      (tester) async {
        final container = await _container(
          listings: FakeListingsRepository([
            testListing(id: 'KSN01', price: 2700000),
          ]),
        );
        await container.read(listingsProvider.future);
        await _pumpApp(tester, container, '/loan-calculator?lot=KSN01');

        expect(find.byType(Slider), findsNothing);
        expect(find.text('Financing option'), findsOneWidget);
        expect(find.text('Pag-IBIG · 6.25%'), findsOneWidget);
        expect(find.text('Bank Loan · 7.50%'), findsOneWidget);
        expect(find.text('₱540,000 (20%)'), findsOneWidget);
        expect(find.text('20%'), findsOneWidget);
        expect(find.text('30%'), findsOneWidget);
        expect(find.text('40%'), findsOneWidget);
        expect(find.text('5 yrs'), findsOneWidget);
        expect(find.text('10 yrs'), findsOneWidget);
        expect(find.text('15 yrs'), findsOneWidget);
        expect(find.text('20 yrs'), findsOneWidget);

        final pagibigRaw = amortization(2160000, 6.25, 15);
        final pagibigMonthly = pagibigRaw.round();
        expect(
          find.text('${php(pagibigMonthly)} / mo', findRichText: true),
          findsOneWidget,
        );
        expect(find.text('₱2,160,000'), findsOneWidget);
        expect(find.text('Pag-IBIG (6.25% p.a.)'), findsOneWidget);
        expect(
          find.text('${php((pagibigRaw * 3).round())} / mo'),
          findsOneWidget,
        );

        await _tapVisible(tester, find.text('Bank Loan · 7.50%'));
        final bankRaw = amortization(2160000, 7.5, 15);
        expect(find.text('Bank Loan (7.50% p.a.)'), findsOneWidget);
        expect(
          find.text('${php(bankRaw.round())} / mo', findRichText: true),
          findsOneWidget,
        );

        await _tapVisible(tester, find.text('30%'));
        expect(find.text('₱810,000 (30%)'), findsOneWidget);
        expect(find.text('₱1,890,000'), findsOneWidget);
        final revisedRaw = amortization(1890000, 7.5, 15);
        expect(
          find.text('${php(revisedRaw.round())} / mo', findRichText: true),
          findsOneWidget,
        );
        expect(
          find.text('${php((revisedRaw * 3).round())} / mo'),
          findsOneWidget,
        );
      },
    );
  });

  group('send inquiry', () {
    testWidgets('prefills contact and message and sends chat with contact line', (
      tester,
    ) async {
      final messages = FakeMessagesRepository();
      final auth = FakeAuthService()
        ..restoreProfile = testProfile(name: 'Maya Santos');
      final container = await _container(
        auth: auth,
        listings: FakeListingsRepository([
          testListing(
            id: 'KSN01',
            title: 'Bunga coastal lot',
            barangay: 'Bunga',
            city: 'Dauin',
          ),
        ]),
        messages: messages,
      );
      await container.read(listingsProvider.future);
      final router = await _pumpApp(
        tester,
        container,
        '/property/KSN01/inquiry',
      );

      final fields = tester
          .widgetList<KsnTextField>(find.byType(KsnTextField))
          .toList();
      final nameField = fields.firstWhere((f) => f.label == 'Full name');
      final phoneField = fields.firstWhere((f) => f.label == 'Phone number');
      final messageField = fields.firstWhere(
        (f) => f.label == 'Message (include name & intended use)',
      );
      expect(nameField.controller!.text, 'Maya Santos');
      expect(phoneField.controller!.text, '+639171234567');
      expect(
        messageField.controller!.text,
        "Hi KSN Property Finder, I'm interested in Bunga coastal lot in "
        'Bunga, Dauin for a private residence. Can we schedule a site viewing?',
      );
      expect(find.text('Preferred contact method'), findsOneWidget);
      expect(find.text('In-app chat'), findsOneWidget);
      expect(find.textContaining('not connected yet'), findsOneWidget);
      expect(find.text('SMS'), findsNothing);
      expect(find.text('WhatsApp'), findsNothing);

      await _tapVisible(tester, find.widgetWithText(KsnButton, 'Send inquiry'));
      await tester.pump(const Duration(milliseconds: 50));

      expect(messages.log, hasLength(1));
      final sent = messages.log.single;
      expect(sent, startsWith('inquiry:KSN01:Hi KSN Property Finder'));
      expect(sent, contains('Contact: Maya Santos · +639171234567'));
      expect(_location(router), '/messages?thread=t-new-1');
    });

    testWidgets('requires a full name before sending', (tester) async {
      final messages = FakeMessagesRepository();
      final auth = FakeAuthService()
        ..restoreProfile = testProfile(name: 'Maya Santos');
      final container = await _container(
        auth: auth,
        listings: FakeListingsRepository([testListing(id: 'KSN01')]),
        messages: messages,
      );
      await container.read(listingsProvider.future);
      await _pumpApp(tester, container, '/property/KSN01/inquiry');

      await tester.enterText(find.byType(KsnTextField).at(0), '');
      await tester.pump();
      await _tapVisible(tester, find.widgetWithText(KsnButton, 'Send inquiry'));
      expect(find.text('Please enter your full name.'), findsOneWidget);
      expect(messages.log, isEmpty);
    });
  });

  group('schedule site visit formats and slots', () {
    testWidgets('shows aligned slots, confirms in-person with representative', (
      tester,
    ) async {
      final day = _firstOpenTestDay();
      final key = toDateKey(day);
      final viewings = FakeViewingsRepository(
        slots: {
          key: ['09:00', '10:30', '13:30', '15:00', '16:30'],
        },
      );
      final auth = FakeAuthService()
        ..restoreProfile = testProfile(name: 'Maya Santos');
      final container = await _container(
        auth: auth,
        listings: FakeListingsRepository([testListing(id: 'KSN01')]),
        viewings: viewings,
      );
      await container.read(listingsProvider.future);
      final router = await _pumpApp(
        tester,
        container,
        '/property/KSN01/schedule-visit',
      );

      await _pickDay(tester, day);
      expect(find.text('9:00 AM'), findsOneWidget);
      expect(find.text('10:30 AM'), findsOneWidget);
      expect(find.text('1:30 PM'), findsOneWidget);
      expect(find.text('3:00 PM'), findsOneWidget);
      expect(find.text('4:30 PM'), findsOneWidget);
      expect(find.text('1:00 PM'), findsNothing);
      expect(find.text('2:30 PM'), findsNothing);
      expect(find.text('4:00 PM'), findsNothing);

      await _tapVisible(tester, find.text('1:30 PM'));
      expect(
        find.text('Authorized local representative (optional for OFW buyers)'),
        findsOneWidget,
      );
      final rep = find.byType(KsnTextField).at(0);
      await tester.ensureVisible(rep);
      await tester.pumpAndSettle();
      await tester.enterText(rep, 'Maria Santos (Sister) · +63 917 555 0199');
      await tester.pump();

      await _tapVisible(tester, find.text('Live video walk'));
      expect(
        find.text(
          'Agent will stream a live GPS-tagged walk of the lot boundaries, '
          'road frontage, and nearby landmarks.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Authorized local representative (optional for OFW buyers)'),
        findsNothing,
      );
      expect(
        find.widgetWithText(KsnButton, 'Confirm live video walk'),
        findsOneWidget,
      );

      await _tapVisible(tester, find.text('In-person'));
      expect(
        find.text('Authorized local representative (optional for OFW buyers)'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<KsnTextField>(find.byType(KsnTextField).at(0))
            .controller!
            .text,
        'Maria Santos (Sister) · +63 917 555 0199',
      );
      expect(
        find.widgetWithText(KsnButton, 'Confirm site visit'),
        findsOneWidget,
      );

      await _tapVisible(
        tester,
        find.widgetWithText(KsnButton, 'Confirm site visit'),
      );
      await tester.pump(const Duration(milliseconds: 50));

      final saved = viewings.viewings.single;
      expect(saved.dateKey, key);
      expect(saved.time, '13:30');
      expect(saved.visitFormat, kVisitFormatInPerson);
      expect(
        saved.localRepresentative,
        'Maria Santos (Sister) · +63 917 555 0199',
      );
      expect(_location(router), '/booking-confirmation?ref=KSN-V-1');
      expect(find.text('Site visit requested'), findsOneWidget);
      expect(find.text('In-person'), findsOneWidget);
      expect(
        find.text('Maria Santos (Sister) · +63 917 555 0199'),
        findsOneWidget,
      );
    });

    testWidgets('books a live video walk and clears any representative', (
      tester,
    ) async {
      final day = _firstOpenTestDay();
      final key = toDateKey(day);
      final viewings = FakeViewingsRepository(
        slots: {
          key: ['15:00'],
        },
      );
      final auth = FakeAuthService()
        ..restoreProfile = testProfile(name: 'Maya Santos');
      final container = await _container(
        auth: auth,
        listings: FakeListingsRepository([testListing(id: 'KSN01')]),
        viewings: viewings,
      );
      await container.read(listingsProvider.future);
      await _pumpApp(tester, container, '/property/KSN01/schedule-visit');

      await _pickDay(tester, day);
      await _tapVisible(tester, find.text('3:00 PM'));
      final rep = find.byType(KsnTextField).at(0);
      await tester.ensureVisible(rep);
      await tester.pumpAndSettle();
      await tester.enterText(rep, 'Should be ignored');
      await tester.pump();

      await _tapVisible(tester, find.text('Live video walk'));
      await _tapVisible(
        tester,
        find.widgetWithText(KsnButton, 'Confirm live video walk'),
      );
      await tester.pump(const Duration(milliseconds: 50));

      final saved = viewings.viewings.single;
      expect(saved.time, '15:00');
      expect(saved.visitFormat, kVisitFormatLiveVideo);
      expect(saved.localRepresentative, '');
      expect(find.text('Site visit requested'), findsOneWidget);
      expect(
        find.textContaining('live video walk request was sent'),
        findsOneWidget,
      );
      expect(find.text('Live video walk'), findsOneWidget);
      expect(find.text('Local representative'), findsNothing);
    });
  });
}
