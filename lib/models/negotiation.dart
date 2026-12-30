class OfferEvent {
  const OfferEvent({required this.at, required this.label, this.note});

  final String at, label;
  final String? note;
}

class Offer {
  const Offer({
    required this.id,
    required this.reference,
    required this.listingId,
    required this.buyerId,
    required this.agentId,
    required this.amount,
    required this.terms,
    required this.message,
    required this.status,
    required this.counterAmount,
    required this.buyerName,
    required this.buyerEmail,
    required this.buyerPhone,
    required this.createdAt,
    required this.respondedAt,
    this.expiresAt,
    required this.history,
  });

  final String id, reference, listingId, buyerId, agentId;
  final int amount;
  final String terms, message, status;
  final int? counterAmount;
  final String buyerName, buyerEmail, buyerPhone;
  final String createdAt;
  final String? respondedAt;
  final String? expiresAt;
  final List<OfferEvent> history;

  static String _s(dynamic v) => v is String ? v : (v == null ? '' : '$v');
  static int _i(dynamic v) =>
      v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
  static int? _ni(dynamic v) =>
      v == null ? null : (v is num ? v.toInt() : int.tryParse('$v'));

  factory Offer.fromRow(Map<String, dynamic> row) {
    final rawEvents = row['offer_events'];
    final events = rawEvents is List
        ? rawEvents
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
        : <Map<String, dynamic>>[];
    events.sort((a, b) {
      final byTime = _s(a['at']).compareTo(_s(b['at']));
      if (byTime != 0) return byTime;
      return _i(a['id']).compareTo(_i(b['id']));
    });
    return Offer(
      id: _s(row['id']),
      reference: _s(row['reference']),
      listingId: _s(row['listing_id']),
      buyerId: _s(row['buyer_id']),
      agentId: _s(row['agent_id']),
      amount: _i(row['amount']),
      terms: _s(row['terms']),
      message: _s(row['message']),
      status: _s(row['status']).isEmpty ? 'submitted' : _s(row['status']),
      counterAmount: _ni(row['counter_amount']),
      buyerName: _s(row['buyer_name']),
      buyerEmail: _s(row['buyer_email']),
      buyerPhone: _s(row['buyer_phone']),
      createdAt: _s(row['created_at']),
      respondedAt: row['responded_at'] is String
          ? row['responded_at'] as String
          : null,
      expiresAt: row['expires_at'] is String
          ? row['expires_at'] as String
          : null,
      history: [
        for (final e in events)
          OfferEvent(
            at: _s(e['at']),
            label: _s(e['label']),
            note: e['note'] is String && (e['note'] as String).trim().isNotEmpty
                ? e['note'] as String
                : null,
          ),
      ],
    );
  }

  bool get isActive => status == 'submitted' || status == 'countered';
  bool get isAccepted => status == 'accepted';
  bool get isCountered => status == 'countered';
  bool get isSubmitted => status == 'submitted';

  /// True after the buyer sends a revised offer while the advisor has not
  /// responded yet. Status returns to `submitted` so the existing advisor
  /// accept/counter/decline workflow keeps working.
  bool get isCounterSent =>
      isSubmitted &&
      history.isNotEmpty &&
      history.last.label.startsWith('Buyer countered');

  DateTime? get expiresOn =>
      expiresAt == null ? null : DateTime.tryParse(expiresAt!)?.toLocal();

  bool isExpired({DateTime? now}) {
    if (!isActive) return false;
    final deadline = expiresOn;
    if (deadline == null) return false;
    return !(now ?? DateTime.now()).isBefore(deadline);
  }

  String? expiryLabel({DateTime? now}) {
    final deadline = expiresOn;
    if (deadline == null) return null;
    final remaining = deadline.difference(now ?? DateTime.now());
    if (remaining <= Duration.zero) return 'Expired';
    final hours = (remaining.inSeconds / 3600).ceil();
    return 'Expires in ${hours}h';
  }
}

const Duration kOfferCounterWindow = Duration(hours: 48);

const List<({String value, String label, String note})> kOfferTerms = [
  (value: 'cash', label: 'Cash', note: 'Full payment at closing'),
  (value: 'bank', label: 'Bank loan', note: 'Pre-approved financing'),
  (value: 'installment', label: 'Installments', note: '12–24 monthly payments'),
];

String offerTermsLabel(String terms) {
  for (final option in kOfferTerms) {
    if (option.value == terms) return option.label;
  }
  return terms;
}

String offerStatusLabel(String status) {
  switch (status) {
    case 'submitted':
      return 'Submitted';
    case 'countered':
      return 'Countered';
    case 'accepted':
      return 'Accepted';
    case 'declined':
      return 'Declined';
    case 'withdrawn':
      return 'Withdrawn';
    default:
      return status;
  }
}

class Reservation {
  const Reservation({
    required this.id,
    required this.reference,
    required this.listingId,
    required this.buyerId,
    required this.agentId,
    required this.fee,
    required this.method,
    required this.status,
    required this.contactName,
    required this.contactEmail,
    required this.contactPhone,
    required this.reservedAt,
    required this.holdExpiresAt,
  });

  final String id, reference, listingId, buyerId, agentId;
  final int fee;
  final String method, status;
  final String contactName, contactEmail, contactPhone;
  final String reservedAt, holdExpiresAt;

  static String _s(dynamic v) => v is String ? v : (v == null ? '' : '$v');
  static int _i(dynamic v) =>
      v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? kReservationFee;

  factory Reservation.fromRow(Map<String, dynamic> row) => Reservation(
    id: _s(row['id']),
    reference: _s(row['reference']),
    listingId: _s(row['listing_id']),
    buyerId: _s(row['buyer_id']),
    agentId: _s(row['agent_id']),
    fee: _i(row['fee']),
    method: _s(row['method']),
    status: _s(row['status']).isEmpty ? 'reserved' : _s(row['status']),
    contactName: _s(row['contact_name']),
    contactEmail: _s(row['contact_email']),
    contactPhone: _s(row['contact_phone']),
    reservedAt: _s(row['reserved_at']),
    holdExpiresAt: _s(row['hold_expires_at']),
  );

  bool get isCancelled => status == 'cancelled';
  bool get isCompleted => status == 'completed';
  bool get isClosed => isCancelled || isCompleted;
  bool get isActive => !isClosed;

  DateTime? get holdUntil {
    final parsed = DateTime.tryParse(holdExpiresAt)?.toLocal();
    if (parsed != null) return parsed;
    final reserved = DateTime.tryParse(reservedAt)?.toLocal();
    return reserved?.add(const Duration(days: kReservationHoldDays));
  }
}

String reservationHoldRemainingLabel(
  Reservation reservation, {
  DateTime? now,
}) {
  if (reservation.isClosed) return '';
  final until = reservation.holdUntil;
  if (until == null) return '';
  final remaining = until.difference(now ?? DateTime.now());
  if (remaining <= Duration.zero) return '';
  final days = remaining.inDays;
  final hours = remaining.inHours % 24;
  if (days > 0) return '${days}d ${hours}h left';
  if (remaining.inHours > 0) return '${remaining.inHours}h left';
  if (remaining.inMinutes > 0) return '${remaining.inMinutes}m left';
  return '<1m left';
}

const int kReservationFee = 20000;
const int kReservationHoldDays = 7;

const List<({String value, String label, String description})>
kReservationStages = [
  (
    value: 'reserved',
    label: 'Reserved',
    description:
        'The lot is held for 7 days while title documents are checked.',
  ),
  (
    value: 'due-diligence',
    label: 'Documents & due diligence',
    description:
        'Title, survey plan, and tax declaration are checked with the advisor.',
  ),
  (
    value: 'payments',
    label: 'Payments',
    description:
        'Down payment and balance are tracked here as payments are settled.',
  ),
  (
    value: 'completed',
    label: 'Turnover',
    description: 'Documents are signed and the lot is turned over to you.',
  ),
];

int reservationStageIndex(String status) =>
    kReservationStages.indexWhere((stage) => stage.value == status);

String reservationStatusLabel(String status) {
  switch (status) {
    case 'reserved':
      return 'Reserved';
    case 'due-diligence':
      return 'Verifying documents';
    case 'payments':
      return 'Down payment';
    case 'completed':
      return 'Turned over';
    case 'cancelled':
      return 'Released';
    default:
      return status;
  }
}

const List<({String value, String label, String note})> kReservationMethods = [
  (value: 'gcash', label: 'GCash', note: 'Instant mobile wallet'),
  (value: 'maya', label: 'Maya', note: 'Instant mobile wallet'),
  (value: 'bank', label: 'InstaPay / Bank', note: 'Instant bank transfer'),
  (
    value: 'card',
    label: 'Debit / Credit Card',
    note: 'Visa or Mastercard · 2.9% fee',
  ),
];

String reservationMethodLabel(String method) {
  for (final option in kReservationMethods) {
    if (option.value == method) return option.label;
  }
  return method;
}

int downPaymentFor(int price) => ((price * 0.1) / 1000).round() * 1000;

const List<String> _kMonths = [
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

String negotiationDateLabel(String isoStamp) {
  final when = DateTime.tryParse(isoStamp)?.toLocal();
  if (when == null) return isoStamp;
  return '${_kMonths[when.month - 1]} ${when.day}, ${when.year}';
}
