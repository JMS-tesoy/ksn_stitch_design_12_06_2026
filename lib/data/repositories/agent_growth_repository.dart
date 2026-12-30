import 'package:supabase/supabase.dart';

import '../../models/agent_growth.dart';

class AgentGrowthRepository {
  AgentGrowthRepository(this.client);
  final SupabaseClient? client;

  SupabaseClient _requireClient() {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    return c;
  }

  Map<String, dynamic> _row(Object? raw) =>
      Map<String, dynamic>.from(raw as Map);

  Future<CobrokeState> fetchCobrokeState() async {
    final c = client;
    if (c == null) return CobrokeState.empty;
    final settingsRows =
        await c.from('listing_cobroke_settings').select('*');
    final referralRows = await c
        .from('cobroke_referrals')
        .select('*')
        .order('created_at', ascending: false);
    final settings = <String, CobrokeSetting>{};
    for (final item in settingsRows as List) {
      final setting = CobrokeSetting.fromRow(_row(item));
      if (setting.listingId.isNotEmpty) {
        settings[setting.listingId] = setting;
      }
    }
    final referrals = <CobrokeReferral>[
      for (final item in referralRows as List)
        CobrokeReferral.fromRow(_row(item)),
    ];
    return CobrokeState(settings: settings, referrals: referrals);
  }

  Future<CobrokeSetting> setCobrokeOpen(
    String listingId,
    bool open,
  ) async {
    final c = _requireClient();
    final data = await c.rpc(
      'set_listing_cobroke',
      params: {'p_listing_id': listingId, 'p_open': open},
    );
    return CobrokeSetting.fromRow(_row(data));
  }

  Future<ListingAnalyticsReport> fetchAnalytics({int days = 7}) async {
    final c = client;
    if (c == null) return ListingAnalyticsReport.empty(days: days);
    final data = await c.rpc(
      'get_my_listing_analytics',
      params: {'p_days': days},
    );
    return ListingAnalyticsReport.fromJson(_row(data));
  }

  Future<bool> trackEvent(String listingId, String eventType) async {
    final c = client;
    if (c == null) return false;
    final data = await c.rpc(
      'track_listing_event',
      params: {'p_listing_id': listingId, 'p_event_type': eventType},
    );
    return data == true;
  }
}
