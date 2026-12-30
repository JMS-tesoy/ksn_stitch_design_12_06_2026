import 'dart:typed_data';

import 'package:supabase/supabase.dart';

import '../../models/agent_availability.dart';
import '../../models/agent_services.dart';
import '../verification_docs.dart';

class AgentServicesRepository {
  AgentServicesRepository(this.client);
  final SupabaseClient? client;

  Future<void> ensure() async {
    final c = client;
    if (c == null) return;
    await c.rpc('ensure_agent_services');
  }

  Future<List<Map<String, dynamic>>> _fetchVerificationDocs(
    SupabaseClient c,
  ) async {
    try {
      final rows = await c.from('agent_verification_docs').select('*');
      return [
        for (final row in rows as List) Map<String, dynamic>.from(row as Map),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> _removeVerificationObject(String ownerId, String path) async {
    final c = client;
    if (c == null) return;
    if (!isOwnVerificationDocPath(path, ownerId)) return;
    try {
      await c.storage.from(kVerificationBucket).remove([path]);
    } catch (_) {}
  }

  Future<AgentVerification?> fetchVerification() async {
    final c = client;
    if (c == null) return null;
    final row = await c
        .from('agent_verifications')
        .select('*')
        .maybeSingle();
    if (row == null) return null;
    final docs = await _fetchVerificationDocs(c);
    return AgentVerification.fromRow(Map<String, dynamic>.from(row), docs: docs);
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

  Future<AgentAvailability?> fetchAvailability() async {
    final c = client;
    if (c == null) return null;
    final row = await c
        .from('agent_viewing_availability')
        .select('*')
        .maybeSingle();
    if (row == null) return null;
    return AgentAvailability.fromJson(Map<String, dynamic>.from(row));
  }

  Future<AgentAvailability> saveAvailability(
    AgentAvailability availability,
  ) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final uid = c.auth.currentUser?.id;
    if (uid == null || uid.isEmpty) throw StateError('UNAUTHENTICATED');
    final data = await c
        .from('agent_viewing_availability')
        .upsert({
          'agent_id': uid,
          ...availability.toJson(),
        }, onConflict: 'agent_id')
        .select('*')
        .single();
    return AgentAvailability.fromJson(Map<String, dynamic>.from(data));
  }

  Future<AgentVerification> uploadVerificationDocument({
    required String uid,
    required String docId,
    required Uint8List bytes,
    required String fileName,
    required String mime,
    required String extension,
    String? previousPath,
  }) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final path = newVerificationDocPath(uid, extension);
    try {
      await c.storage
          .from(kVerificationBucket)
          .uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              cacheControl: '300',
              contentType: mime,
              upsert: false,
            ),
          );
    } catch (error) {
      final text = error.toString().toLowerCase();
      if (text.contains('413') ||
          text.contains('too large') ||
          text.contains('maximum allowed size')) {
        throw StateError('VERIFICATION_UPLOAD_TOO_LARGE');
      }
      throw StateError('VERIFICATION_UPLOAD_FAILED');
    }
    final trimmed = fileName.trim();
    final name = trimmed.length > 160 ? trimmed.substring(0, 160) : trimmed;
    final Map<String, dynamic> row;
    try {
      final data = await c.rpc(
        'set_verification_document',
        params: {'p_doc': docId, 'p_path': path, 'p_name': name},
      );
      row = Map<String, dynamic>.from(data as Map);
    } catch (_) {
      await _removeVerificationObject(uid, path);
      rethrow;
    }
    if (previousPath != null && previousPath != path) {
      await _removeVerificationObject(uid, previousPath);
    }
    final docs = await _fetchVerificationDocs(c);
    return AgentVerification.fromRow(row, docs: docs);
  }

  Future<AgentVerification> removeVerificationDocument({
    required String uid,
    required String docId,
    String? previousPath,
  }) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'set_verification_document',
      params: {'p_doc': docId, 'p_path': null, 'p_name': null},
    );
    if (previousPath != null) {
      await _removeVerificationObject(uid, previousPath);
    }
    final docs = await _fetchVerificationDocs(c);
    return AgentVerification.fromRow(
      Map<String, dynamic>.from(data as Map),
      docs: docs,
    );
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
