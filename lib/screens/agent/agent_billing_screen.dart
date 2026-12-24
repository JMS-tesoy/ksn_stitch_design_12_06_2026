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
    final warning = liveCount > target.listingLimit
        ? KsnNotice(
            message:
                'You have $liveCount live listings right now; ${target.name} includes ${target.listingLimit}. In a full product, extra listings would need pausing.',
            icon: Icons.info_outline,
          )
        : null;
    showAgentActionDialog(
      context,
      eyebrow: 'Change plan',
      title: 'Switch to ${target.name}?',
      body:
          '${php(planPrice(target, cycle))} per ${cycle == 'annual' ? 'year' : 'month'} · up to ${target.listingLimit} live listings. This prototype updates your workspace instantly and does not charge you.',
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

  void _confirmPay(AgentBillingInvoice invoice, SavedPaymentMethod method) {
    showAgentActionDialog(
      context,
      eyebrow: 'Pay invoice',
      title: 'Pay ${php(invoice.amount)}?',
      body:
          '${invoice.id} · ${invoice.description} · issued ${formatShortDate(invoice.issuedAt)}.',
      notice: KsnNotice(
        message:
            'Prototype payment with ${method.label} ${method.detail}. No money moves and no real receipt is issued.',
      ),
      cancelLabel: 'Not now',
      confirmLabel: 'Simulate payment',
      busyLabel: 'Recording...',
      confirmIcon: Icons.check_circle_outline,
      onConfirm: () async {
        await ref.read(agentServicesProvider.notifier).payInvoice(invoice.id);
        if (mounted) {
          showKsnToast(context, '${invoice.id} marked paid. No money moved.');
        }
      },
    );
  }

  Future<void> _openPaymentSheet(SavedPaymentMethod method) async {
    final saved = await showKsnSheet<SavedPaymentMethod>(
      context,
      (_) => _PaymentMethodSheet(initialKind: method.kind),
    );
    if (saved != null && mounted) {
      showKsnToast(context, '${saved.label} set as your default payment method.');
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
    final dueInvoices = [
      for (final invoice in services.invoices)
        if (!invoice.isPaid) invoice,
    ];
    final amountDue = dueInvoices.fold<int>(
      0,
      (sum, invoice) => sum + invoice.amount,
    );
    final remainingSlots = plan.listingLimit - liveCount;
    final paymentMethod = services.paymentMethod;

    return KsnPage(
      title: 'Billing',
      subtitle: 'Agent workspace',
      onBack: () => ksnPop(context, fallback: '/agent/dashboard'),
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
            'Your plan, listing allowance, payment method, and invoices — saved to your account. No real charges are made.',
            style: KsnText.bodyMd.variant,
          ),
          const SizedBox(height: 12),
          const KsnPill(
            'No real charges',
            bg: KsnColors.surfaceLow,
            fg: KsnColors.onSurfaceVariant,
            icon: Icons.verified_user_outlined,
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
              value: '$liveCount / ${plan.listingLimit}',
              note:
                  '${remainingSlots < 0 ? 0 : remainingSlots} slots remaining on ${plan.name}',
            ),
            if (dueInvoices.isNotEmpty) ...[
              const SizedBox(height: 12),
              KsnCard(
                color: KsnColors.secondaryContainer,
                borderColor: KsnColors.secondary.withValues(alpha: .4),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${dueInvoices.length} ${dueInvoices.length == 1 ? 'invoice' : 'invoices'} awaiting payment · ${php(amountDue)}',
                      style: KsnText.labelMd
                          .colored(KsnColors.onSecondaryContainer)
                          .weight(FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Prototype billing — “Pay now” records the payment on your account. No money moves.',
                      style: KsnText.labelSm
                          .variant
                          .colored(
                            KsnColors.onSecondaryContainer.withValues(alpha: .8),
                          ),
                    ),
                    const SizedBox(height: 10),
                    KsnButton(
                      label: 'Pay ${dueInvoices.first.id}',
                      style: KsnButtonStyle.outlined,
                      height: 40,
                      expand: false,
                      onPressed: () =>
                          _confirmPay(dueInvoices.first, paymentMethod),
                    ),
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
              'Receipts saved to your account.',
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
                  child: _invoiceCard(invoice, paymentMethod),
                ),
            const SizedBox(height: 16),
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
                    'Default for prototype renewals — never charged.',
                    style: KsnText.labelSm.variant,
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
                  Text(
                    'PROTOTYPE BILLING',
                    style: KsnText.labelMd.variant.weight(FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  for (final item in const [
                    'Plan changes and invoice statuses are saved to your account.',
                    'Paying an invoice only updates its status — no money moves.',
                    'Payment methods store only the reference you type.',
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

  Widget _invoiceCard(
    AgentBillingInvoice invoice,
    SavedPaymentMethod method,
  ) {
    final paid = invoice.isPaid;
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
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 320;
              final statusPill = KsnPill(
                paid ? 'Paid' : 'Due',
                bg: paid
                    ? KsnColors.primaryContainer
                    : KsnColors.secondaryContainer,
                fg: paid
                    ? KsnColors.onPrimaryContainer
                    : KsnColors.onSecondaryContainer,
              );
              final amount = Text(
                php(invoice.amount),
                style: KsnText.titleMd.tabular,
              );
              final payButton = paid
                  ? null
                  : KsnButton(
                      label: 'Pay now',
                      style: KsnButtonStyle.outlined,
                      height: 36,
                      expand: narrow,
                      onPressed: () => _confirmPay(invoice, method),
                    );
              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        statusPill,
                        const Spacer(),
                        Flexible(child: amount),
                      ],
                    ),
                    if (payButton != null) ...[
                      const SizedBox(height: 10),
                      payButton,
                    ],
                  ],
                );
              }
              return Row(
                children: [
                  statusPill,
                  const Spacer(),
                  amount,
                  if (payButton != null) ...[
                    const SizedBox(width: 8),
                    payButton,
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
  const _PaymentMethodSheet({required this.initialKind});
  final String initialKind;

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
              Text('Update payment method', style: KsnText.headlineSm),
              const SizedBox(height: 6),
              Text(
                'Use a made-up reference only. Only the reference you type is saved to your account — no real account or card number is needed.',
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
                          onTap: () => setState(() => _kind = option.value),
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
