import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/repo_errors.dart';
import '../models/listing.dart';
import 'providers.dart';

class MessagesNotifier extends AsyncNotifier<List<InquiryThread>> {
  Timer? _timer;
  bool _disposed = false;

  @override
  Future<List<InquiryThread>> build() async {
    _disposed = false;
    _timer?.cancel();
    ref.onDispose(() {
      _disposed = true;
      _timer?.cancel();
    });
    final userId = ref.watch(authUserIdProvider);
    if (userId == null) return const [];
    final repo = ref.watch(messagesRepositoryProvider);
    final live = ref.watch(supabaseClientProvider) != null;
    if (live) {
      final channel = repo.watchChanges(_silentRefresh);
      ref.onDispose(() => repo.unwatch(channel));
      _timer = Timer.periodic(
        const Duration(seconds: 30),
        (_) => _silentRefresh(),
      );
    }
    return repo.fetchThreads();
  }

  Future<void> _silentRefresh() async {
    if (_disposed) return;
    if (ref.read(authUserIdProvider) == null) return;
    try {
      final threads = await ref.read(messagesRepositoryProvider).fetchThreads();
      if (!_disposed) state = AsyncData(threads);
    } catch (_) {}
  }

  Future<void> refresh() async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null) {
      state = const AsyncData([]);
      return;
    }
    final repo = ref.read(messagesRepositoryProvider);
    state = await AsyncValue.guard(repo.fetchThreads);
  }

  /// Starts a thread for [listingId] (or appends to the existing one) and
  /// returns the refreshed thread.
  Future<InquiryThread> startThread({
    required String listingId,
    required String body,
  }) async {
    final repo = ref.read(messagesRepositoryProvider);
    try {
      await repo.sendInquiry(listingId: listingId, body: body);
    } catch (error) {
      throw KsnActionException(messageErrorMessage(error));
    }
    List<InquiryThread> threads;
    try {
      threads = await repo.fetchThreads();
    } catch (error) {
      throw KsnActionException(
        repositoryErrorMessage(error, 'Inquiry sent, but we could not refresh your messages.'),
      );
    }
    if (!_disposed) state = AsyncData(threads);
    for (final thread in threads) {
      if (thread.listingId == listingId) return thread;
    }
    throw const KsnActionException(
      'Inquiry sent, but the conversation is not ready yet. Check Messages in a moment.',
    );
  }

  Future<void> sendMessage({
    required String threadId,
    required String body,
  }) async {
    final repo = ref.read(messagesRepositoryProvider);
    try {
      await repo.sendMessage(threadId: threadId, body: body);
    } catch (error) {
      throw KsnActionException(messageErrorMessage(error));
    }
    await _silentRefresh();
  }

  Future<void> markRead(String threadId, {bool advisor = false}) async {
    final threads = state.valueOrNull;
    if (threads == null) return;
    final matches = threads.where((t) => t.id == threadId).toList();
    if (matches.isEmpty) return;
    final current = matches.first;
    if (advisor ? current.advisorUnread == 0 : current.unread == 0) return;
    state = AsyncData([
      for (final t in threads)
        if (t.id == threadId)
          advisor ? t.copyWith(advisorUnread: 0) : t.copyWith(unread: 0)
        else
          t,
    ]);
    try {
      await ref.read(messagesRepositoryProvider).markThreadRead(threadId);
    } catch (_) {
      await _silentRefresh();
    }
  }
}

final messagesProvider =
    AsyncNotifierProvider<MessagesNotifier, List<InquiryThread>>(
      MessagesNotifier.new,
    );

final unreadMessagesProvider = Provider<int>((ref) {
  final threads = ref.watch(messagesProvider).valueOrNull ?? const <InquiryThread>[];
  return threads.fold<int>(0, (sum, t) => sum + t.unread);
});

/// Threads where the signed-in user is the listing's advisor.
final agentThreadsProvider = Provider<List<InquiryThread>>((ref) {
  final userId = ref.watch(authUserIdProvider);
  final threads = ref.watch(messagesProvider).valueOrNull ?? const <InquiryThread>[];
  if (userId == null) return const [];
  return [
    for (final t in threads)
      if (t.agentId == userId) t,
  ];
});

final advisorUnreadMessagesProvider = Provider<int>((ref) {
  final threads = ref.watch(agentThreadsProvider);
  return threads.fold<int>(0, (sum, t) => sum + t.advisorUnread);
});

final inquiriesCountProvider = Provider<int>((ref) {
  final threads = ref.watch(messagesProvider).valueOrNull ?? const <InquiryThread>[];
  return threads.length;
});
