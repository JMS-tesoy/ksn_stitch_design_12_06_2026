import 'package:supabase/supabase.dart';

import '../../models/agent_services.dart';

class AgentServicesRepository {
  AgentServicesRepository(this.client);
  final SupabaseClient? client;

  Future<void> ensure() async {
    final c = client;
    if (c == null) return;
    await c.rpc('ensure_agent_services');
  }

  Future<AgentVerification?> fetchVerification() async {
    final c = client;
    if (c == null) return null;
    final row = await c
        .from('agent_verifications')
        .select('*')
        .maybeSingle();
    if (row == null) return null;
    return AgentVerification.fromRow(Map<String, dynamic>.from(row));
  }

  Future<AgentBilling?> fetchBilling() async {
    final c = client;
    if (c == null) return null;
    final row = await c.from('agent_billing').select('*').maybeSingle();
    if (row == null) return null;
    return AgentBilling.fromRow(Map<String, dynamic>.from(row));
  }

  Future<List<AgentBillingInvoice>> fetchInvoices() async {
    final c = client;
    if (c == null) return const [];
    final rows = await c
        .from('agent_billing_invoices')
        .select('*')
        .order('issued_at', ascending: false);
    return (rows as List)
        .map(
          (row) => AgentBillingInvoice.fromRow(
            Map<String, dynamic>.from(row as Map),
          ),
        )
        .toList();
  }

  Future<List<AgentBoost>> fetchBoosts() async {
    final c = client;
    if (c == null) return const [];
    final rows = await c
        .from('agent_boosts')
        .select('*')
        .order('started_at', ascending: false);
    return (rows as List)
        .map((row) => AgentBoost.fromRow(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  Future<List<AgentBoostRequest>> fetchBoostRequests() async {
    final c = client;
    if (c == null) return const [];
    final rows = await c
        .from('agent_boost_requests')
        .select('*')
        .order('created_at', ascending: false);
    return (rows as List)
        .map(
          (row) => AgentBoostRequest.fromRow(
            Map<String, dynamic>.from(row as Map),
          ),
        )
        .toList();
  }

  Future<AgentVerification> toggleDocument(String docId) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'toggle_verification_doc',
      params: {'p_doc': docId},
    );
    return AgentVerification.fromRow(Map<String, dynamic>.from(data as Map));
  }

  Future<AgentVerification> submitVerification() async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc('submit_verification');
    return AgentVerification.fromRow(Map<String, dynamic>.from(data as Map));
  }

  Future<AgentBilling> changePlan(String planId, {String? cycle}) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'change_billing_plan',
      params: {'p_plan': planId, 'p_cycle': cycle},
    );
    return AgentBilling.fromRow(Map<String, dynamic>.from(data as Map));
  }

  Future<AgentBilling> updatePaymentMethod(String kind, String reference) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'update_payment_method',
      params: {'p_kind': kind, 'p_reference': reference},
    );
    return AgentBilling.fromRow(Map<String, dynamic>.from(data as Map));
  }

  Future<AgentBillingInvoice> submitInvoicePayment(
    String invoiceId,
    String reference,
  ) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'submit_invoice_payment',
      params: {'p_invoice_id': invoiceId, 'p_reference': reference},
    );
    return AgentBillingInvoice.fromRow(Map<String, dynamic>.from(data as Map));
  }

  Future<AgentBoostRequest> requestBoost(
    String listingId,
    String packageId,
  ) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'request_boost',
      params: {'p_listing_id': listingId, 'p_package': packageId},
    );
    return AgentBoostRequest.fromRow(Map<String, dynamic>.from(data as Map));
  }

  Future<AgentBoostRequest> submitBoostPayment(
    String requestId,
    String reference,
  ) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'submit_boost_payment',
      params: {'p_request_id': requestId, 'p_reference': reference},
    );
    return AgentBoostRequest.fromRow(Map<String, dynamic>.from(data as Map));
  }

  Future<AgentBoostRequest> cancelBoostRequest(String requestId) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'cancel_boost_request',
      params: {'p_request_id': requestId},
    );
    return AgentBoostRequest.fromRow(Map<String, dynamic>.from(data as Map));
  }

  Future<AgentBoost> endBoost(String boostId) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc('end_boost', params: {'p_boost_id': boostId});
    return AgentBoost.fromRow(Map<String, dynamic>.from(data as Map));
  }
}
