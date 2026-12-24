import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/repo_errors.dart';
import '../data/repositories/viewings_repository.dart';
import '../data/schedule.dart';
import '../models/listing.dart';
import 'providers.dart';

class VisitsNotifier extends AsyncNotifier<List<Viewing>> {
  bool _disposed = false;

  @override
  Future<List<Viewing>> build() async {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    final userId = ref.watch(authUserIdProvider);
    if (userId == null) return const [];
    final repo = ref.watch(viewingsRepositoryProvider);
    return repo.fetchMine();
  }

  Future<void> refresh() async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null) {
      state = const AsyncData([]);
      return;
    }
    final repo = ref.read(viewingsRepositoryProvider);
    try {
      final items = await repo.fetchMine();
      if (!_disposed) state = AsyncData(items);
    } catch (_) {}
  }

  Future<Viewing> request({
    required String listingId,
    required ViewingRequest request,
  }) async {
    final repo = ref.read(viewingsRepositoryProvider);
    try {
      final viewing = await repo.request(
        listingId: listingId,
        request: request,
      );
      await refresh();
      return viewing;
    } catch (error) {
      throw KsnActionException(viewingErrorMessage(error));
    }
  }

  Future<Viewing> reschedule({
    required String reference,
    required ViewingRequest request,
  }) async {
    final repo = ref.read(viewingsRepositoryProvider);
    try {
      final viewing = await repo.reschedule(
        reference: reference,
        request: request,
      );
      await refresh();
      return viewing;
    } catch (error) {
      throw KsnActionException(viewingErrorMessage(error));
    }
  }

  Future<void> cancel(String reference) async {
    final repo = ref.read(viewingsRepositoryProvider);
    try {
      await repo.cancel(reference);
      await refresh();
    } catch (error) {
      throw KsnActionException(viewingErrorMessage(error));
    }
  }

  Future<Viewing> confirm(String reference) =>
      _updateStatus(reference, 'confirmed');

  Future<Viewing> complete(String reference) =>
      _updateStatus(reference, 'completed');

  Future<Viewing> _updateStatus(String reference, String status) async {
    final repo = ref.read(viewingsRepositoryProvider);
    try {
      final viewing = await repo.updateStatus(
        reference: reference,
        status: status,
      );
      await refresh();
      return viewing;
    } catch (error) {
      throw KsnActionException(viewingErrorMessage(error));
    }
  }
}

final visitsProvider = AsyncNotifierProvider<VisitsNotifier, List<Viewing>>(
  VisitsNotifier.new,
);

/// Next active (requested or confirmed) visit, if any.
final nextVisitProvider = Provider<Viewing?>((ref) {
  final visits = ref.watch(visitsProvider).valueOrNull ?? const <Viewing>[];
  final active = visits.where((v) => v.isActive).toList()
    ..sort((a, b) => a.dateKey.compareTo(b.dateKey));
  return active.isEmpty ? null : active.first;
});

/// Upcoming and past lists split like the web's "My site visits" view.
final activeVisitsProvider = Provider<List<Viewing>>((ref) {
  final visits = ref.watch(visitsProvider).valueOrNull ?? const <Viewing>[];
  final active = visits.where((v) => v.isActive).toList()
    ..sort((a, b) => a.dateKey.compareTo(b.dateKey));
  return active;
});

/// Slots open for a listing across the bookable window, keyed by date_key.
final availableSlotsProvider = FutureProvider.autoDispose
    .family<Map<String, List<String>>, String>((ref, listingId) async {
      final repo = ref.watch(viewingsRepositoryProvider);
      final today = startOfDay(DateTime.now());
      return repo.availableSlots(
        listingId: listingId,
        from: toDateKey(minBookableDate(today)),
        to: toDateKey(maxBookableDate(today)),
      );
    });
