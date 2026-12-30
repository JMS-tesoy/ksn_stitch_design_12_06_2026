import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/models/listing.dart';
import 'package:ksn_stitch_design_12_06_2026/models/workspace.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/router/navigation.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/buyer/workspace/workspace_routes.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/listings_providers.dart';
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
        listings ?? FakeListingsRepository([testListing()]),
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

String _currentPath(GoRouter router) =>
    router.routerDelegate.currentConfiguration.uri.path;

WorkspaceEvaluation _evaluation({
  required String id,
  required WorkspaceListingRef listing,
  required EvaluationClassification classification,
  String remarks = '',
}) => WorkspaceEvaluation(
  id: id,
  listing: listing,
  classification: classification,
  remarks: remarks,
  createdAt: DateTime.utc(2026, 12, 30, 1),
  updatedAt: DateTime.utc(2026, 12, 30, 1),
);

List<Listing> _catalog() => [
  testListing(
    id: 'KSN01',
    slug: 'ksn01',
    title: 'Bunga coastal lot',
    price: 2500000,
    areaSqm: 1000,
    roadAccess: 'Concrete national road',
    terrain: 'Flat',
    utilities: 'Power and municipal water',
  ),
  testListing(
    id: 'KSN02',
    slug: 'ksn02',
    title: 'Tanjay orchard lot',
    price: 1800000,
    areaSqm: 600,
    roadAccess: 'Barangay road',
    terrain: 'Gently sloping',
    utilities: 'Power only',
  ),
  testListing(
    id: 'KSN03',
    slug: 'ksn03',
    title: 'Amlan farm lot',
    price: 3200000,
    areaSqm: 800,
    roadAccess: 'Concrete national road',
    terrain: 'Flat',
    utilities: 'Power and municipal water',
  ),
  testListing(
    id: 'KSN04',
    slug: 'ksn04',
    title: 'Valencia ridge lot',
    price: 2100000,
    areaSqm: 700,
    roadAccess: 'Barangay road',
    terrain: 'Gently sloping',
    utilities: 'Off-grid ready',
  ),
];

void main() {
  group('workspace model helpers', () {
    test('build listing refs from catalog listings and format dates', () {
      final listing = testListing(
        id: 'KSN01',
        title: 'Bunga coastal lot',
        price: 2500000,
        areaSqm: 1000,
      );
      final ref = WorkspaceListingRef.fromListing(listing);
      expect(ref.id, 'KSN01');
      expect(ref.title, 'Bunga coastal lot');
      expect(ref.pricePhp, 2500000);
      expect(ref.areaSqm, 1000);
      expect(ref.locationLine, 'Brgy. Bunga, Dauin');
      expect(formatWorkspaceDate(DateTime(2026, 12, 30, 10)), 'Dec 30, 2026');
      expect(formatWorkspaceDate(null), '—');
    });
  });

  group('evaluations list and forms', () {
    testWidgets('filters evaluations and handles an empty filter', (
      tester,
    ) async {
      final ref1 = testWorkspaceListingRef(
        id: 'KSN01',
        title: 'Bunga coastal lot',
      );
      final ref2 = testWorkspaceListingRef(
        id: 'KSN02',
        title: 'Tanjay orchard lot',
        city: 'Tanjay',
        pricePhp: 1800000,
        areaSqm: 600,
      );
      final repo = FakeWorkspaceRepository(
        evaluations: [
          _evaluation(
            id: 'eval-1',
            listing: ref1,
            classification: EvaluationClassification.topChoice,
            remarks: 'Near highway',
          ),
          _evaluation(
            id: 'eval-2',
            listing: ref2,
            classification: EvaluationClassification.highPotential,
          ),
        ],
      );
      final container = await _container(
        repo,
        listings: FakeListingsRepository(_catalog()),
      );
      await _pumpRoute(tester, container, kWorkspaceEvaluations);

      expect(find.text('My Property Evaluations'), findsOneWidget);
      expect(find.text('2 evaluated properties'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('evaluation-card-KSN01')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('evaluation-card-KSN02')),
        findsOneWidget,
      );
      expect(find.text('"Near highway"'), findsOneWidget);

      await _tap(
        tester,
        find.byKey(const ValueKey('evaluations-filter-high_potential')),
      );
      expect(find.byKey(const ValueKey('evaluation-card-KSN01')), findsNothing);
      expect(
        find.byKey(const ValueKey('evaluation-card-KSN02')),
        findsOneWidget,
      );

      await _tap(
        tester,
        find.byKey(const ValueKey('evaluations-filter-considering')),
      );
      expect(
        find.text('No properties marked Considering yet.'),
        findsOneWidget,
      );
      await _tap(tester, find.text('Show all properties'));
      expect(
        find.byKey(const ValueKey('evaluation-card-KSN01')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('evaluation-card-KSN02')),
        findsOneWidget,
      );
    });

    testWidgets('shows empty state when no evaluations exist', (tester) async {
      final container = await _container(FakeWorkspaceRepository());
      final router = await _pumpRoute(tester, container, kWorkspaceEvaluations);
      expect(find.text('No properties evaluated yet'), findsOneWidget);
      await _tap(tester, find.text('Explore Properties'));
      expect(_currentPath(router), kBuyerHome);
    });

    testWidgets('creates an evaluation from the property CTA', (tester) async {
      final repo = FakeWorkspaceRepository(
        listingRefs: {'KSN01': testWorkspaceListingRef()},
      );
      final container = await _container(
        repo,
        listings: FakeListingsRepository(_catalog()),
      );
      await _pumpRoute(tester, container, '/property/KSN01');

      final cta = find.byKey(const ValueKey('property-evaluate-cta'));
      await tester.scrollUntilVisible(
        cta,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await _tap(tester, cta);
      expect(find.text('Evaluate Property'), findsOneWidget);
      expect(find.text('Bunga coastal lot'), findsOneWidget);

      await _tap(tester, find.byKey(const ValueKey('evaluation-save')));
      expect(
        find.text('Choose a classification before saving.'),
        findsOneWidget,
      );
      expect(repo.evaluations, isEmpty);

      await _tap(
        tester,
        find.byKey(const ValueKey('evaluation-class-top_choice')),
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('evaluation-remarks')),
          matching: find.byType(TextFormField),
        ),
        'Near the national road',
      );
      await _tap(tester, find.byKey(const ValueKey('evaluation-save')));
      expect(find.text('Evaluation saved'), findsOneWidget);
      expect(
        find.text('Added to your private evaluations under Top Choice.'),
        findsOneWidget,
      );
      expect(repo.evaluations, hasLength(1));
      expect(
        repo.evaluations.single.classification,
        EvaluationClassification.topChoice,
      );
      expect(repo.evaluations.single.remarks, 'Near the national road');

      await _tap(tester, find.text('View My Property Evaluations'));
      expect(find.text('My Property Evaluations'), findsOneWidget);
      expect(find.text('Bunga coastal lot'), findsOneWidget);
      expect(find.text('"Near the national road"'), findsOneWidget);
    });

    testWidgets('edits an evaluation and returns to details', (tester) async {
      final repo = FakeWorkspaceRepository(
        evaluations: [
          _evaluation(
            id: 'eval-1',
            listing: testWorkspaceListingRef(),
            classification: EvaluationClassification.considering,
            remarks: 'Old note',
          ),
        ],
      );
      final container = await _container(
        repo,
        listings: FakeListingsRepository(_catalog()),
      );
      await _pumpRoute(
        tester,
        container,
        workspaceEditEvaluationRoute('eval-1'),
      );

      expect(find.text('Edit Evaluation'), findsOneWidget);
      final editable = tester.widget<EditableText>(find.byType(EditableText));
      expect(editable.controller.text, 'Old note');

      await _tap(
        tester,
        find.byKey(const ValueKey('evaluation-class-top_choice')),
      );
      await tester.enterText(find.byType(TextFormField), 'Updated note');
      await _tap(tester, find.byKey(const ValueKey('evaluation-save')));
      expect(find.text('Changes saved'), findsOneWidget);
      expect(find.text('Your evaluation has been updated.'), findsOneWidget);
      expect(repo.evaluations.single.id, 'eval-1');
      expect(
        repo.evaluations.single.classification,
        EvaluationClassification.topChoice,
      );
      expect(repo.evaluations.single.remarks, 'Updated note');

      await _tap(tester, find.text('Back to Evaluation Details'));
      expect(find.text('Evaluation Details'), findsOneWidget);
      expect(find.text('Top Choice'), findsOneWidget);
      expect(find.text('Updated note'), findsOneWidget);
      expect(find.text('Private'), findsOneWidget);
    });

    testWidgets('changes classification on details and removes evaluation', (
      tester,
    ) async {
      final repo = FakeWorkspaceRepository(
        evaluations: [
          _evaluation(
            id: 'eval-1',
            listing: testWorkspaceListingRef(),
            classification: EvaluationClassification.highPotential,
            remarks: 'Good road access',
          ),
        ],
      );
      final container = await _container(
        repo,
        listings: FakeListingsRepository(_catalog()),
      );
      final router = await _pumpRoute(
        tester,
        container,
        workspaceEvaluationRoute('eval-1'),
      );

      expect(find.text('Evaluation Details'), findsOneWidget);
      expect(find.text('High Potential'), findsOneWidget);
      expect(find.text('Good road access'), findsOneWidget);

      await _tap(
        tester,
        find.byKey(const ValueKey('evaluation-change-classification')),
      );
      expect(find.text('Change classification'), findsOneWidget);
      await _tap(
        tester,
        find.byKey(const ValueKey('details-class-top_choice')),
      );
      expect(
        repo.evaluations.single.classification,
        EvaluationClassification.topChoice,
      );
      expect(find.text('Top Choice'), findsOneWidget);
      expect(
        find.text('Classification updated to Top Choice.'),
        findsOneWidget,
      );

      await _tap(tester, find.text('Remove Evaluation'));
      expect(find.text('Remove this evaluation?'), findsOneWidget);
      await _tap(
        tester,
        find.byKey(const ValueKey('workspace-remove-confirm')),
      );
      expect(repo.evaluations, isEmpty);
      expect(_currentPath(router), kWorkspaceEvaluations);
      expect(find.text('No properties evaluated yet'), findsOneWidget);
    });
  });

  group('decision board', () {
    testWidgets('groups evaluations and moves a card between columns', (
      tester,
    ) async {
      final repo = FakeWorkspaceRepository(
        evaluations: [
          _evaluation(
            id: 'eval-1',
            listing: testWorkspaceListingRef(
              id: 'KSN01',
              title: 'Bunga coastal lot',
            ),
            classification: EvaluationClassification.topChoice,
            remarks: 'Top pick so far',
          ),
          _evaluation(
            id: 'eval-2',
            listing: testWorkspaceListingRef(
              id: 'KSN02',
              title: 'Tanjay orchard lot',
              city: 'Tanjay',
            ),
            classification: EvaluationClassification.highPotential,
          ),
        ],
      );
      final container = await _container(
        repo,
        listings: FakeListingsRepository(_catalog()),
      );
      await _pumpRoute(tester, container, kWorkspaceBoard);

      expect(find.text('My Decision Board'), findsOneWidget);
      expect(find.text('Top Choice (1)'), findsOneWidget);
      expect(find.text('High Potential (1)'), findsOneWidget);
      expect(find.byKey(const ValueKey('board-card-KSN01')), findsOneWidget);
      expect(find.byKey(const ValueKey('board-card-KSN02')), findsNothing);

      await _tap(
        tester,
        find.byKey(const ValueKey('board-group-high_potential')),
      );
      expect(find.byKey(const ValueKey('board-card-KSN02')), findsOneWidget);
      expect(find.byKey(const ValueKey('board-card-KSN01')), findsNothing);

      await _tap(tester, find.byKey(const ValueKey('board-move-KSN02')));
      expect(find.text('Move to'), findsOneWidget);
      await _tap(
        tester,
        find.byKey(const ValueKey('board-move-option-top_choice')),
      );
      expect(
        repo.evaluations
            .firstWhere((item) => item.id == 'eval-2')
            .classification,
        EvaluationClassification.topChoice,
      );
      expect(find.text('No properties in High Potential.'), findsOneWidget);
      expect(
        find.text('Moved "Tanjay orchard lot" to Top Choice'),
        findsOneWidget,
      );

      await _tap(tester, find.byKey(const ValueKey('board-group-top_choice')));
      expect(find.byKey(const ValueKey('board-card-KSN01')), findsOneWidget);
      expect(find.byKey(const ValueKey('board-card-KSN02')), findsOneWidget);

      await _tap(tester, find.byKey(const ValueKey('board-list-view')));
      expect(find.text('My Property Evaluations'), findsOneWidget);
    });
  });

  group('smart comparison', () {
    testWidgets('shows criteria, highlights differences, and enforces 3 max', (
      tester,
    ) async {
      final catalog = _catalog();
      final refs = {
        for (final listing in catalog)
          listing.id: WorkspaceListingRef.fromListing(listing),
      };
      final repo = FakeWorkspaceRepository(
        listingRefs: refs,
        evaluations: [
          _evaluation(
            id: 'eval-1',
            listing: refs['KSN01']!,
            classification: EvaluationClassification.topChoice,
          ),
          _evaluation(
            id: 'eval-2',
            listing: refs['KSN02']!,
            classification: EvaluationClassification.highPotential,
          ),
          _evaluation(
            id: 'eval-3',
            listing: refs['KSN03']!,
            classification: EvaluationClassification.considering,
          ),
          _evaluation(
            id: 'eval-4',
            listing: refs['KSN04']!,
            classification: EvaluationClassification.notSuitable,
          ),
        ],
      );
      final container = await _container(
        repo,
        listings: FakeListingsRepository(catalog),
      );
      await _pumpRoute(tester, container, kWorkspaceCompare);

      expect(find.text('Compare Properties'), findsOneWidget);
      expect(find.byKey(const ValueKey('compare-card-KSN01')), findsOneWidget);
      expect(find.text('Concrete national road'), findsWidgets);
      expect(find.text('Flat'), findsWidgets);
      expect(find.text('₱2,500 / sqm'), findsWidgets);

      final rowFinder = find.byKey(
        const ValueKey('compare-row-KSN01-Asking Price'),
      );
      BoxDecoration rowDecoration() =>
          tester.widget<Container>(rowFinder).decoration! as BoxDecoration;
      expect(
        rowDecoration().color,
        KsnColors.secondaryContainer.withValues(alpha: .45),
      );

      await _tap(
        tester,
        find.byKey(const ValueKey('compare-highlight-switch')),
      );
      expect(rowDecoration().color, Colors.transparent);

      await _tap(tester, find.byKey(const ValueKey('compare-remove-KSN01')));
      expect(find.byKey(const ValueKey('compare-card-KSN01')), findsNothing);

      await _tap(tester, find.byKey(const ValueKey('compare-add-property')));
      expect(find.text('Add Property to Compare'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('compare-add-KSN01')));
      expect(
        find.text('Added Bunga coastal lot to comparison.'),
        findsOneWidget,
      );

      await _tap(tester, find.byKey(const ValueKey('compare-add-property')));
      expect(
        find.text(
          'You already have 3 properties selected. Remove one card first to add another.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('compare-add-KSN04')), findsNothing);
    });

    testWidgets('shows empty state and explains no evaluated properties', (
      tester,
    ) async {
      final container = await _container(
        FakeWorkspaceRepository(),
        listings: FakeListingsRepository(_catalog()),
      );
      await _pumpRoute(tester, container, kWorkspaceCompare);

      expect(find.text('No properties selected'), findsOneWidget);
      await _tap(
        tester,
        find.byKey(const ValueKey('compare-add-property-empty')),
      );
      expect(
        find.text('No evaluated properties yet. Evaluate a property first.'),
        findsOneWidget,
      );
    });
  });

  group('profile workspace entries', () {
    testWidgets('exposes workspace, evaluations, evaluate, and compare links', (
      tester,
    ) async {
      final repo = FakeWorkspaceRepository(
        listingRefs: {'KSN01': testWorkspaceListingRef()},
        evaluations: [
          _evaluation(
            id: 'eval-1',
            listing: testWorkspaceListingRef(),
            classification: EvaluationClassification.topChoice,
          ),
        ],
        checklists: [
          WorkspaceChecklist(
            listing: testWorkspaceListingRef(),
            items: const {
              'title': WorkspaceChecklistEntry(
                state: ChecklistState.needsVerification,
              ),
            },
          ),
        ],
      );
      final container = await _container(
        repo,
        listings: FakeListingsRepository(_catalog()),
      );
      await _pumpRoute(tester, container, '/buyer/profile');

      expect(find.text('Decision workspace'), findsOneWidget);
      expect(find.text('My Property Workspace'), findsOneWidget);
      expect(find.text('1 evaluated · 1 to verify'), findsOneWidget);
      expect(find.text('Evaluate a property'), findsOneWidget);
      expect(find.text('Smart comparison'), findsOneWidget);

      await _tap(tester, find.byKey(const ValueKey('profile-evaluate-entry')));
      expect(find.text('Choose a property'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('evaluate-pick-KSN01')));
      expect(find.text('Evaluate Property'), findsOneWidget);
      expect(
        find.text('Organize your thoughts about this property.'),
        findsOneWidget,
      );
    });

    testWidgets('opens workspace hub from profile', (tester) async {
      final repo = FakeWorkspaceRepository();
      final container = await _container(
        repo,
        listings: FakeListingsRepository(_catalog()),
      );
      await _pumpRoute(tester, container, '/buyer/profile');
      await _tap(tester, find.byKey(const ValueKey('profile-workspace-entry')));
      expect(find.text('My Property Workspace'), findsOneWidget);
    });
  });
}
