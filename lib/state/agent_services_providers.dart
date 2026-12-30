import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_controller.dart';
import '../data/repositories/repo_errors.dart';
import '../models/agent_availability.dart';
import '../models/agent_services.dart';
import 'providers.dart';

class AgentServicesNotifier extends AsyncNotifier<AgentServicesState> {
  @override
  Future<AgentServicesState> build() async {
    final userId = ref.watch(authUserIdProvider);
    final isAgent = ref.watch(isActiveAgentProvider);
    final sellerType = ref.watch(
      authProvider.select((s) => s.profile?.sellerType ?? ''),
    );
    if (userId == null || !isAgent) {
      return AgentServicesState.initial(sellerType: sellerType);
    }
    final repo = ref.watch(agentServicesRepositoryProvider);
    try {
      await repo.ensure();
    } catch (_) {
      return AgentServicesState.initial(sellerType: sellerType);
    }
    final verificationFuture = _quiet(repo.fetchVerification());
    final billingFuture = _quiet(repo.fetchBilling());
    final invoicesFuture = _quiet(repo.fetchInvoices());
    final boostsFuture = _quiet(repo.fetchBoosts());
    final boostRequestsFuture = _quiet(repo.fetchBoostRequests());
    final verification = await verificationFuture;
    final billing = await billingFuture;
    final invoices = await invoicesFuture;
    final boosts = await boostsFuture;
    final boostRequests = await boostRequestsFuture;
    var next = AgentServicesState.initial(sellerType: sellerType);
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
    if (boostRequests != null) {
      next = next.copyWith(boostRequests: boostRequests);
    }
    return next;
  }

  Future<T?> _quiet<T>(Future<T?> future) async {
    try {
      return await future;
    } catch (_) {
      return null;
    }
  }

  /// Re-reads verification, billing, invoices, boosts and boost requests so
  /// admin approvals (invoice paid, boost activated) show up without leaving
  /// the screen.
  Future<void> refresh() async {
    final userId = ref.read(authUserIdProvider);
    final isAgent = ref.read(isActiveAgentProvider);
    if (userId == null || !isAgent) {
      state = AsyncData(
        AgentServicesState.initial(
          sellerType: ref.read(authProvider).profile?.sellerType ?? '',
        ),
      );
      return;
    }
    final repo = ref.read(agentServicesRepositoryProvider);
    try {
      await repo.ensure();
    } catch (_) {
      return;
    }
    final current = _current();
    final verification = await _quiet(repo.fetchVerification());
    final billing = await _quiet(repo.fetchBilling());
    final invoices = await _quiet(repo.fetchInvoices());
    final boosts = await _quiet(repo.fetchBoosts());
    final boostRequests = await _quiet(repo.fetchBoostRequests());
    var next = current;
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
    if (boostRequests != null) {
      next = next.copyWith(boostRequests: boostRequests);
    }
    state = AsyncData(next);
  }

  AgentServicesState _current() =>
      state.valueOrNull ?? AgentServicesState.initial();

  Future<AgentVerification> uploadDocument(
    String docId, {
    required Uint8List bytes,
    required String fileName,
    required String mime,
    required String extension,
  }) async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null) {
      throw const KsnActionException('Please sign in to manage agent services.');
    }
    final repo = ref.read(agentServicesRepositoryProvider);
    final current = _current();
    final AgentVerification verification;
    try {
      verification = await repo.uploadVerificationDocument(
        uid: userId,
        docId: docId,
        bytes: bytes,
        fileName: fileName,
        mime: mime,
        extension: extension,
        previousPath: current.verification.fileFor(docId)?.path,
      );
    } catch (error) {
      throw KsnActionException(agentServicesErrorMessage(error));
    }
    state = AsyncData(current.copyWith(verification: verification));
    return verification;
  }

  Future<AgentVerification> removeDocument(String docId) async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null) {
      throw const KsnActionException('Please sign in to manage agent services.');
    }
    final repo = ref.read(agentServicesRepositoryProvider);
    final current = _current();
    final AgentVerification verification;
    try {
      verification = await repo.removeVerificationDocument(
        uid: userId,
        docId: docId,
        previousPath: current.verification.fileFor(docId)?.path,
      );
    } catch (error) {
      throw KsnActionException(agentServicesErrorMessage(error));
    }
    state = AsyncData(current.copyWith(verification: verification));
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

  Future<AgentBillingInvoice> submitInvoicePayment(
    String invoiceId,
    String reference,
  ) async {
    final repo = ref.read(agentServicesRepositoryProvider);
    final AgentBillingInvoice invoice;
    try {
      invoice = await repo.submitInvoicePayment(invoiceId, reference.trim());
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

  Future<SavedPaymentMethod?> updatePaymentMethod(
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

  Future<AgentBoostRequest> requestBoost(
    String listingId,
    String packageId,
  ) async {
    final repo = ref.read(agentServicesRepositoryProvider);
    final AgentBoostRequest request;
    try {
      request = await repo.requestBoost(listingId, packageId);
    } catch (error) {
      throw KsnActionException(agentServicesErrorMessage(error));
    }
    final current = _current();
    state = AsyncData(
      current.copyWith(
        boostRequests: [
          request,
          for (final item in current.boostRequests)
            if (item.id != request.id) item,
        ],
      ),
    );
    return request;
  }

  Future<AgentBoostRequest> submitBoostPayment(
    String requestId,
    String reference,
  ) async {
    final repo = ref.read(agentServicesRepositoryProvider);
    final AgentBoostRequest request;
    try {
      request = await repo.submitBoostPayment(requestId, reference.trim());
    } catch (error) {
      throw KsnActionException(agentServicesErrorMessage(error));
    }
    final current = _current();
    state = AsyncData(
      current.copyWith(
        boostRequests: [
          for (final item in current.boostRequests)
            if (item.id == request.id) request else item,
        ],
      ),
    );
    return request;
  }

  Future<AgentBoostRequest> cancelBoostRequest(String requestId) async {
    final repo = ref.read(agentServicesRepositoryProvider);
    final AgentBoostRequest request;
    try {
      request = await repo.cancelBoostRequest(requestId);
    } catch (error) {
      throw KsnActionException(agentServicesErrorMessage(error));
    }
    final current = _current();
    state = AsyncData(
      current.copyWith(
        boostRequests: [
          for (final item in current.boostRequests)
            if (item.id == request.id) request else item,
        ],
      ),
    );
    return request;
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


class AgentAvailabilityNotifier extends AsyncNotifier<AgentAvailability> {
  @override
  Future<AgentAvailability> build() async {
    final userId = ref.watch(authUserIdProvider);
    final isAgent = ref.watch(isActiveAgentProvider);
    if (userId == null || !isAgent) return const AgentAvailability();
    final repo = ref.watch(agentServicesRepositoryProvider);
    try {
      final saved = await repo.fetchAvailability();
      return saved ?? const AgentAvailability();
    } catch (_) {
      return const AgentAvailability();
    }
  }

  Future<AgentAvailability> save(AgentAvailability next) async {
    if (next.openWeekdays.isEmpty) {
      throw const KsnActionException('Choose at least one viewing day.');
    }
    if (!next.hasTimeWindow) {
      throw const KsnActionException('Choose at least one time window.');
    }
    final userId = ref.read(authUserIdProvider);
    if (userId == null) {
      throw const KsnActionException(
        'Please sign in to manage viewing hours.',
      );
    }
    final repo = ref.read(agentServicesRepositoryProvider);
    final AgentAvailability saved;
    try {
      saved = await repo.saveAvailability(next);
    } catch (error) {
      throw KsnActionException(agentServicesErrorMessage(error));
    }
    state = AsyncData(saved);
    return saved;
  }
}

final agentAvailabilityProvider =
    AsyncNotifierProvider<AgentAvailabilityNotifier, AgentAvailability>(
      AgentAvailabilityNotifier.new,
    );
