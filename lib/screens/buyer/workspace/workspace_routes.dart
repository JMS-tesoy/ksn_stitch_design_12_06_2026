const kWorkspaceRoot = '/buyer/workspace';
const kWorkspaceEvaluations = '$kWorkspaceRoot/evaluations';
const kWorkspaceEvaluate = '$kWorkspaceRoot/evaluate';
const kWorkspaceBoard = '$kWorkspaceRoot/board';
const kWorkspaceCompare = '$kWorkspaceRoot/compare';
const kWorkspaceChecklist = '$kWorkspaceRoot/checklist';
const kWorkspaceVisitNotes = '$kWorkspaceRoot/visit-notes';
const kWorkspaceAffordability = '$kWorkspaceRoot/affordability';
const kWorkspacePreferences = '$kWorkspaceRoot/preferences';
const kWorkspaceQuestions = '$kWorkspaceRoot/questions';
const kWorkspaceLocation = '$kWorkspaceRoot/location';
const kWorkspaceNextSteps = '$kWorkspaceRoot/next-steps';

String workspaceEvaluationRoute(String id) => '$kWorkspaceEvaluations/$id';

String workspaceEditEvaluationRoute(String id) =>
    '$kWorkspaceEvaluations/$id/edit';

String workspaceListingToolRoute(String base, String? listingId) {
  final id = listingId?.trim() ?? '';
  if (id.isEmpty) return base;
  return Uri(path: base, queryParameters: {'listing': id}).toString();
}
