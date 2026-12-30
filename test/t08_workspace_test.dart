import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/repo_errors.dart';
import 'package:ksn_stitch_design_12_06_2026/models/workspace.dart';
import 'package:ksn_stitch_design_12_06_2026/router/app_router.dart';
import 'package:ksn_stitch_design_12_06_2026/screens/buyer/workspace/workspace_routes.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/workspace_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';

import 'support/fake_auth_service.dart';
import 'support/fake_repositories.dart';

Future<ProviderContainer> _container(
  FakeWorkspaceRepository repo, {
  bool signedIn = true,
}) async {
  final auth = FakeAuthService();
  if (signedIn) auth.restoreProfile = testProfile(id: 'buyer-1');
  final container = ProviderContainer(
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      workspaceRepositoryProvider.overrideWithValue(repo),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(auth.dispose);
  container.read(authProvider);
  for (var i = 0; i < 5; i++) {
    await Future<void>.microtask(() {});
  }
  return container;
}

Future<GoRouter> _pumpRoute(
  WidgetTester tester,
  ProviderContainer container,
  String location,
) async {
  final original = FlutterError.onError;
  FlutterError.onError = (d) {
    if (!d.exceptionAsString().contains('overflowed')) original?.call(d);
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

void main() {
  group('workspace models', () {
    test('parse nested listing rows and contract fields', () {
      final listingRef = WorkspaceListingRef.fromNested({
        'id': 'KSN01',
        'slug': 'ksn01',
        'title': 'Bunga coastal lot',
        'barangay': 'Bunga',
        'city': 'Dauin',
        'province': 'Negros Oriental',
        'price': 2500000,
        'area_sqm': 1000,
        'images': ['https://cdn.example.com/cover.jpg'],
      }, fallbackId: 'fallback');
      expect(listingRef.id, 'KSN01');
      expect(listingRef.titleOrFallback, 'Bunga coastal lot');
      expect(listingRef.locationLine, 'Brgy. Bunga, Dauin');
      expect(listingRef.cover, 'https://cdn.example.com/cover.jpg');

      final evaluation = WorkspaceEvaluation.fromRow({
        'id': 'eval-1',
        'listing_id': 'KSN01',
        'classification': 'high_potential',
        'remarks': 'Near highway',
        'created_at': '2026-12-30T01:00:00Z',
        'updated_at': '2026-12-30T02:00:00Z',
        'listings': {
          'id': 'KSN01',
          'title': 'Bunga coastal lot',
          'price': 2500000,
          'area_sqm': 1000,
        },
      });
      expect(evaluation.classification, EvaluationClassification.highPotential);
      expect(evaluation.listing.title, 'Bunga coastal lot');
      expect(evaluation.toUpsert('buyer-1')['user_id'], 'buyer-1');
      expect(evaluation.toUpsert('buyer-1')['listing_id'], 'KSN01');

      final checklist = WorkspaceChecklist.fromRow({
        'listing_id': 'KSN01',
        'items': {
          'title': {'state': 'needs_verification', 'note': 'Ask advisor'},
          'boundaries': {'state': 'verified', 'note': ''},
          'unknown-id': {'state': 'verified', 'note': ''},
        },
        'listings': {'id': 'KSN01', 'title': 'Bunga coastal lot'},
      });
      expect(
        checklist.entryFor('title').state,
        ChecklistState.needsVerification,
      );
      expect(checklist.entryFor('missing').state, ChecklistState.notChecked);
      expect(checklist.verifiedCount, 1);
      expect(checklist.needsVerificationCount, 1);
      expect(checklist.totalCount, kWorkspaceChecklistItems.length);

      final affordability = WorkspaceAffordability.fromRow({
        'listing_id': 'KSN01',
        'asking_price': 2500000,
        'available_budget': 3000000,
        'transfer_cost': 85000,
        'legal_cost': 35000,
        'survey_cost': 25000,
        'listings': {'id': 'KSN01', 'title': 'Bunga coastal lot'},
      });
      expect(affordability.totalAdditionalExpenses, 145000);
      expect(affordability.totalPurchaseCost, 2645000);
      expect(affordability.remainingBudget, 355000);

      final preferences = WorkspacePreferences.fromRow({
        'purpose': 'agricultural',
        'location': 'Bacolod',
        'budget_range': '3m_6m',
        'min_area_sqm': 500,
        'road_access': 'preferred',
        'terrain': 'gently_sloping',
        'utilities': 'power_only',
      });
      expect(preferences.purpose, PropertyPurpose.agricultural);
      expect(preferences.budgetRange, BudgetRangePreference.threeToSix);
      expect(preferences.terrain, TerrainPreference.gentlySloping);
      expect(preferences.utilities, UtilityRequirement.powerOnly);

      final task = WorkspaceTask.fromRow({
        'id': 'task-1',
        'title': 'Book survey',
        'listing_id': 'KSN01',
        'due_date': '2027-01-05',
        'done': true,
        'listings': {'title': 'Bunga coastal lot'},
      });
      expect(task.listingTitle, 'Bunga coastal lot');
      expect(task.dueDate, DateTime.parse('2027-01-05'));
      expect(task.done, isTrue);
    });
  });

  group('workspace providers', () {
    test('evaluations save, upsert by listing, and delete', () async {
      final ref = testWorkspaceListingRef();
      final repo = FakeWorkspaceRepository(listingRefs: {'KSN01': ref});
      final container = await _container(repo);
      expect(
        await container.read(workspaceEvaluationsProvider.future),
        isEmpty,
      );

      final notifier = container.read(workspaceEvaluationsProvider.notifier);
      final saved = await notifier.save(
        listingId: 'KSN01',
        classification: EvaluationClassification.highPotential,
        remarks: '  Near the highway  ',
      );
      expect(saved.id, isNotEmpty);
      expect(saved.remarks, 'Near the highway');
      expect(saved.listing.title, 'Bunga coastal lot');
      var current = container.read(workspaceEvaluationsProvider).requireValue;
      expect(current, hasLength(1));
      expect(
        current.first.classification,
        EvaluationClassification.highPotential,
      );

      final updated = await notifier.save(
        listingId: 'KSN01',
        classification: EvaluationClassification.topChoice,
        remarks: '',
      );
      expect(updated.id, saved.id);
      current = container.read(workspaceEvaluationsProvider).requireValue;
      expect(current, hasLength(1));
      expect(current.first.classification, EvaluationClassification.topChoice);

      await notifier.delete(updated.id);
      expect(
        container.read(workspaceEvaluationsProvider).requireValue,
        isEmpty,
      );
      expect(repo.evaluations, isEmpty);
      expect(
        repo.log.where((entry) => entry.startsWith('saveEvaluation:')).length,
        2,
      );
    });

    test('checklists, visit notes, and affordability persist', () async {
      final ref = testWorkspaceListingRef();
      final repo = FakeWorkspaceRepository(listingRefs: {'KSN01': ref});
      final container = await _container(repo);

      final checklist = await container
          .read(workspaceChecklistsProvider.notifier)
          .save(
            listingId: 'KSN01',
            items: {
              'title': const WorkspaceChecklistEntry(
                state: ChecklistState.verified,
                note: 'Copy received',
              ),
              'flood': const WorkspaceChecklistEntry(
                state: ChecklistState.needsVerification,
              ),
            },
          );
      expect(checklist.verifiedCount, 1);
      expect(checklist.needsVerificationCount, 1);
      expect(
        container.read(workspaceChecklistsProvider).requireValue,
        hasLength(1),
      );

      final visitNotifier = container.read(
        workspaceVisitNotesProvider.notifier,
      );
      final visit = await visitNotifier.save(
        WorkspaceVisitNote(
          id: '',
          listing: ref,
          visitDate: DateTime(2027, 1, 5),
          summary: '  Flat land near road  ',
          liked: 'Corner lot',
        ),
      );
      expect(visit.id, isNotEmpty);
      expect(visit.summary, 'Flat land near road');
      expect(
        container.read(workspaceVisitNotesProvider).requireValue,
        hasLength(1),
      );
      await visitNotifier.delete(visit.id);
      expect(container.read(workspaceVisitNotesProvider).requireValue, isEmpty);

      final plan = await container
          .read(workspaceAffordabilityProvider.notifier)
          .save(
            WorkspaceAffordability(
              listing: ref,
              askingPrice: 2500000,
              availableBudget: 3000000,
            ),
          );
      expect(plan.totalPurchaseCost, 2645000);
      expect(plan.remainingBudget, 355000);
      await container
          .read(workspaceAffordabilityProvider.notifier)
          .save(
            WorkspaceAffordability(
              listing: ref,
              askingPrice: 2500000,
              availableBudget: 3200000,
            ),
          );
      final plans = container.read(workspaceAffordabilityProvider).requireValue;
      expect(plans, hasLength(1));
      expect(plans.first.remainingBudget, 555000);
    });

    test('preferences, questions, location notes, and tasks persist', () async {
      final ref = testWorkspaceListingRef();
      final repo = FakeWorkspaceRepository(
        listingRefs: {'KSN01': ref},
        questions: [
          WorkspaceQuestion(
            id: 'question-seed',
            listing: ref,
            body: 'Is water connected?',
            status: WorkspaceQuestionStatus.toAsk,
          ),
        ],
      );
      final container = await _container(repo);
      expect(await container.read(workspacePreferencesProvider.future), isNull);

      final savedPreferences = await container
          .read(workspacePreferencesProvider.notifier)
          .save(
            const WorkspacePreferences().copyWith(
              purpose: PropertyPurpose.agricultural,
              location: '  Bacolod  ',
              budgetRange: BudgetRangePreference.threeToSix,
              minAreaSqm: 500,
            ),
          );
      expect(savedPreferences.location, 'Bacolod');
      expect(savedPreferences.updatedAt, isNotNull);
      expect(
        container.read(workspacePreferencesProvider).requireValue?.purpose,
        PropertyPurpose.agricultural,
      );

      final questionNotifier = container.read(
        workspaceQuestionsProvider.notifier,
      );
      final question = await questionNotifier.add(
        listingId: 'KSN01',
        body: '  Is the road paved?  ',
      );
      expect(question.body, 'Is the road paved?');
      expect(question.status, WorkspaceQuestionStatus.toAsk);
      final updatedQuestion = await questionNotifier.setStatus(
        question.id,
        WorkspaceQuestionStatus.asked,
      );
      expect(updatedQuestion.status, WorkspaceQuestionStatus.asked);
      await questionNotifier.delete('question-seed');
      final questions = container.read(workspaceQuestionsProvider).requireValue;
      expect(questions, hasLength(1));
      expect(questions.first.id, question.id);

      final locationNote = await container
          .read(workspaceLocationNotesProvider.notifier)
          .save(
            WorkspaceLocationNote(
              listing: ref,
              assessments: const {
                'road': LocationAssessmentEntry(rating: 'Good', note: 'Wide'),
              },
              privateNote: '  Quiet area  ',
            ),
          );
      expect(locationNote.privateNote, 'Quiet area');
      expect(
        container
            .read(workspaceLocationNotesProvider)
            .requireValue
            .first
            .entryFor('road')
            .rating,
        'Good',
      );

      final taskNotifier = container.read(workspaceTasksProvider.notifier);
      final task = await taskNotifier.add(
        title: '  Book survey  ',
        listingId: 'KSN01',
        dueDate: DateTime(2027, 1, 10),
      );
      expect(task.title, 'Book survey');
      expect(task.listingTitle, 'Bunga coastal lot');
      expect(task.done, isFalse);
      final done = await taskNotifier.setDone(task.id, true);
      expect(done.done, isTrue);
      await taskNotifier.delete(task.id);
      expect(container.read(workspaceTasksProvider).requireValue, isEmpty);
    });

    test('signed-out scopes are empty and reject writes', () async {
      final repo = FakeWorkspaceRepository();
      final container = await _container(repo, signedIn: false);
      expect(
        await container.read(workspaceEvaluationsProvider.future),
        isEmpty,
      );
      expect(await container.read(workspaceChecklistsProvider.future), isEmpty);
      expect(await container.read(workspaceTasksProvider.future), isEmpty);
      expect(await container.read(workspacePreferencesProvider.future), isNull);

      await expectLater(
        container
            .read(workspaceEvaluationsProvider.notifier)
            .save(
              listingId: 'KSN01',
              classification: EvaluationClassification.considering,
              remarks: '',
            ),
        throwsA(
          isA<KsnActionException>().having(
            (error) => error.message,
            'message',
            'Sign in to save property evaluations.',
          ),
        ),
      );
      await expectLater(
        container
            .read(workspaceTasksProvider.notifier)
            .add(title: 'Call advisor'),
        throwsA(
          isA<KsnActionException>().having(
            (error) => error.message,
            'message',
            'Sign in to save next steps.',
          ),
        ),
      );
      expect(repo.log.where((entry) => entry.startsWith('save')), isEmpty);
    });
  });

  group('workspace hub screen', () {
    testWidgets('shows metrics, pillars, top choices, and decision tools', (
      tester,
    ) async {
      final ref1 = testWorkspaceListingRef();
      final ref2 = testWorkspaceListingRef(
        id: 'KSN02',
        title: 'Sunrise Ridge Estate Lot',
        barangay: 'Tanjay',
        city: 'Tanjay',
        pricePhp: 3200000,
        areaSqm: 800,
        slug: 'ksn02',
      );
      final repo = FakeWorkspaceRepository(
        listingRefs: {'KSN01': ref1, 'KSN02': ref2},
        evaluations: [
          _evaluation(
            id: 'eval-1',
            listing: ref1,
            classification: EvaluationClassification.topChoice,
            remarks: 'Best value',
          ),
          _evaluation(
            id: 'eval-2',
            listing: ref2,
            classification: EvaluationClassification.highPotential,
          ),
        ],
        checklists: [
          WorkspaceChecklist(
            listing: ref1,
            items: const {
              'title': WorkspaceChecklistEntry(
                state: ChecklistState.needsVerification,
              ),
              'boundaries': WorkspaceChecklistEntry(
                state: ChecklistState.verified,
              ),
            },
          ),
        ],
        tasks: [
          WorkspaceTask(
            id: 'task-1',
            title: 'Request certified true copy of title',
            listingId: 'KSN01',
            listingTitle: 'Bunga coastal lot',
            dueDate: DateTime(2027, 1, 5),
          ),
        ],
      );
      final container = await _container(repo);
      final router = await _pumpRoute(tester, container, kWorkspaceRoot);

      expect(find.text('My Property Workspace'), findsOneWidget);
      expect(
        find.text('Your properties, priorities, and next steps in one place.'),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(
            const ValueKey('workspace-metric-Properties Evaluated'),
          ),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('workspace-metric-High Potential')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('workspace-metric-Top Choices')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('workspace-metric-Items to Verify')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );

      expect(find.text('Your Top Choices'), findsOneWidget);
      expect(find.text('Top Choice'), findsOneWidget);
      expect(find.text('₱2,500,000 · 1,000 sqm · Top Choice'), findsOneWidget);
      expect(
        find.text('₱3,200,000 · 800 sqm · High Potential'),
        findsOneWidget,
      );
      expect(find.text('Update'), findsOneWidget);
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Land title (TCT / OCT)'), findsOneWidget);
      expect(find.text('Request certified true copy of title'), findsOneWidget);
      expect(find.text('Decision Tools'), findsOneWidget);
      expect(find.text('Location & Surroundings Assessment'), findsOneWidget);

      expect(find.text('All Evaluations'), findsOneWidget);
      expect(find.text('Evaluate Property'), findsOneWidget);

      await _tap(tester, find.text('Compare & Decide'));
      expect(find.text('Smart Comparison'), findsOneWidget);
      expect(find.text('Preferences Match'), findsOneWidget);
      expect(find.text('All Evaluations'), findsNothing);

      await _tap(tester, find.text('Readiness'));
      expect(find.text('Verification Checklist'), findsOneWidget);
      expect(find.text('Location Notes'), findsOneWidget);
      expect(find.text('My Next Steps'), findsOneWidget);
      expect(find.text('Smart Comparison'), findsNothing);

      await _tap(tester, find.text('View Evaluations'));
      expect(find.text('My Property Evaluations'), findsOneWidget);
      expect(find.text('All Properties'), findsOneWidget);

      await _tap(tester, find.byIcon(Icons.arrow_back));
      expect(find.text('My Property Workspace'), findsOneWidget);
      expect(
        router.routerDelegate.currentConfiguration.uri.path,
        kWorkspaceRoot,
      );
    });

    testWidgets('shows the empty workspace prompt and tool grid', (
      tester,
    ) async {
      final repo = FakeWorkspaceRepository();
      final container = await _container(repo);
      await _pumpRoute(tester, container, kWorkspaceRoot);

      expect(find.text('My Property Workspace'), findsOneWidget);
      expect(find.text('No properties evaluated yet'), findsOneWidget);
      expect(find.text('Explore Properties'), findsOneWidget);
      expect(find.text('Your Top Choices'), findsNothing);
      expect(find.text('Continue Your Evaluation'), findsNothing);
      expect(find.text('Decision Tools'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(
            const ValueKey('workspace-metric-Properties Evaluated'),
          ),
          matching: find.text('0'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('signed-out deep link redirects to login with redirect', (
      tester,
    ) async {
      final repo = FakeWorkspaceRepository();
      final container = await _container(repo, signedIn: false);
      final router = await _pumpRoute(tester, container, kWorkspaceRoot);

      final uri = router.routerDelegate.currentConfiguration.uri;
      expect(uri.path, '/auth');
      expect(uri.queryParameters['mode'], 'login');
      expect(uri.queryParameters['redirect'], kWorkspaceRoot);
    });
  });
}
