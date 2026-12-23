import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/listing.dart';
import 'providers.dart';

class NotificationsNotifier extends AsyncNotifier<List<AppNotification>> {
  Timer? _timer;
  bool _disposed = false;

  @override
  Future<List<AppNotification>> build() async {
    _disposed = false;
    _timer?.cancel();
    ref.onDispose(() {
      _disposed = true;
      _timer?.cancel();
    });
    final userId = ref.watch(authUserIdProvider);
    if (userId == null) return const [];
    final repo = ref.watch(notificationsRepositoryProvider);
    final live = ref.watch(supabaseClientProvider) != null;
    if (live) {
      final channel = repo.watchChanges(userId, _silentRefresh);
      ref.onDispose(() => repo.unwatch(channel));
      _timer = Timer.periodic(
        const Duration(seconds: 30),
        (_) => _silentRefresh(),
      );
    }
    return repo.fetch();
  }

  Future<void> _silentRefresh() async {
    if (_disposed) return;
    if (ref.read(authUserIdProvider) == null) return;
    try {
      final items = await ref.read(notificationsRepositoryProvider).fetch();
      if (!_disposed) state = AsyncData(items);
    } catch (_) {}
  }

  Future<void> refresh() async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null) {
      state = const AsyncData([]);
      return;
    }
    final repo = ref.read(notificationsRepositoryProvider);
    state = await AsyncValue.guard(repo.fetch);
  }

  Future<void> markRead(String id) async {
    final userId = ref.read(authUserIdProvider);
    final items = state.valueOrNull;
    if (userId == null || items == null) return;
    final target = items.where((n) => n.id == id).toList();
    if (target.isEmpty || target.first.read) return;
    state = AsyncData([
      for (final n in items)
        if (n.id == id) n.copyWith(read: true) else n,
    ]);
    try {
      await ref.read(notificationsRepositoryProvider).markRead(id, userId);
    } catch (_) {
      await _silentRefresh();
    }
  }

  Future<void> markAllRead() async {
    final userId = ref.read(authUserIdProvider);
    final items = state.valueOrNull;
    if (userId == null || items == null) return;
    if (items.every((n) => n.read)) return;
    state = AsyncData([for (final n in items) n.copyWith(read: true)]);
    try {
      await ref.read(notificationsRepositoryProvider).markAllRead(userId);
    } catch (_) {
      await _silentRefresh();
    }
  }

  Future<void> dismiss(String id) async {
    final userId = ref.read(authUserIdProvider);
    final items = state.valueOrNull;
    if (userId == null || items == null) return;
    state = AsyncData(items.where((n) => n.id != id).toList());
    try {
      await ref.read(notificationsRepositoryProvider).dismiss(id, userId);
    } catch (_) {
      await _silentRefresh();
    }
  }
}

final notificationsProvider =
    AsyncNotifierProvider<NotificationsNotifier, List<AppNotification>>(
      NotificationsNotifier.new,
    );

final unreadNotificationsProvider = Provider<int>((ref) {
  final items =
      ref.watch(notificationsProvider).valueOrNull ?? const <AppNotification>[];
  return items.where((n) => !n.read).length;
});
