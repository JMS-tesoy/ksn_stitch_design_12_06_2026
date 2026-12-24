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

  Future<AgentBillingInvoice> payInvoice(String invoiceId) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'pay_invoice',
      params: {'p_invoice_id': invoiceId},
    );
    return AgentBillingInvoice.fromRow(Map<String, dynamic>.from(data as Map));
  }

  Future<AgentBoost> startBoost(String listingId, String packageId) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'start_boost',
      params: {'p_listing_id': listingId, 'p_package': packageId},
    );
    return AgentBoost.fromRow(Map<String, dynamic>.from(data as Map));
  }

  Future<AgentBoost> endBoost(String boostId) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc('end_boost', params: {'p_boost_id': boostId});
    return AgentBoost.fromRow(Map<String, dynamic>.from(data as Map));
  }
}
