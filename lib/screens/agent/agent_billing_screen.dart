import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/schedule.dart';
import '../../models/agent_services.dart';
import '../../router/navigation.dart';
import '../../state/agent_listings_providers.dart';
import '../../state/agent_services_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';
import 'agent_common.dart';

IconData _methodIcon(String kind) => switch (kind) {
  'gcash' => Icons.smartphone_outlined,
  'bank' => Icons.account_balance_outlined,
  _ => Icons.credit_card_outlined,
};

class AgentBillingScreen extends ConsumerStatefulWidget {
  const AgentBillingScreen({super.key});

  @override
  ConsumerState<AgentBillingScreen> createState() => _AgentBillingScreenState();
}

class _AgentBillingScreenState extends ConsumerState<AgentBillingScreen> {
  bool _cycleBusy = false;

  Future<void> _changeCycle(String next) async {
    final services =
        ref.read(agentServicesProvider).valueOrNull ??
        AgentServicesState.initial();
    if (next == services.cycle || _cycleBusy) return;
    setState(() => _cycleBusy = true);
    try {
      await ref.read(agentServicesProvider.notifier).changeCycle(next);
      if (!mounted) return;
      showKsnToast(
        context,
        next == 'annual'
            ? 'Billing switched to annual.'
            : 'Billing switched to monthly.',
      );
    } catch (error) {
      if (mounted) showKsnToast(context, agentActionError(error));
    } finally {
      if (mounted) setState(() => _cycleBusy = false);
    }
  }

  void _confirmPlan(BillingPlan target, String cycle, int liveCount) {
    final current =
        ref.read(agentServicesProvider).valueOrNull?.plan ??
        planById('pro');
    final warning = !target.allowsLiveCount(liveCount)
        ? KsnNotice(
            message:
                'You have $liveCount live listings right now; ${target.name} includes ${target.listingLimitLabel.toLowerCase()}. Pause extra listings before switching.',
            icon: Icons.info_outline,
          )
        : null;
    showAgentActionDialog(
      context,
      eyebrow: 'Change plan',
      title: 'Switch to ${target.name}?',
      body:
          '${php(planPrice(target, cycle))} per ${cycle == 'annual' ? 'year' : 'month'} · ${target.isUnlimited ? 'unlimited live listings' : 'up to ${target.listingLimit} live listings'}. Plan changes are saved to your account.',
      cancelLabel: 'Keep ${current.name}',
      confirmLabel: 'Switch plan',
      busyLabel: 'Switching...',
      confirmIcon: Icons.check_circle_outline,
      notice: warning,
      onConfirm: () async {
        await ref
            .read(agentServicesProvider.notifier)
            .changePlan(target.id, cycle: cycle);
        if (mounted) {
          showKsnToast(context, '${target.name} plan is now active.');
        }
      },
    );
  }

  Future<void> _submitReference(AgentBillingInvoice invoice) async {
    final updating = invoice.awaitingVerification;
    final submitted = await showPaymentReferenceSheet(
      context,
      eyebrow: updating ? 'Update payment reference' : 'Submit payment reference',
      title: '${invoice.id} · ${php(invoice.amount)}',
      summary:
          '${invoice.description} · issued ${formatShortDate(invoice.issuedAt)}.',
      instructions:
          'Pay ${php(invoice.amount)} through your chosen KSN payment channel, then enter the transaction reference below. A KSN admin checks the reference before this invoice is marked paid.',
      confirmLabel: updating ? 'Update reference' : 'Submit reference',
      initialReference: invoice.paymentReference,
      onSubmit: (reference) async {
        await ref
            .read(agentServicesProvider.notifier)
            .submitInvoicePayment(invoice.id, reference);
      },
    );
    if (submitted && mounted) {
      showKsnToast(
        context,
        'Payment reference submitted. A KSN admin will confirm it.',
      );
    }
  }

  Future<void> _openPaymentSheet(SavedPaymentMethod? method) async {
    final saved = await showKsnSheet<SavedPaymentMethod>(
      context,
      (_) => _PaymentMethodSheet(
        initialKind: method?.kind ?? 'gcash',
        title: method == null ? 'Add payment method' : 'Update payment method',
      ),
    );
    if (saved != null && mounted) {
      showKsnToast(context, '${saved.label} saved as a payment method reminder.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final servicesAsync = ref.watch(agentServicesProvider);
    final services =
        servicesAsync.valueOrNull ?? AgentServicesState.initial();
    final liveCount = ref.watch(liveAgentListingsCountProvider);
    final plan = services.plan;
    final cycle = services.cycle;
    final awaitingInvoices = [
      for (final invoice in services.invoices)
        if (invoice.awaitingVerification) invoice,
    ];
    final dueInvoices = [
      for (final invoice in services.invoices)
        if (!invoice.isPaid && !invoice.awaitingVerification) invoice,
    ];
    final amountDue = dueInvoices.fold<int>(
      0,
      (sum, invoice) => sum + invoice.amount,
    );
    final amountAwaiting = awaitingInvoices.fold<int>(
      0,
      (sum, invoice) => sum + invoice.amount,
    );
    final remainingSlots = plan.isUnlimited
        ? null
        : plan.listingLimit - liveCount;
    final paymentMethod = services.paymentMethod;

    return KsnPage(
      title: 'Billing',
      subtitle: 'Agent workspace',
      onBack: () => ksnPop(context, fallback: '/agent/dashboard'),
      onRefresh: () => ref.read(agentServicesProvider.notifier).refresh(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'AGENT WORKSPACE · BILLING',
            style: KsnText.labelSm.variant.weight(FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Billing, '),
                const TextSpan(
                  text: 'plainly.',
                  style: TextStyle(
                    fontStyle: FontStyle.italic,
                    color: KsnColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            style: KsnText.headlineLg,
          ),
          const SizedBox(height: 8),
          Text(
            'Your plan, listing allowance, saved payment method, and invoices — saved to your account.',
            style: KsnText.bodyMd.variant,
          ),
          const SizedBox(height: 12),
          const KsnPill(
            'Payments confirmed by KSN admin',
            bg: KsnColors.surfaceLow,
            fg: KsnColors.onSurfaceVariant,
            icon: Icons.verified_user_outlined,
            wrapLabel: true,
          ),
          const SizedBox(height: 16),
          if (servicesAsync.isLoading && servicesAsync.valueOrNull == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: KsnLoading(label: 'Loading billing…'),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: _summaryCard(
                    label: 'Current plan',
                    value: plan.name,
                    note: '${php(planPrice(plan, cycle))} · ${billingCycleLabel(cycle)}',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _summaryCard(
                    label: 'Next renewal',
                    value: formatShortDate(services.renewalOn),
                    note:
                        '${php(planPrice(plan, cycle))} · ${cycle == 'annual' ? 'yearly' : 'monthly'}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _summaryCard(
              label: 'Live listings',
              value: plan.isUnlimited
                  ? '$liveCount / ∞'
                  : '$liveCount / ${plan.listingLimit}',
              note: plan.isUnlimited
                  ? 'Unlimited live listings on ${plan.name}'
                  : '${remainingSlots! < 0 ? 0 : remainingSlots} slots remaining on ${plan.name}',
            ),
            if (dueInvoices.isNotEmpty || awaitingInvoices.isNotEmpty) ...[
              const SizedBox(height: 12),
              KsnCard(
                color: KsnColors.secondaryContainer,
                borderColor: KsnColors.secondary.withValues(alpha: .4),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (dueInvoices.isNotEmpty)
                      Text(
                        '${dueInvoices.length} ${dueInvoices.length == 1 ? 'invoice' : 'invoices'} awaiting payment · ${php(amountDue)}',
                        style: KsnText.labelMd
                            .colored(KsnColors.onSecondaryContainer)
                            .weight(FontWeight.w700),
                      ),
                    if (dueInvoices.isNotEmpty && awaitingInvoices.isNotEmpty)
                      const SizedBox(height: 4),
                    if (awaitingInvoices.isNotEmpty)
                      Text(
                        '${awaitingInvoices.length} ${awaitingInvoices.length == 1 ? 'invoice' : 'invoices'} awaiting KSN confirmation · ${php(amountAwaiting)}',
                        style: KsnText.labelMd
                            .colored(KsnColors.onSecondaryContainer)
                            .weight(FontWeight.w700),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      'Submit a payment reference once you have paid. A KSN admin confirms it before an invoice is marked paid.',
                      style: KsnText.labelSm
                          .variant
                          .colored(
                            KsnColors.onSecondaryContainer.withValues(alpha: .8),
                          ),
                    ),
                    if (dueInvoices.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      KsnButton(
                        label: 'Submit payment for ${dueInvoices.first.id}',
                        style: KsnButtonStyle.outlined,
                        height: 40,
                        expand: false,
                        onPressed: () => _submitReference(dueInvoices.first),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            Text('Plans', style: KsnText.headlineSm),
            const SizedBox(height: 2),
            Text(
              'Switch any time; prices update immediately.',
              style: KsnText.labelMd.variant,
            ),
            const SizedBox(height: 10),
            _cycleToggle(cycle),
            const SizedBox(height: 12),
            for (final option in kBillingPlans)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _planCard(option, plan, cycle, liveCount),
              ),
            const SizedBox(height: 16),
            Text('Invoices', style: KsnText.headlineSm),
            const SizedBox(height: 2),
            Text(
              'Receipts and payment references saved to your account.',
              style: KsnText.labelMd.variant,
            ),
            const SizedBox(height: 10),
            if (services.invoices.isEmpty)
              KsnCard(
                color: KsnColors.surfaceLow,
                padding: const EdgeInsets.all(16),
                child: Text(
                  'No invoices yet. Receipts appear here as they are issued.',
                  style: KsnText.labelMd.variant,
                ),
              )
            else
              for (final invoice in services.invoices)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _invoiceCard(invoice),
                ),
            const SizedBox(height: 16),
            KsnCard(
              color: KsnColors.surfaceLow,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'LINKED PAYOUT & BILLING',
                    style: KsnText.labelMd.variant.weight(FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    paymentMethod == null
                        ? 'No linked payout method yet'
                        : '${paymentMethod.label} · ${paymentMethod.detail}',
                    style: KsnText.bodyMd.weight(FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    paymentMethod == null
                        ? 'Add a payment method reminder below so your billing and payout reference stays consistent.'
                        : 'Payouts are coordinated by the KSN team using this reference. Saved methods are a reminder only — invoices are never auto-charged.',
                    style: KsnText.labelMd.variant,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            KsnCard(
              color: KsnColors.surfaceLow,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'PAYMENT METHOD',
                          style: KsnText.labelMd.variant.weight(
                            FontWeight.w700,
                          ),
                        ),
                      ),
                      if (paymentMethod != null)
                        KsnButton(
                          label: 'Update',
                          style: KsnButtonStyle.text,
                          height: 36,
                          expand: false,
                          onPressed: () => _openPaymentSheet(paymentMethod),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (paymentMethod == null) ...[
                    Text(
                      'No payment method saved',
                      style: KsnText.bodyMd.weight(FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Add a last-4 reminder so you can spot your payment reference faster.',
                      style: KsnText.labelMd.variant,
                    ),
                    const SizedBox(height: 10),
                    KsnButton(
                      label: 'Add payment method',
                      style: KsnButtonStyle.outlined,
                      height: 40,
                      expand: false,
                      onPressed: () => _openPaymentSheet(null),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Saved methods are a reminder only. KSN does not auto-charge them; each invoice is confirmed by a KSN admin after you submit a payment reference.',
                      style: KsnText.labelSm.variant,
                    ),
                  ] else ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: KsnColors.surface,
                        borderRadius: BorderRadius.circular(KsnRadius.md),
                        border: Border.all(color: KsnColors.outlineVariant),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: const BoxDecoration(
                              color: KsnColors.primaryContainer,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              _methodIcon(paymentMethod.kind),
                              size: 19,
                              color: KsnColors.primary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  paymentMethod.label,
                                  style: KsnText.bodyMd.weight(FontWeight.w700),
                                ),
                                Text(
                                  paymentMethod.detail,
                                  style: KsnText.labelMd.variant,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Saved as a reminder only — KSN does not auto-charge this method. Each invoice is confirmed by a KSN admin after you submit a payment reference.',
                      style: KsnText.labelSm.variant,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            KsnCard(
              color: KsnColors.surfaceLow,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'HOW PAYMENT WORKS',
                    style: KsnText.labelMd.variant.weight(FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  for (final item in const [
                    'Pay an invoice through your chosen KSN payment channel, then submit the reference on this screen.',
                    'A KSN admin checks the reference and marks the invoice paid. Until then it shows as awaiting verification.',
                    'Saved payment methods keep a masked last-4 reminder only — KSN does not auto-charge them.',
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.check,
                              size: 14,
                              color: KsnColors.primary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(item, style: KsnText.labelMd.variant),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _summaryCard({
    required String label,
    required String value,
    required String note,
  }) => KsnCard(
    color: KsnColors.surfaceLow,
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: KsnText.labelSm.variant.weight(FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(value, style: KsnText.headlineSm),
        const SizedBox(height: 4),
        Text(note, style: KsnText.labelMd.variant),
      ],
    ),
  );

  Widget _cycleToggle(String cycle) => Align(
    alignment: Alignment.centerLeft,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: KsnColors.surfaceLow,
          borderRadius: BorderRadius.circular(KsnRadius.full),
          border: Border.all(color: KsnColors.outlineVariant),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final option in const [
              ('monthly', 'Monthly'),
              ('annual', 'Annual · 2 months free'),
            ])
              GestureDetector(
                onTap: _cycleBusy ? null : () => _changeCycle(option.$1),
                child: AnimatedContainer(
                  duration: KsnMotion.state,
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: cycle == option.$1
                        ? KsnColors.primary
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(KsnRadius.full),
                  ),
                  child: Text(
                    option.$2,
                    style: KsnText.labelMd
                        .colored(
                          cycle == option.$1
                              ? KsnColors.onPrimary
                              : KsnColors.onSurfaceVariant,
                        )
                        .weight(FontWeight.w700),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );

  Widget _planCard(
    BillingPlan option,
    BillingPlan current,
    String cycle,
    int liveCount,
  ) {
    final isCurrent = option.id == current.id;
    return KsnCard(
      color: KsnColors.surfaceLow,
      borderColor: isCurrent ? KsnColors.primary : KsnColors.outlineVariant,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(option.name, style: KsnText.titleMd),
                    const SizedBox(height: 2),
                    Text(option.tagline, style: KsnText.labelSm.variant),
                  ],
                ),
              ),
              if (isCurrent) ...[
                const SizedBox(width: 8),
                const KsnPill(
                  'Current',
                  bg: KsnColors.primary,
                  fg: KsnColors.onPrimary,
                  icon: Icons.check,
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                php(planPrice(option, cycle)),
                style: KsnText.headlineMd.tabular,
              ),
              const SizedBox(width: 4),
              Text(
                '/${cycle == 'annual' ? 'yr' : 'mo'}',
                style: KsnText.labelMd.variant.weight(FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            cycle == 'annual'
                ? '${php(option.priceMonthly)}/mo billed yearly'
                : option.priceMonthly == 0
                ? 'Free forever'
                : 'Billed monthly',
            style: KsnText.labelSm.variant,
          ),
          const SizedBox(height: 12),
          const KsnDivider(),
          const SizedBox(height: 10),
          for (final feature in option.features)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.check,
                      size: 14,
                      color: KsnColors.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(feature, style: KsnText.labelMd.variant),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          if (isCurrent)
            Text(
              'Your current plan',
              style: KsnText.labelMd
                  .colored(KsnColors.primary)
                  .weight(FontWeight.w600),
            )
          else
            KsnButton(
              label: 'Switch to ${option.name}',
              style: KsnButtonStyle.outlined,
              height: 40,
              onPressed: () => _confirmPlan(option, cycle, liveCount),
            ),
        ],
      ),
    );
  }

  Widget _invoiceCard(AgentBillingInvoice invoice) {
    final paid = invoice.isPaid;
    final awaiting = invoice.awaitingVerification;
    final statusLabel = paid
        ? 'Paid'
        : awaiting
        ? 'Awaiting verification'
        : 'Due';
    final (statusBg, statusFg) = paid
        ? (KsnColors.primaryContainer, KsnColors.onPrimaryContainer)
        : awaiting
        ? (KsnColors.surfaceContainer, KsnColors.onSurfaceVariant)
        : (KsnColors.secondaryContainer, KsnColors.onSecondaryContainer);
    final reference = invoice.paymentReference?.trim() ?? '';
    final submitted = invoice.submittedAt?.trim() ?? '';
    final action = paid
        ? null
        : KsnButton(
            label: awaiting ? 'Update reference' : 'Submit payment',
            style: KsnButtonStyle.outlined,
            height: 36,
            expand: false,
            onPressed: () => _submitReference(invoice),
          );
    return KsnCard(
      color: KsnColors.surfaceLow,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: paid
                      ? KsnColors.primaryContainer
                      : KsnColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(KsnRadius.md),
                ),
                child: Icon(
                  Icons.description_outlined,
                  size: 18,
                  color: paid ? KsnColors.primary : KsnColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      invoice.id.toUpperCase(),
                      style: KsnText.labelSm.variant.weight(FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      invoice.description,
                      style: KsnText.labelLg.weight(FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Issued ${formatShortDate(invoice.issuedAt)}',
                      style: KsnText.labelMd.variant,
                    ),
                    if (reference.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Reference $reference',
                        style: KsnText.labelMd.weight(FontWeight.w600),
                      ),
                    ],
                    if (submitted.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Submitted ${formatShortDate(submitted)}',
                        style: KsnText.labelSm.variant,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final stackActions = constraints.maxWidth < 360;
              final statusPill = KsnPill(
                statusLabel,
                bg: statusBg,
                fg: statusFg,
                wrapLabel: true,
              );
              final amount = Text(
                php(invoice.amount),
                style: KsnText.titleMd.tabular,
              );
              if (stackActions) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [statusPill, amount],
                    ),
                    if (action != null) ...[
                      const SizedBox(height: 10),
                      action,
                    ],
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: statusPill,
                    ),
                  ),
                  const SizedBox(width: 8),
                  amount,
                  if (action != null) ...[
                    const SizedBox(width: 8),
                    action,
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _PaymentMethodSheet extends ConsumerStatefulWidget {
  const _PaymentMethodSheet({required this.initialKind, required this.title});
  final String initialKind;
  final String title;

  @override
  ConsumerState<_PaymentMethodSheet> createState() => _PaymentMethodSheetState();
}

class _PaymentMethodSheetState extends ConsumerState<_PaymentMethodSheet> {
  late String _kind = widget.initialKind;
  final _reference = TextEditingController();
  String _error = '';
  bool _saving = false;

  @override
  void dispose() {
    _reference.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final compact = _reference.text.replaceAll(RegExp(r'\s'), '');
    if (compact.length < 4) {
      setState(
        () => _error =
            'Enter at least the last 4 characters of a payment reference.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = '';
    });
    try {
      final method = await ref
          .read(agentServicesProvider.notifier)
          .updatePaymentMethod(_kind, compact);
      if (mounted) Navigator.of(context).pop(method);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = agentActionError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const KsnSheetHandle(),
              Text(
                'PAYMENT METHOD',
                style: KsnText.labelSm.variant.weight(FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(widget.title, style: KsnText.headlineSm),
              const SizedBox(height: 6),
              Text(
                'Save the payment method you use with KSN. Only the kind and last digits you enter are kept as a masked reminder — KSN does not auto-charge it.',
                style: KsnText.labelMd.variant,
              ),
              const SizedBox(height: 14),
              Text('Method', style: KsnText.labelMd.variant),
              const SizedBox(height: 6),
              Row(
                children: [
                  for (final option in kPaymentMethodKinds)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: option == kPaymentMethodKinds.last ? 0 : 8,
                        ),
                        child: GestureDetector(
                          onTap: _saving
                              ? null
                              : () => setState(() => _kind = option.value),
                          child: AnimatedContainer(
                            duration: KsnMotion.state,
                            height: 44,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _kind == option.value
                                  ? KsnColors.primary
                                  : KsnColors.surfaceLow,
                              borderRadius: BorderRadius.circular(KsnRadius.md),
                              border: Border.all(
                                color: _kind == option.value
                                    ? KsnColors.primary
                                    : KsnColors.outlineVariant,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _methodIcon(option.value),
                                  size: 16,
                                  color: _kind == option.value
                                      ? KsnColors.onPrimary
                                      : KsnColors.onSurfaceVariant,
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    option.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: KsnText.labelMd
                                        .colored(
                                          _kind == option.value
                                              ? KsnColors.onPrimary
                                              : KsnColors.onSurfaceVariant,
                                        )
                                        .weight(FontWeight.w700),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              KsnTextField(
                label: 'Reference or last 4 digits',
                hint: 'e.g. 0142',
                controller: _reference,
                enabled: !_saving,
                errorText: _error.isEmpty ? null : _error,
                onChanged: (_) {
                  if (_error.isNotEmpty) setState(() => _error = '');
                },
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: KsnButton(
                      label: 'Cancel',
                      style: KsnButtonStyle.outlined,
                      height: 44,
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: KsnButton(
                      label: _saving ? 'Saving...' : 'Save method',
                      height: 44,
                      onPressed: _saving ? null : _save,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
