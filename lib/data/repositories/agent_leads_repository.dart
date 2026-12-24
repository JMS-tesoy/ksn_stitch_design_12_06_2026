import 'package:supabase/supabase.dart';

import '../../models/agent_services.dart';

class AgentLeadsRepository {
  AgentLeadsRepository(this.client);
  final SupabaseClient? client;

  Future<List<AgentLead>> fetchStored() async {
    final c = client;
    if (c == null) return const [];
    final rows = await c
        .from('agent_leads')
        .select('*')
        .order('created_at', ascending: false);
    return (rows as List)
        .map((row) => AgentLead.fromRow(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  Future<List<AgentLeadOverride>> fetchOverrides() async {
    final c = client;
    if (c == null) return const [];
    final rows = await c.from('agent_lead_overrides').select('*');
    return (rows as List)
        .map(
          (row) => AgentLeadOverride.fromRow(
            Map<String, dynamic>.from(row as Map),
          ),
        )
        .toList();
  }

  Future<AgentLead> addLead({
    required String listingId,
    required String name,
    required String email,
    required String phone,
    required String source,
    required String note,
  }) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'add_agent_lead',
      params: {
        'p_listing_id': listingId,
        'p_name': name,
        'p_email': email,
        'p_phone': phone,
        'p_source': source,
        'p_note': note,
      },
    );
    return AgentLead.fromRow(Map<String, dynamic>.from(data as Map));
  }

  Future<AgentLead> updateLeadStatus(String id, String status) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'update_agent_lead_status',
      params: {'p_lead_id': id, 'p_status': status},
    );
    return AgentLead.fromRow(Map<String, dynamic>.from(data as Map));
  }

  Future<AgentLeadOverride> setOverride(String leadKey, String status) async {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'set_lead_override',
      params: {'p_lead_key': leadKey, 'p_status': status},
    );
    return AgentLeadOverride.fromRow(Map<String, dynamic>.from(data as Map));
  }
}
