import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/auth_controller.dart';
import '../../auth/auth_policy.dart';
import '../../data/repositories/repo_errors.dart';
import '../../data/verification_docs.dart';
import '../../models/listing.dart';
import '../../models/negotiation.dart';
import '../../router/navigation.dart';
import '../../state/handover_providers.dart';
import '../../state/listings_providers.dart';
import '../../state/reservations_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';
import 'buyer_account.dart' show LotSummary;
import 'negotiation_common.dart';

class ReservationStatusBadge extends StatelessWidget {
  const ReservationStatusBadge(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final label = reservationStatusLabel(status);
    switch (status) {
      case 'due-diligence':
        return KsnPill.sand(label);
      case 'payments':
        return KsnPill(label, icon: Icons.check_circle_outline);
      case 'completed':
        return KsnPill(
          label,
          bg: KsnColors.surfaceContainer,
          fg: KsnColors.onSurfaceVariant,
        );
      case 'cancelled':
        return KsnPill.error(label);
      default:
        return KsnPill(label);
    }
  }
}

IconData _methodIcon(String method) => switch (method) {
  'gcash' => Icons.smartphone_outlined,
  'maya' => Icons.account_balance_wallet_outlined,
  'card' => Icons.credit_card_outlined,
  _ => Icons.account_balance_outlined,
};

typedef KycDocPicker = Future<VerificationDocPick?> Function();

final kycDocPickerProvider = Provider<KycDocPicker>(
  (ref) => pickVerificationDocument,
);

// ───────────────────────── Reserve checkout ─────────────────────────

class ReserveCheckoutScreen extends ConsumerWidget {
  const ReserveCheckoutScreen({super.key, required this.lotId});
  final String lotId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final async = ref.watch(listingsProvider);
    final catalog = async.valueOrNull ?? const <Listing>[];
    final listing = findNegotiationListing(catalog, lotId);
    if (!auth.isSignedIn) {
      return NegotiationAuthGate(
        title: 'Reserve lot',
        redirectPath: '/property/$lotId/reserve',
        heading: 'Sign in to reserve this lot.',
        message:
            'A reservation holds this parcel for 7 days and needs a signed-in account. Sign in, or create one in a few seconds, and we will bring you straight back to the reservation.',
        listing: listing,
        listingId: lotId,
      );
    }
    if (listing == null) {
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              KsnHeader(title: 'Reserve lot', onBack: () => ksnPop(context)),
              Expanded(
                child: switch (async) {
                  AsyncLoading() => const KsnLoading(label: 'Loading listing…'),
                  AsyncError(:final error) => KsnErrorView(
                    message: repositoryErrorMessage(
                      error,
                      'Unable to load this listing. Check your connection and try again.',
                    ),
                    onRetry: () =>
                        ref.read(listingsProvider.notifier).refresh(),
                  ),
                  _ => const KsnEmptyView(
                    message: 'This listing is no longer available.',
                    icon: Icons.landscape_outlined,
                  ),
                },
              ),
            ],
          ),
        ),
      );
    }
    final existing = ref.watch(activeReservationForListingProvider(lotId));
    if (existing != null) {
      return _ExistingReservationScreen(
        reservation: existing,
        listing: listing,
      );
    }
    return _ReservationCheckoutForm(
      key: ValueKey(listing.id),
      listing: listing,
    );
  }
}

class _ExistingReservationScreen extends StatelessWidget {
  const _ExistingReservationScreen({
    required this.reservation,
    required this.listing,
  });

  final Reservation reservation;
  final Listing listing;

  @override
  Widget build(BuildContext context) => KsnPage(
    title: 'Reservation in progress',
    onBack: () => ksnPop(context),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        KsnCard(
          padding: const EdgeInsets.all(12),
          child: LotSummary(lot: listing),
        ),
        const SizedBox(height: 20),
        Container(
          width: 56,
          height: 56,
          decoration: const BoxDecoration(
            color: KsnColors.primaryContainer,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.verified_user_outlined,
            color: KsnColors.primary,
            size: 26,
          ),
        ),
        const SizedBox(height: 16),
        Text('HOLD IN PROGRESS', style: KsnText.labelMd.variant),
        const SizedBox(height: 4),
        Text(
          'You already have a reservation on this lot.',
          style: KsnText.headlineSm,
        ),
        const SizedBox(height: 8),
        Text(
          '${reservation.reference} · ${reservationStatusLabel(reservation.status)} · ${reservationMethodLabel(reservation.method)}. One active hold per parcel keeps things clear.',
          style: KsnText.bodyMd.variant,
        ),
        const SizedBox(height: 24),
        KsnButton(
          label: 'View reservation',
          icon: Icons.open_in_new,
          onPressed: () => context.pushReplacement(
            '/buyer/reservations/${reservation.reference}',
          ),
        ),
        const SizedBox(height: 8),
        KsnButton(
          label: 'Keep browsing',
          style: KsnButtonStyle.outlined,
          onPressed: () => ksnPop(context),
        ),
      ],
    ),
  );
}

class _ReservationCheckoutForm extends ConsumerStatefulWidget {
  const _ReservationCheckoutForm({super.key, required this.listing});
  final Listing listing;

  @override
  ConsumerState<_ReservationCheckoutForm> createState() =>
      _ReservationCheckoutFormState();
}

class _ReservationCheckoutFormState
    extends ConsumerState<_ReservationCheckoutForm> {
  static const _holdSeconds = 15 * 60;

  String _method = 'gcash';
  bool _agreed = false;
  bool _submitting = false;
  bool _pickingId = false;
  bool _conflict = false;
  String? _kycName;
  int _secondsLeft = _holdSeconds;
  Timer? _timer;
  late final TextEditingController _name;
  late final TextEditingController _email;
  late final TextEditingController _phone;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(authProvider).profile;
    _name = TextEditingController(text: profile?.name ?? '');
    _email = TextEditingController(text: profile?.email ?? '');
    _phone = TextEditingController(text: profile?.phone ?? '');
    _startCountdown();
  }

  void _startCountdown() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_conflict) return;
      if (_secondsLeft <= 0) {
        _timer?.cancel();
        return;
      }
      setState(() => _secondsLeft -= 1);
    });
  }

  void _resumeCheckout() {
    setState(() {
      _conflict = false;
      if (_secondsLeft <= 0) _secondsLeft = _holdSeconds;
    });
    _startCountdown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  String get _clock {
    final minutes = (_secondsLeft ~/ 60).toString().padLeft(2, '0');
    final seconds = (_secondsLeft % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  bool get _detailsReady =>
      _name.text.trim().length > 1 &&
      emailError(_email.text) == null &&
      phoneError(_phone.text) == null;

  bool get _termsReady => _kycName != null && _agreed;

  bool get _canPay =>
      _detailsReady &&
      _termsReady &&
      _secondsLeft > 0 &&
      !_conflict &&
      !_submitting;

  Future<void> _attachId() async {
    if (_pickingId || _submitting) return;
    setState(() => _pickingId = true);
    try {
      final picked = await ref.read(kycDocPickerProvider)();
      if (!mounted || picked == null) return;
      final problem = verificationDocPickError(picked);
      if (problem != null) {
        showKsnToast(context, problem);
        return;
      }
      setState(() => _kycName = picked.name);
    } catch (_) {
      if (mounted) {
        showKsnToast(context, 'We could not open your files. Try again.');
      }
    } finally {
      if (mounted) setState(() => _pickingId = false);
    }
  }

  Future<void> _confirm() async {
    if (!_canPay) return;
    setState(() => _submitting = true);
    try {
      final reservation = await ref
          .read(reservationsProvider.notifier)
          .create(
            listingId: widget.listing.id,
            method: _method,
            name: _name.text.trim(),
            email: _email.text.trim(),
            phone: normalizePhone(_phone.text) ?? _phone.text.trim(),
          );
      if (!mounted) return;
      context.pushReplacement(
        '/reservation-confirmed?ref=${Uri.encodeQueryComponent(reservation.reference)}',
      );
    } on KsnActionException catch (e) {
      if (mounted) showKsnToast(context, e.message);
    } catch (_) {
      if (mounted) {
        showKsnToast(
          context,
          'Something went wrong with your reservation. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    final nameProblem = _name.text.trim().isEmpty
        ? null
        : (_name.text.trim().length <= 1 ? 'Enter your full name.' : null);
    final emailProblem = _email.text.trim().isEmpty
        ? null
        : emailError(_email.text);
    final phoneProblem = _phone.text.trim().isEmpty
        ? null
        : phoneError(_phone.text);
    final methodLabel = reservationMethodLabel(_method);

    return KsnPage(
      title: 'Reserve lot',
      subtitle: listing.title,
      onBack: () => ksnPop(context),
      bottom: KsnButton(
        label: _submitting
            ? 'Creating reservation…'
            : 'Pay ${php(kReservationFee)} via $methodLabel',
        icon: Icons.verified_user_outlined,
        onPressed: _canPay ? _confirm : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _holdRow(),
          if (_conflict) ...[const SizedBox(height: 12), _conflictCard()],
          if (_secondsLeft <= 0) ...[
            const SizedBox(height: 12),
            const KsnNotice(
              message:
                  'Your checkout hold expired. Resume to refresh the hold before paying.',
              icon: Icons.timer_off_outlined,
            ),
            const SizedBox(height: 8),
            KsnButton(
              label: 'Resume checkout',
              style: KsnButtonStyle.tonal,
              height: 44,
              onPressed: _submitting ? null : _resumeCheckout,
            ),
          ],
          const SizedBox(height: 16),
          _lotSummaryCard(listing),
          const SizedBox(height: 20),
          _escrowHoldCard(),
          const SizedBox(height: 20),
          Text('Select payment method', style: KsnText.titleMd),
          const SizedBox(height: 10),
          for (final option in kReservationMethods) ...[
            _MethodTile(
              icon: _methodIcon(option.value),
              label: option.label,
              note: option.note,
              selected: _method == option.value,
              onTap: _submitting
                  ? () {}
                  : () => setState(() => _method = option.value),
            ),
            if (option != kReservationMethods.last) const SizedBox(height: 8),
          ],
          const SizedBox(height: 20),
          _kycCard(),
          const SizedBox(height: 14),
          _termsRow(),
          if (!_termsReady) ...[
            const SizedBox(height: 10),
            Text(
              'Please attach your Gov’t ID and accept the escrow terms to proceed.',
              style: KsnText.labelSm.variant,
            ),
          ],
          if (!_detailsReady) ...[
            const SizedBox(height: 20),
            _contactDetailsSection(nameProblem, emailProblem, phoneProblem),
          ],
          const SizedBox(height: 16),
          Text(
            'Your reservation is held in KSN Escrow and saved to your account. KSN Property Finder confirms the next steps.',
            textAlign: TextAlign.center,
            style: KsnText.labelSm.variant,
          ),
        ],
      ),
    );
  }

  Widget _holdRow() => Wrap(
    spacing: 8,
    runSpacing: 4,
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: KsnColors.secondaryContainer,
          borderRadius: BorderRadius.circular(KsnRadius.full),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.timer_outlined,
              size: 16,
              color: KsnColors.onSecondaryContainer,
            ),
            const SizedBox(width: 6),
            Text(
              'Lot held for you: $_clock',
              style: KsnText.labelMd
                  .colored(KsnColors.onSecondaryContainer)
                  .tabular,
            ),
          ],
        ),
      ),
      TextButton(
        onPressed: _submitting || _conflict
            ? null
            : () => setState(() => _conflict = true),
        child: Text(
          'Simulate conflict',
          style: KsnText.labelMd.colored(KsnColors.primary),
        ),
      ),
    ],
  );

  Widget _conflictCard() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: KsnColors.errorContainer,
      borderRadius: BorderRadius.circular(KsnRadius.lg),
      border: Border.all(color: KsnColors.error.withValues(alpha: .3)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.event_busy_outlined,
              size: 20,
              color: KsnColors.onErrorContainer,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'This lot was just reserved',
                style: KsnText.titleMd.colored(KsnColors.onErrorContainer),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Another buyer completed a reservation hold seconds ago. You have not been charged.',
          style: KsnText.bodyMd.colored(KsnColors.onErrorContainer),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: KsnButton(
                label: 'Browse similar lots',
                style: KsnButtonStyle.outlined,
                height: 42,
                onPressed: () => context.push('/results'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: KsnButton(
                label: 'Resume checkout',
                height: 42,
                onPressed: _resumeCheckout,
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _lotSummaryCard(Listing listing) => KsnCard(
    padding: const EdgeInsets.all(12),
    child: Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(KsnRadius.md),
          child: KsnImage(listing.cover, width: 72, height: 72),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${sqm(listing.areaSqm.round())} · ${listing.propertyType}',
                style: KsnText.labelMd.variant.tabular,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                listingPrice(listing),
                style: KsnText.titleMd.tabular.colored(KsnColors.primary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                '${listing.title} · ${listing.city}',
                style: KsnText.labelSm.variant,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _escrowHoldCard() => KsnCard(
    color: KsnColors.surfaceLow,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.verified_user_outlined,
              size: 20,
              color: KsnColors.primary,
            ),
            const SizedBox(width: 8),
            Expanded(child: Text('KSN Escrow Hold', style: KsnText.titleMd)),
            const KsnPill('7-Day Hold'),
          ],
        ),
        const SizedBox(height: 14),
        _amountRow('Refundable reservation fee', php(kReservationFee)),
        const SizedBox(height: 8),
        _amountRow('Platform escrow fee', '₱0 (Free)'),
        const SizedBox(height: 10),
        const KsnDivider(),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text(
                'Total due now',
                style: KsnText.bodyMd.weight(FontWeight.w700),
              ),
            ),
            Text(
              php(kReservationFee),
              style: KsnText.headlineSm.tabular.colored(KsnColors.primary),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          '100% refundable within 7 days if TCT or tax clearance fails verification. Deducted from your downpayment upon signing.',
          style: KsnText.labelSm.variant,
        ),
      ],
    ),
  );

  Widget _kycCard() => KsnCard(
    color: KsnColors.surfaceLow,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text("Buyer KYC (Gov't ID)", style: KsnText.titleMd),
            ),
            if (_kycName == null)
              const KsnPill(
                'Required',
                bg: KsnColors.secondaryContainer,
                fg: KsnColors.onSecondaryContainer,
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text('Required before escrow hold', style: KsnText.labelSm.variant),
        const SizedBox(height: 12),
        if (_kycName == null)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  'Attach a clear photo or scan of your government-issued ID.',
                  style: KsnText.labelMd.variant,
                ),
              ),
              const SizedBox(width: 8),
              KsnButton(
                label: _pickingId ? 'Opening…' : 'Attach ID',
                icon: Icons.attach_file,
                style: KsnButtonStyle.outlined,
                height: 40,
                expand: false,
                onPressed: _pickingId || _submitting ? null : _attachId,
              ),
            ],
          )
        else
          Row(
            children: [
              const Icon(
                Icons.verified_outlined,
                size: 20,
                color: KsnColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _kycName!,
                  style: KsnText.labelMd.weight(FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TextButton(
                onPressed: _submitting || _pickingId ? null : _attachId,
                child: Text(
                  'Replace',
                  style: KsnText.labelMd.colored(KsnColors.primary),
                ),
              ),
            ],
          ),
      ],
    ),
  );

  Widget _termsRow() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 24,
        height: 24,
        child: Checkbox(
          value: _agreed,
          onChanged: _submitting
              ? null
              : (value) => setState(() => _agreed = value ?? false),
          activeColor: KsnColors.primary,
          side: const BorderSide(color: KsnColors.outlineVariant, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _submitting ? null : () => setState(() => _agreed = !_agreed),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text(
              'I agree to the 7-day KSN Escrow Hold terms and 100% refundable verification policy.',
              style: KsnText.labelMd.variant,
            ),
          ),
        ),
      ),
    ],
  );

  Widget _contactDetailsSection(
    String? nameProblem,
    String? emailProblem,
    String? phoneProblem,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Reservation contact', style: KsnText.titleMd),
      const SizedBox(height: 4),
      Text(
        'These details are shared with KSN Property Finder for your escrow hold.',
        style: KsnText.labelSm.variant,
      ),
      const SizedBox(height: 12),
      KsnTextField(
        label: 'Full name',
        hint: 'Juan Dela Cruz',
        controller: _name,
        inputFormatters: [LengthLimitingTextInputFormatter(80)],
        errorText: nameProblem,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 14),
      KsnTextField(
        label: 'Email address',
        hint: 'you@example.com',
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        inputFormatters: [LengthLimitingTextInputFormatter(120)],
        errorText: emailProblem,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 14),
      KsnTextField(
        label: 'Mobile number',
        hint: phoneHint,
        controller: _phone,
        keyboardType: TextInputType.phone,
        inputFormatters: [LengthLimitingTextInputFormatter(24)],
        errorText: phoneProblem,
        onChanged: (_) => setState(() {}),
      ),
    ],
  );

  Widget _amountRow(String label, String value) => Row(
    children: [
      Expanded(child: Text(label, style: KsnText.bodyMd.variant)),
      Text(
        value,
        style: KsnText.bodyMd
            .colored(KsnColors.onSurface)
            .weight(FontWeight.w500),
      ),
    ],
  );
}

class _MethodTile extends StatelessWidget {
  const _MethodTile({
    required this.icon,
    required this.label,
    required this.note,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String note;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(KsnRadius.lg),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? KsnColors.primaryContainer : KsnColors.surface,
          borderRadius: BorderRadius.circular(KsnRadius.lg),
          border: Border.all(
            color: selected ? KsnColors.primary : KsnColors.outlineVariant,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 22,
              color: selected ? KsnColors.primary : KsnColors.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: KsnText.labelMd
                        .weight(FontWeight.w600)
                        .colored(
                          selected
                              ? KsnColors.onPrimaryContainer
                              : KsnColors.onSurface,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(note, style: KsnText.labelSm.variant),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              size: 20,
              color: selected ? KsnColors.primary : KsnColors.outline,
            ),
          ],
        ),
      ),
    ),
  );
}

class ReservationConfirmedScreen extends ConsumerWidget {
  const ReservationConfirmedScreen({super.key, this.reference});
  final String? reference;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expected = reference?.trim() ?? '';
    final async = ref.watch(reservationsProvider);
    final catalog =
        ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];
    Reservation? reservation;
    for (final item in async.valueOrNull ?? const <Reservation>[]) {
      if (item.reference == expected) {
        reservation = item;
        break;
      }
    }

    Widget notFound() => Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const Spacer(),
              const KsnEmptyView(
                message: 'We could not find that reservation.',
                icon: Icons.verified_user_outlined,
              ),
              KsnButton(
                label: 'My reservations',
                onPressed: () => context.go('/buyer/reservations'),
              ),
              TextButton(
                onPressed: () => context.go('/buyer/home'),
                child: Text('Back to home', style: KsnText.labelLg.variant),
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );

    if (expected.isEmpty) return notFound();
    if (reservation == null && async.isLoading) {
      return const Scaffold(body: SafeArea(child: KsnLoading()));
    }
    if (reservation == null) return notFound();

    final current = reservation;
    Listing? listing;
    for (final item in catalog) {
      if (item.id == current.listingId) {
        listing = item;
        break;
      }
    }
    final holdUntil = current.holdUntil;
    final holdLabel = holdUntil == null
        ? '—'
        : negotiationDateLabel(holdUntil.toIso8601String());
    final agencyLocation = listing != null && listing.city.isNotEmpty
        ? ' · ${listing.city}'
        : '';

    Widget receiptRow(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: KsnText.bodyMd.variant),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: KsnText.labelLg.tabular,
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(
                  color: KsnColors.primaryContainer,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.verified_user,
                  size: 30,
                  color: KsnColors.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Lot reserved for 7 days',
                textAlign: TextAlign.center,
                style: KsnText.headlineMd,
              ),
              const SizedBox(height: 8),
              Text(
                'Your ${php(current.fee)} reservation fee is safely held in KSN Escrow while KSN Property Finder prepares your lot & title documents.',
                textAlign: TextAlign.center,
                style: KsnText.bodyMd.variant,
              ),
              const SizedBox(height: 12),
              KsnPill(
                'Ref #${current.reference}',
                bg: KsnColors.secondaryContainer,
                fg: KsnColors.onSecondaryContainer,
              ),
              const SizedBox(height: 24),
              KsnCard(
                color: KsnColors.surfaceLow,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (listing != null) ...[
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(KsnRadius.md),
                            child: KsnImage(
                              listing.cover,
                              width: 64,
                              height: 64,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${listing.price == null ? listingPrice(listing) : php(listing.price!)} · ${sqm(listing.areaSqm.round())}',
                                  style: KsnText.titleMd.tabular.colored(
                                    KsnColors.primary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${listing.title} · ${listing.city}',
                                  style: KsnText.labelMd.variant,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const KsnDivider(),
                      const SizedBox(height: 4),
                    ],
                    receiptRow(
                      'Amount held',
                      '${php(current.fee)} · ${reservationMethodLabel(current.method)}',
                    ),
                    receiptRow('Hold expires', holdLabel),
                    receiptRow('Agency', 'KSN Property Finder$agencyLocation'),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              KsnButton(
                label: 'Track My Reservation',
                icon: Icons.assignment_turned_in_outlined,
                onPressed: () =>
                    context.go('/buyer/reservations/${current.reference}'),
              ),
              const SizedBox(height: 10),
              KsnButton(
                label: 'Message KSN Property Finder',
                icon: Icons.chat_bubble_outline,
                style: KsnButtonStyle.outlined,
                onPressed: () => context.push(
                  listing == null
                      ? '/messages'
                      : '/property/${listing.id}/inquiry',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── My reservations ─────────────────────────

class MyReservationsScreen extends ConsumerStatefulWidget {
  const MyReservationsScreen({super.key});

  @override
  ConsumerState<MyReservationsScreen> createState() =>
      _MyReservationsScreenState();
}

class _MyReservationsScreenState extends ConsumerState<MyReservationsScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final async = ref.watch(reservationsProvider);
    final catalog =
        ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];
    final items = async.valueOrNull ?? const <Reservation>[];
    final active = items.where((r) => r.isActive).toList();
    final history = items.where((r) => r.isClosed).toList();
    final tab = _tab.clamp(0, 1);
    final shown = tab == 0 ? active : history;

    Widget body;
    if (!auth.isSignedIn) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: [
            const KsnEmptyView(
              message: 'Sign in to see your reservations.',
              icon: Icons.verified_user_outlined,
            ),
            const SizedBox(height: 8),
            KsnButton(
              label: 'Sign in',
              onPressed: () => context.push(
                '$kLoginRoute&redirect=${Uri.encodeQueryComponent('/buyer/reservations')}',
              ),
            ),
          ],
        ),
      );
    } else if (async.isLoading && items.isEmpty) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: KsnLoading(label: 'Loading your reservations…'),
      );
    } else if (async.hasError && items.isEmpty) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: KsnErrorView(
          message: repositoryErrorMessage(
            async.error,
            'Unable to load your reservations. Check your connection and try again.',
          ),
          onRetry: () => ref.read(reservationsProvider.notifier).refresh(),
        ),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KsnTabBarLite(
            tabs: ['Active (${active.length})', 'History (${history.length})'],
            index: tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: 16),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: KsnEmptyView(
                message: tab == 0
                    ? 'No reservations yet. When you reserve a parcel, its documents, payments, and turnover steps will be tracked here.'
                    : 'Released and turned-over reservations appear here.',
                icon: Icons.verified_user_outlined,
              ),
            )
          else
            for (final reservation in shown) ...[
              _reservationCard(
                reservation,
                findNegotiationListing(catalog, reservation.listingId),
              ),
              const SizedBox(height: 12),
            ],
          const SizedBox(height: 8),
          KsnButton(
            label: 'Browse listings',
            style: KsnButtonStyle.outlined,
            onPressed: () => context.go('/buyer/home'),
          ),
        ],
      );
    }

    return KsnPage(
      title: 'My reservations',
      subtitle: active.isEmpty
          ? 'Reservations & trackers'
          : '${active.length} active hold${active.length == 1 ? '' : 's'}',
      onBack: () => ksnPop(context),
      child: body,
    );
  }

  Widget _reservationCard(Reservation reservation, Listing? listing) {
    final closed = reservation.isClosed;
    final currentIndex = reservationStageIndex(reservation.status);
    return KsnCard(
      onTap: () => context.push('/buyer/reservations/${reservation.reference}'),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ReservationStatusBadge(reservation.status),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  reservation.reference,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KsnText.labelSm.variant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          NegotiationListingSummary(
            listing: listing,
            listingId: reservation.listingId,
          ),
          const SizedBox(height: 12),
          const KsnDivider(),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                size: 16,
                color: KsnColors.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  negotiationDateLabel(reservation.reservedAt),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KsnText.labelMd.variant,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                php(reservation.fee),
                style: KsnText.labelLg.tabular.colored(KsnColors.primary),
              ),
            ],
          ),
          if (!closed && currentIndex >= 0) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                for (var i = 0; i < kReservationStages.length; i++)
                  Expanded(
                    child: Container(
                      height: 4,
                      margin: EdgeInsets.only(
                        right: i == kReservationStages.length - 1 ? 0 : 4,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(2),
                        color: i <= currentIndex
                            ? KsnColors.primary
                            : KsnColors.surfaceContainer,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Step ${currentIndex + 1} of ${kReservationStages.length} · ${kReservationStages[currentIndex].label}',
              style: KsnText.labelSm.variant.weight(FontWeight.w600),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                'Open tracker',
                style: KsnText.labelMd
                    .colored(KsnColors.primary)
                    .weight(FontWeight.w700),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.arrow_outward,
                size: 14,
                color: KsnColors.primary,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Reservation detail ─────────────────────────

const List<({String label, String note, int from})> _kDocuments = [
  (
    label: 'Reservation agreement',
    note: 'Signed and countersigned during the sale',
    from: 0,
  ),
  (label: 'Certificate of title', note: 'Registry copy checked', from: 1),
  (label: 'Approved survey plan', note: 'Boundaries checked', from: 1),
  (label: 'Tax declaration', note: 'Assessor records updated', from: 2),
  (label: 'Deed of sale draft', note: 'Prepared for your review', from: 2),
  (label: 'Notarized deed & transfer', note: 'Signed at turnover', from: 3),
];

class ReservationDetailScreen extends ConsumerStatefulWidget {
  const ReservationDetailScreen({super.key, required this.reference});
  final String reference;

  @override
  ConsumerState<ReservationDetailScreen> createState() =>
      _ReservationDetailScreenState();
}

class _ReservationDetailScreenState
    extends ConsumerState<ReservationDetailScreen> {
  String? _busy;

  Future<void> _cancel(Reservation reservation, Listing? listing) async {
    if (_busy != null) return;
    final ok = await showNegotiationConfirm(
      context,
      title: 'Cancel reservation?',
      message:
          '${listing?.title ?? 'This parcel'} will return to the public listings. Contact your advisor about any reservation fee already paid.',
      confirmLabel: 'Yes, cancel',
      cancelLabel: 'Keep reservation',
    );
    if (!ok || !mounted) return;
    setState(() => _busy = 'cancel');
    try {
      await ref
          .read(reservationsProvider.notifier)
          .cancel(reservation.reference);
      if (!mounted) return;
      showKsnToast(
        context,
        'Reservation released. The parcel is back on the public listings.',
      );
    } on KsnActionException catch (e) {
      if (mounted) showKsnToast(context, e.message);
    } catch (_) {
      if (mounted) {
        showKsnToast(
          context,
          'Something went wrong with your reservation. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(reservationsProvider);
    final catalog =
        ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];
    final items = async.valueOrNull ?? const <Reservation>[];
    Reservation? reservation;
    for (final item in items) {
      if (item.reference == widget.reference) {
        reservation = item;
        break;
      }
    }
    if (reservation == null) {
      if (async.isLoading) {
        return KsnPage(
          title: 'Reservation ${widget.reference}',
          onBack: () => ksnPop(context, fallback: '/buyer/reservations'),
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: KsnLoading(label: 'Loading your reservation…'),
          ),
        );
      }
      if (async.hasError) {
        return KsnPage(
          title: 'Reservation ${widget.reference}',
          onBack: () => ksnPop(context, fallback: '/buyer/reservations'),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: KsnErrorView(
              message: repositoryErrorMessage(
                async.error,
                'Unable to load your reservation. Check your connection and try again.',
              ),
              onRetry: () => ref.read(reservationsProvider.notifier).refresh(),
            ),
          ),
        );
      }
      return KsnPage(
        title: 'Reservation ${widget.reference}',
        onBack: () => ksnPop(context, fallback: '/buyer/reservations'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 24),
            const KsnEmptyView(
              message:
                  'We could not find that reservation. This reservation may not belong to your account, or it may have been removed.',
              icon: Icons.verified_user_outlined,
            ),
            const SizedBox(height: 8),
            KsnButton(
              label: 'View your reservations',
              onPressed: () => context.go('/buyer/reservations'),
            ),
          ],
        ),
      );
    }

    final current = reservation;
    final listing = findNegotiationListing(catalog, current.listingId);
    final price = listing?.price;
    final cancelled = current.isCancelled;
    final completed = current.isCompleted;
    final closed = current.isClosed;
    final currentIndex = cancelled ? 0 : reservationStageIndex(current.status);
    final down = price == null ? null : downPaymentFor(price);
    final balance = price == null || down == null ? null : price - down;
    final holdDate = current.holdUntil == null
        ? '—'
        : negotiationDateLabel(current.holdUntil!.toIso8601String());
    final busy = _busy != null;

    String stageState(int index) {
      if (cancelled) return index == 0 ? 'released' : 'pending';
      if (completed) return 'done';
      if (index < currentIndex) return 'done';
      if (index == currentIndex) return 'current';
      return 'pending';
    }

    bool documentDone(int from) => !cancelled && currentIndex >= from;

    final trackerSubtitle = cancelled
        ? 'Progress stopped when the reservation was released.'
        : completed
        ? 'Everything is signed — congratulations on the new lot.'
        : 'Follow each step as our team verifies, prepares, and turns over the parcel.';

    return KsnPage(
      title: 'Reservation ${current.reference}',
      subtitle: listing?.title ?? 'Listing no longer public',
      onBack: () => ksnPop(context, fallback: '/buyer/reservations'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  listing?.title ?? 'Listing ${current.listingId}',
                  style: KsnText.headlineSm,
                ),
              ),
              const SizedBox(width: 8),
              ReservationStatusBadge(current.status),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                size: 16,
                color: KsnColors.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Reserved ${negotiationDateLabel(current.reservedAt)}',
                  style: KsnText.labelMd.variant,
                ),
              ),
            ],
          ),
          if (cancelled) ...[
            const SizedBox(height: 16),
            KsnCard(
              color: KsnColors.secondaryContainer,
              borderColor: KsnColors.secondary.withValues(alpha: .4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.close, size: 18, color: KsnColors.tertiary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'This reservation was released.',
                          style: KsnText.titleMd.colored(KsnColors.tertiary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'The parcel is back on the market. Your advisor can help with any reservation fee already paid.',
                          style: KsnText.labelMd.variant,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          KsnCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Purchase tracker', style: KsnText.titleMd),
                    ),
                    Text(
                      'STEP ${currentIndex + 1} OF ${kReservationStages.length}',
                      style: KsnText.labelSm.variant.copyWith(
                        letterSpacing: .8,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(trackerSubtitle, style: KsnText.labelMd.variant),
                const SizedBox(height: 16),
                for (var i = 0; i < kReservationStages.length; i++)
                  _stageRow(
                    i,
                    kReservationStages[i],
                    stageState(i),
                    last: i == kReservationStages.length - 1,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          KsnCard(
            color: KsnColors.surfaceLow,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PAYMENT SCHEDULE',
                  style: KsnText.labelSm.variant.copyWith(letterSpacing: 1.1),
                ),
                const SizedBox(height: 12),
                _scheduleRow(
                  'Reservation fee',
                  cancelled
                      ? 'Refund processing'
                      : 'Paid · credited to purchase',
                  php(current.fee),
                ),
                const SizedBox(height: 10),
                const KsnDivider(),
                const SizedBox(height: 10),
                _scheduleRow(
                  'Down payment (10%)',
                  cancelled
                      ? 'Released'
                      : completed
                      ? 'Settled'
                      : currentIndex >= 2
                      ? 'Processing'
                      : 'Due by $holdDate',
                  down == null ? '—' : php(down),
                ),
                const SizedBox(height: 10),
                const KsnDivider(),
                const SizedBox(height: 10),
                _scheduleRow(
                  'Balance',
                  completed ? 'Settled' : 'Due at turnover',
                  balance == null ? '—' : php(balance),
                  muted: cancelled,
                ),
                const SizedBox(height: 12),
                const KsnDivider(),
                const SizedBox(height: 10),
                Text(
                  'Payment schedule — amounts are settled with your KSN advisor.',
                  style: KsnText.labelSm.variant,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          KsnCard(
            color: KsnColors.surfaceLow,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'DOCUMENTS',
                  style: KsnText.labelSm.variant.copyWith(letterSpacing: 1.1),
                ),
                const SizedBox(height: 4),
                Text(
                  'Document checklist — your advisor updates each item as the sale progresses.',
                  style: KsnText.labelSm.variant,
                ),
                const SizedBox(height: 12),
                for (final document in _kDocuments) ...[
                  _documentRow(document, documentDone(document.from)),
                  if (document != _kDocuments.last) const SizedBox(height: 10),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (!cancelled) ...[
            Consumer(
              builder: (context, ref, _) {
                final packet = ref
                    .watch(handoverPacketProvider(current.reference))
                    .valueOrNull;
                final readyLabel = packet == null
                    ? ''
                    : ' (${packet.readyCount}/${packet.total} ready)';
                return KsnButton(
                  key: const ValueKey('reservation-handover-link'),
                  label: 'View my handover packet$readyLabel',
                  icon: Icons.folder_open_outlined,
                  style: KsnButtonStyle.tonal,
                  height: 46,
                  onPressed: () => context.push(
                    '/buyer/reservations/${current.reference}/handover',
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
          ],
          KsnCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'HELD PARCEL',
                  style: KsnText.labelSm.variant.copyWith(letterSpacing: 1.1),
                ),
                const SizedBox(height: 8),
                NegotiationListingSummary(
                  listing: listing,
                  listingId: current.listingId,
                ),
                const SizedBox(height: 12),
                Text(
                  price == null ? 'Price on request' : php(price),
                  style: KsnText.headlineSm.tabular.colored(KsnColors.primary),
                ),
                const SizedBox(height: 2),
                Text(
                  listing == null
                      ? 'This listing is no longer public.'
                      : '${sqm(listing.areaSqm.round())} · ${listing.propertyType}',
                  style: KsnText.labelMd.variant,
                ),
                const SizedBox(height: 12),
                const KsnDivider(),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _miniLabel('REFERENCE'),
                          const SizedBox(height: 2),
                          Text(
                            current.reference,
                            style: KsnText.bodyMd.weight(FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _miniLabel(closed ? 'RESERVED ON' : 'HELD UNTIL'),
                          const SizedBox(height: 2),
                          Text(
                            closed
                                ? negotiationDateLabel(current.reservedAt)
                                : holdDate,
                            style: KsnText.bodyMd.weight(FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const KsnDivider(),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      _methodIcon(current.method),
                      size: 16,
                      color: KsnColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${reservationMethodLabel(current.method)} · ${php(current.fee)} fee',
                        style: KsnText.bodyMd.variant,
                      ),
                    ),
                  ],
                ),
                if (current.contactName.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    '${current.contactName.trim()} · ${current.contactEmail.trim()}',
                    style: KsnText.labelSm.variant,
                  ),
                ],
                const SizedBox(height: 16),
                if (listing != null) ...[
                  KsnButton(
                    label: 'View parcel',
                    style: KsnButtonStyle.outlined,
                    trailingIcon: Icons.arrow_outward,
                    height: 44,
                    onPressed: () => context.push('/property/${listing.id}'),
                  ),
                  const SizedBox(height: 8),
                ],
                if (!closed) ...[
                  KsnButton(
                    label: _busy == 'cancel'
                        ? 'Cancelling…'
                        : 'Cancel reservation',
                    icon: Icons.cancel_outlined,
                    style: KsnButtonStyle.outlined,
                    height: 44,
                    onPressed: busy ? null : () => _cancel(current, listing),
                  ),
                ],
                const SizedBox(height: 12),
                Center(
                  child: Text(
                    'Stages are updated by your KSN advisor as each step is completed.',
                    textAlign: TextAlign.center,
                    style: KsnText.labelSm.variant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stageRow(
    int index,
    ({String value, String label, String description}) stage,
    String state, {
    required bool last,
  }) {
    final Widget marker = switch (state) {
      'done' => const Icon(Icons.check, size: 14, color: KsnColors.onPrimary),
      'released' => const Icon(
        Icons.close,
        size: 14,
        color: KsnColors.tertiary,
      ),
      'current' => Container(
        width: 8,
        height: 8,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: KsnColors.primary,
        ),
      ),
      _ => Text(
        '${index + 1}',
        style: KsnText.labelSm
            .colored(KsnColors.onSurfaceVariant)
            .weight(FontWeight.w700),
      ),
    };
    final Color bg = switch (state) {
      'done' => KsnColors.primary,
      'current' => KsnColors.surfaceLow,
      'released' => KsnColors.secondaryContainer,
      _ => Colors.transparent,
    };
    final Color border = switch (state) {
      'done' || 'current' => KsnColors.primary,
      'released' => KsnColors.secondary.withValues(alpha: .4),
      _ => KsnColors.outlineVariant,
    };
    final Color lineColor = state == 'done'
        ? KsnColors.primary.withValues(alpha: .25)
        : KsnColors.onSurface.withValues(alpha: .1);
    final Widget chip = switch (state) {
      'done' => const KsnPill('Complete'),
      'current' => KsnPill(
        'In progress',
        bg: KsnColors.warmSand.withValues(alpha: .45),
        fg: KsnColors.onWarmSand,
      ),
      'released' => KsnPill(
        'Stopped',
        bg: KsnColors.secondaryContainer,
        fg: KsnColors.tertiary,
      ),
      _ => KsnPill(
        'Waiting',
        bg: KsnColors.surfaceContainer,
        fg: KsnColors.onSurfaceVariant,
      ),
    };
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 27,
            child: Column(
              children: [
                Container(
                  width: 27,
                  height: 27,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: bg,
                    border: Border.all(color: border),
                  ),
                  alignment: Alignment.center,
                  child: marker,
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 1,
                      margin: const EdgeInsets.only(top: 4),
                      color: lineColor,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        stage.label,
                        style: KsnText.bodyMd.weight(FontWeight.w700),
                      ),
                      chip,
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(stage.description, style: KsnText.labelMd.variant),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _scheduleRow(
    String title,
    String subtitle,
    String amount, {
    bool muted = false,
  }) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: KsnText.bodyMd.weight(FontWeight.w600)),
            const SizedBox(height: 2),
            Text(subtitle, style: KsnText.labelSm.variant),
          ],
        ),
      ),
      const SizedBox(width: 8),
      Text(
        amount,
        style: KsnText.bodyMd.tabular
            .weight(FontWeight.w700)
            .colored(muted ? KsnColors.onSurfaceVariant : KsnColors.onSurface),
      ),
    ],
  );

  Widget _documentRow(
    ({String label, String note, int from}) document,
    bool done,
  ) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: 18,
        height: 18,
        margin: const EdgeInsets.only(top: 2),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: done ? KsnColors.primary : Colors.transparent,
          border: Border.all(
            color: done ? KsnColors.primary : KsnColors.outlineVariant,
          ),
        ),
        alignment: Alignment.center,
        child: done
            ? const Icon(Icons.check, size: 12, color: KsnColors.onPrimary)
            : null,
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              document.label,
              style: KsnText.bodyMd
                  .weight(FontWeight.w600)
                  .colored(
                    done ? KsnColors.onSurface : KsnColors.onSurfaceVariant,
                  ),
            ),
            Text(document.note, style: KsnText.labelSm.variant),
          ],
        ),
      ),
    ],
  );

  Widget _miniLabel(String text) =>
      Text(text, style: KsnText.labelSm.variant.copyWith(letterSpacing: .8));
}
