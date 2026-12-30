import 'package:supabase/supabase.dart';

import '../../models/workspace.dart';

class WorkspaceRepository {
  WorkspaceRepository(this.client);
  final SupabaseClient? client;

  static const _listingSelect =
      '*, listings(id, slug, title, barangay, city, province, price, area_sqm, images)';

  SupabaseClient _requireClient() {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    return c;
  }

  Map<String, dynamic> _row(Object? raw) =>
      Map<String, dynamic>.from(raw as Map);

  Future<List<WorkspaceEvaluation>> fetchEvaluations(String userId) async {
    final c = client;
    if (c == null) return const [];
    final rows = await c
        .from('workspace_evaluations')
        .select(_listingSelect)
        .eq('user_id', userId)
        .order('updated_at', ascending: false);
    return (rows as List)
        .map((row) => WorkspaceEvaluation.fromRow(_row(row)))
        .toList();
  }

  Future<WorkspaceEvaluation> saveEvaluation({
    required String userId,
    required String listingId,
    required EvaluationClassification classification,
    required String remarks,
  }) async {
    final c = _requireClient();
    final row = await c
        .from('workspace_evaluations')
        .upsert({
          'user_id': userId,
          'listing_id': listingId,
          'classification': classification.value,
          'remarks': remarks.trim(),
        }, onConflict: 'user_id,listing_id')
        .select(_listingSelect)
        .single();
    return WorkspaceEvaluation.fromRow(_row(row));
  }

  Future<void> deleteEvaluation(String userId, String id) async {
    final c = _requireClient();
    await c
        .from('workspace_evaluations')
        .delete()
        .eq('user_id', userId)
        .eq('id', id);
  }

  Future<List<WorkspaceChecklist>> fetchChecklists(String userId) async {
    final c = client;
    if (c == null) return const [];
    final rows = await c
        .from('workspace_checklists')
        .select(_listingSelect)
        .eq('user_id', userId)
        .order('updated_at', ascending: false);
    return (rows as List)
        .map((row) => WorkspaceChecklist.fromRow(_row(row)))
        .toList();
  }

  Future<WorkspaceChecklist> saveChecklist({
    required String userId,
    required String listingId,
    required Map<String, WorkspaceChecklistEntry> items,
  }) async {
    final c = _requireClient();
    final row = await c
        .from('workspace_checklists')
        .upsert({
          'user_id': userId,
          'listing_id': listingId,
          'items': {
            for (final entry in items.entries) entry.key: entry.value.toJson(),
          },
        }, onConflict: 'user_id,listing_id')
        .select(_listingSelect)
        .single();
    return WorkspaceChecklist.fromRow(_row(row));
  }

  Future<List<WorkspaceVisitNote>> fetchVisitNotes(String userId) async {
    final c = client;
    if (c == null) return const [];
    final rows = await c
        .from('workspace_visit_notes')
        .select(_listingSelect)
        .eq('user_id', userId)
        .order('updated_at', ascending: false);
    return (rows as List)
        .map((row) => WorkspaceVisitNote.fromRow(_row(row)))
        .toList();
  }

  Future<WorkspaceVisitNote> saveVisitNote({
    required String userId,
    required WorkspaceVisitNote note,
  }) async {
    final c = _requireClient();
    final values = note.toUpsert(userId);
    final query = note.id.isEmpty
        ? c.from('workspace_visit_notes').insert(values)
        : c
              .from('workspace_visit_notes')
              .update(values)
              .eq('id', note.id)
              .eq('user_id', userId);
    final row = await query.select(_listingSelect).single();
    return WorkspaceVisitNote.fromRow(_row(row));
  }

  Future<void> deleteVisitNote(String userId, String id) async {
    final c = _requireClient();
    await c
        .from('workspace_visit_notes')
        .delete()
        .eq('user_id', userId)
        .eq('id', id);
  }

  Future<List<WorkspaceAffordability>> fetchAffordabilityPlans(
    String userId,
  ) async {
    final c = client;
    if (c == null) return const [];
    final rows = await c
        .from('workspace_affordability')
        .select(_listingSelect)
        .eq('user_id', userId)
        .order('updated_at', ascending: false);
    return (rows as List)
        .map((row) => WorkspaceAffordability.fromRow(_row(row)))
        .toList();
  }

  Future<WorkspaceAffordability> saveAffordabilityPlan({
    required String userId,
    required WorkspaceAffordability plan,
  }) async {
    final c = _requireClient();
    final row = await c
        .from('workspace_affordability')
        .upsert(plan.toUpsert(userId), onConflict: 'user_id,listing_id')
        .select(_listingSelect)
        .single();
    return WorkspaceAffordability.fromRow(_row(row));
  }

  Future<WorkspacePreferences?> fetchPreferences(String userId) async {
    final c = client;
    if (c == null) return null;
    final row = await c
        .from('workspace_preferences')
        .select('*')
        .eq('user_id', userId)
        .maybeSingle();
    if (row == null) return null;
    return WorkspacePreferences.fromRow(_row(row));
  }

  Future<WorkspacePreferences> savePreferences({
    required String userId,
    required WorkspacePreferences preferences,
  }) async {
    final c = _requireClient();
    final row = await c
        .from('workspace_preferences')
        .upsert(preferences.toUpsert(userId), onConflict: 'user_id')
        .select('*')
        .single();
    return WorkspacePreferences.fromRow(_row(row));
  }

  Future<List<WorkspaceQuestion>> fetchQuestions(String userId) async {
    final c = client;
    if (c == null) return const [];
    final rows = await c
        .from('workspace_questions')
        .select(_listingSelect)
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    return (rows as List)
        .map((row) => WorkspaceQuestion.fromRow(_row(row)))
        .toList();
  }

  Future<WorkspaceQuestion> addQuestion({
    required String userId,
    required String listingId,
    required String body,
  }) async {
    final c = _requireClient();
    final row = await c
        .from('workspace_questions')
        .insert({
          'user_id': userId,
          'listing_id': listingId,
          'body': body.trim(),
          'status': WorkspaceQuestionStatus.toAsk.value,
        })
        .select(_listingSelect)
        .single();
    return WorkspaceQuestion.fromRow(_row(row));
  }

  Future<WorkspaceQuestion> updateQuestionStatus({
    required String userId,
    required String id,
    required WorkspaceQuestionStatus status,
  }) async {
    final c = _requireClient();
    final row = await c
        .from('workspace_questions')
        .update({'status': status.value})
        .eq('user_id', userId)
        .eq('id', id)
        .select(_listingSelect)
        .single();
    return WorkspaceQuestion.fromRow(_row(row));
  }

  Future<void> deleteQuestion(String userId, String id) async {
    final c = _requireClient();
    await c
        .from('workspace_questions')
        .delete()
        .eq('user_id', userId)
        .eq('id', id);
  }

  Future<List<WorkspaceLocationNote>> fetchLocationNotes(String userId) async {
    final c = client;
    if (c == null) return const [];
    final rows = await c
        .from('workspace_location_notes')
        .select(_listingSelect)
        .eq('user_id', userId)
        .order('updated_at', ascending: false);
    return (rows as List)
        .map((row) => WorkspaceLocationNote.fromRow(_row(row)))
        .toList();
  }

  Future<WorkspaceLocationNote> saveLocationNote({
    required String userId,
    required WorkspaceLocationNote note,
  }) async {
    final c = _requireClient();
    final row = await c
        .from('workspace_location_notes')
        .upsert({
          'user_id': userId,
          'listing_id': note.listing.id,
          'assessments': {
            for (final entry in note.assessments.entries)
              entry.key: entry.value.toJson(),
          },
          'private_note': note.privateNote.trim(),
        }, onConflict: 'user_id,listing_id')
        .select(_listingSelect)
        .single();
    return WorkspaceLocationNote.fromRow(_row(row));
  }

  Future<List<WorkspaceTask>> fetchTasks(String userId) async {
    final c = client;
    if (c == null) return const [];
    final rows = await c
        .from('workspace_tasks')
        .select(_listingSelect)
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    return (rows as List)
        .map((row) => WorkspaceTask.fromRow(_row(row)))
        .toList();
  }

  Future<WorkspaceTask> addTask({
    required String userId,
    required String title,
    String? listingId,
    DateTime? dueDate,
  }) async {
    final c = _requireClient();
    final dateKey = workspaceDateKey(dueDate);
    final row = await c
        .from('workspace_tasks')
        .insert({
          'user_id': userId,
          'listing_id': listingId == null || listingId.isEmpty
              ? null
              : listingId,
          'title': title.trim(),
          'due_date': dateKey.isEmpty ? null : dateKey,
          'done': false,
        })
        .select(_listingSelect)
        .single();
    return WorkspaceTask.fromRow(_row(row));
  }

  Future<WorkspaceTask> setTaskDone({
    required String userId,
    required String id,
    required bool done,
  }) async {
    final c = _requireClient();
    final row = await c
        .from('workspace_tasks')
        .update({'done': done})
        .eq('user_id', userId)
        .eq('id', id)
        .select(_listingSelect)
        .single();
    return WorkspaceTask.fromRow(_row(row));
  }

  Future<void> deleteTask(String userId, String id) async {
    final c = _requireClient();
    await c.from('workspace_tasks').delete().eq('user_id', userId).eq('id', id);
  }
}
