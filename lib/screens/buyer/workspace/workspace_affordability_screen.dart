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

const _affordabilityTitle = 'Property Affordability';
const _affordabilitySubtitle = 'Personal purchase budget & expense planner';
const _affordabilityDisclaimer =
    'Figures are estimates for planning purposes. Actual costs may vary.';

String _signedPhp(int value) => value < 0 ? '-${php(value.abs())}' : php(value);

class WorkspaceAffordabilityScreen extends ConsumerWidget {
  const WorkspaceAffordabilityScreen({super.key, this.listingId});

  final String? listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = listingId?.trim() ?? '';
    if (id.isEmpty) {
      return const WorkspaceToolListingPicker(
        title: _affordabilityTitle,
        subtitle: _affordabilitySubtitle,
        routeBase: kWorkspaceAffordability,
        message: 'Choose a property to plan your purchase budget.',
      );
    }

    final async = ref.watch(workspaceAffordabilityProvider);
    if (async.isLoading && !async.hasValue) {
      return KsnPage(
        title: _affordabilityTitle,
        subtitle: _affordabilitySubtitle,
        onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
        child: const SizedBox(
          height: 320,
          child: KsnLoading(label: 'Loading affordability planner…'),
        ),
      );
    }
    if (async.hasError && !async.hasValue) {
      return KsnPage(
        title: _affordabilityTitle,
        subtitle: _affordabilitySubtitle,
        onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
        child: SizedBox(
          height: 320,
          child: KsnErrorView(
            message: repositoryErrorMessage(
              async.error,
              'Unable to load your affordability plan. Check your connection and try again.',
            ),
            onRetry: () =>
                ref.read(workspaceAffordabilityProvider.notifier).refresh(),
          ),
        ),
      );
    }

    final plans = async.valueOrNull ?? const <WorkspaceAffordability>[];
    WorkspaceAffordability? existing;
    for (final plan in plans) {
      if (plan.listing.id == id) {
        existing = plan;
        break;
      }
    }
    final listingsAsync = ref.watch(listingsProvider);
    final listing = workspaceResolveListing(ref, id, saved: existing?.listing);
    if (listing == null) {
      if (listingsAsync.isLoading && !listingsAsync.hasValue) {
        return KsnPage(
          title: _affordabilityTitle,
          subtitle: _affordabilitySubtitle,
          onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
          child: const SizedBox(
            height: 320,
            child: KsnLoading(label: 'Loading property…'),
          ),
        );
      }
      if (listingsAsync.hasError && !listingsAsync.hasValue) {
        return KsnPage(
          title: _affordabilityTitle,
          subtitle: _affordabilitySubtitle,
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
        title: _affordabilityTitle,
        message:
            'This property is not available in your active catalog right now.',
        backLabel: 'Open Property Workspace',
        backIcon: Icons.workspace_premium_outlined,
        onBack: () => context.go(kWorkspaceRoot),
      );
    }

    return _AffordabilityBody(
      key: ValueKey('affordability-$id'),
      listing: listing,
      existing: existing,
    );
  }
}

class _AffordabilityBody extends ConsumerStatefulWidget {
  const _AffordabilityBody({
    super.key,
    required this.listing,
    required this.existing,
  });

  final WorkspaceListingRef listing;
  final WorkspaceAffordability? existing;

  @override
  ConsumerState<_AffordabilityBody> createState() => _AffordabilityBodyState();
}

class _AffordabilityBodyState extends ConsumerState<_AffordabilityBody> {
  late final TextEditingController _asking, _budget, _transfer, _legal, _survey;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final initialAsking = existing != null
        ? existing.askingPrice
        : widget.listing.pricePhp;
    _asking = TextEditingController(
      text: initialAsking > 0 ? '$initialAsking' : '',
    );
    _budget = TextEditingController(
      text: existing == null ? '' : '${existing.availableBudget}',
    );
    _transfer = TextEditingController(
      text: '${existing?.transferCost ?? kDefaultTransferCost}',
    );
    _legal = TextEditingController(
      text: '${existing?.legalCost ?? kDefaultLegalCost}',
    );
    _survey = TextEditingController(
      text: '${existing?.surveyCost ?? kDefaultSurveyCost}',
    );
  }

  @override
  void dispose() {
    _asking.dispose();
    _budget.dispose();
    _transfer.dispose();
    _legal.dispose();
    _survey.dispose();
    super.dispose();
  }

  int _parse(TextEditingController controller) =>
      int.tryParse(controller.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  WorkspaceAffordability get _plan => WorkspaceAffordability(
    listing: widget.listing,
    askingPrice: _parse(_asking),
    availableBudget: _parse(_budget),
    transferCost: _parse(_transfer),
    legalCost: _parse(_legal),
    surveyCost: _parse(_survey),
  );

  void _changed(String _) {
    setState(() => _error = null);
  }

  Future<void> _refresh() => Future.wait([
    ref.read(workspaceAffordabilityProvider.notifier).refresh(),
    ref.read(listingsProvider.notifier).refresh(),
  ]);

  Future<void> _save() async {
    final plan = _plan;
    if (plan.askingPrice <= 0) {
      setState(() => _error = 'Enter the property asking price before saving.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(workspaceAffordabilityProvider.notifier).save(plan);
      if (!mounted) return;
      setState(() => _saving = false);
      showKsnToast(context, 'Affordability plan saved.');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error is KsnActionException
            ? error.message
            : repositoryErrorMessage(
                error,
                'Unable to save your affordability plan. Please try again.',
              );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    final total = plan.totalPurchaseCost;
    final expenses = plan.totalAdditionalExpenses;
    final remaining = plan.remainingBudget;
    final denominator = [
      plan.availableBudget,
      total,
      1,
    ].reduce((a, b) => a > b ? a : b);

    return KsnPage(
      title: _affordabilityTitle,
      subtitle: _affordabilitySubtitle,
      onBack: () => ksnPop(context, fallback: kWorkspaceRoot),
      onRefresh: _refresh,
      bottom: KsnButton(
        key: const ValueKey('affordability-save'),
        label: 'Save Affordability Plan',
        icon: Icons.save_outlined,
        onPressed: _saving ? null : _save,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WorkspaceListingSummaryCard(listing: widget.listing),
          const SizedBox(height: KsnSpace.md),
          KsnCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Estimated Total Purchase Cost',
                  style: KsnText.labelMd.variant,
                ),
                const SizedBox(height: 4),
                Text(
                  php(total),
                  key: const ValueKey('affordability-total'),
                  style: KsnText.headlineMd.colored(KsnColors.primary).tabular,
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(KsnRadius.full),
                  child: SizedBox(
                    height: 10,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth;
                        double segment(int value) =>
                            (width * (value / denominator).clamp(0.0, 1.0))
                                .toDouble();
                        return Row(
                          children: [
                            if (plan.askingPrice > 0)
                              Container(
                                width: segment(plan.askingPrice),
                                color: KsnColors.primary,
                              ),
                            if (expenses > 0)
                              Container(
                                width: segment(expenses),
                                color: KsnColors.secondary,
                              ),
                            if (remaining > 0)
                              Container(
                                width: segment(remaining),
                                color: KsnColors.primaryContainer,
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _AmountRow(label: 'Asking Price', value: php(plan.askingPrice)),
                const SizedBox(height: 6),
                _AmountRow(label: 'Additional Expenses', value: php(expenses)),
                const SizedBox(height: 10),
                const KsnDivider(),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Available Budget',
                            style: KsnText.labelSm.variant,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            php(plan.availableBudget),
                            key: const ValueKey('affordability-budget-display'),
                            style: KsnText.titleMd.tabular,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Estimated Remaining Budget',
                            style: KsnText.labelSm.variant,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _signedPhp(remaining),
                            key: const ValueKey('affordability-remaining'),
                            style: KsnText.titleMd
                                .colored(
                                  remaining < 0
                                      ? KsnColors.error
                                      : KsnColors.primary,
                                )
                                .tabular,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: KsnSpace.lg),
          Text('Budget & Estimated Expenses', style: KsnText.headlineSm),
          const SizedBox(height: KsnSpace.md),
          KsnTextField(
            key: const ValueKey('affordability-asking'),
            label: 'Property Asking Price (₱)',
            hint: '0',
            controller: _asking,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: _changed,
          ),
          const SizedBox(height: KsnSpace.md),
          KsnTextField(
            key: const ValueKey('affordability-budget'),
            label: 'Your Available Budget (₱)',
            hint: '0',
            controller: _budget,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: _changed,
          ),
          const SizedBox(height: KsnSpace.lg),
          Text('Estimated Additional Expenses', style: KsnText.titleMd),
          const SizedBox(height: KsnSpace.md),
          KsnTextField(
            key: const ValueKey('affordability-transfer'),
            label: 'Transfer & Registration Est.',
            hint: '0',
            controller: _transfer,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: _changed,
          ),
          const SizedBox(height: KsnSpace.md),
          KsnTextField(
            key: const ValueKey('affordability-legal'),
            label: 'Legal & Notarial Buffer',
            hint: '0',
            controller: _legal,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: _changed,
          ),
          const SizedBox(height: KsnSpace.md),
          KsnTextField(
            key: const ValueKey('affordability-survey'),
            label: 'Survey & Inspection Est.',
            hint: '0',
            controller: _survey,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: _changed,
          ),
          const SizedBox(height: KsnSpace.md),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Total Additional Expenses',
                  style: KsnText.labelMd.variant,
                ),
              ),
              Text(
                php(expenses),
                key: const ValueKey('affordability-expenses'),
                style: KsnText.titleMd.tabular,
              ),
            ],
          ),
          const SizedBox(height: KsnSpace.lg),
          const KsnNotice(message: _affordabilityDisclaimer),
          if (_error != null) ...[
            const SizedBox(height: KsnSpace.md),
            KsnNotice(message: _error!, tone: KsnNoticeTone.error),
          ],
          const SizedBox(height: KsnSpace.md),
          KsnButton(
            key: const ValueKey('affordability-loan-calc'),
            label: 'Open Monthly Loan Calculator',
            style: KsnButtonStyle.outlined,
            icon: Icons.calculate_outlined,
            onPressed: () =>
                context.push('/loan-calculator?lot=${widget.listing.id}'),
          ),
        ],
      ),
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({required this.label, required this.value});

  final String label, value;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(label, style: KsnText.labelMd.variant)),
      Text(value, style: KsnText.labelMd.tabular),
    ],
  );
}
