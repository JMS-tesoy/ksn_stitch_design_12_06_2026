import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_controller.dart';
import '../data/repositories/repo_errors.dart';
import '../models/agent_application.dart';
import 'providers.dart';

class AgentApplicationNotifier extends AsyncNotifier<AgentApplication?> {
  @override
  Future<AgentApplication?> build() async {
    final userId = ref.watch(authUserIdProvider);
    if (userId == null) return null;
    final repo = ref.watch(agentApplicationsRepositoryProvider);
    return repo.fetchMine(userId);
  }

  Future<AgentApplication> submit({
    required String fullName,
    required String phone,
    required String serviceArea,
    required String agencyName,
    required String licenseNumber,
    required int experienceYears,
    required List<String> specialties,
    required String motivation,
  }) async {
    final repo = ref.read(agentApplicationsRepositoryProvider);
    final AgentApplication application;
    try {
      application = await repo.submit(
        fullName: fullName,
        phone: phone,
        serviceArea: serviceArea,
        agencyName: agencyName,
        licenseNumber: licenseNumber,
        experienceYears: experienceYears,
        specialties: specialties,
        motivation: motivation,
      );
    } catch (error) {
      throw KsnActionException(agentApplicationErrorMessage(error));
    }
    state = AsyncData(application);
    try {
      await ref.read(authProvider.notifier).refreshProfile();
    } catch (_) {}
    return application;
  }

  Future<void> refresh() async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null) {
      state = const AsyncData(null);
      return;
    }
    state = const AsyncLoading();
    try {
      final application = await ref
          .read(agentApplicationsRepositoryProvider)
          .fetchMine(userId);
      state = AsyncData(application);
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
    }
  }
}

final agentApplicationProvider =
    AsyncNotifierProvider<AgentApplicationNotifier, AgentApplication?>(
      AgentApplicationNotifier.new,
    );
