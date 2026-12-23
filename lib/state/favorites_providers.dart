import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/repo_errors.dart';
import 'providers.dart';

class FavoritesNotifier extends AsyncNotifier<Set<String>> {
  bool _disposed = false;

  @override
  Future<Set<String>> build() async {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    final userId = ref.watch(authUserIdProvider);
    if (userId == null) return <String>{};
    final repo = ref.watch(favoritesRepositoryProvider);
    try {
      return await repo.fetchIds(userId);
    } catch (_) {
      return <String>{};
    }
  }

  Future<void> refresh() async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null) {
      state = const AsyncData(<String>{});
      return;
    }
    final repo = ref.read(favoritesRepositoryProvider);
    try {
      final ids = await repo.fetchIds(userId);
      state = AsyncData(ids);
    } catch (_) {}
  }

  /// Optimistically toggles a favorite and rolls back if the write fails.
  /// Throws [KsnActionException] with a readable message.
  Future<void> toggle(String listingId) async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null) {
      throw const KsnActionException('Sign in to save parcels.');
    }
    final previous = state.valueOrNull ?? <String>{};
    final wasSaved = previous.contains(listingId);
    final next = {...previous};
    if (wasSaved) {
      next.remove(listingId);
    } else {
      next.add(listingId);
    }
    state = AsyncData(next);

    final repo = ref.read(favoritesRepositoryProvider);
    try {
      if (wasSaved) {
        await repo.remove(userId, listingId);
      } else {
        await repo.add(userId, listingId);
      }
    } catch (error) {
      if (!_disposed) state = AsyncData(previous);
      throw KsnActionException(
        repositoryErrorMessage(error, 'Unable to update your saved lots.'),
      );
    }
  }

  Future<void> clear() async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null) return;
    final previous = state.valueOrNull ?? <String>{};
    if (previous.isEmpty) return;
    state = const AsyncData(<String>{});
    final repo = ref.read(favoritesRepositoryProvider);
    try {
      await repo.clear(userId);
    } catch (error) {
      if (!_disposed) state = AsyncData(previous);
      throw KsnActionException(
        repositoryErrorMessage(error, 'Unable to clear your saved lots.'),
      );
    }
  }
}

final favoritesProvider =
    AsyncNotifierProvider<FavoritesNotifier, Set<String>>(
      FavoritesNotifier.new,
    );

final savedCountProvider = Provider<int>(
  (ref) => ref.watch(favoritesProvider).valueOrNull?.length ?? 0,
);
