import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/repo_errors.dart';
import '../models/negotiation.dart';
import 'providers.dart';

class OffersNotifier extends AsyncNotifier<List<Offer>> {
  Timer? _timer;
  bool _disposed = false;

  @override
  Future<List<Offer>> build() async {
    _disposed = false;
    _timer?.cancel();
    ref.onDispose(() {
      _disposed = true;
      _timer?.cancel();
    });
    final userId = ref.watch(authUserIdProvider);
    if (userId == null) return const [];
    final repo = ref.watch(offersRepositoryProvider);
    await repo.expireStale();
    final live = ref.watch(supabaseClientProvider) != null;
    if (live) {
      final channel = repo.watchChanges(userId, _silentRefresh);
      ref.onDispose(() => repo.unwatch(channel));
      _timer = Timer.periodic(
        const Duration(seconds: 30),
        (_) => _silentRefresh(),
      );
    }
    return repo.fetchMine(userId);
  }

  Future<void> _silentRefresh() async {
    if (_disposed) return;
    final userId = ref.read(authUserIdProvider);
    if (userId == null) return;
    try {
      final repo = ref.read(offersRepositoryProvider);
      await repo.expireStale();
      final items = await repo.fetchMine(userId);
      if (!_disposed) state = AsyncData(items);
    } catch (_) {}
  }

  Future<void> refresh() async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null) {
      state = const AsyncData([]);
      return;
    }
    final repo = ref.read(offersRepositoryProvider);
    state = await AsyncValue.guard(() async {
      await repo.expireStale();
      return repo.fetchMine(userId);
    });
  }

  Future<Offer> create({
    required String listingId,
    required int amount,
    required String terms,
    required String message,
    required String name,
    required String email,
    required String phone,
  }) async {
    final repo = ref.read(offersRepositoryProvider);
    final Offer offer;
    try {
      offer = await repo.submit(
        listingId: listingId,
        amount: amount,
        terms: terms,
        message: message,
        name: name,
        email: email,
        phone: phone,
      );
    } catch (error) {
      throw KsnActionException(offerErrorMessage(error));
    }
    await _silentRefresh();
    return offer;
  }

  Future<Offer> withdraw(String reference) async {
    final repo = ref.read(offersRepositoryProvider);
    final Offer offer;
    try {
      offer = await repo.withdraw(reference);
    } catch (error) {
      throw KsnActionException(offerErrorMessage(error));
    }
    await _silentRefresh();
    return offer;
  }

  Future<Offer> respond(String reference, {required bool accept}) async {
    final repo = ref.read(offersRepositoryProvider);
    final Offer offer;
    try {
      offer = await repo.respond(reference, accept: accept);
    } catch (error) {
      throw KsnActionException(offerErrorMessage(error));
    }
    await _silentRefresh();
    return offer;
  }

  Future<Offer> counter(String reference, {required int amount}) async {
    final repo = ref.read(offersRepositoryProvider);
    final Offer offer;
    try {
      offer = await repo.buyerCounter(reference, amount: amount);
    } catch (error) {
      throw KsnActionException(offerErrorMessage(error));
    }
    await _silentRefresh();
    return offer;
  }
}

final offersProvider = AsyncNotifierProvider<OffersNotifier, List<Offer>>(
  OffersNotifier.new,
);

final activeOffersProvider = Provider<List<Offer>>((ref) {
  final offers = ref.watch(offersProvider).valueOrNull ?? const <Offer>[];
  return offers.where((offer) => offer.isActive).toList();
});

final activeOffersCountProvider = Provider<int>(
  (ref) => ref.watch(activeOffersProvider).length,
);

final offerByReferenceProvider = Provider.family<Offer?, String>((
  ref,
  reference,
) {
  final offers = ref.watch(offersProvider).valueOrNull ?? const <Offer>[];
  for (final offer in offers) {
    if (offer.reference == reference) return offer;
  }
  return null;
});

final activeOfferForListingProvider = Provider.family<Offer?, String>((
  ref,
  listingId,
) {
  final offers = ref.watch(activeOffersProvider);
  for (final offer in offers) {
    if (offer.listingId == listingId) return offer;
  }
  return null;
});
