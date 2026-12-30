import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/auth_controller.dart';
import '../../auth/auth_policy.dart';
import '../../data/repositories/repo_errors.dart';
import '../../data/schedule.dart';
import '../../models/listing.dart';
import '../../models/negotiation.dart';
import '../../router/navigation.dart';
import '../../state/listings_providers.dart';
import '../../state/messages_providers.dart';
import '../../state/offers_providers.dart';
import '../../state/reservations_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';
import 'buyer_account.dart' show LotSummary;
import 'negotiation_common.dart';

class OfferStatusBadge extends StatelessWidget {
  const OfferStatusBadge(this.status, {super.key, this.label});
  final String status;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final resolved = label ?? offerStatusLabel(status);
    switch (status) {
      case 'accepted':
        return KsnPill(resolved, icon: Icons.check_circle_outline);
      case 'declined':
        return KsnPill.error(resolved);
      case 'withdrawn':
        return KsnPill(
          resolved,
          bg: KsnColors.surfaceContainer,
          fg: KsnColors.onSurfaceVariant,
        );
      default:
        return KsnPill.sand(resolved);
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
        Text(
          'You already have an offer on this lot.',
          style: KsnText.headlineSm,
        ),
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
            label: 'Note to the advisor (optional)',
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
                "Offers are saved to your account and sent to the listing's advisor for review.",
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
              Text(label, style: KsnText.bodyMd.weight(FontWeight.w700)),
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
  String? _counterRef;
  String? _counterError;
  String? _busyRef;
  final _revision = TextEditingController();

  @override
  void dispose() {
    _revision.dispose();
    super.dispose();
  }

  int _suggestedRevision(Offer offer) {
    final counter = offer.counterAmount ?? offer.amount;
    final midpoint = ((offer.amount + counter) / 2 / 10000).round() * 10000;
    if (midpoint < offer.amount) return offer.amount;
    if (midpoint > counter) return counter;
    return midpoint;
  }

  void _toggleCounter(Offer offer) {
    setState(() {
      if (_counterRef == offer.reference) {
        _counterRef = null;
        _counterError = null;
      } else {
        _counterRef = offer.reference;
        _counterError = null;
        _revision.text = '${_suggestedRevision(offer)}';
      }
    });
  }

  Future<void> _sendCounter(Offer offer) async {
    if (_busyRef != null) return;
    final amount = int.tryParse(
      _revision.text.replaceAll(RegExp(r'[^0-9]'), ''),
    );
    final counter = offer.counterAmount ?? 0;
    String? error;
    if (amount == null || amount < 100000) {
      error = 'Enter a revised offer of at least ₱100,000.';
    } else if (amount < offer.amount) {
      error = 'Your revised offer cannot be lower than your current offer.';
    } else if (amount > counter) {
      error = 'Enter no more than the seller’s counter of ${php(counter)}.';
    }
    if (error != null) {
      setState(() => _counterError = error);
      return;
    }
    setState(() {
      _busyRef = offer.reference;
      _counterError = null;
    });
    try {
      await ref
          .read(offersProvider.notifier)
          .counter(offer.reference, amount: amount!);
      if (!mounted) return;
      setState(() {
        _counterRef = null;
        _revision.clear();
      });
      showKsnToast(
        context,
        'Sent revised offer ${php(amount)} to your advisor',
      );
    } on KsnActionException catch (e) {
      if (mounted) setState(() => _counterError = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _counterError =
              'Something went wrong with your offer. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busyRef = null);
    }
  }

  Future<void> _respond(Offer offer, {required bool accept}) async {
    if (_busyRef != null) return;
    setState(() => _busyRef = offer.reference);
    try {
      await ref
          .read(offersProvider.notifier)
          .respond(offer.reference, accept: accept);
      if (!mounted) return;
      showKsnToast(
        context,
        accept
            ? 'Counteroffer accepted! Proceed to lock ₱20k GCash hold.'
            : 'Counteroffer declined',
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
      if (mounted) setState(() => _busyRef = null);
    }
  }

  String? _advisorNote(Offer offer) {
    for (final event in offer.history.reversed) {
      if (event.label.startsWith('Advisor countered') &&
          event.note != null &&
          event.note!.trim().isNotEmpty) {
        return event.note!.trim();
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final async = ref.watch(offersProvider);
    final catalog =
        ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];
    final offers = async.valueOrNull ?? const <Offer>[];
    final threads =
        ref.watch(messagesProvider).valueOrNull ?? const <InquiryThread>[];
    final counters = offers.where((o) => o.isCountered).toList();
    final pending = offers.where((o) => o.isSubmitted).toList();
    final tab = _tab.clamp(0, 2);
    final selected = switch (tab) {
      0 => offers,
      1 => counters,
      _ => pending,
    };
    final shown = [...selected]
      ..sort((a, b) {
        final active = (a.isActive ? 0 : 1) - (b.isActive ? 0 : 1);
        if (active != 0) return active;
        return b.createdAt.compareTo(a.createdAt);
      });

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
              'All (${offers.length})',
              'Counter Received (${counters.length})',
              'Pending (${pending.length})',
            ],
            index: tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: 16),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: KsnEmptyView(
                message: switch (tab) {
                  0 =>
                    'No offers yet. Open any parcel and choose Make an offer.',
                  1 => 'No seller counters waiting for your response.',
                  _ => 'No offers awaiting a seller response.',
                },
                icon: Icons.handshake_outlined,
              ),
            )
          else
            for (final offer in shown) ...[
              _offerCard(
                offer,
                findNegotiationListing(catalog, offer.listingId),
                threads,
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
      title: 'Offers & counters',
      trailing: counters.isEmpty
          ? null
          : KsnPill(
              '${counters.length} counter${counters.length == 1 ? '' : 's'}',
            ),
      onBack: () => ksnPop(context),
      child: body,
    );
  }

  Widget _offerCard(
    Offer offer,
    Listing? listing,
    List<InquiryThread> threads,
  ) {
    if (offer.isCountered && offer.counterAmount != null) {
      return _counterCard(offer, listing, offer.counterAmount!);
    }
    if (offer.isAccepted) {
      return _acceptedCard(offer, listing);
    }
    if (offer.isSubmitted) {
      return _pendingCard(offer, listing, threads);
    }
    return _settledCard(offer, listing);
  }

  Widget _counterCard(Offer offer, Listing? listing, int counter) {
    final price = listing?.price;
    final expiry = offer.expiryLabel();
    final expired = offer.isExpired();
    final note = _advisorNote(offer);
    final busy = _busyRef != null;
    final showForm = _counterRef == offer.reference;
    final delta = counter - offer.amount;
    final ask = _askPercentLabel(counter, price);
    return KsnCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: KsnPill(
                  expired ? 'Counter Expired' : 'Counter Received',
                  wrapLabel: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  expiry ?? 'Awaiting your response',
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
            onTap: listing == null
                ? null
                : () => context.push('/property/${listing.id}'),
          ),
          const SizedBox(height: 6),
          Text(
            'Agent: KSN Property Finder · Verified advisor',
            style: KsnText.labelSm.variant,
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: KsnColors.surface,
              borderRadius: BorderRadius.circular(KsnRadius.md),
              border: Border.all(
                color: KsnColors.outlineVariant.withValues(alpha: .6),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _figureColumn(
                    'Your offer',
                    php(offer.amount),
                    offerTermsLabel(offer.terms),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _figureColumn(
                    'Seller counter',
                    php(counter),
                    ask.isEmpty
                        ? _signedDelta(delta)
                        : '${_signedDelta(delta)} ($ask)',
                    highlight: true,
                  ),
                ),
              ],
            ),
          ),
          if (note != null) ...[
            const SizedBox(height: 10),
            Text('“$note”', style: KsnText.bodyMd.variant),
          ],
          if (showForm && !expired) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: KsnColors.surface,
                borderRadius: BorderRadius.circular(KsnRadius.md),
                border: Border.all(color: KsnColors.primary),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KsnTextField(
                    label: 'Your revised offer (₱)',
                    controller: _revision,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9]')),
                    ],
                    errorText: _counterError,
                    onChanged: (_) {
                      if (_counterError != null) {
                        setState(() => _counterError = null);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: KsnButton(
                          label: 'Cancel',
                          style: KsnButtonStyle.outlined,
                          height: 44,
                          onPressed: busy ? null : () => _toggleCounter(offer),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: KsnButton(
                          label: _busyRef == offer.reference
                              ? 'Sending…'
                              : 'Send counter',
                          height: 44,
                          onPressed: busy ? null : () => _sendCounter(offer),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (expired)
            Text(
              'This counteroffer has expired. Make a new offer to continue.',
              style: KsnText.labelMd.variant,
            )
          else
            Row(
              children: [
                Expanded(
                  child: KsnButton(
                    label: 'Decline',
                    style: KsnButtonStyle.outlined,
                    height: 44,
                    onPressed: busy
                        ? null
                        : () => _respond(offer, accept: false),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: KsnButton(
                    label: 'Counter',
                    style: KsnButtonStyle.tonal,
                    height: 44,
                    onPressed: busy ? null : () => _toggleCounter(offer),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: KsnButton(
                    label: 'Accept',
                    height: 44,
                    onPressed: busy
                        ? null
                        : () => _respond(offer, accept: true),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _pendingCard(
    Offer offer,
    Listing? listing,
    List<InquiryThread> threads,
  ) {
    final price = listing?.price;
    final ask = price == null ? '' : _askPercentLabel(offer.amount, price);
    final badge = offer.isCounterSent ? 'Counter Sent' : 'Awaiting Seller';
    return KsnCard(
      onTap: () => context.push('/buyer/offers/${offer.reference}'),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(child: KsnPill.sand(badge)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Sent ${relativeTimeLabel(offer.respondedAt ?? offer.createdAt).toLowerCase()}',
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
            onTap: listing == null
                ? null
                : () => context.push('/property/${listing.id}'),
          ),
          const SizedBox(height: 6),
          Text(
            'Agent: KSN Property Finder · Verified advisor',
            style: KsnText.labelSm.variant,
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: KsnColors.surface,
              borderRadius: BorderRadius.circular(KsnRadius.md),
              border: Border.all(
                color: KsnColors.outlineVariant.withValues(alpha: .6),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your offer (Negotiable)',
                        style: KsnText.labelSm.variant,
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          php(offer.amount),
                          style: KsnText.titleMd
                              .colored(KsnColors.primary)
                              .tabular,
                        ),
                      ),
                    ],
                  ),
                ),
                if (price != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    ask.isEmpty
                        ? 'Asking ${phpShort(price)}'
                        : 'Asking ${phpShort(price)} ($ask)',
                    style: KsnText.labelSm.variant,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: KsnButton(
                  label: 'Message agent',
                  style: KsnButtonStyle.tonal,
                  height: 44,
                  onPressed: () => _messageAgent(offer, threads),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: KsnButton(
                  label: 'View lot',
                  style: KsnButtonStyle.outlined,
                  height: 44,
                  onPressed: listing == null
                      ? null
                      : () => context.push('/property/${listing.id}'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _acceptedCard(Offer offer, Listing? listing) {
    final reservation = ref.watch(
      activeReservationForListingProvider(offer.listingId),
    );
    return KsnCard(
      onTap: () => context.push('/buyer/offers/${offer.reference}'),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const KsnPill('Accepted', icon: Icons.check_circle_outline),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  negotiationDateLabel(offer.respondedAt ?? offer.createdAt),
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
            onTap: listing == null
                ? null
                : () => context.push('/property/${listing.id}'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  php(offer.amount),
                  style: KsnText.headlineSm.tabular,
                ),
              ),
              Text('Offer ${offer.reference}', style: KsnText.labelSm.variant),
            ],
          ),
          const SizedBox(height: 12),
          if (reservation != null)
            KsnButton(
              label: 'View reservation',
              icon: Icons.verified_user_outlined,
              height: 44,
              onPressed: () =>
                  context.push('/buyer/reservations/${reservation.reference}'),
            )
          else if (listing != null)
            KsnButton(
              label: 'Proceed to ₱20k GCash Hold',
              icon: Icons.lock_outline,
              height: 44,
              onPressed: () => context.push('/property/${listing.id}/reserve'),
            ),
        ],
      ),
    );
  }

  Widget _settledCard(Offer offer, Listing? listing) {
    final price = listing?.price;
    final percent = price != null && price > 0
        ? (offer.amount / price * 100).round()
        : null;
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
          Text(
            '${negotiationDateLabel(offer.respondedAt ?? offer.createdAt)} · no action needed',
            style: KsnText.labelMd.variant,
          ),
        ],
      ),
    );
  }

  void _messageAgent(Offer offer, List<InquiryThread> threads) {
    for (final thread in threads) {
      if (thread.listingId == offer.listingId) {
        context.push('/messages?thread=${thread.id}');
        return;
      }
    }
    context.push('/messages');
  }

  Widget _figureColumn(
    String label,
    String amount,
    String note, {
    bool highlight = false,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: highlight
            ? KsnText.labelSm.colored(KsnColors.primary)
            : KsnText.labelSm.variant,
      ),
      const SizedBox(height: 2),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          amount,
          style: KsnText.titleMd
              .colored(highlight ? KsnColors.primary : KsnColors.onSurface)
              .tabular,
        ),
      ),
      const SizedBox(height: 2),
      Text(
        note,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: KsnText.labelSm.variant,
      ),
    ],
  );
}

String _signedDelta(int delta) {
  final abs = delta.abs();
  final amount = abs >= 1000000 ? phpShort(abs) : '₱${(abs / 1000).round()}k';
  return '${delta >= 0 ? '+' : '-'}$amount';
}

String _askPercentLabel(int value, int? price) {
  if (price == null || price <= 0) return '';
  final pct = (value - price) / price * 100;
  final sign = pct >= 0 ? '+' : '';
  return '$sign${pct.toStringAsFixed(1)}% ask';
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
  bool _countering = false;
  String? _counterError;
  final _revision = TextEditingController();

  @override
  void dispose() {
    _revision.dispose();
    super.dispose();
  }

  int _suggestedRevision(Offer offer) {
    final counter = offer.counterAmount ?? offer.amount;
    final midpoint = ((offer.amount + counter) / 2 / 10000).round() * 10000;
    if (midpoint < offer.amount) return offer.amount;
    if (midpoint > counter) return counter;
    return midpoint;
  }

  void _toggleCounter(Offer offer) {
    setState(() {
      _countering = !_countering;
      _counterError = null;
      if (_countering) {
        _revision.text = '${_suggestedRevision(offer)}';
      }
    });
  }

  Future<void> _sendCounter(Offer offer) async {
    if (_busy != null) return;
    final amount = int.tryParse(
      _revision.text.replaceAll(RegExp(r'[^0-9]'), ''),
    );
    final counter = offer.counterAmount ?? 0;
    String? error;
    if (amount == null || amount < 100000) {
      error = 'Enter a revised offer of at least ₱100,000.';
    } else if (amount < offer.amount) {
      error = 'Your revised offer cannot be lower than your current offer.';
    } else if (amount > counter) {
      error = 'Enter no more than the seller’s counter of ${php(counter)}.';
    }
    if (error != null) {
      setState(() => _counterError = error);
      return;
    }
    setState(() {
      _busy = 'counter';
      _counterError = null;
    });
    try {
      await ref
          .read(offersProvider.notifier)
          .counter(offer.reference, amount: amount!);
      if (!mounted) return;
      setState(() {
        _countering = false;
        _revision.clear();
      });
      showKsnToast(
        context,
        'Sent revised offer ${php(amount)} to your advisor',
      );
    } on KsnActionException catch (e) {
      if (mounted) setState(() => _counterError = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _counterError =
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
      showKsnToast(
        context,
        'Offer withdrawn. The parcel is open to other buyers.',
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

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(offersProvider);
    final catalog =
        ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];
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
    final expired = offer.isExpired();
    final expiry = offer.expiryLabel();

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
              OfferStatusBadge(
                offer.status,
                label: offer.isCounterSent ? 'Counter Sent' : null,
              ),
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
                          "ADVISOR'S COUNTER",
                          style: KsnText.labelSm
                              .colored(KsnColors.secondary)
                              .weight(FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Text(
                                php(offer.counterAmount!),
                                style: KsnText.headlineSm.tabular,
                              ),
                            ),
                            if (expiry != null) ...[
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  expiry,
                                  textAlign: TextAlign.right,
                                  style: KsnText.labelSm.variant,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (expired)
                          Text(
                            'This counteroffer has expired. Make a new offer to continue.',
                            style: KsnText.labelMd.variant,
                          )
                        else ...[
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
                          const SizedBox(height: 8),
                          KsnButton(
                            label: _countering
                                ? 'Hide counter'
                                : 'Counter offer',
                            style: KsnButtonStyle.tonal,
                            height: 44,
                            onPressed: busy
                                ? null
                                : () => _toggleCounter(offer!),
                          ),
                          if (_countering) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: KsnColors.surface,
                                borderRadius: BorderRadius.circular(
                                  KsnRadius.md,
                                ),
                                border: Border.all(color: KsnColors.primary),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  KsnTextField(
                                    label: 'Your revised offer (₱)',
                                    controller: _revision,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.allow(
                                        RegExp(r'[0-9]'),
                                      ),
                                    ],
                                    errorText: _counterError,
                                    onChanged: (_) {
                                      if (_counterError != null) {
                                        setState(() => _counterError = null);
                                      }
                                    },
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: KsnButton(
                                          label: 'Cancel',
                                          style: KsnButtonStyle.outlined,
                                          height: 44,
                                          onPressed: busy
                                              ? null
                                              : () => _toggleCounter(offer!),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: KsnButton(
                                          label: _busy == 'counter'
                                              ? 'Sending…'
                                              : 'Send counter',
                                          height: 44,
                                          onPressed: busy
                                              ? null
                                              : () => _sendCounter(offer!),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ],
                if (offer.message.trim().isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const KsnDivider(),
                  const SizedBox(height: 12),
                  Text(
                    'YOUR NOTE TO THE ADVISOR',
                    style: KsnText.labelSm.variant.copyWith(letterSpacing: 1.1),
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
                  Row(
                    children: [
                      const Icon(
                        Icons.hourglass_top_rounded,
                        size: 18,
                        color: KsnColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Awaiting advisor response',
                          style: KsnText.titleMd,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "The listing's advisor will accept, counter, or decline this offer. The outcome appears here as soon as they respond.",
                    style: KsnText.labelSm.variant,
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
            "Offers are saved to your account and sent to the listing's advisor. You'll be notified when the advisor responds.",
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
