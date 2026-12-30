import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/models/models.dart';
import 'package:ksn_stitch_design_12_06_2026/data/listing_uploads.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/repo_errors.dart';
import 'package:ksn_stitch_design_12_06_2026/data/verification_docs.dart';
import 'package:ksn_stitch_design_12_06_2026/models/listing.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/agent/agent_common.dart';
import 'package:ksn_stitch_design_12_06_2026/state/agent_listings_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_widgets.dart';

import 'support/fake_auth_service.dart';
import 'support/fake_repositories.dart';

final _png = Uint8List.fromList(const [
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
]);
final _jpg = Uint8List.fromList(const [0xFF, 0xD8, 0xFF, 0xE0, 0x00]);
final _pdf = Uint8List.fromList(const [0x25, 0x50, 0x44, 0x46, 0x2D]);

void _ignoreOverflows() {
  final original = FlutterError.onError;
  FlutterError.onError = (d) {
    if (!d.exceptionAsString().contains('overflowed')) original?.call(d);
  };
  addTearDown(() => FlutterError.onError = original);
}

Future<ProviderContainer> _container({
  required FakeAgentListingsRepository agentListings,
  List<ListingPhotoPick> photoPicks = const [],
  List<VerificationDocPick?> docPicks = const [],
  List<int>? photoLimits,
}) async {
  final auth = FakeAuthService()
    ..restoreProfile = testProfile(
      id: 'agent-1',
      name: 'Maya Cruz',
      role: UserRole.agent,
      agentStatus: 'active',
    );
  var docIndex = 0;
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
      agentListingsRepositoryProvider.overrideWithValue(agentListings),
      agentLeadsRepositoryProvider.overrideWithValue(
        FakeAgentLeadsRepository(),
      ),
      agentServicesRepositoryProvider.overrideWithValue(
        FakeAgentServicesRepository(),
      ),
      listingPhotoPickerProvider.overrideWithValue((limit) async {
        photoLimits?.add(limit);
        return photoPicks;
      }),
      listingDocumentPickerProvider.overrideWithValue(() async {
        if (docPicks.isEmpty) return null;
        final pick = docPicks[docIndex.clamp(0, docPicks.length - 1)];
        docIndex += 1;
        return pick;
      }),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(auth.dispose);
  container.read(authProvider);
  for (var i = 0; i < 5; i++) {
    await Future<void>.microtask(() {});
  }
  await container.read(agentListingsProvider.future);
  return container;
}

Future<GoRouter> _pump(
  WidgetTester tester,
  ProviderContainer container,
  String initialLocation,
) async {
  _ignoreOverflows();
  tester.view.physicalSize = const Size(390 * 3, 2600 * 3);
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

Future<void> _enter(WidgetTester tester, int index, String text) async {
  await tester.enterText(find.byType(KsnTextField).at(index), text);
  await tester.pump();
}

Future<void> _fillDetails(
  WidgetTester tester, {
  String title = 'Sunrise Ridge Estate Lot',
  String city = 'Bacong',
  String barangay = 'Alangilan',
  String price = '4200000',
  String area = '1050',
}) async {
  await _enter(tester, 1, title);
  await _tap(tester, find.text('Select a city'));
  await _tap(tester, find.text(city));
  await _enter(tester, 0, barangay);
  await _enter(tester, 2, price);
  await _enter(tester, 3, area);
}

void main() {
  group('listing editor model and uploads', () {
    test('parses listing docs and readiness flags with owner validation', () {
      final listing = Listing.fromRow({
        'id': 'AGL-1',
        'slug': 'agl-1',
        'agent_id': '11111111-1111-4111-8111-111111111111',
        'status': 'pending_review',
        'title': 'Sunrise Ridge Estate Lot',
        'city': 'Bacong',
        'province': 'Negros Oriental',
        'barangay': 'Alangilan',
        'price': 4200000,
        'area_sqm': 1050,
        'property_type': 'Residential Lot',
        'description': 'Lot',
        'images': ['https://storage.test/listing-photos/a.png'],
        'road_right_of_way_verified': true,
        'flood_free_elevated': true,
        'listing_docs': {
          'tct': {
            'path':
                '11111111-1111-4111-8111-111111111111/'
                '33333333-3333-4333-8333-333333333333.pdf',
            'name': 'tct.pdf',
          },
          'rpt': {
            'path':
                '22222222-2222-4222-8222-222222222222/'
                '33333333-3333-4333-8333-333333333333.pdf',
            'name': 'rpt.pdf',
          },
        },
      });

      expect(listing.status, 'pending_review');
      expect(listing.roadRightOfWayVerified, isTrue);
      expect(listing.floodFreeElevated, isTrue);
      expect(listing.documents.keys, ['tct']);
      expect(listing.documents['tct']!.name, 'tct.pdf');
      expect(
        isValidListingDocPath(
          '11111111-1111-4111-8111-111111111111/'
              '33333333-3333-4333-8333-333333333333.PDF',
          '11111111-1111-4111-8111-111111111111',
        ),
        isTrue,
      );
      expect(
        isValidListingDocPath(
          '11111111-1111-4111-8111-111111111111/'
              '33333333-3333-4333-8333-333333333333.pdf',
          '22222222-2222-4222-8222-222222222222',
        ),
        isFalse,
      );
      expect(
        isValidListingDocPath(
          '11111111-1111-4111-8111-111111111111/'
              '33333333-3333-4333-8333-333333333333.exe',
          '11111111-1111-4111-8111-111111111111',
        ),
        isFalse,
      );
      expect(
        isValidListingDocPath(
          newListingDocPath('11111111-1111-4111-8111-111111111111', 'pdf'),
          '11111111-1111-4111-8111-111111111111',
        ),
        isTrue,
      );
    });

    test('splits utility access tokens and validates photo picks', () {
      expect(
        utilityTokensFromListing(
          'Paved Road, Foot trail',
          'Electricity, Water Line',
        ),
        ['Paved Road', 'Foot trail', 'Electricity', 'Water Line'],
      );
      expect(
        roadAccessFromTokens([
          'Paved Road',
          'Electricity',
          'Water Line',
          'Fiber Internet',
        ]),
        'Paved Road',
      );
      expect(
        utilitiesFromTokens([
          'Paved Road',
          'Electricity',
          'Water Line',
          'Fiber Internet',
        ]),
        'Electricity, Water Line, Fiber Internet',
      );

      expect(detectListingPhotoMime(_png)?.mime, 'image/png');
      expect(detectListingPhotoMime(_jpg)?.extension, 'jpg');
      expect(detectListingPhotoMime(_pdf), isNull);
      expect(
        listingPhotoPickError(ListingPhotoPick(bytes: _png, name: 'lot.png')),
        isNull,
      );
      expect(
        listingPhotoPickError(ListingPhotoPick(bytes: _pdf, name: 'lot.pdf')),
        'Choose a JPEG, PNG, or WebP photo.',
      );
      expect(
        listingPhotoPickError(
          ListingPhotoPick(bytes: Uint8List(0), name: 'empty.png'),
        ),
        'That photo is empty. Choose a JPEG, PNG, or WebP image.',
      );
      expect(
        listingPhotoPickError(
          ListingPhotoPick(
            bytes: Uint8List(kListingPhotoMaxBytes + 1),
            name: 'huge.png',
          ),
        ),
        'That photo is larger than 5 MB. Choose a smaller image.',
      );
      expect(
        listingDocPickError(VerificationDocPick(bytes: _pdf, name: 'tct.pdf')),
        isNull,
      );
    });

    test('maps listing editor error codes and status labels', () {
      expect(agentListingStatusLabel('pending_review'), 'In review');
      expect(
        agentListingErrorMessage(StateError('INVALID_PROVINCE')),
        'Choose Negros Oriental or Negros Occidental.',
      );
      expect(
        agentListingErrorMessage(StateError('INVALID_PAYMENT_TERMS')),
        'Choose a valid set of payment terms.',
      );
      expect(
        agentListingErrorMessage(StateError('INVALID_COORDINATES')),
        'Tap the map to pin a valid lot location.',
      );
      expect(
        agentListingErrorMessage(StateError('INVALID_DOCUMENTS')),
        'We could not attach those listing documents. Upload them again.',
      );
      expect(
        agentListingErrorMessage(StateError('LISTING_UPLOAD_TOO_LARGE')),
        'That file is larger than the 5 MB upload limit.',
      );
    });
  });

  group('two-step listing editor', () {
    testWidgets(
      'walks both steps, uploads photos and docs, pins the lot and publishes for review',
      (tester) async {
        final agentListings = FakeAgentListingsRepository();
        final limits = <int>[];
        final container = await _container(
          agentListings: agentListings,
          photoLimits: limits,
          photoPicks: [
            ListingPhotoPick(bytes: _png, name: 'front-lot.png'),
            ListingPhotoPick(bytes: _jpg, name: 'beach-path.jpg'),
          ],
          docPicks: [
            VerificationDocPick(bytes: _pdf, name: 'tct-title.pdf'),
            VerificationDocPick(bytes: _pdf, name: 'rpt-2026.pdf'),
          ],
        );
        final router = await _pump(tester, container, '/agent/post-listing');

        expect(find.text('Post a lot'), findsOneWidget);
        expect(find.text('Step 1 of 2'), findsOneWidget);
        expect(find.text('Save as draft'), findsNothing);
        expect(find.text('Publish lot listing'), findsNothing);
        expect(
          tester
              .widget<KsnButton>(
                find.widgetWithText(KsnButton, 'Continue to photos & pin'),
              )
              .onPressed,
          isNull,
        );

        await _fillDetails(tester);
        expect(find.text('₱4,000 / sqm'), findsOneWidget);

        await _tap(
          tester,
          find.byKey(const ValueKey('listing-type-Beachfront')),
        );
        await _tap(
          tester,
          find.byKey(const ValueKey('listing-province-Negros Occidental')),
        );
        await _tap(
          tester,
          find.byKey(const ValueKey('listing-payment-Bank Financing')),
        );
        await _tap(
          tester,
          find.byKey(const ValueKey('listing-payment-Spot Cash')),
        );
        await _tap(
          tester,
          find.byKey(const ValueKey('listing-payment-Pag-IBIG')),
        );
        await _tap(
          tester,
          find.byKey(const ValueKey('listing-title-status-Tax Declaration')),
        );

        await _tap(
          tester,
          find.widgetWithText(KsnButton, 'Continue to photos & pin'),
        );
        expect(find.text('Photos & pin'), findsOneWidget);
        expect(find.text('Step 2 of 2'), findsOneWidget);
        expect(find.text('Lot photos (1 of 8)'), findsOneWidget);
        expect(find.text('0% Ready'), findsOneWidget);
        expect(
          find.textContaining('Pinned: 9.2452° N, 123.2951° E'),
          findsOneWidget,
        );
        expect(find.textContaining('Alangilan, Bacong'), findsOneWidget);

        await _tap(tester, find.byKey(const ValueKey('listing-add-photo')));
        expect(limits, [7]);
        expect(agentListings.log, contains('uploadPhoto:front-lot.png'));
        expect(agentListings.log, contains('uploadPhoto:beach-path.jpg'));
        expect(find.text('Lot photos (3 of 8)'), findsOneWidget);
        expect(find.text('2 photos added.'), findsOneWidget);
        await tester.pump(const Duration(seconds: 3));
        await tester.pump();

        await _tap(tester, find.byKey(const ValueKey('listing-photo-1')));
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('listing-photo-0')),
            matching: find.text('Cover'),
          ),
          findsOneWidget,
        );

        await _tap(
          tester,
          find.byKey(const ValueKey('listing-doc-upload-tct')),
        );
        expect(agentListings.log, contains('uploadDoc:tct-title.pdf'));
        expect(find.text('25% Ready'), findsOneWidget);
        expect(find.text('tct-title.pdf'), findsOneWidget);
        await tester.pump(const Duration(seconds: 3));
        await tester.pump();

        await _tap(
          tester,
          find.byKey(const ValueKey('listing-doc-upload-rpt')),
        );
        expect(find.text('50% Ready'), findsOneWidget);
        expect(
          find.text('${DateTime.now().year} real property tax receipt'),
          findsOneWidget,
        );
        await tester.pump(const Duration(seconds: 3));
        await tester.pump();

        await _tap(tester, find.byKey(const ValueKey('listing-check-road')));
        expect(find.text('75% Ready'), findsOneWidget);
        await _tap(tester, find.byKey(const ValueKey('listing-check-flood')));
        expect(find.text('100% Ready'), findsOneWidget);
        expect(find.widgetWithText(KsnButton, 'Replace PDF'), findsNWidgets(2));

        await _tap(
          tester,
          find.byKey(const ValueKey('listing-utility-Paved Road')),
        );
        await _tap(
          tester,
          find.byKey(const ValueKey('listing-utility-Electricity')),
        );

        final pinFinder = find.byKey(const ValueKey('listing-pin-map'));
        await tester.ensureVisible(pinFinder);
        await tester.pump();
        final captionBefore = tester
            .widget<Text>(find.byKey(const ValueKey('listing-pin-caption')))
            .data!;
        final rect = tester.getRect(pinFinder);
        await tester.tapAt(rect.center);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        final captionAfter = tester
            .widget<Text>(find.byKey(const ValueKey('listing-pin-caption')))
            .data!;
        expect(captionAfter, isNot(captionBefore));

        await _tap(tester, find.byIcon(Icons.arrow_back));
        expect(find.text('Step 1 of 2'), findsOneWidget);
        expect(
          tester
              .widget<KsnTextField>(find.byType(KsnTextField).at(1))
              .controller
              ?.text,
          'Sunrise Ridge Estate Lot',
        );
        await _tap(
          tester,
          find.widgetWithText(KsnButton, 'Continue to photos & pin'),
        );
        expect(find.text('100% Ready'), findsOneWidget);

        await _tap(
          tester,
          find.widgetWithText(KsnButton, 'Publish lot listing'),
        );

        expect(
          agentListings.log,
          contains('create:Sunrise Ridge Estate Lot:pending_review'),
        );
        expect(router.state.uri.path, '/agent/listing-published');
        expect(find.text('Listing submitted for review'), findsOneWidget);
        expect(
          find.textContaining('We are verifying your TCT copy'),
          findsOneWidget,
        );
        expect(find.text('₱4,200,000 · 1,050 sqm'), findsOneWidget);
        expect(find.text('Brgy. Alangilan, Bacong'), findsOneWidget);
        expect(find.widgetWithText(KsnButton, 'Boost listing'), findsOneWidget);
        expect(find.widgetWithText(KsnButton, 'Preview lot'), findsOneWidget);
        expect(find.text('Back to Agent Dashboard'), findsOneWidget);

        final created = agentListings.listings.single;
        expect(created.status, 'pending_review');
        expect(created.propertyType, 'Beachfront');
        expect(created.province, 'Negros Occidental');
        expect(created.titleStatus, 'Tax Declaration');
        expect(created.paymentTerms, ['Bank Financing', 'Pag-IBIG']);
        expect(created.paymentTerms.contains('Spot Cash'), isFalse);
        expect(created.roadAccess, 'Paved Road');
        expect(created.utilities, 'Electricity');
        expect(created.images, hasLength(3));
        expect(created.images[0], startsWith('https://storage.test/'));
        expect(created.images[2], startsWith('https://storage.test/'));
        expect(created.roadRightOfWayVerified, isTrue);
        expect(created.floodFreeElevated, isTrue);
        expect(created.documents.keys.toSet(), {'tct', 'rpt'});
        expect(created.documents['tct']!.name, 'tct-title.pdf');
        expect(created.documents['rpt']!.name, 'rpt-2026.pdf');
        expect(created.latitude, isNotNull);
        expect(created.longitude, isNotNull);
        expect(created.latitude, isNot(closeTo(9.2452, 0.0002)));
      },
    );

    testWidgets(
      'rejects invalid picks and upload failures with readable messages',
      (tester) async {
        final agentListings = FakeAgentListingsRepository();
        final photoPicks = <ListingPhotoPick>[
          ListingPhotoPick(bytes: _pdf, name: 'not-a-photo.pdf'),
        ];
        final container = await _container(
          agentListings: agentListings,
          photoPicks: photoPicks,
          docPicks: [VerificationDocPick(bytes: _pdf, name: 'tct-title.pdf')],
        );
        await _pump(tester, container, '/agent/post-listing');
        await _fillDetails(tester);
        await _tap(
          tester,
          find.widgetWithText(KsnButton, 'Continue to photos & pin'),
        );

        await _tap(tester, find.byKey(const ValueKey('listing-add-photo')));
        expect(find.text('Choose a JPEG, PNG, or WebP photo.'), findsOneWidget);
        expect(agentListings.log, isEmpty);
        await tester.pump(const Duration(seconds: 3));
        await tester.pump();

        photoPicks[0] = ListingPhotoPick(bytes: _png, name: 'front-lot.png');
        agentListings.uploadPhotoError = StateError('LISTING_UPLOAD_FAILED');
        await _tap(tester, find.byKey(const ValueKey('listing-add-photo')));
        expect(
          find.text(
            'We could not upload that file. Check your connection and try again.',
          ),
          findsOneWidget,
        );
        expect(find.text('Lot photos (1 of 8)'), findsOneWidget);
        await tester.pump(const Duration(seconds: 3));
        await tester.pump();

        agentListings.uploadDocError = StateError('LISTING_UPLOAD_TOO_LARGE');
        await _tap(
          tester,
          find.byKey(const ValueKey('listing-doc-upload-tct')),
        );
        expect(
          find.text('That file is larger than the 5 MB upload limit.'),
          findsOneWidget,
        );
        expect(find.text('0% Ready'), findsOneWidget);
      },
    );

    testWidgets('publishes with defaults when photos and docs are skipped', (
      tester,
    ) async {
      final agentListings = FakeAgentListingsRepository();
      final container = await _container(agentListings: agentListings);
      await _pump(tester, container, '/agent/post-listing');
      await _fillDetails(tester, city: 'Dauin', barangay: 'Bunga');
      await _tap(
        tester,
        find.widgetWithText(KsnButton, 'Continue to photos & pin'),
      );
      expect(
        find.textContaining('Pinned: 9.1905° N, 123.2259° E'),
        findsOneWidget,
      );
      await _tap(tester, find.widgetWithText(KsnButton, 'Save as draft'));
      expect(agentListings.log.single, 'create:Sunrise Ridge Estate Lot:draft');
    });

    testWidgets(
      'edit prefills documents, utilities and pin then saves changes',
      (tester) async {
        final existing = testListing(
          id: 'KSN01',
          status: 'active',
          province: 'Negros Oriental',
          roadAccess: 'Paved Road',
          utilities: 'Electricity, Water Line',
          paymentTerms: ['Spot Cash', 'Pag-IBIG'],
          roadRightOfWayVerified: true,
          floodFreeElevated: true,
          latitude: 9.2,
          longitude: 123.3,
          documents: const {
            'tct': ListingDocumentRef(
              path: 'agent-1/33333333-3333-4333-8333-333333333333.pdf',
              name: 'tct.pdf',
            ),
            'rpt': ListingDocumentRef(
              path: 'agent-1/44444444-4444-4444-8444-444444444444.pdf',
              name: 'rpt.pdf',
            ),
          },
        );
        final agentListings = FakeAgentListingsRepository([existing]);
        final container = await _container(agentListings: agentListings);
        final router = await _pump(
          tester,
          container,
          '/agent/post-listing?id=KSN01',
        );
        expect(find.text('Edit listing'), findsOneWidget);
        expect(find.text('Step 1 of 2'), findsOneWidget);
        await _enter(tester, 1, 'Bunga coastal lot updated');
        await _tap(
          tester,
          find.widgetWithText(KsnButton, 'Continue to photos & pin'),
        );
        expect(find.text('Step 2 of 2'), findsOneWidget);
        expect(find.text('100% Ready'), findsOneWidget);
        expect(find.text('Replace PDF'), findsNWidgets(2));
        expect(
          find.textContaining('Pinned: 9.2000° N, 123.3000° E'),
          findsOneWidget,
        );
        await _tap(
          tester,
          find.byKey(const ValueKey('listing-utility-Fiber Internet')),
        );
        await _tap(
          tester,
          find.byKey(const ValueKey('listing-utility-Electricity')),
        );
        await _tap(tester, find.widgetWithText(KsnButton, 'Save changes'));

        expect(agentListings.log, ['update:KSN01:Bunga coastal lot updated']);
        await tester.pump(const Duration(milliseconds: 400));
        expect(router.state.uri.path, '/agent/listings');
        final updated = agentListings.listings.single;
        expect(updated.status, 'active');
        expect(updated.title, 'Bunga coastal lot updated');
        expect(updated.roadAccess, 'Paved Road');
        expect(updated.utilities, 'Water Line, Fiber Internet');
        expect(updated.paymentTerms, ['Spot Cash', 'Pag-IBIG']);
        expect(updated.latitude, 9.2);
        expect(updated.longitude, 123.3);
        expect(updated.documents.keys.toSet(), {'tct', 'rpt'});
        expect(updated.roadRightOfWayVerified, isTrue);
        expect(updated.floodFreeElevated, isTrue);
      },
    );
  });
}
