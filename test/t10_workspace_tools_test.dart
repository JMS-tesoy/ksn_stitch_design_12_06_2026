import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/models/listing.dart';
import 'package:ksn_stitch_design_12_06_2026/models/workspace.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/buyer/workspace/workspace_routes.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/buyer/workspace/workspace_suitability.dart';
import 'package:ksn_stitch_design_12_06_2026/state/listings_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';

import 'support/fake_auth_service.dart';
import 'support/fake_repositories.dart';

Future<ProviderContainer> _container(
  FakeWorkspaceRepository repo, {
  FakeListingsRepository? listings,
  bool signedIn = true,
}) async {
  final auth = FakeAuthService();
  if (signedIn) auth.restoreProfile = testProfile(id: 'buyer-1');
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      listingsRepositoryProvider.overrideWithValue(
        listings ?? FakeListingsRepository(_catalog()),
      ),
      workspaceRepositoryProvider.overrideWithValue(repo),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(auth.dispose);
  container.read(authProvider);
  for (var i = 0; i < 6; i++) {
    await Future<void>.microtask(() {});
  }
  await container.read(listingsProvider.future);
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

Future<void> _enter(WidgetTester tester, String key, String text) async {
  final target = find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.byType(TextFormField),
  );
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.enterText(target, text);
  await tester.pump();
}

String _fieldText(WidgetTester tester, String key) {
  final field = tester.widget<TextFormField>(
    find.descendant(
      of: find.byKey(ValueKey(key)),
      matching: find.byType(TextFormField),
    ),
  );
  return field.controller?.text ?? '';
}

List<Listing> _catalog() => [
  testListing(
    id: 'KSN01',
    slug: 'ksn01',
    title: 'Bunga coastal lot',
    propertyType: 'Residential Lot',
    price: 2500000,
    areaSqm: 1000,
    city: 'Dauin',
    barangay: 'Bunga',
    roadAccess: 'Concrete national road',
    terrain: 'Flat',
    utilities: 'Power and municipal water',
  ),
  testListing(
    id: 'KSN02',
    slug: 'ksn02',
    title: 'Tanjay orchard lot',
    propertyType: 'Residential Lot',
    price: 1800000,
    areaSqm: 600,
    city: 'Tanjay',
    barangay: 'San Isidro',
    roadAccess: 'Barangay road',
    terrain: 'Gently sloping',
    utilities: 'Power only',
  ),
];

Map<String, WorkspaceListingRef> _refs() => {
  'KSN01': testWorkspaceListingRef(id: 'KSN01', title: 'Bunga coastal lot'),
  'KSN02': testWorkspaceListingRef(
    id: 'KSN02',
    title: 'Tanjay orchard lot',
    barangay: 'San Isidro',
    city: 'Tanjay',
    pricePhp: 1800000,
    areaSqm: 600,
    slug: 'ksn02',
  ),
};

void main() {
  group('workspace suitability', () {
    test(
      'matches all criteria when listing metadata satisfies preferences',
      () {
        final listing = _catalog().first;
        const preferences = WorkspacePreferences(location: 'Dauin');
        final result = evaluateWorkspaceSuitability(
          preferences: preferences,
          listing: listing,
        );
        expect(result.total, 7);
        expect(result.matchCount, 7);
        expect(result.unmatched, isEmpty);
        expect(result.unknown, isEmpty);
        expect(
          result.matched.map((item) => item.id).toList(),
          containsAll([
            'purpose',
            'location',
            'budget',
            'area',
            'road',
            'terrain',
            'utilities',
          ]),
        );
      },
    );

    test('marks missing metadata as unknown and mismatches as unmatched', () {
      final listing = testListing(
        propertyType: 'Farm Lot',
        price: 3500000,
        areaSqm: 100,
        city: '',
        province: '',
        barangay: null,
        terrain: 'Gently sloping',
      );
      const preferences = WorkspacePreferences(location: 'Dauin');
      final result = evaluateWorkspaceSuitability(
        preferences: preferences,
        listing: listing,
      );
      expect(result.total, 7);
      expect(result.matchCount, 0);
      expect(
        result.unmatched.map((item) => item.id).toList(),
        containsAll(['purpose', 'budget', 'area', 'terrain']),
      );
      expect(result.unmatched.length, 4);
      expect(
        result.unknown.map((item) => item.id).toList(),
        containsAll(['location', 'road', 'utilities']),
      );
      expect(result.unknown.length, 3);
    });

    test('honors budget boundaries and informational any preferences', () {
      final atCeiling = testListing(price: 3000000);
      expect(
        evaluateWorkspaceSuitability(
          preferences: const WorkspacePreferences(),
          listing: atCeiling,
        ).matched.any((item) => item.id == 'budget'),
        isTrue,
      );
      final aboveCeiling = testListing(price: 3000001);
      expect(
        evaluateWorkspaceSuitability(
          preferences: const WorkspacePreferences(),
          listing: aboveCeiling,
        ).unmatched.any((item) => item.id == 'budget'),
        isTrue,
      );
      final bare = testListing(price: 2000000, areaSqm: 300);
      final anyResult = evaluateWorkspaceSuitability(
        preferences: const WorkspacePreferences(
          roadAccess: RoadAccessPreference.any,
          terrain: TerrainPreference.any,
        ),
        listing: bare,
      );
      expect(
        anyResult.matched.map((item) => item.id).toList(),
        containsAll(['road', 'terrain']),
      );
    });
  });

  group('verification checklist', () {
    testWidgets(
      'picks a listing, saves states and notes, and tracks progress',
      (tester) async {
        final repo = FakeWorkspaceRepository(listingRefs: _refs());
        final container = await _container(repo);
        await _pumpRoute(tester, container, kWorkspaceChecklist);

        expect(find.text('Property Verification Checklist'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('workspace-tool-pick-KSN01')),
          findsOneWidget,
        );
        await _tap(
          tester,
          find.byKey(const ValueKey('workspace-tool-pick-KSN01')),
        );

        expect(
          find.byKey(const ValueKey('checklist-progress-label')),
          findsOneWidget,
        );
        expect(find.text('0 / 15 Verified'), findsOneWidget);
        expect(
          find.textContaining('not official legal verification'),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('checklist-progress-label')),
          findsOneWidget,
        );

        await _tap(
          tester,
          find.byKey(const ValueKey('checklist-state-title-verified')),
        );
        expect(find.text('1 / 15 Verified'), findsOneWidget);
        expect(repo.log, contains('saveChecklist:buyer-1:KSN01:15'));
        expect(
          repo.checklists.single.items['title']?.state,
          ChecklistState.verified,
        );

        await _tap(
          tester,
          find.byKey(
            const ValueKey('checklist-state-flood-needs_verification'),
          ),
        );
        expect(find.text('1 / 15 Verified'), findsOneWidget);
        expect(find.text('1 item needs verification'), findsOneWidget);
        expect(
          repo.checklists.single.items['flood']?.state,
          ChecklistState.needsVerification,
        );

        await _tap(tester, find.byKey(const ValueKey('checklist-note-title')));
        await _enter(
          tester,
          'checklist-note-input',
          'Ask for certified true copy',
        );
        await _tap(tester, find.byKey(const ValueKey('checklist-note-save')));
        expect(find.text('Checklist note saved.'), findsOneWidget);
        expect(
          repo.checklists.single.items['title']?.note,
          'Ask for certified true copy',
        );
        expect(find.text('Note: Ask for certified true copy'), findsOneWidget);
      },
    );

    testWidgets('reloads a saved checklist with states and notes', (
      tester,
    ) async {
      final ref = testWorkspaceListingRef();
      final repo = FakeWorkspaceRepository(
        listingRefs: _refs(),
        checklists: [
          WorkspaceChecklist(
            listing: ref,
            items: const {
              'title': WorkspaceChecklistEntry(
                state: ChecklistState.verified,
                note: 'TCT verified at registry',
              ),
              'flood': WorkspaceChecklistEntry(
                state: ChecklistState.needsVerification,
                note: 'Ask barangay',
              ),
            },
            createdAt: DateTime.utc(2026, 12, 30, 1),
            updatedAt: DateTime.utc(2026, 12, 30, 2),
          ),
        ],
      );
      final container = await _container(repo);
      await _pumpRoute(
        tester,
        container,
        workspaceListingToolRoute(kWorkspaceChecklist, 'KSN01'),
      );

      expect(find.text('1 / 15 Verified'), findsOneWidget);
      expect(find.text('1 item needs verification'), findsOneWidget);
      expect(find.text('Note: TCT verified at registry'), findsOneWidget);
      expect(find.text('Note: Ask barangay'), findsOneWidget);
      expect(find.text('Bunga coastal lot'), findsWidgets);
    });
  });

  group('visit notes', () {
    testWidgets('shows saved notes, edits them, and deletes them', (
      tester,
    ) async {
      final ref = testWorkspaceListingRef();
      final repo = FakeWorkspaceRepository(
        listingRefs: _refs(),
        visitNotes: [
          WorkspaceVisitNote(
            id: 'visit-seed',
            listing: ref,
            visitDate: DateTime(2026, 12, 20),
            summary: 'Morning drive-by',
            liked: 'Wide frontage',
            concerns: 'Narrow access road',
            questions: 'Is right of way documented?',
            notes: 'Near highway',
            createdAt: DateTime.utc(2026, 12, 20, 1),
            updatedAt: DateTime.utc(2026, 12, 20, 1),
          ),
          WorkspaceVisitNote(
            id: 'visit-other',
            listing: testWorkspaceListingRef(
              id: 'KSN02',
              title: 'Tanjay orchard lot',
            ),
            visitDate: DateTime(2026, 12, 18),
            summary: 'Other property note',
          ),
        ],
      );
      final container = await _container(repo);
      await _pumpRoute(
        tester,
        container,
        workspaceListingToolRoute(kWorkspaceVisitNotes, 'KSN01'),
      );

      expect(find.text('My Visit Notes'), findsOneWidget);
      expect(find.text('Morning drive-by'), findsOneWidget);
      expect(find.text('Wide frontage'), findsOneWidget);
      expect(find.text('Narrow access road'), findsOneWidget);
      expect(find.text('Is right of way documented?'), findsOneWidget);
      expect(find.text('Near highway'), findsOneWidget);
      expect(find.text('Other property note'), findsNothing);
      expect(
        find.byKey(const ValueKey('visit-banner-visit-seed')),
        findsOneWidget,
      );
      expect(find.text('Visit Date: Dec 20, 2026'), findsOneWidget);

      await _tap(tester, find.byKey(const ValueKey('visit-edit-notes')));
      expect(_fieldText(tester, 'visit-summary-input'), 'Morning drive-by');
      await _enter(tester, 'visit-summary-input', 'Updated drive-by summary');
      await _tap(tester, find.byKey(const ValueKey('visit-save-note')));
      expect(find.text('Visit notes updated'), findsOneWidget);
      expect(find.text('Updated drive-by summary'), findsOneWidget);
      expect(repo.visitNotes.length, 2);
      expect(
        repo.visitNotes.firstWhere((note) => note.id == 'visit-seed').summary,
        'Updated drive-by summary',
      );

      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 300));
      await _tap(tester, find.byKey(const ValueKey('visit-delete-note')));
      await _tap(tester, find.byKey(const ValueKey('visit-delete-confirm')));
      expect(find.text('Visit note removed.'), findsOneWidget);
      expect(repo.visitNotes.length, 1);
      expect(repo.visitNotes.single.id, 'visit-other');
    });

    testWidgets('validates and adds a new visit note', (tester) async {
      final repo = FakeWorkspaceRepository(listingRefs: _refs());
      final container = await _container(repo);
      await _pumpRoute(
        tester,
        container,
        workspaceListingToolRoute(kWorkspaceVisitNotes, 'KSN01'),
      );

      expect(find.text('No visit notes yet'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('visit-add-empty')));
      await _enter(tester, 'visit-summary-input', 'Second visit');
      await _enter(tester, 'visit-date-input', '12-21-2026');
      await _tap(tester, find.byKey(const ValueKey('visit-save-note')));
      expect(find.text('Use YYYY-MM-DD for the visit date.'), findsOneWidget);
      expect(repo.visitNotes, isEmpty);

      await _enter(tester, 'visit-date-input', '2026-12-21');
      await _tap(tester, find.byKey(const ValueKey('visit-save-note')));
      expect(find.text('Visit note added'), findsOneWidget);
      expect(repo.visitNotes.length, 1);
      expect(repo.visitNotes.single.summary, 'Second visit');
      expect(repo.visitNotes.single.listing.id, 'KSN01');
      expect(find.byKey(const ValueKey('visit-tab-visit-1')), findsOneWidget);
    });

    testWidgets('links visit questions to the agent questions organizer', (
      tester,
    ) async {
      final repo = FakeWorkspaceRepository(
        listingRefs: _refs(),
        visitNotes: [
          WorkspaceVisitNote(
            id: 'visit-seed',
            listing: testWorkspaceListingRef(),
            summary: 'Drive-by',
          ),
        ],
      );
      final container = await _container(repo);
      await _pumpRoute(
        tester,
        container,
        workspaceListingToolRoute(kWorkspaceVisitNotes, 'KSN01'),
      );

      await _tap(tester, find.byKey(const ValueKey('visit-open-questions')));
      expect(find.byKey(const ValueKey('question-new-input')), findsOneWidget);
    });
  });

  group('affordability planner', () {
    testWidgets(
      'calculates totals, saves the plan, and opens the loan calculator',
      (tester) async {
        final repo = FakeWorkspaceRepository(listingRefs: _refs());
        final container = await _container(repo);
        await _pumpRoute(
          tester,
          container,
          workspaceListingToolRoute(kWorkspaceAffordability, 'KSN01'),
        );

        expect(_fieldText(tester, 'affordability-asking'), '2500000');
        expect(_fieldText(tester, 'affordability-transfer'), '85000');
        expect(find.text('₱2,645,000'), findsWidgets);
        expect(
          find.byKey(const ValueKey('affordability-expenses')),
          findsOneWidget,
        );

        await _enter(tester, 'affordability-budget', '2800000');
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey('affordability-remaining')),
              )
              .data,
          '₱155,000',
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey('affordability-budget-display')),
              )
              .data,
          '₱2,800,000',
        );

        await _enter(tester, 'affordability-transfer', '90000');
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey('affordability-expenses')),
              )
              .data,
          '₱150,000',
        );
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('affordability-total')))
              .data,
          '₱2,650,000',
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey('affordability-remaining')),
              )
              .data,
          '₱150,000',
        );

        await _tap(tester, find.byKey(const ValueKey('affordability-save')));
        expect(find.text('Affordability plan saved.'), findsOneWidget);
        expect(repo.affordability.length, 1);
        final saved = repo.affordability.single;
        expect(saved.listing.id, 'KSN01');
        expect(saved.askingPrice, 2500000);
        expect(saved.availableBudget, 2800000);
        expect(saved.transferCost, 90000);
        expect(saved.legalCost, kDefaultLegalCost);
        expect(saved.surveyCost, kDefaultSurveyCost);
        expect(repo.log, contains('saveAffordabilityPlan:buyer-1:KSN01'));

        await _tap(
          tester,
          find.byKey(const ValueKey('affordability-loan-calc')),
        );
        expect(find.text('Financing option'), findsOneWidget);
      },
    );

    testWidgets('reloads a saved plan and keeps negative remaining clear', (
      tester,
    ) async {
      final ref = testWorkspaceListingRef();
      final repo = FakeWorkspaceRepository(
        listingRefs: _refs(),
        affordability: [
          WorkspaceAffordability(
            listing: ref,
            askingPrice: 2500000,
            availableBudget: 2000000,
            transferCost: 90000,
            legalCost: 40000,
            surveyCost: 30000,
            updatedAt: DateTime.utc(2026, 12, 30, 2),
          ),
        ],
      );
      final container = await _container(repo);
      await _pumpRoute(
        tester,
        container,
        workspaceListingToolRoute(kWorkspaceAffordability, 'KSN01'),
      );

      expect(_fieldText(tester, 'affordability-budget'), '2000000');
      expect(_fieldText(tester, 'affordability-transfer'), '90000');
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('affordability-total')))
            .data,
        '₱2,660,000',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('affordability-remaining')))
            .data,
        '-₱660,000',
      );
    });
  });

  group('property preferences and suitability', () {
    testWidgets(
      'updates suitability as criteria change and persists preferences',
      (tester) async {
        final repo = FakeWorkspaceRepository(listingRefs: _refs());
        final container = await _container(repo);
        await _pumpRoute(
          tester,
          container,
          workspaceListingToolRoute(kWorkspacePreferences, 'KSN01'),
        );

        expect(find.text('My Property Preferences'), findsOneWidget);
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('pref-match-count')))
              .data,
          'Matches 6 of your 7 preferences',
        );
        expect(
          find.byKey(const ValueKey('pref-unknown-location')),
          findsOneWidget,
        );

        await _enter(tester, 'pref-location', 'Dauin');
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('pref-match-count')))
              .data,
          'Matches 7 of your 7 preferences',
        );
        expect(
          find.byKey(const ValueKey('pref-match-location')),
          findsOneWidget,
        );

        await _tap(
          tester,
          find.byKey(const ValueKey('pref-purpose-commercial')),
        );
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('pref-match-count')))
              .data,
          'Matches 6 of your 7 preferences',
        );
        expect(
          find.byKey(const ValueKey('pref-unmatched-purpose')),
          findsOneWidget,
        );

        await _tap(tester, find.byKey(const ValueKey('pref-save')));
        expect(find.text('Preferences updated.'), findsOneWidget);
        expect(find.byKey(const ValueKey('pref-updated')), findsOneWidget);
        expect(repo.preferences?.location, 'Dauin');
        expect(repo.preferences?.purpose, PropertyPurpose.commercial);
        expect(repo.log, contains('savePreferences:buyer-1'));

        final reloaded = await _container(repo);
        await _pumpRoute(
          tester,
          reloaded,
          workspaceListingToolRoute(kWorkspacePreferences, 'KSN01'),
        );
        expect(find.byKey(const ValueKey('pref-updated')), findsOneWidget);
        expect(_fieldText(tester, 'pref-location'), 'Dauin');
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('pref-match-count')))
              .data,
          'Matches 6 of your 7 preferences',
        );
        expect(
          find.byKey(const ValueKey('pref-unmatched-purpose')),
          findsOneWidget,
        );
      },
    );

    testWidgets('switches the listing used for the suitability summary', (
      tester,
    ) async {
      final repo = FakeWorkspaceRepository(listingRefs: _refs());
      final container = await _container(repo);
      await _pumpRoute(
        tester,
        container,
        workspaceListingToolRoute(kWorkspacePreferences, 'KSN01'),
      );

      expect(find.text('Bunga coastal lot'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('pref-change-listing')));
      await _tap(
        tester,
        find.byKey(const ValueKey('pref-suitability-pick-KSN02')),
      );
      expect(find.text('Tanjay orchard lot'), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('pref-match-count')))
            .data,
        'Matches 4 of your 7 preferences',
      );
      expect(
        find.byKey(const ValueKey('pref-unmatched-terrain')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('pref-unmatched-utilities')),
        findsOneWidget,
      );
    });
  });

  group('agent questions', () {
    testWidgets('adds, updates, copies, and deletes listing questions', (
      tester,
    ) async {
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
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );

      final ref = testWorkspaceListingRef();
      final repo = FakeWorkspaceRepository(
        listingRefs: _refs(),
        questions: [
          WorkspaceQuestion(
            id: 'q1',
            listing: ref,
            body: 'Is the road right-of-way documented?',
          ),
          WorkspaceQuestion(
            id: 'q2',
            listing: ref,
            body: 'Is water connection available?',
            status: WorkspaceQuestionStatus.asked,
          ),
          WorkspaceQuestion(
            id: 'q3',
            listing: testWorkspaceListingRef(
              id: 'KSN02',
              title: 'Tanjay orchard lot',
            ),
            body: 'Other listing question',
            status: WorkspaceQuestionStatus.answered,
          ),
        ],
      );
      final container = await _container(repo);
      await _pumpRoute(
        tester,
        container,
        workspaceListingToolRoute(kWorkspaceQuestions, 'KSN01'),
      );

      expect(find.text('Questions for the Agent'), findsOneWidget);
      expect(find.byKey(const ValueKey('question-card-q1')), findsOneWidget);
      expect(find.byKey(const ValueKey('question-card-q2')), findsOneWidget);
      expect(find.byKey(const ValueKey('question-card-q3')), findsNothing);
      expect(find.text('Status: To Ask'), findsOneWidget);
      expect(find.text('Status: Asked'), findsOneWidget);

      await _tap(tester, find.byKey(const ValueKey('question-add')));
      expect(find.text('Enter a question before adding.'), findsOneWidget);
      expect(repo.questions.length, 3);

      await _enter(
        tester,
        'question-new-input',
        'Can we see the tax declaration?',
      );
      await _tap(tester, find.byKey(const ValueKey('question-add')));
      expect(find.text('Question added'), findsOneWidget);
      expect(repo.questions.length, 4);
      expect(repo.questions.first.id, 'question-1');
      expect(repo.questions.first.body, 'Can we see the tax declaration?');
      expect(_fieldText(tester, 'question-new-input'), '');
      expect(
        find.byKey(const ValueKey('question-card-question-1')),
        findsOneWidget,
      );

      await _tap(tester, find.byKey(const ValueKey('question-answer-q1')));
      expect(find.text('Marked as Answered'), findsOneWidget);
      expect(
        repo.questions.firstWhere((question) => question.id == 'q1').status,
        WorkspaceQuestionStatus.answered,
      );
      expect(find.byKey(const ValueKey('question-answer-q1')), findsNothing);

      await _tap(tester, find.byKey(const ValueKey('question-status-q2')));
      await _tap(
        tester,
        find.byKey(const ValueKey('question-status-option-needs_follow_up')),
      );
      expect(find.text('Question status updated.'), findsOneWidget);
      expect(
        repo.questions.firstWhere((question) => question.id == 'q2').status,
        WorkspaceQuestionStatus.needsFollowUp,
      );
      expect(
        repo.log,
        contains('updateQuestionStatus:buyer-1:q2:needs_follow_up'),
      );

      await _tap(tester, find.byKey(const ValueKey('questions-copy')));
      expect(copied, isNotNull);
      expect(
        copied,
        '1. Can we see the tax declaration?\n'
        '2. Is the road right-of-way documented?\n'
        '3. Is water connection available?',
      );
      expect(find.text('Copied 3 questions to clipboard'), findsOneWidget);

      await _tap(tester, find.byKey(const ValueKey('question-delete-q1')));
      await _tap(tester, find.byKey(const ValueKey('question-delete-confirm')));
      expect(find.text('Question removed.'), findsOneWidget);
      expect(find.byKey(const ValueKey('question-card-q1')), findsNothing);
      expect(repo.questions.length, 3);
    });
  });

  group('location and surroundings', () {
    testWidgets('reloads, saves, and reloads location observations', (
      tester,
    ) async {
      final ref = testWorkspaceListingRef();
      final repo = FakeWorkspaceRepository(
        listingRefs: _refs(),
        locationNotes: [
          WorkspaceLocationNote(
            listing: ref,
            assessments: const {
              'road': LocationAssessmentEntry(
                rating: 'Good',
                note: 'Concrete road',
              ),
              'noise': LocationAssessmentEntry(
                rating: 'Moderate',
                note: 'Some tricycles',
              ),
            },
            privateNote: 'Check flooding in rainy season',
            updatedAt: DateTime.utc(2026, 12, 30, 2),
          ),
        ],
      );
      final container = await _container(repo);
      await _pumpRoute(
        tester,
        container,
        workspaceListingToolRoute(kWorkspaceLocation, 'KSN01'),
      );

      expect(find.text('Location & Surroundings'), findsOneWidget);
      expect(find.text('Personal Surroundings Assessment'), findsOneWidget);
      expect(find.text('Private Location Notes'), findsOneWidget);
      expect(find.byKey(const ValueKey('location-open-map')), findsOneWidget);
      expect(_fieldText(tester, 'location-rating-road'), 'Good');
      expect(_fieldText(tester, 'location-note-road'), 'Concrete road');
      expect(_fieldText(tester, 'location-rating-noise'), 'Moderate');
      expect(
        _fieldText(tester, 'location-private-note'),
        'Check flooding in rainy season',
      );

      await _enter(tester, 'location-rating-road', 'Excellent');
      await _enter(
        tester,
        'location-note-drainage',
        'Needs checking after heavy rain',
      );
      await _enter(
        tester,
        'location-private-note',
        'Observed during dry season only',
      );
      await _tap(tester, find.byKey(const ValueKey('location-save')));
      expect(find.text('Observation saved'), findsOneWidget);
      expect(repo.locationNotes.length, 1);
      final saved = repo.locationNotes.single;
      expect(saved.listing.id, 'KSN01');
      expect(saved.privateNote, 'Observed during dry season only');
      expect(saved.assessments['road']?.rating, 'Excellent');
      expect(saved.assessments['road']?.note, 'Concrete road');
      expect(saved.assessments['noise']?.rating, 'Moderate');
      expect(
        saved.assessments['drainage']?.note,
        'Needs checking after heavy rain',
      );
      expect(saved.assessments.length, 3);
      expect(repo.log, contains('saveLocationNote:buyer-1:KSN01'));

      final reloaded = await _container(repo);
      await _pumpRoute(
        tester,
        reloaded,
        workspaceListingToolRoute(kWorkspaceLocation, 'KSN01'),
      );
      expect(_fieldText(tester, 'location-rating-road'), 'Excellent');
      expect(
        _fieldText(tester, 'location-note-drainage'),
        'Needs checking after heavy rain',
      );
      expect(
        _fieldText(tester, 'location-private-note'),
        'Observed during dry season only',
      );
    });
  });

  group('next steps tasks', () {
    testWidgets('groups tasks, saves new tasks, toggles, and deletes them', (
      tester,
    ) async {
      final repo = FakeWorkspaceRepository(
        listingRefs: _refs(),
        tasks: [
          WorkspaceTask(
            id: 't1',
            title: 'Request survey plan',
            listingId: 'KSN01',
            listingTitle: 'Bunga coastal lot',
            dueDate: DateTime(2026, 12, 28),
            createdAt: DateTime.utc(2026, 12, 20, 1),
            updatedAt: DateTime.utc(2026, 12, 20, 1),
          ),
          WorkspaceTask(
            id: 't2',
            title: 'Verify title details',
            listingId: 'KSN01',
            listingTitle: 'Bunga coastal lot',
            done: true,
            createdAt: DateTime.utc(2026, 12, 20, 1),
            updatedAt: DateTime(2026, 12, 20, 9),
          ),
          WorkspaceTask(
            id: 't3',
            title: 'Review purchase budget',
            done: true,
            createdAt: DateTime.utc(2026, 12, 19, 1),
            updatedAt: DateTime(2026, 12, 19, 9),
          ),
          WorkspaceTask(
            id: 't4',
            title: 'Call barangay about drainage',
            createdAt: DateTime.utc(2026, 12, 18, 1),
            updatedAt: DateTime.utc(2026, 12, 18, 1),
          ),
        ],
      );
      final container = await _container(repo);
      await _pumpRoute(tester, container, kWorkspaceNextSteps);

      expect(find.text('My Next Steps'), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('tasks-progress-label')))
            .data,
        '2 of 4 tasks completed',
      );
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('Bunga coastal lot'), findsOneWidget);
      expect(find.text('General'), findsOneWidget);
      expect(find.byKey(const ValueKey('task-toggle-t1')), findsOneWidget);
      expect(find.byKey(const ValueKey('task-toggle-t4')), findsOneWidget);
      expect(find.text('Due Dec 28, 2026'), findsOneWidget);
      expect(find.text('Completed Dec 20, 2026'), findsOneWidget);
      expect(find.text('No due date'), findsOneWidget);

      await _tap(tester, find.byKey(const ValueKey('task-toggle-t1')));
      expect(find.text('Task completed'), findsOneWidget);
      expect(repo.tasks.firstWhere((task) => task.id == 't1').done, isTrue);
      expect(repo.log, contains('setTaskDone:buyer-1:t1:true'));
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('tasks-progress-label')))
            .data,
        '3 of 4 tasks completed',
      );
      expect(find.text('75%'), findsOneWidget);

      await _tap(tester, find.byKey(const ValueKey('tasks-add-toggle')));
      expect(find.byKey(const ValueKey('task-title-input')), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('task-save')));
      expect(find.text('Enter a task title before saving.'), findsOneWidget);

      await _enter(tester, 'task-title-input', 'Confirm boundary pins');
      await _enter(tester, 'task-due-input', '01-05-2027');
      await _tap(tester, find.byKey(const ValueKey('task-save')));
      expect(find.text('Use YYYY-MM-DD for the due date.'), findsOneWidget);
      expect(repo.tasks.length, 4);

      await _enter(tester, 'task-due-input', '2027-01-05');
      await _tap(tester, find.byKey(const ValueKey('task-listing-select')));
      await _tap(
        tester,
        find.byKey(const ValueKey('task-listing-option-KSN01')),
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('task-listing-select')),
          matching: find.text('Bunga coastal lot'),
        ),
        findsOneWidget,
      );

      await _tap(tester, find.byKey(const ValueKey('task-save')));
      expect(find.text('Task added'), findsOneWidget);
      expect(repo.tasks.length, 5);
      final added = repo.tasks.first;
      expect(added.id, 'task-1');
      expect(added.title, 'Confirm boundary pins');
      expect(added.listingId, 'KSN01');
      expect(added.listingTitle, 'Bunga coastal lot');
      expect(added.dueDate, DateTime(2027, 1, 5));
      expect(added.done, isFalse);
      expect(find.byKey(const ValueKey('task-toggle-task-1')), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('tasks-progress-label')))
            .data,
        '3 of 5 tasks completed',
      );
      expect(find.text('60%'), findsOneWidget);

      await _tap(tester, find.byKey(const ValueKey('task-delete-t4')));
      await _tap(tester, find.byKey(const ValueKey('task-delete-confirm')));
      expect(find.text('Task removed.'), findsOneWidget);
      expect(repo.tasks.length, 4);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('tasks-progress-label')))
            .data,
        '3 of 4 tasks completed',
      );
      expect(find.text('75%'), findsOneWidget);
    });
  });
}
