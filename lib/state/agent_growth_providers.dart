import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/repo_errors.dart';
import '../models/agent_growth.dart';
import 'providers.dart';

class AgentCobrokeNotifier extends AsyncNotifier<CobrokeState> {
  @override
  Future<CobrokeState> build() async {
    final userId = ref.watch(authUserIdProvider);
    final isAgent = ref.watch(isActiveAgentProvider);
    if (userId == null || !isAgent) return CobrokeState.empty;
    return ref.watch(agentGrowthRepositoryProvider).fetchCobrokeState();
  }

  Future<void> refresh() async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null || !ref.read(isActiveAgentProvider)) {
      state = const AsyncData(CobrokeState.empty);
      return;
    }
    final repo = ref.read(agentGrowthRepositoryProvider);
    state = await AsyncValue.guard(() => repo.fetchCobrokeState());
  }

  Future<CobrokeSetting> setOpen(String listingId, bool open) async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null) {
      throw const KsnActionException(
        'Please sign in to manage agent growth tools.',
      );
    }
    if (!ref.read(isActiveAgentProvider)) {
      throw const KsnActionException(
        'Only active KSN advisors can use growth tools.',
      );
    }
    final current = state.valueOrNull ?? CobrokeState.empty;
    final previous = current.settingOrNull(listingId);
    final optimistic =
        previous?.copyWith(isOpen: open) ??
        CobrokeSetting(listingId: listingId, isOpen: open);
    state = AsyncData(current.withSetting(optimistic));
    try {
      final saved = await ref
          .read(agentGrowthRepositoryProvider)
          .setCobrokeOpen(listingId, open);
      final latest = state.valueOrNull ?? current;
      state = AsyncData(latest.withSetting(saved));
      return saved;
    } catch (error) {
      var rollback = state.valueOrNull ?? current;
      if (previous != null) {
        rollback = rollback.withSetting(previous);
      } else {
        final settings = Map<String, CobrokeSetting>.from(rollback.settings)
          ..remove(listingId);
        rollback = CobrokeState(
          settings: settings,
          referrals: rollback.referrals,
        );
      }
      state = AsyncData(rollback);
      throw KsnActionException(growthErrorMessage(error));
    }
  }
}

final agentCobrokeProvider =
    AsyncNotifierProvider<AgentCobrokeNotifier, CobrokeState>(
      AgentCobrokeNotifier.new,
    );

class AgentAnalyticsNotifier extends AsyncNotifier<ListingAnalyticsReport> {
  @override
  Future<ListingAnalyticsReport> build() async {
    final userId = ref.watch(authUserIdProvider);
    final isAgent = ref.watch(isActiveAgentProvider);
    if (userId == null || !isAgent) {
      return ListingAnalyticsReport.empty();
    }
    return ref.watch(agentGrowthRepositoryProvider).fetchAnalytics(days: 7);
  }

  Future<void> refresh() async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null || !ref.read(isActiveAgentProvider)) {
      state = AsyncData(ListingAnalyticsReport.empty());
      return;
    }
    final repo = ref.read(agentGrowthRepositoryProvider);
    state = await AsyncValue.guard(() => repo.fetchAnalytics(days: 7));
  }
}

final agentAnalyticsProvider =
    AsyncNotifierProvider<AgentAnalyticsNotifier, ListingAnalyticsReport>(
      AgentAnalyticsNotifier.new,
    );
