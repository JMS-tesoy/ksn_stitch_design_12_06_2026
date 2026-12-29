import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/repo_errors.dart';
import '../models/agent_services.dart';
import '../models/listing.dart';
import '../models/negotiation.dart';
import 'providers.dart';
import 'visits_providers.dart';

class AgentLeadsStore {
  const AgentLeadsStore({required this.stored, required this.overrides});

  final List<AgentLead> stored;
  final Map<String, AgentLeadOverride> overrides;

  static const empty = AgentLeadsStore(stored: [], overrides: {});
}

final _uuidRe = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  caseSensitive: false,
);

class AgentLeadsNotifier extends AsyncNotifier<AgentLeadsStore> {
  @override
  Future<AgentLeadsStore> build() async {
    final userId = ref.watch(authUserIdProvider);
    final isAgent = ref.watch(isActiveAgentProvider);
    if (userId == null || !isAgent) return AgentLeadsStore.empty;
    final repo = ref.watch(agentLeadsRepositoryProvider);
    List<AgentLead> stored = const [];
    var overrides = <String, AgentLeadOverride>{};
    try {
      stored = await repo.fetchStored();
    } catch (_) {}
    try {
      overrides = {
        for (final row in await repo.fetchOverrides()) row.leadKey: row,
      };
    } catch (_) {}
    return AgentLeadsStore(stored: stored, overrides: overrides);
  }

  Future<void> refresh() async {
    final userId = ref.read(authUserIdProvider);
    final isAgent = ref.read(isActiveAgentProvider);
    if (userId == null || !isAgent) {
      state = const AsyncData(AgentLeadsStore.empty);
      return;
    }
    final repo = ref.read(agentLeadsRepositoryProvider);
    state = await AsyncValue.guard(() async {
      List<AgentLead> stored = const [];
      var overrides = <String, AgentLeadOverride>{};
      try {
        stored = await repo.fetchStored();
      } catch (_) {}
      try {
        overrides = {
          for (final row in await repo.fetchOverrides()) row.leadKey: row,
        };
      } catch (_) {}
      return AgentLeadsStore(stored: stored, overrides: overrides);
    });
  }

  AgentLeadsStore _current() => state.valueOrNull ?? AgentLeadsStore.empty;

  Future<void> updateStatus(String id, String status) async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null || !ref.read(isActiveAgentProvider)) {
      throw const KsnActionException(
        'Only active KSN advisors can manage leads.',
      );
    }
    final repo = ref.read(agentLeadsRepositoryProvider);
    final current = _current();
    if (_uuidRe.hasMatch(id)) {
      final AgentLead updated;
      try {
        updated = await repo.updateLeadStatus(id, status);
      } catch (error) {
        throw KsnActionException(leadErrorMessage(error));
      }
      state = AsyncData(
        AgentLeadsStore(
          stored: [
            for (final lead in current.stored)
              if (lead.id == updated.id) updated else lead,
          ],
          overrides: current.overrides,
        ),
      );
      return;
    }
    final AgentLeadOverride override;
    try {
      override = await repo.setOverride(id, status);
    } catch (error) {
      throw KsnActionException(leadErrorMessage(error));
    }
    state = AsyncData(
      AgentLeadsStore(
        stored: current.stored,
        overrides: {
          ...current.overrides,
          override.leadKey: override,
        },
      ),
    );
  }
}

final agentLeadsStoreProvider =
    AsyncNotifierProvider<AgentLeadsNotifier, AgentLeadsStore>(
      AgentLeadsNotifier.new,
    );

class AgentOffersNotifier extends AsyncNotifier<List<Offer>> {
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
    final isAgent = ref.watch(isActiveAgentProvider);
    if (userId == null || !isAgent) return const [];
    final repo = ref.watch(offersRepositoryProvider);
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
    if (userId == null) return;
    try {
      final repo = ref.read(offersRepositoryProvider);
      await repo.expireStale();
      final items = await repo.fetchForAgent(userId);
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
      return repo.fetchForAgent(userId);
    });
  }

  Future<Offer> agentRespond(
    String reference,
    String action, {
    int? counterAmount,
    String? note,
  }) async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null || !ref.read(isActiveAgentProvider)) {
      throw const KsnActionException(
        'Only active KSN advisors can respond to offers.',
      );
    }
    final repo = ref.read(offersRepositoryProvider);
    final Offer offer;
    try {
      offer = await repo.agentRespondToOffer(
        reference,
        action,
        counterAmount: counterAmount,
        note: note,
      );
    } catch (error) {
      throw KsnActionException(offerErrorMessage(error));
    }
    await _silentRefresh();
    return offer;
  }
}

final agentOffersProvider =
    AsyncNotifierProvider<AgentOffersNotifier, List<Offer>>(
      AgentOffersNotifier.new,
    );

final agentLeadsProvider = Provider<List<AgentLead>>((ref) {
  final userId = ref.watch(authUserIdProvider);
  final isAgent = ref.watch(isActiveAgentProvider);
  if (userId == null || !isAgent) return const [];
  final store =
      ref.watch(agentLeadsStoreProvider).valueOrNull ?? AgentLeadsStore.empty;
  final viewings = ref.watch(visitsProvider).valueOrNull ?? const <Viewing>[];
  final offers = ref.watch(agentOffersProvider).valueOrNull ?? const <Offer>[];
  final derived = deriveAgentLeads(
    userId: userId,
    viewings: viewings,
    offers: offers,
  );
  return mergeLeads(
    stored: store.stored,
    derived: derived,
    overrides: store.overrides,
  );
});

final leadStatusCountsProvider = Provider<Map<String, int>>((ref) {
  return leadStatusCounts(ref.watch(agentLeadsProvider));
});

final newLeadsCountProvider = Provider<int>(
  (ref) => ref.watch(leadStatusCountsProvider)['new'] ?? 0,
);
