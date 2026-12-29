import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/repo_errors.dart';
import '../models/negotiation.dart';
import 'providers.dart';

class ReservationsNotifier extends AsyncNotifier<List<Reservation>> {
  Timer? _timer;
  bool _disposed = false;

  @override
  Future<List<Reservation>> build() async {
    _disposed = false;
    _timer?.cancel();
    ref.onDispose(() {
      _disposed = true;
      _timer?.cancel();
    });
    final userId = ref.watch(authUserIdProvider);
    if (userId == null) return const [];
    final repo = ref.watch(reservationsRepositoryProvider);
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
      final repo = ref.read(reservationsRepositoryProvider);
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
    final repo = ref.read(reservationsRepositoryProvider);
    state = await AsyncValue.guard(() async {
      await repo.expireStale();
      return repo.fetchMine(userId);
    });
  }

  Future<Reservation> create({
    required String listingId,
    required String method,
    required String name,
    required String email,
    required String phone,
  }) async {
    final repo = ref.read(reservationsRepositoryProvider);
    final Reservation reservation;
    try {
      reservation = await repo.create(
        listingId: listingId,
        method: method,
        name: name,
        email: email,
        phone: phone,
      );
    } catch (error) {
      throw KsnActionException(reservationErrorMessage(error));
    }
    await _silentRefresh();
    return reservation;
  }

  Future<Reservation> cancel(String reference) async {
    final repo = ref.read(reservationsRepositoryProvider);
    final Reservation reservation;
    try {
      reservation = await repo.cancel(reference);
    } catch (error) {
      throw KsnActionException(reservationErrorMessage(error));
    }
    await _silentRefresh();
    return reservation;
  }
}

final reservationsProvider =
    AsyncNotifierProvider<ReservationsNotifier, List<Reservation>>(
      ReservationsNotifier.new,
    );

final activeReservationsProvider = Provider<List<Reservation>>((ref) {
  final items =
      ref.watch(reservationsProvider).valueOrNull ?? const <Reservation>[];
  return items.where((reservation) => reservation.isActive).toList();
});

final activeReservationsCountProvider = Provider<int>(
  (ref) => ref.watch(activeReservationsProvider).length,
);

final reservationByReferenceProvider =
    Provider.family<Reservation?, String>((ref, reference) {
      final items =
          ref.watch(reservationsProvider).valueOrNull ?? const <Reservation>[];
      for (final reservation in items) {
        if (reservation.reference == reference) return reservation;
      }
      return null;
    });

final activeReservationForListingProvider =
    Provider.family<Reservation?, String>((ref, listingId) {
      final items = ref.watch(activeReservationsProvider);
      for (final reservation in items) {
        if (reservation.listingId == listingId) return reservation;
      }
      return null;
    });

/// Reservations on listings assigned to the signed-in advisor.
/// Advisors advance stages and can cancel; buyers only see their own list.
class AgentReservationsNotifier extends AsyncNotifier<List<Reservation>> {
  Timer? _timer;
  bool _disposed = false;

  @override
  Future<List<Reservation>> build() async {
    _disposed = false;
    _timer?.cancel();
    ref.onDispose(() {
      _disposed = true;
      _timer?.cancel();
    });
    final userId = ref.watch(authUserIdProvider);
    final isAgent = ref.watch(isActiveAgentProvider);
    if (userId == null || !isAgent) return const [];
    final repo = ref.watch(reservationsRepositoryProvider);
    await repo.expireStale();
    final live = ref.watch(supabaseClientProvider) != null;
    if (live) {
      final channel = repo.watchAgentChanges(userId, _silentRefresh);
      ref.onDispose(() => repo.unwatch(channel));
      _timer = Timer.periodic(
        const Duration(seconds: 30),
        (_) => _silentRefresh(),
      );
    }
    return repo.fetchForAgent(userId);
  }

  Future<void> _silentRefresh() async {
    if (_disposed) return;
    final userId = ref.read(authUserIdProvider);
    if (userId == null || !ref.read(isActiveAgentProvider)) return;
    try {
      final repo = ref.read(reservationsRepositoryProvider);
      await repo.expireStale();
      final items = await repo.fetchForAgent(userId);
      if (!_disposed) state = AsyncData(items);
    } catch (_) {}
  }

  Future<void> refresh() async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null || !ref.read(isActiveAgentProvider)) {
      state = const AsyncData([]);
      return;
    }
    final repo = ref.read(reservationsRepositoryProvider);
    state = await AsyncValue.guard(() async {
      await repo.expireStale();
      return repo.fetchForAgent(userId);
    });
  }

  Future<Reservation> advance(String reference) async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null || !ref.read(isActiveAgentProvider)) {
      throw const KsnActionException(
        'Only the listing’s advisor can advance a reservation.',
      );
    }
    final repo = ref.read(reservationsRepositoryProvider);
    final Reservation reservation;
    try {
      reservation = await repo.advance(reference);
    } catch (error) {
      throw KsnActionException(reservationErrorMessage(error));
    }
    await _silentRefresh();
    return reservation;
  }

  Future<Reservation> cancel(String reference) async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null || !ref.read(isActiveAgentProvider)) {
      throw const KsnActionException(
        'Only active KSN advisors can manage reservations.',
      );
    }
    final repo = ref.read(reservationsRepositoryProvider);
    final Reservation reservation;
    try {
      reservation = await repo.cancel(reference);
    } catch (error) {
      throw KsnActionException(reservationErrorMessage(error));
    }
    await _silentRefresh();
    return reservation;
  }
}

final agentReservationsProvider =
    AsyncNotifierProvider<AgentReservationsNotifier, List<Reservation>>(
      AgentReservationsNotifier.new,
    );
