import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/repositories/repo_errors.dart';
import '../../../models/workspace.dart';
import '../../../router/navigation.dart';
import '../../../state/listings_providers.dart';
import '../../../state/workspace_providers.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/ksn_widgets.dart';
import 'workspace_routes.dart';
import 'workspace_tool_picker.dart';
import 'workspace_widgets.dart';

const _questionsTitle = 'Questions for the Agent';

class WorkspaceQuestionsScreen extends ConsumerWidget {
  const WorkspaceQuestionsScreen({super.key, this.listingId});

  final String? listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = listingId?.trim() ?? '';
    if (id.isEmpty) {
      return const WorkspaceToolListingPicker(
        title: _questionsTitle,
        subtitle: 'Personal organizer for questions to ask an agent',
        routeBase: kWorkspaceQuestions,
        message: 'Choose a property to organize your agent questions.',
      );
    }

    final async = ref.watch(workspaceQuestionsProvider);
    if (async.isLoading && !async.hasValue) {
      return KsnPage(
        title: _questionsTitle,
        subtitle: 'Personal organizer for your agent questions',
        onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
        child: const SizedBox(
          height: 320,
          child: KsnLoading(label: 'Loading questions…'),
        ),
      );
    }
    if (async.hasError && !async.hasValue) {
      return KsnPage(
        title: _questionsTitle,
        subtitle: 'Personal organizer for your agent questions',
        onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
        child: SizedBox(
          height: 320,
          child: KsnErrorView(
            message: repositoryErrorMessage(
              async.error,
              'Unable to load your questions. Check your connection and try again.',
            ),
            onRetry: () =>
                ref.read(workspaceQuestionsProvider.notifier).refresh(),
          ),
        ),
      );
    }

    final questions = async.valueOrNull ?? const <WorkspaceQuestion>[];
    WorkspaceListingRef? saved;
    for (final question in questions) {
      if (question.listing.id == id) {
        saved = question.listing;
        break;
      }
    }
    final listingsAsync = ref.watch(listingsProvider);
    final listing = workspaceResolveListing(ref, id, saved: saved);
    if (listing == null) {
      if (listingsAsync.isLoading && !listingsAsync.hasValue) {
        return KsnPage(
          title: _questionsTitle,
          subtitle: 'Personal organizer for your agent questions',
          onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
          child: const SizedBox(
            height: 320,
            child: KsnLoading(label: 'Loading property…'),
          ),
        );
      }
      if (listingsAsync.hasError && !listingsAsync.hasValue) {
        return KsnPage(
          title: _questionsTitle,
          subtitle: 'Personal organizer for your agent questions',
          onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
          child: SizedBox(
            height: 320,
            child: KsnErrorView(
              message: repositoryErrorMessage(
                listingsAsync.error,
                'Unable to load this property. Check your connection and try again.',
              ),
              onRetry: () => ref.read(listingsProvider.notifier).refresh(),
            ),
          ),
        );
      }
      return WorkspaceMissingView(
        title: _questionsTitle,
        message:
            'This property is not available in your active catalog right now.',
        backLabel: 'Open Property Workspace',
        backIcon: Icons.workspace_premium_outlined,
        onBack: () => context.go(kWorkspaceRoot),
      );
    }

    return _QuestionsBody(key: ValueKey('questions-$id'), listing: listing);
  }
}

class _QuestionsBody extends ConsumerStatefulWidget {
  const _QuestionsBody({super.key, required this.listing});

  final WorkspaceListingRef listing;

  @override
  ConsumerState<_QuestionsBody> createState() => _QuestionsBodyState();
}

class _QuestionsBodyState extends ConsumerState<_QuestionsBody> {
  final _question = TextEditingController();
  bool _adding = false;
  String? _addError;

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  Future<void> _refresh() => Future.wait([
    ref.read(workspaceQuestionsProvider.notifier).refresh(),
    ref.read(listingsProvider.notifier).refresh(),
  ]);

  Future<void> _add() async {
    final body = _question.text.trim();
    if (body.isEmpty) {
      setState(() => _addError = 'Enter a question before adding.');
      return;
    }
    setState(() {
      _adding = true;
      _addError = null;
    });
    try {
      await ref
          .read(workspaceQuestionsProvider.notifier)
          .add(listingId: widget.listing.id, body: body);
      if (!mounted) return;
      _question.clear();
      setState(() => _adding = false);
      showKsnToast(context, 'Question added');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _adding = false;
        _addError = error is KsnActionException
            ? error.message
            : repositoryErrorMessage(
                error,
                'Unable to add this question. Please try again.',
              );
      });
    }
  }

  Future<void> _setStatus(
    WorkspaceQuestion question,
    WorkspaceQuestionStatus status,
  ) async {
    if (question.status == status) return;
    try {
      await ref
          .read(workspaceQuestionsProvider.notifier)
          .setStatus(question.id, status);
      if (!mounted) return;
      showKsnToast(
        context,
        status == WorkspaceQuestionStatus.answered
            ? 'Marked as Answered'
            : 'Question status updated.',
      );
    } catch (error) {
      if (!mounted) return;
      showKsnToast(
        context,
        error is KsnActionException
            ? error.message
            : repositoryErrorMessage(error, 'Unable to update this question.'),
      );
    }
  }

  Future<void> _openStatus(WorkspaceQuestion question) async {
    final status = await showKsnSheet<WorkspaceQuestionStatus>(
      context,
      (sheetContext) => _QuestionStatusSheet(
        question: question,
        onPick: (value) => Navigator.pop(sheetContext, value),
      ),
    );
    if (status == null || !mounted) return;
    await _setStatus(question, status);
  }

  Future<void> _delete(WorkspaceQuestion question) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove this question?'),
        content: const Text(
          'This question will be removed from your personal organizer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const ValueKey('question-delete-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove Question'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(workspaceQuestionsProvider.notifier).delete(question.id);
      if (!mounted) return;
      showKsnToast(context, 'Question removed.');
    } catch (error) {
      if (!mounted) return;
      showKsnToast(
        context,
        error is KsnActionException
            ? error.message
            : repositoryErrorMessage(error, 'Unable to remove this question.'),
      );
    }
  }

  Future<void> _copy(List<WorkspaceQuestion> questions) async {
    if (questions.isEmpty) {
      showKsnToast(context, 'No questions to copy yet.');
      return;
    }
    final lines = [
      for (var i = 0; i < questions.length; i++)
        '${i + 1}. ${questions[i].body.trim()}',
    ];
    await Clipboard.setData(ClipboardData(text: lines.join('\n')));
    if (!mounted) return;
    showKsnToast(
      context,
      'Copied ${questions.length} ${questions.length == 1 ? 'question' : 'questions'} to clipboard',
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(workspaceQuestionsProvider);
    final all = async.valueOrNull ?? const <WorkspaceQuestion>[];
    final questions = [
      for (final question in all)
        if (question.listing.id == widget.listing.id) question,
    ];

    return KsnPage(
      title: _questionsTitle,
      subtitle: 'Personal organizer for ${widget.listing.titleOrFallback}',
      onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
      onRefresh: _refresh,
      trailing: KsnChip(
        'Copy Questions',
        key: const ValueKey('questions-copy'),
        icon: Icons.content_copy,
        compact: true,
        onTap: () => _copy(questions),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WorkspaceListingSummaryCard(listing: widget.listing),
          const SizedBox(height: KsnSpace.md),
          KsnCard(
            padding: const EdgeInsets.all(12),
            color: KsnColors.surfaceLow,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: KsnTextField(
                        key: const ValueKey('question-new-input'),
                        hint: 'Add a question for the agent...',
                        controller: _question,
                        onChanged: (_) {
                          if (_addError != null) {
                            setState(() => _addError = null);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    KsnButton(
                      key: const ValueKey('question-add'),
                      label: _adding ? 'Adding…' : 'Add Question',
                      height: 48,
                      expand: false,
                      onPressed: _adding ? null : _add,
                    ),
                  ],
                ),
                if (_addError != null) ...[
                  const SizedBox(height: KsnSpace.sm),
                  KsnNotice(message: _addError!, tone: KsnNoticeTone.error),
                ],
              ],
            ),
          ),
          const SizedBox(height: KsnSpace.lg),
          if (questions.isEmpty)
            KsnCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Icon(
                    Icons.help_outline,
                    size: 36,
                    color: KsnColors.outline,
                  ),
                  const SizedBox(height: KsnSpace.md),
                  Text('No questions saved yet', style: KsnText.titleMd),
                  const SizedBox(height: KsnSpace.xs),
                  Text(
                    'Add a question to keep track of what to ask the agent.',
                    style: KsnText.bodyMd.variant,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else
            for (var i = 0; i < questions.length; i++) ...[
              if (i > 0) const SizedBox(height: KsnSpace.md),
              _QuestionCard(
                key: ValueKey('question-card-${questions[i].id}'),
                question: questions[i],
                onStatus: () => _openStatus(questions[i]),
                onAnswer: () =>
                    _setStatus(questions[i], WorkspaceQuestionStatus.answered),
                onDelete: () => _delete(questions[i]),
              ),
            ],
        ],
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    super.key,
    required this.question,
    required this.onStatus,
    required this.onAnswer,
    required this.onDelete,
  });

  final WorkspaceQuestion question;
  final VoidCallback onStatus, onAnswer, onDelete;

  @override
  Widget build(BuildContext context) => KsnCard(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(question.body.trim(), style: KsnText.bodyLg)),
            const SizedBox(width: 8),
            questionStatusPill(
              question.status,
              key: ValueKey('question-pill-${question.id}'),
            ),
          ],
        ),
        const SizedBox(height: KsnSpace.md),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            KsnChip(
              'Status: ${question.status.label}',
              key: ValueKey('question-status-${question.id}'),
              icon: Icons.expand_more,
              compact: true,
              onTap: onStatus,
            ),
            if (question.status != WorkspaceQuestionStatus.answered)
              KsnChip(
                'Mark as Answered',
                key: ValueKey('question-answer-${question.id}'),
                icon: Icons.check,
                compact: true,
                onTap: onAnswer,
              ),
            KsnIconButton(
              Icons.delete_outline,
              key: ValueKey('question-delete-${question.id}'),
              size: 32,
              color: KsnColors.onSurfaceVariant,
              onTap: onDelete,
            ),
          ],
        ),
      ],
    ),
  );
}

Widget questionStatusPill(WorkspaceQuestionStatus status, {Key? key}) =>
    switch (status) {
      WorkspaceQuestionStatus.answered => KsnPill(status.label, key: key),
      WorkspaceQuestionStatus.asked => KsnPill.sand(status.label, key: key),
      WorkspaceQuestionStatus.needsFollowUp => KsnPill.error(
        status.label,
        key: key,
      ),
      WorkspaceQuestionStatus.toAsk => KsnPill(
        status.label,
        key: key,
        bg: KsnColors.surfaceContainer,
        fg: KsnColors.onSurfaceVariant,
      ),
    };

class _QuestionStatusSheet extends StatelessWidget {
  const _QuestionStatusSheet({required this.question, required this.onPick});

  final WorkspaceQuestion question;
  final ValueChanged<WorkspaceQuestionStatus> onPick;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const KsnSheetHandle(),
          Text('Update Question Status', style: KsnText.headlineSm),
          const SizedBox(height: 4),
          Text(
            question.body.trim(),
            style: KsnText.bodyMd.variant,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: KsnSpace.md),
          for (var i = 0; i < WorkspaceQuestionStatus.values.length; i++) ...[
            if (i > 0) const SizedBox(height: KsnSpace.sm),
            KsnCard(
              key: ValueKey(
                'question-status-option-${WorkspaceQuestionStatus.values[i].value}',
              ),
              padding: const EdgeInsets.all(12),
              onTap: () => onPick(WorkspaceQuestionStatus.values[i]),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      WorkspaceQuestionStatus.values[i].label,
                      style: KsnText.titleMd,
                    ),
                  ),
                  if (question.status == WorkspaceQuestionStatus.values[i])
                    const Icon(
                      Icons.check_circle,
                      size: 20,
                      color: KsnColors.primary,
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: KsnSpace.md),
          KsnButton(
            label: 'Cancel',
            style: KsnButtonStyle.outlined,
            height: 44,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    ),
  );
}
