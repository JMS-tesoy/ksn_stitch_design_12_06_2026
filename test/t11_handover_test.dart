import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/models/handover.dart';
import 'package:ksn_stitch_design_12_06_2026/models/listing.dart';
import 'package:ksn_stitch_design_12_06_2026/models/negotiation.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/state/handover_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/reservations_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_widgets.dart';

import 'support/fake_auth_service.dart';
import 'support/fake_repositories.dart';

const _reservationId = '11111111-1111-4111-8111-111111111111';

class _SharedCall {
  const _SharedCall({required this.files, this.subject});

  final List<HandoverFile> files;
  final String? subject;
}

class _ShareLog {
  final List<_SharedCall> calls = [];

  Future<void> call(List<HandoverFile> files, {String? subject}) async {
    calls.add(_SharedCall(files: List.of(files), subject: subject));
  }
}

List<Listing> _catalog() => [
  testListing(
    id: 'KSN01',
    slug: 'ksn01',
    title: 'Bunga coastal lot',
    city: 'Dauin',
    barangay: 'Bunga',
    price: 2500000,
    areaSqm: 1000,
  ),
];

Reservation _reservation({
  String status = 'completed',
  String buyerId = 'buyer-1',
}) => testReservation(
  id: _reservationId,
  reference: 'KSN-R-1',
  listingId: 'KSN01',
  buyerId: buyerId,
  status: status,
);

Future<ProviderContainer> _container({
  required FakeHandoverRepository handover,
  required _ShareLog shares,
  bool signedIn = true,
  List<Reservation>? reservations,
}) async {
  final auth = FakeAuthService();
  if (signedIn) auth.restoreProfile = testProfile(id: 'buyer-1');
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      listingsRepositoryProvider.overrideWithValue(
        FakeListingsRepository(_catalog()),
      ),
      reservationsRepositoryProvider.overrideWithValue(
        FakeReservationsRepository(reservations: reservations ?? const []),
      ),
      handoverRepositoryProvider.overrideWithValue(handover),
      handoverSharerProvider.overrideWithValue(shares.call),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(auth.dispose);
  container.read(authProvider);
  for (var i = 0; i < 6; i++) {
    await Future<void>.microtask(() {});
  }
  await container.read(reservationsProvider.future);
  return container;
}

Future<GoRouter> _pumpRoute(
  WidgetTester tester,
  ProviderContainer container,
  String location,
) async {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (!details.exceptionAsString().contains('overflowed')) {
      original?.call(details);
    }
  };
  addTearDown(() => FlutterError.onError = original);
  tester.view.physicalSize = const Size(390 * 3, 900 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final router = createAppRouter(
    () => container.read(authProvider),
    initialLocation: location,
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

Future<void> _clearToast(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pump();
}

void main() {
  group('handover model', () {
    test('normalizes document states and rejects foreign storage paths', () {
      final packet = HandoverPacket.fromRow({
        'reservation_id': _reservationId,
        'listing_id': 'KSN01',
        'buyer_id': 'buyer-1',
        'agent_id': 'agent-1',
        'documents': {
          'tct': {
            'status': 'ready',
            'path': '$_reservationId/33333333-3333-4333-8333-333333333333.pdf',
            'name': 'tct.pdf',
            'detail': 'TCT #T-44821 · ROD Negros Oriental',
          },
          'ecar': {
            'status': 'ready',
            'path':
                '99999999-9999-4999-8999-999999999999/33333333-3333-4333-8333-333333333333.pdf',
            'name': 'ecar.pdf',
          },
          'doas': {
            'status': 'ready',
            'path':
                '$_reservationId/..%2F..%2F33333333-3333-4333-8333-333333333333.pdf',
            'name': 'doas.pdf',
          },
        },
        'buyer_checklist': {
          'electricity_meter': true,
          'water_district': 'yes',
          'amilyar_reminder': false,
        },
      });

      expect(packet.total, 5);
      expect(packet.readyCount, 1);
      expect(packet.pendingCount, 4);
      expect(packet.allReady, isFalse);
      expect(packet.documents.first.isReady, isTrue);
      expect(
        packet.documents.first.displayDetail,
        'TCT #T-44821 · ROD Negros Oriental',
      );
      expect(packet.documents[1].isReady, isFalse);
      expect(packet.documents[2].isReady, isFalse);
      expect(
        packet.documents[1].displayDetail,
        'Awaiting upload from your KSN advisor',
      );
      expect(packet.taskDone('electricity_meter'), isTrue);
      expect(packet.taskDone('water_district'), isFalse);
      expect(packet.taskDone('amilyar_reminder'), isFalse);

      expect(
        isValidHandoverDocPath(
          '${_reservationId.toUpperCase()}/33333333-3333-4333-8333-333333333333.PDF',
          _reservationId,
        ),
        isTrue,
      );
      expect(
        isValidHandoverDocPath(
          'other/33333333-3333-4333-8333-333333333333.pdf',
          _reservationId,
        ),
        isFalse,
      );
    });

    test('builds post-closing labels from the city and next year', () {
      final items = handoverChecklistItems(city: 'Bacong', year: 2026);
      expect(items.map((item) => item.label).toList(), [
        'NORECO II electricity meter transfer',
        'Bacong Water District application',
        'Set 2027 Amilyar (RPT) reminder',
      ]);
      expect(
        handoverChecklistItems(city: '', year: 2026).last.label,
        'Set 2027 Amilyar (RPT) reminder',
      );
      expect(
        handoverChecklistItems(city: '', year: 2026)[1].label,
        'Water district application',
      );
    });
  });

  group('buyer handover packet', () {
    testWidgets(
      'shows the verified vault, saves documents and bundle, and persists checklist',
      (tester) async {
        final shares = _ShareLog();
        final handover = FakeHandoverRepository(
          packets: [
            testHandoverPacket(
              reservationId: _reservationId,
              documents: testHandoverDocuments(
                reservationId: _reservationId,
                details: const {
                  'tct': 'TCT #T-44821 · ROD Negros Oriental',
                  'ecar': 'RDO 79 Dumaguete · Stamped',
                  'doas': 'Doc #114, Page 24, Book VIII',
                  'tax_declaration': 'Municipality of Bacong · 2026',
                  'survey_plan': 'Geodetic Engr. M. Villanueva',
                },
              ),
            ),
          ],
        );
        final container = await _container(
          handover: handover,
          shares: shares,
          reservations: [_reservation()],
        );
        await _pumpRoute(
          tester,
          container,
          '/buyer/reservations/KSN-R-1/handover',
        );

        expect(find.text('My Handover Packet'), findsOneWidget);
        expect(find.text('Ref #KSN-R-1 · Closed Lot'), findsOneWidget);
        expect(find.text('5/5 Verified'), findsOneWidget);
        expect(find.text('₱2,500,000 · 1,000 sqm'), findsOneWidget);
        expect(find.text('Brgy. Bunga, Dauin'), findsOneWidget);
        expect(find.text('Agent: KSN Property Finder advisor'), findsOneWidget);
        expect(find.text('Title & deed vault'), findsOneWidget);
        expect(find.text('ROD & BIR verified'), findsOneWidget);
        for (final def in kHandoverDocumentDefs) {
          expect(find.text(def.title), findsOneWidget);
          expect(
            find.byKey(ValueKey('handover-doc-save-${def.id}')),
            findsOneWidget,
          );
          expect(
            find.byKey(ValueKey('handover-doc-pending-${def.id}')),
            findsNothing,
          );
        }
        expect(find.text('TCT #T-44821 · ROD Negros Oriental'), findsOneWidget);
        expect(find.text('Save PDF'), findsNWidgets(5));

        final nextYear = DateTime.now().year + 1;
        expect(find.text('0/3 done'), findsOneWidget);
        expect(
          find.text('1. NORECO II electricity meter transfer'),
          findsOneWidget,
        );
        expect(
          find.text('2. Dauin Water District application'),
          findsOneWidget,
        );
        expect(
          find.text('3. Set $nextYear Amilyar (RPT) reminder'),
          findsOneWidget,
        );

        await _tap(tester, find.byKey(const ValueKey('handover-doc-save-tct')));
        expect(shares.calls, hasLength(1));
        expect(shares.calls.single.files.single.name, 'tct.pdf');
        expect(shares.calls.single.files.single.mime, 'application/pdf');
        expect(shares.calls.single.subject, 'Handover document — KSN-R-1');
        expect(find.text('tct.pdf ready to save.'), findsOneWidget);
        await _clearToast(tester);

        await _tap(tester, find.byKey(const ValueKey('handover-save-bundle')));
        expect(shares.calls, hasLength(2));
        expect(shares.calls.last.files.map((file) => file.name).toList(), [
          'tct.pdf',
          'ecar.pdf',
          'doas.pdf',
          'tax_declaration.pdf',
          'survey_plan.pdf',
        ]);
        expect(shares.calls.last.subject, 'KSN handover bundle — #KSN-R-1');
        expect(
          find.text('Saved all 5 verified handover documents (#KSN-R-1)'),
          findsOneWidget,
        );
        await _clearToast(tester);

        await _tap(
          tester,
          find.byKey(const ValueKey('handover-task-electricity_meter')),
        );
        expect(find.text('1/3 done'), findsOneWidget);
        expect(
          handover.log,
          contains('saveChecklist:buyer-1:$_reservationId:electricity_meter'),
        );
        expect(handover.packets.single.taskDone('electricity_meter'), isTrue);
        expect(find.text('1/3 done'), findsOneWidget);
      },
    );

    testWidgets(
      'loads saved checklist state and shows pending document states',
      (tester) async {
        final handover = FakeHandoverRepository(
          packets: [
            testHandoverPacket(
              reservationId: _reservationId,
              documents: testHandoverDocuments(
                reservationId: _reservationId,
                readyIds: const {'tct', 'ecar'},
              ),
              checklist: const {'water_district': true},
            ),
          ],
        );
        final container = await _container(
          handover: handover,
          shares: _ShareLog(),
          reservations: [_reservation(status: 'payments')],
        );
        await _pumpRoute(
          tester,
          container,
          '/buyer/reservations/KSN-R-1/handover',
        );

        expect(find.text('Ref #KSN-R-1 · Reservation'), findsOneWidget);
        expect(find.text('2/5 Verified'), findsOneWidget);
        expect(find.text('2/5 verified'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('handover-doc-save-tct')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('handover-doc-save-ecar')),
          findsOneWidget,
        );
        for (final id in ['doas', 'tax_declaration', 'survey_plan']) {
          expect(find.byKey(ValueKey('handover-doc-save-$id')), findsNothing);
          expect(
            find.byKey(ValueKey('handover-doc-pending-$id')),
            findsOneWidget,
          );
        }
        expect(
          find.textContaining('3 of 5 documents are still pending'),
          findsOneWidget,
        );
        expect(find.text('1/3 done'), findsOneWidget);
        final checkIcon = tester.widget<Icon>(
          find.byKey(const ValueKey('handover-task-check-water_district')),
        );
        expect(checkIcon.icon, Icons.check_box);
        final bundle = tester.widget<KsnButton>(
          find.byKey(const ValueKey('handover-save-bundle')),
        );
        expect(bundle.onPressed, isNull);
        expect(
          find.textContaining('All five documents need to be verified'),
          findsOneWidget,
        );
      },
    );

    testWidgets('rejects a packet that belongs to another buyer', (
      tester,
    ) async {
      final handover = FakeHandoverRepository(
        packets: [
          testHandoverPacket(
            reservationId: _reservationId,
            buyerId: 'other-buyer',
          ),
        ],
      );
      final container = await _container(
        handover: handover,
        shares: _ShareLog(),
        reservations: [_reservation(buyerId: 'other-buyer')],
      );
      await _pumpRoute(
        tester,
        container,
        '/buyer/reservations/KSN-R-1/handover',
      );

      expect(
        find.textContaining('We could not find that handover packet'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('handover-doc-save-tct')), findsNothing);
      expect(
        handover.log.where((entry) => entry.startsWith('fetch:')),
        isEmpty,
      );
    });

    testWidgets('hides handover documents for a cancelled reservation', (
      tester,
    ) async {
      final handover = FakeHandoverRepository(
        packets: [testHandoverPacket(reservationId: _reservationId)],
      );
      final container = await _container(
        handover: handover,
        shares: _ShareLog(),
        reservations: [_reservation(status: 'cancelled')],
      );
      await _pumpRoute(
        tester,
        container,
        '/buyer/reservations/KSN-R-1/handover',
      );

      expect(
        find.textContaining('This reservation was released'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('handover-doc-save-tct')), findsNothing);
      expect(
        handover.log.where((entry) => entry.startsWith('fetch:')),
        isEmpty,
      );
    });

    testWidgets('reverts a checklist change when saving fails', (tester) async {
      final handover = FakeHandoverRepository(
        packets: [testHandoverPacket(reservationId: _reservationId)],
      );
      handover.saveError = StateError('INVALID_CHECKLIST');
      final container = await _container(
        handover: handover,
        shares: _ShareLog(),
        reservations: [_reservation()],
      );
      await _pumpRoute(
        tester,
        container,
        '/buyer/reservations/KSN-R-1/handover',
      );

      await _tap(
        tester,
        find.byKey(const ValueKey('handover-task-electricity_meter')),
      );

      expect(find.text('0/3 done'), findsOneWidget);
      expect(
        find.text('That post-closing task could not be saved.'),
        findsOneWidget,
      );
      expect(handover.packets.single.taskDone('electricity_meter'), isFalse);
    });

    testWidgets(
      'reservation detail links to the handover packet with progress',
      (tester) async {
        final handover = FakeHandoverRepository(
          packets: [
            testHandoverPacket(
              reservationId: _reservationId,
              documents: testHandoverDocuments(
                reservationId: _reservationId,
                readyIds: const {'tct', 'ecar'},
              ),
            ),
          ],
        );
        final container = await _container(
          handover: handover,
          shares: _ShareLog(),
          reservations: [_reservation(status: 'payments')],
        );
        final router = await _pumpRoute(
          tester,
          container,
          '/buyer/reservations/KSN-R-1',
        );

        expect(
          find.text('View my handover packet (2/5 ready)'),
          findsOneWidget,
        );
        await _tap(
          tester,
          find.byKey(const ValueKey('reservation-handover-link')),
        );
        expect(router.state.uri.path, '/buyer/reservations/KSN-R-1/handover');
        expect(find.text('My Handover Packet'), findsOneWidget);
        expect(find.text('2/5 Verified'), findsOneWidget);
      },
    );

    testWidgets(
      'message agent and buying guide links navigate from the packet',
      (tester) async {
        final handover = FakeHandoverRepository(
          packets: [testHandoverPacket(reservationId: _reservationId)],
        );
        final container = await _container(
          handover: handover,
          shares: _ShareLog(),
          reservations: [_reservation()],
        );
        final router = await _pumpRoute(
          tester,
          container,
          '/buyer/reservations/KSN-R-1/handover',
        );

        await _tap(
          tester,
          find.byKey(const ValueKey('handover-message-agent')),
        );
        expect(router.state.uri.path, '/messages');

        router.go('/buyer/reservations/KSN-R-1/handover');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 50));

        await _tap(tester, find.byKey(const ValueKey('handover-buying-guide')));
        expect(router.state.uri.path, '/buying-guide');
      },
    );
  });
}
