import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/repo_errors.dart';
import '../models/agent_services.dart';
import 'providers.dart';

class AgentServicesNotifier extends AsyncNotifier<AgentServicesState> {
  @override
  Future<AgentServicesState> build() async {
    final userId = ref.watch(authUserIdProvider);
    final isAgent = ref.watch(isActiveAgentProvider);
    if (userId == null || !isAgent) return AgentServicesState.initial();
    final repo = ref.watch(agentServicesRepositoryProvider);
    try {
      await repo.ensure();
    } catch (_) {
      return AgentServicesState.initial();
    }
    final verificationFuture = _quiet(repo.fetchVerification());
    final billingFuture = _quiet(repo.fetchBilling());
    final invoicesFuture = _quiet(repo.fetchInvoices());
    final boostsFuture = _quiet(repo.fetchBoosts());
    final verification = await verificationFuture;
    final billing = await billingFuture;
    final invoices = await invoicesFuture;
    final boosts = await boostsFuture;
    var next = AgentServicesState.initial();
    if (verification != null) {
      next = next.copyWith(verification: verification);
    }
    if (billing != null) {
      next = next.copyWith(
        planId: billing.planId,
        cycle: billing.cycle,
        renewalOn: billing.renewalOn,
        paymentMethod: SavedPaymentMethod.fromBilling(billing),
      );
    }
    if (invoices != null) next = next.copyWith(invoices: invoices);
    if (boosts != null) next = next.copyWith(boosts: boosts);
    return next;
  }

  Future<T?> _quiet<T>(Future<T?> future) async {
    try {
      return await future;
    } catch (_) {
      return null;
    }
  }

  AgentServicesState _current() =>
      state.valueOrNull ?? AgentServicesState.initial();

  Future<AgentVerification> toggleDocument(String docId) async {
    final repo = ref.read(agentServicesRepositoryProvider);
    final AgentVerification verification;
    try {
      verification = await repo.toggleDocument(docId);
    } catch (error) {
      throw KsnActionException(agentServicesErrorMessage(error));
    }
    state = AsyncData(_current().copyWith(verification: verification));
    return verification;
  }

  Future<AgentVerification> submitVerification() async {
    final repo = ref.read(agentServicesRepositoryProvider);
    final AgentVerification verification;
    try {
      verification = await repo.submitVerification();
    } catch (error) {
      throw KsnActionException(agentServicesErrorMessage(error));
    }
    state = AsyncData(_current().copyWith(verification: verification));
    return verification;
  }

  Future<void> changePlan(String planId, {String? cycle}) async {
    final repo = ref.read(agentServicesRepositoryProvider);
    final AgentBilling billing;
    try {
      billing = await repo.changePlan(planId, cycle: cycle);
    } catch (error) {
      throw KsnActionException(agentServicesErrorMessage(error));
    }
    state = AsyncData(
      _current().copyWith(
        planId: billing.planId,
        cycle: billing.cycle,
        renewalOn: billing.renewalOn,
        paymentMethod: SavedPaymentMethod.fromBilling(billing),
      ),
    );
  }

  Future<void> changeCycle(String cycle) async {
    final planId = _current().planId;
    await changePlan(planId, cycle: cycle);
  }

  Future<AgentBillingInvoice> payInvoice(String invoiceId) async {
    final repo = ref.read(agentServicesRepositoryProvider);
    final AgentBillingInvoice invoice;
    try {
      invoice = await repo.payInvoice(invoiceId);
    } catch (error) {
      throw KsnActionException(agentServicesErrorMessage(error));
    }
    final current = _current();
    state = AsyncData(
      current.copyWith(
        invoices: [
          for (final item in current.invoices)
            if (item.id == invoice.id) invoice else item,
        ],
      ),
    );
    return invoice;
  }

  Future<SavedPaymentMethod> updatePaymentMethod(
    String kind,
    String reference,
  ) async {
    final repo = ref.read(agentServicesRepositoryProvider);
    final AgentBilling billing;
    try {
      billing = await repo.updatePaymentMethod(kind, reference);
    } catch (error) {
      throw KsnActionException(agentServicesErrorMessage(error));
    }
    final method = SavedPaymentMethod.fromBilling(billing);
    state = AsyncData(
      _current().copyWith(
        planId: billing.planId,
        cycle: billing.cycle,
        renewalOn: billing.renewalOn,
        paymentMethod: method,
      ),
    );
    return method;
  }

  Future<AgentBoost> startBoost(String listingId, String packageId) async {
    final repo = ref.read(agentServicesRepositoryProvider);
    final AgentBoost boost;
    try {
      boost = await repo.startBoost(listingId, packageId);
    } catch (error) {
      throw KsnActionException(agentServicesErrorMessage(error));
    }
    final current = _current();
    state = AsyncData(
      current.copyWith(
        boosts: [
          boost,
          for (final item in current.boosts)
            if (item.id != boost.id) item,
        ],
      ),
    );
    return boost;
  }

  Future<AgentBoost> endBoost(String boostId) async {
    final repo = ref.read(agentServicesRepositoryProvider);
    final AgentBoost boost;
    try {
      boost = await repo.endBoost(boostId);
    } catch (error) {
      throw KsnActionException(agentServicesErrorMessage(error));
    }
    final current = _current();
    state = AsyncData(
      current.copyWith(
        boosts: [
          for (final item in current.boosts)
            if (item.id == boost.id) boost else item,
        ],
      ),
    );
    return boost;
  }
}

final agentServicesProvider =
    AsyncNotifierProvider<AgentServicesNotifier, AgentServicesState>(
      AgentServicesNotifier.new,
    );
