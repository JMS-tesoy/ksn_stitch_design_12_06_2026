const List<String> kAgentSpecialtyOptions = [
  'Residential Lot',
  'Farm Lot',
  'Beachfront',
  'Commercial Lot',
  'Hillside Lot',
  'Agricultural Land',
  'Vacant Land',
  'Coastal Land',
];

const Map<String, ({String label, String description})>
kAgentApplicationStatusMeta = {
  'pending': (
    label: 'Under review',
    description: 'A KSN administrator is reviewing your application.',
  ),
  'active': (
    label: 'Active advisor',
    description: 'Your agent workspace is active.',
  ),
  'rejected': (
    label: 'Changes requested',
    description: 'Review the note below and reapply when you are ready.',
  ),
  'suspended': (
    label: 'Access suspended',
    description:
        'Your agent workspace is paused while the review team follows up.',
  ),
  'revoked': (
    label: 'Access revoked',
    description:
        'This agent account is closed and cannot reapply from this page.',
  ),
};

const Map<String, String> kAgentApplicationHeadings = {
  'pending': 'Your application is in review.',
  'active': 'Your advisor workspace is ready.',
  'rejected': 'Let’s refine your application.',
  'suspended': 'Your agent access is paused.',
  'revoked': 'Your agent access is closed.',
};

const Map<String, String> kAgentApplicationEventLabels = {
  'submitted': 'Application submitted',
  'resubmitted': 'Application resubmitted',
  'approved': 'Application approved',
  'rejected': 'Changes requested',
  'suspended': 'Agent access suspended',
  'reinstated': 'Agent access reinstated',
  'revoked': 'Agent access revoked',
};

({String label, String description})? agentApplicationStatusMeta(
  String? status,
) {
  if (status == null) return null;
  return kAgentApplicationStatusMeta[status];
}

class AgentApplicationEvent {
  const AgentApplicationEvent({
    required this.id,
    required this.action,
    required this.note,
    required this.createdAt,
  });

  final String id, action, note, createdAt;

  String get label => kAgentApplicationEventLabels[action] ?? action;

  static String _s(dynamic v) => v is String ? v : (v == null ? '' : '$v');

  factory AgentApplicationEvent.fromRow(Map<String, dynamic> row) =>
      AgentApplicationEvent(
        id: _s(row['id']),
        action: _s(row['action']),
        note: _s(row['note']),
        createdAt: _s(row['created_at']),
      );
}

class AgentApplication {
  const AgentApplication({
    required this.id,
    required this.userId,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.serviceArea,
    required this.agencyName,
    required this.licenseNumber,
    required this.experienceYears,
    required this.specialties,
    required this.motivation,
    required this.status,
    required this.decisionNote,
    required this.submittedAt,
    required this.createdAt,
    required this.updatedAt,
    required this.events,
  });

  final String id, userId;
  final String fullName, email, phone, serviceArea;
  final String agencyName, licenseNumber;
  final int experienceYears;
  final List<String> specialties;
  final String motivation, status, decisionNote;
  final String submittedAt, createdAt, updatedAt;
  final List<AgentApplicationEvent> events;

  static String _s(dynamic v) => v is String ? v : (v == null ? '' : '$v');
  static int _i(dynamic v) =>
      v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

  static List<String> _strings(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .map((e) => e == null ? '' : '$e')
        .where((e) => e.trim().isNotEmpty)
        .toList();
  }

  factory AgentApplication.fromRow(Map<String, dynamic> row) {
    final rawEvents = row['agent_application_events'];
    final events = rawEvents is List
        ? rawEvents
              .whereType<Map>()
              .map(
                (e) =>
                    AgentApplicationEvent.fromRow(Map<String, dynamic>.from(e)),
              )
              .toList()
        : <AgentApplicationEvent>[];
    events.sort((a, b) {
      final byTime = a.createdAt.compareTo(b.createdAt);
      if (byTime != 0) return byTime;
      return a.id.compareTo(b.id);
    });
    final status = _s(row['status']);
    return AgentApplication(
      id: _s(row['id']),
      userId: _s(row['user_id']),
      fullName: _s(row['full_name']),
      email: _s(row['email']),
      phone: _s(row['phone']),
      serviceArea: _s(row['service_area']),
      agencyName: _s(row['agency_name']),
      licenseNumber: _s(row['license_number']),
      experienceYears: _i(row['experience_years']),
      specialties: _strings(row['specialties']),
      motivation: _s(row['motivation']),
      status: status.isEmpty ? 'pending' : status,
      decisionNote: _s(row['decision_note']),
      submittedAt: _s(row['submitted_at']),
      createdAt: _s(row['created_at']),
      updatedAt: _s(row['updated_at']),
      events: events,
    );
  }

  bool get isPending => status == 'pending';
  bool get isActive => status == 'active';
  bool get isRejected => status == 'rejected';
}

const List<String> _kMonthsShort = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String formatApplicationTimestamp(String? raw) {
  final trimmed = raw?.trim() ?? '';
  if (trimmed.isEmpty) return '—';
  final when = DateTime.tryParse(trimmed)?.toLocal();
  if (when == null) return trimmed;
  final hour12 = when.hour % 12 == 0 ? 12 : when.hour % 12;
  final minute = when.minute.toString().padLeft(2, '0');
  final period = when.hour >= 12 ? 'PM' : 'AM';
  return '${_kMonthsShort[when.month - 1]} ${when.day}, ${when.year}, '
      '$hour12:$minute $period';
}
