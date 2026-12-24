import 'package:supabase/supabase.dart';

import '../../models/agent_application.dart';

class AgentApplicationsRepository {
  AgentApplicationsRepository(this.client);
  final SupabaseClient? client;

  Future<AgentApplication?> fetchMine(String userId) async {
    final c = client;
    if (c == null) return null;
    final row = await c
        .from('agent_applications')
        .select('*, agent_application_events(*)')
        .eq('user_id', userId)
        .maybeSingle();
    if (row == null) return null;
    return AgentApplication.fromRow(Map<String, dynamic>.from(row));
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
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    final data = await c.rpc(
      'submit_agent_application',
      params: {
        'p_full_name': fullName,
        'p_phone': phone,
        'p_service_area': serviceArea,
        'p_agency_name': agencyName,
        'p_license_number': licenseNumber,
        'p_experience_years': experienceYears,
        'p_specialties': specialties,
        'p_motivation': motivation,
      },
    );
    final row = Map<String, dynamic>.from(data as Map);
    final userId = row['user_id']?.toString() ?? '';
    if (userId.isNotEmpty) {
      try {
        final fresh = await fetchMine(userId);
        if (fresh != null) return fresh;
      } catch (_) {}
    }
    return AgentApplication.fromRow(row);
  }
}
