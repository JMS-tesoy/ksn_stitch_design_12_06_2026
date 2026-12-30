import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/data/handover_docs.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/repo_errors.dart';
import 'package:ksn_stitch_design_12_06_2026/models/handover.dart';
import 'package:ksn_stitch_design_12_06_2026/models/listing.dart';
import 'package:ksn_stitch_design_12_06_2026/models/models.dart';
import 'package:ksn_stitch_design_12_06_2026/models/negotiation.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/router/navigation.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_handover_screen.dart';
import 'package:ksn_stitch_design_12_06_2026/state/handover_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/reservations_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_widgets.dart';

import 'support/fake_auth_service.dart';
import 'support/fake_repositories.dart';

const _reservationId = '11111111-1111-4111-8111-111111111111';
const _reservationId2 = '22222222-2222-4222-8222-222222222222';
const _reservationId3 = '33333333-3333-4333-8333-333333333333';

final Uint8List _pdfBytes = Uint8List.fromList('%PDF-1.4'.codeUnits);
final Uint8List _jpgBytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]);

List<Listing> _catalog() => [
  testListing(
    id: 'KSN01',
    slug: 'ksn01',
    title: 'Poblacion estate lot',
    city: 'Bacong',
    barangay: 'Poblacion',
    price: 6000000,
    areaSqm: 443,
  ),
  testListing(
    id: 'KSN02',
    slug: 'ksn02',
    title: 'Dauin ridge lot',
    city: 'Dauin',
    barangay: 'Bunga',
    price: 3200000,
    areaSqm: 620,
  ),
];

Future<ProviderContainer> _agentContainer({
  required FakeHandoverRepository handover,
  FakeReservationsRepository? reservations,
  bool agent = true,
}) async {
  final auth = FakeAuthService();
  if (agent) {
    auth.restoreProfile = testProfile(
      id: 'agent-1',
      name: 'Maya Cruz',
      role: UserRole.agent,
      agentStatus: 'active',
    );
  } else {
    auth.restoreProfile = testProfile();
  }
  final catalog = _catalog();
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      listingsRepositoryProvider.overrideWithValue(
        FakeListingsRepository(catalog),
      ),
      favoritesRepositoryProvider.overrideWithValue(FakeFavoritesRepository()),
      viewingsRepositoryProvider.overrideWithValue(FakeViewingsRepository()),
      messagesRepositoryProvider.overrideWithValue(FakeMessagesRepository()),
      notificationsRepositoryProvider.overrideWithValue(
        FakeNotificationsRepository(),
      ),
      offersRepositoryProvider.overrideWithValue(FakeOffersRepository()),
      reservationsRepositoryProvider.overrideWithValue(
        reservations ?? FakeReservationsRepository(),
      ),
      agentListingsRepositoryProvider.overrideWithValue(
        FakeAgentListingsRepository(catalog),
      ),
      agentLeadsRepositoryProvider.overrideWithValue(FakeAgentLeadsRepository()),
      agentServicesRepositoryProvider.overrideWithValue(
        FakeAgentServicesRepository(),
      ),
      handoverRepositoryProvider.overrideWithValue(handover),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(auth.dispose);
  container.read(authProvider);
  for (var i = 0; i < 6; i++) {
    await Future<void>.microtask(() {});
  }
  await container.read(agentReservationsProvider.future);
  return container;
}

Future<GoRouter> _pumpRoute(
  WidgetTester tester,
  ProviderContainer container,
  String location, {
  Size size = const Size(390 * 3, 2800 * 3),
}) async {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (!details.exceptionAsString().contains('overflowed')) {
      original?.call(details);
    }
  };
  addTearDown(() => FlutterError.onError = original);
  tester.view.physicalSize = size;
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

Future<void> _pumpWidget(
  WidgetTester tester,
  ProviderContainer container,
  Widget home, {
  Size size = const Size(390 * 3, 2800 * 3),
}) async {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (!details.exceptionAsString().contains('overflowed')) {
      original?.call(details);
    }
  };
  addTearDown(() => FlutterError.onError = original);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(theme: buildKsnTheme(), home: home),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _go(WidgetTester tester, GoRouter router, String location) async {
  router.go(location);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 50));
}

Uri _uri(GoRouter router) => router.state.uri;

void main() {
  group('closing handover model and helpers', () {
    test('parses sent state and preserves it through packet copies', () {
      final packet = HandoverPacket.fromRow({
        'reservation_id': _reservationId,
        'listing_id': 'KSN01',
        'buyer_id': 'buyer-1',
        'agent_id': 'agent-1',
        'documents': const {},
        'buyer_checklist': const {},
        'check_in_scheduled': false,
        'handover_sent_at': '2026-12-29T05:00:00Z',
      });
      expect(packet.isSent, isTrue);
      expect(packet.handoverSentAt, '2026-12-29T05:00:00Z');

      final updated = packet
          .copyWithDocument(
            testHandoverDocument(
              id: 'tct',
              reservationId: _reservationId,
              detail: 'TCT No. 123',
            ),
          )
          .copyWithCheckIn(true)
          .copyWithSentAt('2026-12-30T01:00:00Z');
      expect(updated.readyCount, 1);
      expect(updated.documents.first.detail, 'TCT No. 123');
      expect(updated.checkInScheduled, isTrue);
      expect(updated.handoverSentAt, '2026-12-30T01:00:00Z');
      expect(updated.isSent, isTrue);
      expect(
        updated.copyWithChecklist({'electricity_meter': true}).isSent,
        isTrue,
      );

      final pending = HandoverPacket.pendingFor(
        testReservation(id: _reservationId, reference: 'KSN-R-1'),
      );
      expect(pending.isSent, isFalse);
      expect(pending.allReady, isFalse);
      expect(pending.total, 5);
    });

    test('formats the reservation hold countdown', () {
      final reservation = testReservation(
        reservedAt: '2026-12-22T01:00:00Z',
        holdExpiresAt: '2026-12-29T01:00:00Z',
      );
      final now = DateTime.parse('2026-12-23T11:00:00Z');
      expect(
        reservationHoldRemainingLabel(reservation, now: now),
        '5d 14h left',
      );
      expect(
        reservationHoldRemainingLabel(
          testReservation(
            reservedAt: '2026-12-22T01:00:00Z',
            holdExpiresAt: '2026-12-23T14:00:00Z',
          ),
          now: now,
        ),
        '3h left',
      );
      expect(
        reservationHoldRemainingLabel(
          testReservation(
            reservedAt: '2026-12-22T01:00:00Z',
            holdExpiresAt: '2026-12-23T11:15:00Z',
          ),
          now: now,
        ),
        '15m left',
      );
      expect(
        reservationHoldRemainingLabel(
          testReservation(
            reservedAt: '2026-12-22T01:00:00Z',
            holdExpiresAt: '2026-12-23T11:00:30Z',
          ),
          now: now,
        ),
        '<1m left',
      );
      expect(
        reservationHoldRemainingLabel(reservation, now: DateTime.parse('2026-12-30T01:00:00Z')),
        '',
      );
      expect(
        reservationHoldRemainingLabel(
          testReservation(status: 'cancelled'),
          now: now,
        ),
        '',
      );
    });

    test('validates picked handover files, paths and links', () {
      expect(
        handoverDocPickError(
          HandoverDocPick(bytes: Uint8List(0), name: 'empty.pdf'),
        ),
        'That file is empty. Choose a JPEG, PNG, WebP, or PDF document.',
      );
      expect(
        handoverDocPickError(
          HandoverDocPick(
            bytes: Uint8List(kHandoverDocMaxBytes + 1),
            name: 'huge.pdf',
          ),
        ),
        'That file is larger than 5 MB. Choose a smaller document.',
      );
      expect(
        handoverDocPickError(
          HandoverDocPick(
            bytes: Uint8List.fromList(const [1, 2, 3]),
            name: 'notes.pdf',
          ),
        ),
        'Choose a JPEG, PNG, WebP, or PDF document.',
      );
      expect(
        handoverDocPickError(HandoverDocPick(bytes: _pdfBytes, name: 'tct.pdf')),
        isNull,
      );
      expect(detectHandoverDocMime(_pdfBytes)?.extension, 'pdf');
      expect(detectHandoverDocMime(_jpgBytes)?.mime, 'image/jpeg');

      final path = newHandoverDocPath(_reservationId, 'pdf');
      expect(isValidHandoverDocPath(path, _reservationId), isTrue);
      expect(isValidHandoverDocPath(path, _reservationId2), isFalse);

      expect(handoverPacketLink(' KSN-R-1 '), '/buyer/reservations/KSN-R-1/handover');
      expect(
        handoverPacketLink('KSN R/1'),
        '/buyer/reservations/KSN%20R%2F1/handover',
      );
    });

    test('maps agent handover error codes and notification routes', () {
      expect(
        handoverErrorMessage(StateError('INVALID_DETAIL')),
        'Keep the document detail under 200 characters.',
      );
      expect(
        handoverErrorMessage(StateError('AGENT_ACCESS_REQUIRED')),
        'Only active KSN advisors can manage handover packets.',
      );
      expect(
        handoverErrorMessage(StateError('HANDOVER_INCOMPLETE')),
        'Upload all five closing documents before sending the handover packet.',
      );
      expect(
        notificationRoute('/reservations/KSN-R-1/handover'),
        '/buyer/reservations/KSN-R-1/handover',
      );
      expect(
        notificationRoute('/reservations/KSN-R-1/handover?from=push'),
        '/buyer/reservations/KSN-R-1/handover?from=push',
      );
      expect(
        notificationRoute('/agent/reservations/KSN-R-1/handover'),
        '/agent/reservations/KSN-R-1/handover',
      );
      expect(notificationRoute('/reservations/KSN-R-1/unknown'), isNull);
      expect(notificationRoute('/agent/reservations/extra'), isNull);
    });
  });

  group('agent handover provider', () {
    test('stays null for buyers, foreign reservations and cancelled holds', () async {
      final handover = FakeHandoverRepository();
      final buyer = await _agentContainer(
        handover: handover,
        agent: false,
        reservations: FakeReservationsRepository(
          reservations: [
            testReservation(id: _reservationId, reference: 'KSN-R-1'),
          ],
        ),
      );
      expect(
        await buyer.read(agentHandoverPacketProvider('KSN-R-1').future),
        isNull,
      );

      final foreign = await _agentContainer(
        handover: handover,
        reservations: FakeReservationsRepository(
          reservations: [
            testReservation(
              id: _reservationId,
              reference: 'KSN-R-1',
              agentId: 'agent-2',
            ),
          ],
        ),
      );
      expect(
        await foreign.read(agentHandoverPacketProvider('KSN-R-1').future),
        isNull,
      );

      final cancelled = await _agentContainer(
        handover: handover,
        reservations: FakeReservationsRepository(
          reservations: [
            testReservation(
              id: _reservationId,
              reference: 'KSN-R-1',
              status: 'cancelled',
            ),
          ],
        ),
      );
      expect(
        await cancelled.read(agentHandoverPacketProvider('KSN-R-1').future),
        isNull,
      );
    });

    test('validates uploads, replaces documents, sends and rolls back check-in', () async {
      final handover = FakeHandoverRepository();
      final reservations = FakeReservationsRepository(
        reservations: [
          testReservation(
            id: _reservationId,
            reference: 'KSN-R-1',
            status: 'payments',
          ),
        ],
      );
      final container = await _agentContainer(
        handover: handover,
        reservations: reservations,
      );
      final provider = agentHandoverPacketProvider('KSN-R-1');
      final initial = await container.read(provider.future);
      expect(initial, isNotNull);
      expect(initial!.allReady, isFalse);
      final notifier = container.read(provider.notifier);
      final reservation = reservations.reservations.single;
      final pdfPick = HandoverDocPick(bytes: _pdfBytes, name: 'tct.pdf');

      await expectLater(
        notifier.uploadDocument(
          reservation: reservation,
          docId: 'unknown',
          pick: pdfPick,
          detail: '',
        ),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'That handover document is not recognised.',
          ),
        ),
      );
      await expectLater(
        notifier.uploadDocument(
          reservation: reservation,
          docId: 'tct',
          pick: HandoverDocPick(bytes: Uint8List(0), name: 'empty.pdf'),
          detail: '',
        ),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'That file is empty. Choose a JPEG, PNG, WebP, or PDF document.',
          ),
        ),
      );
      await expectLater(
        notifier.uploadDocument(
          reservation: reservation,
          docId: 'tct',
          pick: pdfPick,
          detail: 'x' * 201,
        ),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'Keep the document detail under 200 characters.',
          ),
        ),
      );
      await expectLater(
        notifier.uploadDocument(
          reservation: testReservation(
            id: _reservationId,
            reference: 'KSN-R-1',
            agentId: 'agent-2',
          ),
          docId: 'tct',
          pick: pdfPick,
          detail: '',
        ),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'Only the listing’s advisor can update handover documents.',
          ),
        ),
      );
      expect(handover.log.where((e) => e.startsWith('upload:')), isEmpty);

      final afterTct = await notifier.uploadDocument(
        reservation: reservation,
        docId: 'tct',
        pick: pdfPick,
        detail: ' TCT No. 123 ',
      );
      expect(afterTct.readyCount, 1);
      expect(afterTct.documents.first.detail, 'TCT No. 123');
      expect(
        handover.log,
        contains(
          'upload:$_reservationId:tct:tct.pdf:application/pdf:TCT No. 123:-',
        ),
      );

      final jpgPick = HandoverDocPick(bytes: _jpgBytes, name: 'tct-new.jpg');
      final afterReplace = await notifier.uploadDocument(
        reservation: reservation,
        docId: 'tct',
        pick: jpgPick,
        detail: 'Updated TCT',
      );
      expect(afterReplace.readyCount, 1);
      expect(afterReplace.documents.first.isPdf, isFalse);
      expect(afterReplace.documents.first.detail, 'Updated TCT');
      expect(
        handover.log.last,
        contains('upload:$_reservationId:tct:tct-new.jpg:image/jpeg:Updated TCT:$_reservationId/tct.pdf'),
      );

      await expectLater(
        notifier.sendPacket(reservation: reservation),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'Upload all five closing documents before sending the handover packet.',
          ),
        ),
      );
      for (final id in ['ecar', 'doas', 'tax_declaration', 'survey_plan']) {
        await notifier.uploadDocument(
          reservation: reservation,
          docId: id,
          pick: pdfPick,
          detail: '',
        );
      }
      expect(container.read(provider).valueOrNull!.allReady, isTrue);
      final sent = await notifier.sendPacket(reservation: reservation);
      expect(sent.isSent, isTrue);
      expect(handover.log, contains('send:$_reservationId'));

      final scheduled = await notifier.setCheckIn(
        reservation: reservation,
        scheduled: true,
      );
      expect(scheduled.checkInScheduled, isTrue);
      expect(scheduled.isSent, isTrue);
      handover.checkInError = StateError('INVALID_CHECKIN');
      await expectLater(
        notifier.setCheckIn(reservation: reservation, scheduled: false),
        throwsA(
          isA<KsnActionException>().having(
            (e) => e.message,
            'message',
            'That check-in setting could not be saved.',
          ),
        ),
      );
      expect(
        container.read(provider).valueOrNull!.checkInScheduled,
        isTrue,
      );
      expect(container.read(provider).valueOrNull!.isSent, isTrue);
    });
  });

  group('agent handover screen', () {
    testWidgets(
      'shows packet summary, docs, check-in, copy link, disabled send and message route',
      (tester) async {
        String? copied;
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
        addTearDown(
          () => messenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );

        final handover = FakeHandoverRepository(
          packets: [
            testHandoverPacket(
              reservationId: _reservationId,
              listingId: 'KSN01',
              agentId: 'agent-1',
              documents: testHandoverDocuments(
                reservationId: _reservationId,
                readyIds: const {'tct', 'ecar', 'doas'},
                details: const {
                  'tct': 'TCT No. 12345',
                  'ecar': 'BIR eCAR issued',
                },
              ),
            ),
          ],
        );
        final reservations = FakeReservationsRepository(
          reservations: [
            testReservation(
              id: _reservationId,
              reference: 'KSN-R-1',
              listingId: 'KSN01',
              agentId: 'agent-1',
              status: 'completed',
              contactName: 'Maria Clara Reyes',
              method: 'gcash',
            ),
          ],
        );
        final container = await _agentContainer(
          handover: handover,
          reservations: reservations,
        );
        final router = await _pumpRoute(
          tester,
          container,
          '/agent/reservations/KSN-R-1/handover',
        );

        expect(find.text('Client Handover Packet'), findsOneWidget);
        expect(find.text('Ref #KSN-R-1 · Closed Deal'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('agent-handover-tct-pill')),
            matching: find.text('TCT Ready'),
          ),
          findsOneWidget,
        );
        expect(find.text('₱6,000,000 · 443 sqm'), findsOneWidget);
        expect(find.text('Brgy. Poblacion, Bacong'), findsOneWidget);
        expect(find.text('Buyer: Maria Clara Reyes · GCash'), findsOneWidget);
        expect(find.text('Verified handover documents'), findsOneWidget);
        expect(find.text('3/5 ready'), findsOneWidget);
        for (final def in kHandoverDocumentDefs) {
          expect(find.text(def.title), findsOneWidget);
          expect(
            find.byKey(ValueKey('agent-handover-doc-${def.id}')),
            findsOneWidget,
          );
        }
        expect(find.text('TCT No. 12345'), findsOneWidget);
        expect(find.text('BIR eCAR issued'), findsOneWidget);
        expect(find.text('Ready · PDF'), findsNWidgets(3));
        expect(find.text('Pending'), findsNWidgets(2));
        expect(find.text('Replace'), findsNWidgets(3));
        expect(find.text('Upload'), findsNWidgets(2));
        expect(
          find.text(
            'Includes NORECO II meter transfer guide, Bacong Water District application, and 12-month property check-in.',
          ),
          findsOneWidget,
        );
        expect(find.text('Post-closing buyer checklist'), findsOneWidget);
        expect(find.text('Not scheduled yet'), findsOneWidget);

        final sendButton = tester.widget<KsnButton>(
          find.byKey(const ValueKey('agent-handover-send')),
        );
        expect(sendButton.onPressed, isNull);
        expect(
          find.text(
            'Upload all five closing documents before sending the handover packet.',
          ),
          findsOneWidget,
        );

        await _tap(tester, find.byKey(const ValueKey('agent-handover-checkin')));
        expect(handover.log, contains('checkIn:$_reservationId:true'));
        expect(find.text('Scheduled for 30 days after closing'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('agent-handover-checkin-check')),
          findsOneWidget,
        );

        await _tap(
          tester,
          find.byKey(const ValueKey('agent-handover-copy-link')),
        );
        expect(copied, '/buyer/reservations/KSN-R-1/handover');
        expect(
          find.text('Packet link copied: /buyer/reservations/KSN-R-1/handover'),
          findsOneWidget,
        );

        await _tap(
          tester,
          find.byKey(const ValueKey('agent-handover-message-buyer')),
        );
        expect(_uri(router).path, '/agent/inbox');
      },
    );

    testWidgets('validates detail and uploads the missing closing document, then sends', (
      tester,
    ) async {
      final handover = FakeHandoverRepository(
        packets: [
          testHandoverPacket(
            reservationId: _reservationId,
            listingId: 'KSN01',
            agentId: 'agent-1',
            documents: testHandoverDocuments(
              reservationId: _reservationId,
              readyIds: const {'tct', 'ecar', 'doas', 'tax_declaration'},
            ),
          ),
        ],
      );
      final reservations = FakeReservationsRepository(
        reservations: [
          testReservation(
            id: _reservationId,
            reference: 'KSN-R-1',
            listingId: 'KSN01',
            agentId: 'agent-1',
            status: 'payments',
            contactName: 'Maria Clara Reyes',
          ),
        ],
      );
      final container = await _agentContainer(
        handover: handover,
        reservations: reservations,
      );
      await _pumpWidget(
        tester,
        container,
        AgentHandoverScreen(
          reference: 'KSN-R-1',
          pickDocument: () async =>
              HandoverDocPick(bytes: _pdfBytes, name: 'survey.pdf'),
        ),
      );

      expect(find.text('4/5 ready'), findsOneWidget);
      expect(
        tester
            .widget<KsnButton>(
              find.byKey(const ValueKey('agent-handover-send')),
            )
            .onPressed,
        isNull,
      );

      await _tap(
        tester,
        find.byKey(const ValueKey('agent-handover-upload-survey_plan')),
      );
      expect(find.text('UPLOAD CLOSING DOCUMENT'), findsOneWidget);
      expect(find.text('Signed Relocation Survey Plan'), findsWidgets);
      expect(find.text('Selected file: survey.pdf'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('handover-detail-input')),
        'x' * 201,
      );
      await _tap(tester, find.byKey(const ValueKey('handover-detail-confirm')));
      expect(
        find.text('Keep the document detail under 200 characters.'),
        findsOneWidget,
      );
      expect(find.text('UPLOAD CLOSING DOCUMENT'), findsOneWidget);
      expect(handover.log.where((e) => e.startsWith('upload:')), isEmpty);

      await tester.enterText(
        find.byKey(const ValueKey('handover-detail-input')),
        'Signed survey plan · Lot 4',
      );
      await _tap(tester, find.byKey(const ValueKey('handover-detail-confirm')));

      expect(
        handover.log,
        contains(
          'upload:$_reservationId:survey_plan:survey.pdf:application/pdf:Signed survey plan · Lot 4:-',
        ),
      );
      expect(find.text('5/5 ready'), findsOneWidget);
      expect(find.text('Signed survey plan · Lot 4'), findsOneWidget);
      expect(
        find.text('Signed Relocation Survey Plan saved to packet #KSN-R-1.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<KsnButton>(
              find.byKey(const ValueKey('agent-handover-send')),
            )
            .onPressed,
        isNotNull,
      );

      await _tap(tester, find.byKey(const ValueKey('agent-handover-send')));
      expect(handover.log, contains('send:$_reservationId'));
      expect(
        find.byKey(const ValueKey('agent-handover-sent-notice')),
        findsOneWidget,
      );
      expect(
        find.text('Handover packet sent. The buyer has been notified in KSN.'),
        findsOneWidget,
      );
      expect(handover.packets.single.isSent, isTrue);
    });

    testWidgets('rejects an empty pick before opening the detail sheet', (
      tester,
    ) async {
      final handover = FakeHandoverRepository();
      final reservations = FakeReservationsRepository(
        reservations: [
          testReservation(
            id: _reservationId,
            reference: 'KSN-R-1',
            listingId: 'KSN01',
            agentId: 'agent-1',
          ),
        ],
      );
      final container = await _agentContainer(
        handover: handover,
        reservations: reservations,
      );
      await _pumpWidget(
        tester,
        container,
        AgentHandoverScreen(
          reference: 'KSN-R-1',
          pickDocument: () async =>
              HandoverDocPick(bytes: Uint8List(0), name: 'empty.pdf'),
        ),
      );

      await _tap(
        tester,
        find.byKey(const ValueKey('agent-handover-upload-tct')),
      );
      expect(
        find.text(
          'That file is empty. Choose a JPEG, PNG, WebP, or PDF document.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('handover-detail-input')), findsNothing);
      expect(handover.log.where((e) => e.startsWith('upload:')), isEmpty);
    });

    testWidgets('blocks cancelled packets and unknown references', (
      tester,
    ) async {
      final handover = FakeHandoverRepository();
      final reservations = FakeReservationsRepository(
        reservations: [
          testReservation(
            id: _reservationId,
            reference: 'KSN-R-1',
            listingId: 'KSN01',
            agentId: 'agent-1',
            status: 'cancelled',
          ),
        ],
      );
      final container = await _agentContainer(
        handover: handover,
        reservations: reservations,
      );
      final router = await _pumpRoute(
        tester,
        container,
        '/agent/reservations/KSN-R-1/handover',
      );
      expect(
        find.text(
          'This reservation was released. Handover documents are not available for a released reservation.',
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('agent-handover-upload-tct')),
        findsNothing,
      );

      await _go(tester, router, '/agent/reservations/KSN-R-9/handover');
      expect(
        find.textContaining('We could not find that handover packet'),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('agent-handover-upload-tct')),
        findsNothing,
      );
    });
  });

  group('agent reservations and closing', () {
    testWidgets(
      'shows escrow, trackers, closing progress, filters and packet actions',
      (tester) async {
        String? copied;
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
        addTearDown(
          () => messenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );

        final handover = FakeHandoverRepository();
        final futureHold = DateTime.now()
            .toUtc()
            .add(const Duration(days: 5, hours: 14, minutes: 30))
            .toIso8601String();
        final reservations = FakeReservationsRepository(
          reservations: [
            testReservation(
              id: _reservationId,
              reference: 'KSN-R-1',
              listingId: 'KSN01',
              agentId: 'agent-1',
              status: 'reserved',
              contactName: 'Maria Clara Reyes',
              method: 'gcash',
              reservedAt: '2026-12-22T01:00:00Z',
              holdExpiresAt: futureHold,
            ),
            testReservation(
              id: _reservationId2,
              reference: 'KSN-R-2',
              listingId: 'KSN02',
              agentId: 'agent-1',
              status: 'payments',
              contactName: 'Carlo Reyes',
              method: 'bank',
              reservedAt: '2026-12-22T01:00:00Z',
            ),
            testReservation(
              id: _reservationId3,
              reference: 'KSN-R-3',
              listingId: 'KSN01',
              agentId: 'agent-1',
              status: 'completed',
              contactName: 'Ana Lim',
              method: 'gcash',
              reservedAt: '2026-12-22T01:00:00Z',
            ),
          ],
        );
        final container = await _agentContainer(
          handover: handover,
          reservations: reservations,
        );
        final router = await _pumpRoute(
          tester,
          container,
          '/agent/reservations',
        );

        expect(find.text('Reservations & closing'), findsOneWidget);
        expect(find.text('AGENT WORKSPACE · RESERVATIONS'), findsOneWidget);
        expect(find.text('3 active holds'), findsNothing);
        expect(find.text('2 active holds'), findsOneWidget);
        expect(find.text('Held in KSN Escrow'), findsOneWidget);
        expect(find.text('₱40,000.00'), findsOneWidget);
        expect(find.text('All (3)'), findsOneWidget);
        expect(find.text('7-Day Hold (1)'), findsOneWidget);
        expect(find.text('In Closing (1)'), findsOneWidget);

        expect(find.text('7-Day Hold · 5d 14h left'), findsOneWidget);
        expect(find.text('Reservation fee (GCash)'), findsOneWidget);
        expect(find.text('Reservation fee (InstaPay / Bank)'), findsOneWidget);
        expect(find.text('₱20,000.00'), findsNWidgets(2));
        expect(
          find.textContaining('Escrow locked · Reserved'),
          findsNWidgets(2),
        );

        expect(find.text('Closing & title tracker'), findsNWidgets(2));
        expect(find.text('1. Hold fee paid in escrow'), findsNWidgets(2));
        expect(find.text('2. Share certified TCT & Tax Dec'), findsNWidgets(2));
        expect(find.text('3. Deed of Sale & BIR eCAR'), findsNWidgets(2));
        expect(find.text('4. Title transferred & payout'), findsNWidgets(2));
        expect(find.text('In progress'), findsNWidgets(2));
        expect(find.text('Pending'), findsNWidgets(3));

        expect(find.text('In Closing · Stage 3 of 4'), findsOneWidget);
        expect(find.text('BIR & ROD Title Transfer'), findsNWidgets(2));
        expect(find.text('3/5 · 60%'), findsOneWidget);
        expect(find.text('5/5 · 100%'), findsOneWidget);
        expect(find.text('Closed Deal · Stage 4 of 4'), findsOneWidget);
        for (final milestone in const [
          '1. Notarized Deed of Absolute Sale',
          '2. BIR CGT & Doc Stamp Tax paid',
          '3. BIR eCAR issued',
          '4. ROD Title (TCT) transferred',
          '5. Assessor Tax Dec updated',
        ]) {
          expect(find.text(milestone), findsNWidgets(2));
        }

        expect(
          find.byKey(const ValueKey('agent-reservation-upload-KSN-R-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('agent-reservation-upload-KSN-R-2')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('agent-reservation-share-KSN-R-3')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('agent-reservation-packet-KSN-R-3')),
          findsOneWidget,
        );
        expect(find.widgetWithText(KsnButton, 'Upload certified TCT & Tax Dec'), findsNWidgets(2));
        expect(find.widgetWithText(KsnButton, 'Advance stage'), findsNWidgets(2));
        expect(find.widgetWithText(KsnButton, 'Cancel reservation'), findsNWidgets(2));
        expect(find.widgetWithText(KsnButton, 'Share progress'), findsOneWidget);
        expect(find.widgetWithText(KsnButton, 'Open client handover packet'), findsOneWidget);
        expect(find.widgetWithText(KsnButton, 'Message buyer'), findsNWidgets(3));

        await _tap(tester, find.text('7-Day Hold (1)'));
        expect(find.text('1 reservation · 7-Day Hold'), findsOneWidget);
        expect(find.text('Maria Clara Reyes'), findsOneWidget);
        expect(find.text('Carlo Reyes'), findsNothing);
        expect(find.text('Ana Lim'), findsNothing);

        await _tap(tester, find.text('In Closing (1)'));
        expect(find.text('1 reservation · In Closing'), findsOneWidget);
        expect(find.text('Carlo Reyes'), findsOneWidget);
        expect(find.text('Maria Clara Reyes'), findsNothing);

        await _tap(tester, find.text('All (3)'));
        expect(find.text('3 reservations · All'), findsOneWidget);
        expect(find.text('Maria Clara Reyes'), findsOneWidget);
        expect(find.text('Carlo Reyes'), findsOneWidget);
        expect(find.text('Ana Lim'), findsOneWidget);

        await _tap(
          tester,
          find.byKey(const ValueKey('agent-reservation-share-KSN-R-3')),
        );
        expect(
          copied,
          'KSN-R-3 · BIR & ROD Title Transfer · 5/5 milestones · 100%',
        );

        await _tap(
          tester,
          find.byKey(const ValueKey('agent-reservation-message-KSN-R-1')),
        );
        expect(_uri(router).path, '/agent/inbox');
        await _go(tester, router, '/agent/reservations');

        await _tap(
          tester,
          find.byKey(const ValueKey('agent-reservation-upload-KSN-R-1')),
        );
        expect(_uri(router).path, '/agent/reservations/KSN-R-1/handover');
        expect(find.text('Client Handover Packet'), findsOneWidget);
        await _go(tester, router, '/agent/reservations');

        await _tap(
          tester,
          find.byKey(const ValueKey('agent-reservation-packet-KSN-R-3')),
        );
        expect(_uri(router).path, '/agent/reservations/KSN-R-3/handover');
        await _go(tester, router, '/agent/reservations');

        await _tap(
          tester,
          find.byKey(const ValueKey('agent-escrow-payout-settings')),
        );
        expect(_uri(router).path, '/agent/billing');
      },
    );
  });
}
