import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/auth_controller.dart';
import '../../auth/auth_policy.dart';
import '../../data/repositories/repo_errors.dart';
import '../../models/listing.dart';
import '../../models/negotiation.dart';
import '../../router/navigation.dart';
import '../../state/listings_providers.dart';
import '../../state/offers_providers.dart';
import '../../state/reservations_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';
import 'buyer_account.dart' show LotSummary;
import 'negotiation_common.dart';

class OfferStatusBadge extends StatelessWidget {
  const OfferStatusBadge(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final label = offerStatusLabel(status);
    switch (status) {
      case 'accepted':
        return KsnPill(label, icon: Icons.check_circle_outline);
      case 'declined':
        return KsnPill.error(label);
      case 'withdrawn':
        return KsnPill(
          label,
          bg: KsnColors.surfaceContainer,
          fg: KsnColors.onSurfaceVariant,
        );
      default:
        return KsnPill.sand(label);
    }
  }
}

int _suggestedOffer(int? price) =>
    price == null ? 100000 : ((price * 0.95) / 10000).round() * 10000;

// ───────────────────────── Make an offer ─────────────────────────

class MakeOfferScreen extends ConsumerWidget {
  const MakeOfferScreen({super.key, required this.lotId});
  final String lotId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final async = ref.watch(listingsProvider);
    final catalog = async.valueOrNull ?? const <Listing>[];
    final listing = findNegotiationListing(catalog, lotId);
    if (!auth.isSignedIn) {
      return NegotiationAuthGate(
        title: 'Make an offer',
        redirectPath: '/property/$lotId/offer',
        heading: 'Sign in to make an offer.',
        message:
            'Offers are saved to your account and need a signed-in buyer. Sign in, or create one in a few seconds, and we will bring you straight back here.',
        listing: listing,
        listingId: lotId,
      );
    }
    if (listing == null) {
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              KsnHeader(title: 'Make an offer', onBack: () => ksnPop(context)),
              Expanded(
                child: switch (async) {
                  AsyncLoading() => const KsnLoading(
                    label: 'Loading listing…',
                  ),
                  AsyncError(:final error) => KsnErrorView(
                    message: repositoryErrorMessage(
                      error,
                      'Unable to load this listing. Check your connection and try again.',
                    ),
                    onRetry: () => ref.read(listingsProvider.notifier).refresh(),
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
    final existing = ref.watch(activeOfferForListingProvider(lotId));
    if (existing != null) {
      return _ExistingOfferScreen(offer: existing, listing: listing);
    }
    return _MakeOfferForm(key: ValueKey(listing.id), listing: listing);
  }
}

class _ExistingOfferScreen extends StatelessWidget {
  const _ExistingOfferScreen({required this.offer, required this.listing});
  final Offer offer;
  final Listing listing;

  @override
  Widget build(BuildContext context) => KsnPage(
    title: 'Offer in progress',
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
            Icons.handshake_outlined,
            color: KsnColors.primary,
            size: 26,
          ),
        ),
        const SizedBox(height: 16),
        Text('Offer in progress', style: KsnText.labelMd.variant),
        const SizedBox(height: 4),
        Text('You already have an offer on this lot.', style: KsnText.headlineSm),
        const SizedBox(height: 8),
        Text(
          '${offer.reference} · ${php(offer.amount)} · waiting on the table. One active negotiation per parcel keeps things clear.',
          style: KsnText.bodyMd.variant,
        ),
        const SizedBox(height: 24),
        KsnButton(
          label: 'View your offer',
          icon: Icons.open_in_new,
          onPressed: () =>
              context.pushReplacement('/buyer/offers/${offer.reference}'),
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

class _MakeOfferForm extends ConsumerStatefulWidget {
  const _MakeOfferForm({super.key, required this.listing});
  final Listing listing;

  @override
  ConsumerState<_MakeOfferForm> createState() => _MakeOfferFormState();
}

class _MakeOfferFormState extends ConsumerState<_MakeOfferForm> {
  late final TextEditingController _amount;
  final _message = TextEditingController();
  late final TextEditingController _name;
  late final TextEditingController _email;
  late final TextEditingController _phone;
  String _terms = 'bank';
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(authProvider).profile;
    _amount = TextEditingController(
      text: '${_suggestedOffer(widget.listing.price)}',
    );
    _name = TextEditingController(text: profile?.name ?? '');
    _email = TextEditingController(text: profile?.email ?? '');
    _phone = TextEditingController(text: profile?.phone ?? '');
  }

  @override
  void dispose() {
    _amount.dispose();
    _message.dispose();
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  int get _amountValue {
    final digits = _amount.text.replaceAll(RegExp(r'[^\d]'), '');
    return int.tryParse(digits) ?? 0;
  }

  void _setAmount(int value) {
    final text = '$value';
    _amount.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    setState(() {});
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final offer = await ref
          .read(offersProvider.notifier)
          .create(
            listingId: widget.listing.id,
            amount: _amountValue,
            terms: _terms,
            message: _message.text.trim(),
            name: _name.text.trim(),
            email: _email.text.trim(),
            phone: normalizePhone(_phone.text) ?? _phone.text.trim(),
          );
      if (!mounted) return;
      showKsnToast(
        context,
        'Offer ${offer.reference} submitted and saved to your account.',
      );
      context.pushReplacement('/buyer/offers/${offer.reference}');
    } on KsnActionException catch (e) {
      if (mounted) showKsnToast(context, e.message);
    } catch (_) {
      if (mounted) {
        showKsnToast(
          context,
          'Something went wrong with your offer. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    final price = listing.price;
    final amountValue = _amountValue;
    final percent = price != null && price > 0
        ? (amountValue / price * 100).round()
        : 0;
    final amountError = amountValue == 0
        ? null
        : amountValue < 100000
        ? 'Enter an offer of at least ₱100,000.'
        : (price != null && amountValue > price * 1.2)
        ? 'Your offer cannot exceed 120% of the asking price.'
        : null;
    final emailProblem = _email.text.trim().isEmpty
        ? null
        : emailError(_email.text);
    final phoneProblem = _phone.text.trim().isEmpty
        ? null
        : phoneError(_phone.text);
    final nameProblem = _name.text.trim().isEmpty
        ? null
        : (_name.text.trim().length <= 1 ? 'Enter your full name.' : null);
    final detailsReady =
        _name.text.trim().length > 1 &&
        emailError(_email.text) == null &&
        phoneError(_phone.text) == null;
    final valid =
        !_submitting &&
        amountValue >= 100000 &&
        (price == null || amountValue <= price * 1.2) &&
        detailsReady;
    final messageLen = _message.text.characters.length;

    return KsnPage(
      title: 'Make an offer',
      subtitle: listing.title,
      onBack: () => ksnPop(context),
      bottom: KsnButton(
        label: _submitting ? 'Submitting…' : 'Submit offer',
        icon: Icons.verified_user_outlined,
        onPressed: valid ? _submit : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KsnCard(
            padding: const EdgeInsets.all(12),
            child: LotSummary(lot: listing),
          ),
          const SizedBox(height: 20),
          Text('Put your figure on the table.', style: KsnText.headlineMd),
          const SizedBox(height: 6),
          Text(
            '${listing.title} · ${price == null ? 'asking price unconfirmed' : 'asking ${php(price)}'}',
            style: KsnText.bodyMd.variant,
          ),
          const SizedBox(height: 20),
          KsnTextField(
            label: 'Your offer',
            hint: '${_suggestedOffer(price)}',
            controller: _amount,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(12),
            ],
            onChanged: (_) => setState(() {}),
            errorText: amountError,
          ),
          if (price != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final ratio in const [0.95, 0.9, 1.0])
                  Builder(
                    builder: (_) {
                      final value = ((price * ratio) / 10000).round() * 10000;
                      return KsnChip(
                        '${(ratio * 100).round()}% · ${php(value)}',
                        compact: true,
                        selected: amountValue == value,
                        onTap: () => _setAmount(value),
                      );
                    },
                  ),
              ],
            ),
          ],
          if (percent > 0) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                '$percent% of asking',
                style: KsnText.labelSm.variant,
              ),
            ),
          ],
          const SizedBox(height: 20),
          Text('How you will pay', style: KsnText.labelMd.variant),
          const SizedBox(height: 8),
          for (final option in kOfferTerms) ...[
            _SelectionTile(
              label: option.label,
              note: option.note,
              selected: _terms == option.value,
              onTap: () => setState(() => _terms = option.value),
            ),
            if (option != kOfferTerms.last) const SizedBox(height: 8),
          ],
          const SizedBox(height: 20),
          KsnTextField(
            label: 'Note to the seller (optional)',
            hint: 'Timeline, conditions, or why this parcel fits.',
            controller: _message,
            maxLines: 4,
            inputFormatters: [LengthLimitingTextInputFormatter(400)],
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '$messageLen / 400',
              style: KsnText.labelSm.colored(
                messageLen > 400 ? KsnColors.error : KsnColors.outline,
              ),
            ),
          ),
          const SizedBox(height: 12),
          KsnTextField(
            label: 'Name',
            controller: _name,
            errorText: nameProblem,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          KsnTextField(
            label: 'Email',
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            errorText: emailProblem,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          KsnTextField(
            label: 'Phone',
            hint: phoneHint,
            controller: _phone,
            keyboardType: TextInputType.phone,
            errorText: phoneProblem,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          const KsnNotice(
            message:
                "Offers are saved to your account. In this prototype, the seller's response is simulated — no real seller is notified.",
          ),
        ],
      ),
    );
  }
}

class _SelectionTile extends StatelessWidget {
  const _SelectionTile({
    required this.label,
    required this.note,
    required this.selected,
    required this.onTap,
  });

  final String label, note;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => KsnCard(
    onTap: onTap,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    color: selected
        ? KsnColors.primaryContainer.withValues(alpha: .55)
        : KsnColors.surface,
    borderColor: selected ? KsnColors.primary : KsnColors.outlineVariant,
    radius: KsnRadius.md,
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: KsnText.bodyMd.weight(FontWeight.w700),
              ),
              const SizedBox(height: 2),
              Text(note, style: KsnText.labelSm.variant),
            ],
          ),
        ),
        Icon(
          selected ? Icons.check_circle : Icons.radio_button_unchecked,
          size: 20,
          color: selected ? KsnColors.primary : KsnColors.outlineVariant,
        ),
      ],
    ),
  );
}

// ───────────────────────── My offers ─────────────────────────

class MyOffersScreen extends ConsumerStatefulWidget {
  const MyOffersScreen({super.key});

  @override
  ConsumerState<MyOffersScreen> createState() => _MyOffersScreenState();
}

class _MyOffersScreenState extends ConsumerState<MyOffersScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final async = ref.watch(offersProvider);
    final catalog = ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];
    final offers = async.valueOrNull ?? const <Offer>[];
    final active = offers.where((o) => o.isActive).toList();
    final settled = offers.where((o) => !o.isActive).toList();
    final tab = _tab.clamp(0, 1);
    final shown = tab == 0 ? active : settled;

    Widget body;
    if (!auth.isSignedIn) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: [
            const KsnEmptyView(
              message: 'Sign in to see your offers.',
              icon: Icons.handshake_outlined,
            ),
            const SizedBox(height: 8),
            KsnButton(
              label: 'Sign in',
              onPressed: () => context.push(
                '$kLoginRoute&redirect=${Uri.encodeQueryComponent('/buyer/offers')}',
              ),
            ),
          ],
        ),
      );
    } else if (async.isLoading && offers.isEmpty) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: KsnLoading(label: 'Loading your offers…'),
      );
    } else if (async.hasError && offers.isEmpty) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: KsnErrorView(
          message: repositoryErrorMessage(
            async.error,
            'Unable to load your offers. Check your connection and try again.',
          ),
          onRetry: () => ref.read(offersProvider.notifier).refresh(),
        ),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KsnTabBarLite(
            tabs: [
              'Active (${active.length})',
              'Settled (${settled.length})',
            ],
            index: tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: 16),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: KsnEmptyView(
                message: tab == 0
                    ? 'No active offers. Open any parcel and choose Make an offer.'
                    : 'No settled offers yet. Declined, withdrawn, and accepted offers appear here.',
                icon: Icons.handshake_outlined,
              ),
            )
          else
            for (final offer in shown) ...[
              _offerCard(
                offer,
                findNegotiationListing(catalog, offer.listingId),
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
      title: 'Your offers',
      subtitle: active.isEmpty
          ? 'Negotiations saved to your account'
          : '${active.length} active negotiation${active.length == 1 ? '' : 's'}',
      onBack: () => ksnPop(context),
      child: body,
    );
  }

  Widget _offerCard(Offer offer, Listing? listing) {
    final price = listing?.price;
    final percent = price != null && price > 0
        ? (offer.amount / price * 100).round()
        : null;
    final detail = offer.isActive && offer.isCountered
        ? 'Seller countered at ${php(offer.counterAmount ?? 0)}'
        : offer.isSubmitted
        ? 'Submitted ${negotiationDateLabel(offer.createdAt)} · awaiting seller'
        : '${negotiationDateLabel(offer.respondedAt ?? offer.createdAt)} · no action needed';
    return KsnCard(
      onTap: () => context.push('/buyer/offers/${offer.reference}'),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              OfferStatusBadge(offer.status),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  offer.reference,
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
            listingId: offer.listingId,
          ),
          const SizedBox(height: 12),
          const KsnDivider(),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(php(offer.amount), style: KsnText.headlineSm.tabular),
                    const SizedBox(height: 2),
                    Text(
                      percent == null
                          ? offerTermsLabel(offer.terms)
                          : '$percent% of asking · ${offerTermsLabel(offer.terms)}',
                      style: KsnText.labelSm.variant,
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_outward,
                size: 18,
                color: KsnColors.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(detail, style: KsnText.labelMd.variant),
        ],
      ),
    );
  }
}

// ───────────────────────── Offer detail ─────────────────────────

class OfferDetailScreen extends ConsumerStatefulWidget {
  const OfferDetailScreen({super.key, required this.reference});
  final String reference;

  @override
  ConsumerState<OfferDetailScreen> createState() => _OfferDetailScreenState();
}

class _OfferDetailScreenState extends ConsumerState<OfferDetailScreen> {
  String? _busy;

  Future<void> _simulate(Offer offer) async {
    if (_busy != null) return;
    setState(() => _busy = 'simulate');
    try {
      final updated = await ref
          .read(offersProvider.notifier)
          .simulateReview(offer.reference);
      if (!mounted) return;
      final counter = updated.counterAmount;
      showKsnToast(
        context,
        counter != null
            ? 'Simulated seller counter at ${php(counter)}.'
            : 'Simulated seller response recorded.',
      );
    } on KsnActionException catch (e) {
      if (mounted) showKsnToast(context, e.message);
    } catch (_) {
      if (mounted) {
        showKsnToast(
          context,
          'Something went wrong with your offer. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _respond(Offer offer, {required bool accept}) async {
    if (_busy != null) return;
    setState(() => _busy = 'respond');
    try {
      await ref
          .read(offersProvider.notifier)
          .respond(offer.reference, accept: accept);
      if (!mounted) return;
      showKsnToast(
        context,
        accept
            ? 'Counteroffer accepted. Your offer is now accepted.'
            : 'Counteroffer declined. The offer is closed.',
      );
    } on KsnActionException catch (e) {
      if (mounted) showKsnToast(context, e.message);
    } catch (_) {
      if (mounted) {
        showKsnToast(
          context,
          'Something went wrong with your offer. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _withdraw(Offer offer) async {
    if (_busy != null) return;
    final ok = await showNegotiationConfirm(
      context,
      title: 'Take ${offer.reference} off the table?',
      message:
          'Your offer is withdrawn and the parcel stays open to other buyers. This cannot be undone.',
      confirmLabel: 'Withdraw offer',
      cancelLabel: 'Keep offer',
    );
    if (!ok || !mounted) return;
    setState(() => _busy = 'withdraw');
    try {
      await ref.read(offersProvider.notifier).withdraw(offer.reference);
      if (!mounted) return;
      showKsnToast(context, 'Offer withdrawn. The parcel is open to other buyers.');
    } on KsnActionException catch (e) {
      if (mounted) showKsnToast(context, e.message);
    } catch (_) {
      if (mounted) {
        showKsnToast(
          context,
          'Something went wrong with your offer. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(offersProvider);
    final catalog = ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];
    final offers = async.valueOrNull ?? const <Offer>[];
    Offer? offer;
    for (final item in offers) {
      if (item.reference == widget.reference) {
        offer = item;
        break;
      }
    }
    if (offer == null) {
      if (async.isLoading) {
        return KsnPage(
          title: 'Offer ${widget.reference}',
          onBack: () => ksnPop(context, fallback: '/buyer/offers'),
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: KsnLoading(label: 'Loading your offer…'),
          ),
        );
      }
      if (async.hasError) {
        return KsnPage(
          title: 'Offer ${widget.reference}',
          onBack: () => ksnPop(context, fallback: '/buyer/offers'),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: KsnErrorView(
              message: repositoryErrorMessage(
                async.error,
                'Unable to load your offer. Check your connection and try again.',
              ),
              onRetry: () => ref.read(offersProvider.notifier).refresh(),
            ),
          ),
        );
      }
      return KsnPage(
        title: 'Offer ${widget.reference}',
        onBack: () => ksnPop(context, fallback: '/buyer/offers'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 24),
            const KsnEmptyView(
              message:
                  'We could not find that offer. This offer may not belong to your account, or it may have been removed.',
              icon: Icons.handshake_outlined,
            ),
            const SizedBox(height: 8),
            KsnButton(
              label: 'View your offers',
              onPressed: () => context.go('/buyer/offers'),
            ),
          ],
        ),
      );
    }

    final listing = findNegotiationListing(catalog, offer.listingId);
    final reservation = ref.watch(
      activeReservationForListingProvider(offer.listingId),
    );
    final price = listing?.price;
    final percent = price != null && price > 0
        ? (offer.amount / price * 100).round()
        : null;
    final diff = price != null && price > 0
        ? '${((offer.amount - price) / price * 100).round()}%'
        : '—';
    final reversedHistory = offer.history.reversed.toList();
    final busy = _busy != null;

    Widget? bottom;
    if (offer.isAccepted) {
      if (reservation != null) {
        bottom = KsnButton(
          label: 'View reservation',
          icon: Icons.verified_user_outlined,
          onPressed: () =>
              context.push('/buyer/reservations/${reservation.reference}'),
        );
      } else if (listing != null) {
        bottom = KsnButton(
          label: 'Reserve this lot',
          icon: Icons.handshake_outlined,
          onPressed: () => context.push('/property/${listing.id}/reserve'),
        );
      }
    }

    return KsnPage(
      title: 'Offer ${offer.reference}',
      subtitle: listing?.title ?? 'Listing no longer public',
      onBack: () => ksnPop(context, fallback: '/buyer/offers'),
      bottom: bottom,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  listing?.title ?? 'Listing ${offer.listingId}',
                  style: KsnText.headlineSm,
                ),
              ),
              const SizedBox(width: 8),
              OfferStatusBadge(offer.status),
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
                  'Offered ${negotiationDateLabel(offer.createdAt)}',
                  style: KsnText.labelMd.variant,
                ),
              ),
            ],
          ),
          if (offer.isAccepted) ...[
            const SizedBox(height: 16),
            KsnCard(
              color: KsnColors.primaryContainer.withValues(alpha: .55),
              borderColor: KsnColors.primaryContainer,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.auto_awesome,
                    size: 18,
                    color: KsnColors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Offer accepted.',
                          style: KsnText.titleMd.colored(KsnColors.primary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'The negotiation is saved to your account. You can reserve the lot next, or message your advisor to arrange next steps.',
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
                Text(
                  'YOUR FIGURE',
                  style: KsnText.labelSm.variant.copyWith(letterSpacing: 1.1),
                ),
                const SizedBox(height: 4),
                Text(php(offer.amount), style: KsnText.headlineMd.tabular),
                const SizedBox(height: 6),
                Text(
                  price == null
                      ? 'Asking price unconfirmed · ${offerTermsLabel(offer.terms)}'
                      : 'Asking ${php(price)} · your offer is $percent% of asking · ${offerTermsLabel(offer.terms)}',
                  style: KsnText.labelMd.variant,
                ),
                const SizedBox(height: 14),
                const KsnDivider(),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _figureStat(
                        'Asking price',
                        price == null ? '—' : php(price),
                      ),
                    ),
                    Expanded(
                      child: _figureStat('Your offer', php(offer.amount)),
                    ),
                    Expanded(child: _figureStat('Difference', diff)),
                  ],
                ),
                if (offer.isCountered && offer.counterAmount != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: KsnColors.secondaryContainer,
                      borderRadius: BorderRadius.circular(KsnRadius.md),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "SELLER'S COUNTER",
                          style: KsnText.labelSm
                              .colored(KsnColors.secondary)
                              .weight(FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          php(offer.counterAmount!),
                          style: KsnText.headlineSm.tabular,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: KsnButton(
                                label: _busy == 'respond'
                                    ? 'Saving…'
                                    : 'Accept counter',
                                height: 44,
                                onPressed: busy
                                    ? null
                                    : () => _respond(offer!, accept: true),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: KsnButton(
                                label: 'Decline',
                                style: KsnButtonStyle.outlined,
                                height: 44,
                                onPressed: busy
                                    ? null
                                    : () => _respond(offer!, accept: false),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
                if (offer.message.trim().isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const KsnDivider(),
                  const SizedBox(height: 12),
                  Text(
                    'YOUR NOTE TO THE SELLER',
                    style: KsnText.labelSm.variant.copyWith(
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '“${offer.message.trim()}”',
                    style: KsnText.bodyMd.variant,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          KsnCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'NEGOTIATION TRAIL',
                  style: KsnText.labelSm.variant.copyWith(letterSpacing: 1.1),
                ),
                const SizedBox(height: 4),
                Text('Every turn of the table', style: KsnText.titleMd),
                const SizedBox(height: 14),
                if (reversedHistory.isEmpty)
                  Text('Offer submitted', style: KsnText.bodyMd)
                else
                  for (var i = 0; i < reversedHistory.length; i++)
                    _trailRow(
                      reversedHistory[i],
                      latest: i == 0,
                      last: i == reversedHistory.length - 1,
                    ),
                if (offer.isSubmitted) ...[
                  const SizedBox(height: 8),
                  const KsnDivider(),
                  const SizedBox(height: 10),
                  Text(
                    "Prototype control — record the seller's simulated response to this offer.",
                    style: KsnText.labelSm.variant,
                  ),
                  const SizedBox(height: 10),
                  KsnButton(
                    label: _busy == 'simulate'
                        ? 'Recording…'
                        : 'Simulate seller response',
                    style: KsnButtonStyle.outlined,
                    height: 44,
                    onPressed: busy ? null : () => _simulate(offer!),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          KsnCard(
            padding: const EdgeInsets.all(12),
            onTap: listing == null
                ? null
                : () => context.push('/property/${listing.id}'),
            child: NegotiationListingSummary(
              listing: listing,
              listingId: offer.listingId,
            ),
          ),
          if (offer.isActive) ...[
            const SizedBox(height: 16),
            KsnButton(
              label: _busy == 'withdraw'
                  ? 'Withdrawing…'
                  : 'Withdraw this offer',
              style: KsnButtonStyle.outlined,
              icon: Icons.remove_circle_outline,
              onPressed: busy ? null : () => _withdraw(offer!),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            'Offers are saved to your account. In this prototype, seller responses are simulated and no real seller is notified.',
            style: KsnText.labelSm.variant,
          ),
        ],
      ),
    );
  }

  Widget _figureStat(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label.toUpperCase(),
        style: KsnText.labelSm.variant.copyWith(letterSpacing: .8),
      ),
      const SizedBox(height: 4),
      Text(value, style: KsnText.titleMd.tabular),
    ],
  );

  Widget _trailRow(
    OfferEvent event, {
    required bool latest,
    required bool last,
  }) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 8,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: latest
                        ? KsnColors.primary
                        : KsnColors.surfaceContainer,
                  ),
                ),
              ),
              if (!last)
                Expanded(
                  child: Container(
                    width: 1,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color: KsnColors.surfaceContainer,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: last ? 0 : 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.label,
                  style: KsnText.bodyMd.weight(FontWeight.w700),
                ),
                if (event.note != null) ...[
                  const SizedBox(height: 2),
                  Text(event.note!, style: KsnText.labelMd.variant),
                ],
                const SizedBox(height: 2),
                Text(
                  negotiationDateLabel(event.at).toUpperCase(),
                  style: KsnText.labelSm.variant,
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
