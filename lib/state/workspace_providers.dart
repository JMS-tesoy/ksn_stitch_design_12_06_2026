import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/repo_errors.dart';
import '../models/workspace.dart';
import 'providers.dart';

String _workspaceError(Object error, String fallback) =>
    repositoryErrorMessage(error, fallback);

String _requireUser(String? userId, String message) {
  if (userId == null) throw KsnActionException(message);
  return userId;
}

class WorkspaceEvaluationsNotifier
    extends AsyncNotifier<List<WorkspaceEvaluation>> {
  @override
  Future<List<WorkspaceEvaluation>> build() async {
    final userId = ref.watch(authUserIdProvider);
    if (userId == null) return const [];
    final repo = ref.watch(workspaceRepositoryProvider);
    return repo.fetchEvaluations(userId);
  }

  Future<void> refresh() async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null) {
      state = const AsyncData([]);
      return;
    }
    final repo = ref.read(workspaceRepositoryProvider);
    state = await AsyncValue.guard(() => repo.fetchEvaluations(userId));
  }

  Future<WorkspaceEvaluation> save({
    required String listingId,
    required EvaluationClassification classification,
    required String remarks,
  }) async {
    final userId = _requireUser(
      ref.read(authUserIdProvider),
      'Sign in to save property evaluations.',
    );
    final repo = ref.read(workspaceRepositoryProvider);
    final WorkspaceEvaluation saved;
    try {
      saved = await repo.saveEvaluation(
        userId: userId,
        listingId: listingId,
        classification: classification,
        remarks: remarks,
      );
    } catch (error) {
      throw KsnActionException(
        _workspaceError(error, 'Unable to save this evaluation.'),
      );
    }
    final current = state.valueOrNull ?? const <WorkspaceEvaluation>[];
    state = AsyncData([
      saved,
      ...current.where((item) => item.listing.id != listingId),
    ]);
    return saved;
  }

  Future<void> delete(String id) async {
    final userId = _requireUser(
      ref.read(authUserIdProvider),
      'Sign in to update your evaluations.',
    );
    final repo = ref.read(workspaceRepositoryProvider);
    try {
      await repo.deleteEvaluation(userId, id);
    } catch (error) {
      throw KsnActionException(
        _workspaceError(error, 'Unable to remove this evaluation.'),
      );
    }
    final current = state.valueOrNull ?? const <WorkspaceEvaluation>[];
    state = AsyncData(current.where((item) => item.id != id).toList());
  }
}

final workspaceEvaluationsProvider =
    AsyncNotifierProvider<
      WorkspaceEvaluationsNotifier,
      List<WorkspaceEvaluation>
    >(WorkspaceEvaluationsNotifier.new);

class WorkspaceChecklistsNotifier
    extends AsyncNotifier<List<WorkspaceChecklist>> {
  @override
  Future<List<WorkspaceChecklist>> build() async {
    final userId = ref.watch(authUserIdProvider);
    if (userId == null) return const [];
    final repo = ref.watch(workspaceRepositoryProvider);
    return repo.fetchChecklists(userId);
  }

  Future<void> refresh() async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null) {
      state = const AsyncData([]);
      return;
    }
    final repo = ref.read(workspaceRepositoryProvider);
    state = await AsyncValue.guard(() => repo.fetchChecklists(userId));
  }

  Future<WorkspaceChecklist> save({
    required String listingId,
    required Map<String, WorkspaceChecklistEntry> items,
  }) async {
    final userId = _requireUser(
      ref.read(authUserIdProvider),
      'Sign in to save verification checklists.',
    );
    final repo = ref.read(workspaceRepositoryProvider);
    final WorkspaceChecklist saved;
    try {
      saved = await repo.saveChecklist(
        userId: userId,
        listingId: listingId,
        items: items,
      );
    } catch (error) {
      throw KsnActionException(
        _workspaceError(error, 'Unable to save this checklist.'),
      );
    }
    final current = state.valueOrNull ?? const <WorkspaceChecklist>[];
    state = AsyncData([
      saved,
      ...current.where((item) => item.listing.id != listingId),
    ]);
    return saved;
  }
}

final workspaceChecklistsProvider =
    AsyncNotifierProvider<
      WorkspaceChecklistsNotifier,
      List<WorkspaceChecklist>
    >(WorkspaceChecklistsNotifier.new);

class WorkspaceVisitNotesNotifier
    extends AsyncNotifier<List<WorkspaceVisitNote>> {
  @override
  Future<List<WorkspaceVisitNote>> build() async {
    final userId = ref.watch(authUserIdProvider);
    if (userId == null) return const [];
    final repo = ref.watch(workspaceRepositoryProvider);
    return repo.fetchVisitNotes(userId);
  }

  Future<void> refresh() async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null) {
      state = const AsyncData([]);
      return;
    }
    final repo = ref.read(workspaceRepositoryProvider);
    state = await AsyncValue.guard(() => repo.fetchVisitNotes(userId));
  }

  Future<WorkspaceVisitNote> save(WorkspaceVisitNote note) async {
    final userId = _requireUser(
      ref.read(authUserIdProvider),
      'Sign in to save visit notes.',
    );
    final repo = ref.read(workspaceRepositoryProvider);
    final WorkspaceVisitNote saved;
    try {
      saved = await repo.saveVisitNote(userId: userId, note: note);
    } catch (error) {
      throw KsnActionException(
        _workspaceError(error, 'Unable to save your visit notes.'),
      );
    }
    final current = state.valueOrNull ?? const <WorkspaceVisitNote>[];
    state = AsyncData([
      saved,
      ...current.where((item) => item.id != saved.id && item.id != note.id),
    ]);
    return saved;
  }

  Future<void> delete(String id) async {
    final userId = _requireUser(
      ref.read(authUserIdProvider),
      'Sign in to update your visit notes.',
    );
    final repo = ref.read(workspaceRepositoryProvider);
    try {
      await repo.deleteVisitNote(userId, id);
    } catch (error) {
      throw KsnActionException(
        _workspaceError(error, 'Unable to remove these visit notes.'),
      );
    }
    final current = state.valueOrNull ?? const <WorkspaceVisitNote>[];
    state = AsyncData(current.where((item) => item.id != id).toList());
  }
}

final workspaceVisitNotesProvider =
    AsyncNotifierProvider<
      WorkspaceVisitNotesNotifier,
      List<WorkspaceVisitNote>
    >(WorkspaceVisitNotesNotifier.new);

class WorkspaceAffordabilityNotifier
    extends AsyncNotifier<List<WorkspaceAffordability>> {
  @override
  Future<List<WorkspaceAffordability>> build() async {
    final userId = ref.watch(authUserIdProvider);
    if (userId == null) return const [];
    final repo = ref.watch(workspaceRepositoryProvider);
    return repo.fetchAffordabilityPlans(userId);
  }

  Future<void> refresh() async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null) {
      state = const AsyncData([]);
      return;
    }
    final repo = ref.read(workspaceRepositoryProvider);
    state = await AsyncValue.guard(() => repo.fetchAffordabilityPlans(userId));
  }

  Future<WorkspaceAffordability> save(WorkspaceAffordability plan) async {
    final userId = _requireUser(
      ref.read(authUserIdProvider),
      'Sign in to save affordability plans.',
    );
    final repo = ref.read(workspaceRepositoryProvider);
    final WorkspaceAffordability saved;
    try {
      saved = await repo.saveAffordabilityPlan(userId: userId, plan: plan);
    } catch (error) {
      throw KsnActionException(
        _workspaceError(error, 'Unable to save your affordability plan.'),
      );
    }
    final current = state.valueOrNull ?? const <WorkspaceAffordability>[];
    state = AsyncData([
      saved,
      ...current.where((item) => item.listing.id != saved.listing.id),
    ]);
    return saved;
  }
}

final workspaceAffordabilityProvider =
    AsyncNotifierProvider<
      WorkspaceAffordabilityNotifier,
      List<WorkspaceAffordability>
    >(WorkspaceAffordabilityNotifier.new);

class WorkspacePreferencesNotifier
    extends AsyncNotifier<WorkspacePreferences?> {
  @override
  Future<WorkspacePreferences?> build() async {
    final userId = ref.watch(authUserIdProvider);
    if (userId == null) return null;
    final repo = ref.watch(workspaceRepositoryProvider);
    return repo.fetchPreferences(userId);
  }

  Future<void> refresh() async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null) {
      state = const AsyncData(null);
      return;
    }
    final repo = ref.read(workspaceRepositoryProvider);
    state = await AsyncValue.guard(() => repo.fetchPreferences(userId));
  }

  Future<WorkspacePreferences> save(WorkspacePreferences preferences) async {
    final userId = _requireUser(
      ref.read(authUserIdProvider),
      'Sign in to save your preferences.',
    );
    final repo = ref.read(workspaceRepositoryProvider);
    final WorkspacePreferences saved;
    try {
      saved = await repo.savePreferences(
        userId: userId,
        preferences: preferences,
      );
    } catch (error) {
      throw KsnActionException(
        _workspaceError(error, 'Unable to save your preferences.'),
      );
    }
    state = AsyncData(saved);
    return saved;
  }
}

final workspacePreferencesProvider =
    AsyncNotifierProvider<WorkspacePreferencesNotifier, WorkspacePreferences?>(
      WorkspacePreferencesNotifier.new,
    );

class WorkspaceQuestionsNotifier
    extends AsyncNotifier<List<WorkspaceQuestion>> {
  @override
  Future<List<WorkspaceQuestion>> build() async {
    final userId = ref.watch(authUserIdProvider);
    if (userId == null) return const [];
    final repo = ref.watch(workspaceRepositoryProvider);
    return repo.fetchQuestions(userId);
  }

  Future<void> refresh() async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null) {
      state = const AsyncData([]);
      return;
    }
    final repo = ref.read(workspaceRepositoryProvider);
    state = await AsyncValue.guard(() => repo.fetchQuestions(userId));
  }

  Future<WorkspaceQuestion> add({
    required String listingId,
    required String body,
  }) async {
    final userId = _requireUser(
      ref.read(authUserIdProvider),
      'Sign in to save questions for agents.',
    );
    final repo = ref.read(workspaceRepositoryProvider);
    final WorkspaceQuestion added;
    try {
      added = await repo.addQuestion(
        userId: userId,
        listingId: listingId,
        body: body,
      );
    } catch (error) {
      throw KsnActionException(
        _workspaceError(error, 'Unable to add this question.'),
      );
    }
    final current = state.valueOrNull ?? const <WorkspaceQuestion>[];
    state = AsyncData([added, ...current]);
    return added;
  }

  Future<WorkspaceQuestion> setStatus(
    String id,
    WorkspaceQuestionStatus status,
  ) async {
    final userId = _requireUser(
      ref.read(authUserIdProvider),
      'Sign in to update your questions.',
    );
    final repo = ref.read(workspaceRepositoryProvider);
    final WorkspaceQuestion updated;
    try {
      updated = await repo.updateQuestionStatus(
        userId: userId,
        id: id,
        status: status,
      );
    } catch (error) {
      throw KsnActionException(
        _workspaceError(error, 'Unable to update this question.'),
      );
    }
    final current = state.valueOrNull ?? const <WorkspaceQuestion>[];
    state = AsyncData([
      for (final item in current)
        if (item.id == id) updated else item,
    ]);
    return updated;
  }

  Future<void> delete(String id) async {
    final userId = _requireUser(
      ref.read(authUserIdProvider),
      'Sign in to update your questions.',
    );
    final repo = ref.read(workspaceRepositoryProvider);
    try {
      await repo.deleteQuestion(userId, id);
    } catch (error) {
      throw KsnActionException(
        _workspaceError(error, 'Unable to remove this question.'),
      );
    }
    final current = state.valueOrNull ?? const <WorkspaceQuestion>[];
    state = AsyncData(current.where((item) => item.id != id).toList());
  }
}

final workspaceQuestionsProvider =
    AsyncNotifierProvider<WorkspaceQuestionsNotifier, List<WorkspaceQuestion>>(
      WorkspaceQuestionsNotifier.new,
    );

class WorkspaceLocationNotesNotifier
    extends AsyncNotifier<List<WorkspaceLocationNote>> {
  @override
  Future<List<WorkspaceLocationNote>> build() async {
    final userId = ref.watch(authUserIdProvider);
    if (userId == null) return const [];
    final repo = ref.watch(workspaceRepositoryProvider);
    return repo.fetchLocationNotes(userId);
  }

  Future<void> refresh() async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null) {
      state = const AsyncData([]);
      return;
    }
    final repo = ref.read(workspaceRepositoryProvider);
    state = await AsyncValue.guard(() => repo.fetchLocationNotes(userId));
  }

  Future<WorkspaceLocationNote> save(WorkspaceLocationNote note) async {
    final userId = _requireUser(
      ref.read(authUserIdProvider),
      'Sign in to save location notes.',
    );
    final repo = ref.read(workspaceRepositoryProvider);
    final WorkspaceLocationNote saved;
    try {
      saved = await repo.saveLocationNote(userId: userId, note: note);
    } catch (error) {
      throw KsnActionException(
        _workspaceError(error, 'Unable to save location notes.'),
      );
    }
    final current = state.valueOrNull ?? const <WorkspaceLocationNote>[];
    state = AsyncData([
      saved,
      ...current.where((item) => item.listing.id != saved.listing.id),
    ]);
    return saved;
  }
}

final workspaceLocationNotesProvider =
    AsyncNotifierProvider<
      WorkspaceLocationNotesNotifier,
      List<WorkspaceLocationNote>
    >(WorkspaceLocationNotesNotifier.new);

class WorkspaceTasksNotifier extends AsyncNotifier<List<WorkspaceTask>> {
  @override
  Future<List<WorkspaceTask>> build() async {
    final userId = ref.watch(authUserIdProvider);
    if (userId == null) return const [];
    final repo = ref.watch(workspaceRepositoryProvider);
    return repo.fetchTasks(userId);
  }

  Future<void> refresh() async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null) {
      state = const AsyncData([]);
      return;
    }
    final repo = ref.read(workspaceRepositoryProvider);
    state = await AsyncValue.guard(() => repo.fetchTasks(userId));
  }

  Future<WorkspaceTask> add({
    required String title,
    String? listingId,
    DateTime? dueDate,
  }) async {
    final userId = _requireUser(
      ref.read(authUserIdProvider),
      'Sign in to save next steps.',
    );
    final repo = ref.read(workspaceRepositoryProvider);
    final WorkspaceTask added;
    try {
      added = await repo.addTask(
        userId: userId,
        title: title,
        listingId: listingId,
        dueDate: dueDate,
      );
    } catch (error) {
      throw KsnActionException(
        _workspaceError(error, 'Unable to add this task.'),
      );
    }
    final current = state.valueOrNull ?? const <WorkspaceTask>[];
    state = AsyncData([added, ...current]);
    return added;
  }

  Future<WorkspaceTask> setDone(String id, bool done) async {
    final userId = _requireUser(
      ref.read(authUserIdProvider),
      'Sign in to update your next steps.',
    );
    final repo = ref.read(workspaceRepositoryProvider);
    final WorkspaceTask updated;
    try {
      updated = await repo.setTaskDone(userId: userId, id: id, done: done);
    } catch (error) {
      throw KsnActionException(
        _workspaceError(error, 'Unable to update this task.'),
      );
    }
    final current = state.valueOrNull ?? const <WorkspaceTask>[];
    state = AsyncData([
      for (final item in current)
        if (item.id == id) updated else item,
    ]);
    return updated;
  }

  Future<void> delete(String id) async {
    final userId = _requireUser(
      ref.read(authUserIdProvider),
      'Sign in to update your next steps.',
    );
    final repo = ref.read(workspaceRepositoryProvider);
    try {
      await repo.deleteTask(userId, id);
    } catch (error) {
      throw KsnActionException(
        _workspaceError(error, 'Unable to remove this task.'),
      );
    }
    final current = state.valueOrNull ?? const <WorkspaceTask>[];
    state = AsyncData(current.where((item) => item.id != id).toList());
  }
}

final workspaceTasksProvider =
    AsyncNotifierProvider<WorkspaceTasksNotifier, List<WorkspaceTask>>(
      WorkspaceTasksNotifier.new,
    );
