import 'package:intl/intl.dart';

import '../auth/auth_models.dart';
import '../data/schedule.dart';
import 'listing.dart';
import 'negotiation.dart';

final _peso = NumberFormat.decimalPattern('en_PH');
String _formatPeso(num v) => '₱${_peso.format(v)}';

const Map<String, int> kLeadStatusOrder = {
  'new': 0,
  'contacted': 1,
  'qualified': 2,
  'closed': 3,
};

const Map<String, String?> kLeadStatusFlow = {
  'new': 'contacted',
  'contacted': 'qualified',
  'qualified': 'closed',
  'closed': null,
};

const Map<String, String> kLeadSourceLabels = {
  'viewing': 'Visit request',
  'offer': 'Offer',
  'inquiry': 'Inquiry',
  'direct': 'Direct',
};

String leadStatusLabel(String status) {
  switch (status) {
    case 'new':
      return 'New';
    case 'contacted':
      return 'Contacted';
    case 'qualified':
      return 'Qualified';
    case 'closed':
      return 'Closed';
    default:
      return status;
  }
}

String leadSourceLabel(String source) => kLeadSourceLabels[source] ?? source;

class AgentLead {
  const AgentLead({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.listingId,
    required this.source,
    required this.status,
    required this.note,
    required this.createdAt,
    required this.reference,
    this.lastTouchAt,
  });

  final String id, name, email, phone, listingId, source, status, note;
  final String createdAt, reference;
  final String? lastTouchAt;

  static String _s(dynamic v) => v is String ? v : (v == null ? '' : '$v');

  factory AgentLead.fromRow(Map<String, dynamic> row) {
    final createdAt = _s(row['created_at']);
    final updatedAt = _s(row['updated_at']);
    return AgentLead(
      id: _s(row['id']),
      name: _s(row['name']),
      email: _s(row['email']),
      phone: _s(row['phone']),
      listingId: _s(row['listing_id']),
      source: _s(row['source']).isEmpty ? 'direct' : _s(row['source']),
      status: _s(row['status']).isEmpty ? 'new' : _s(row['status']),
      note: _s(row['note']),
      createdAt: createdAt,
      reference: _s(row['reference']),
      lastTouchAt:
          updatedAt.isNotEmpty && updatedAt != createdAt ? updatedAt : null,
    );
  }

  String? get nextStatus => kLeadStatusFlow[status];
  bool get canAdvance => nextStatus != null;
}

class AgentLeadOverride {
  const AgentLeadOverride({
    required this.leadKey,
    required this.status,
    required this.lastTouchAt,
  });

  final String leadKey, status, lastTouchAt;

  factory AgentLeadOverride.fromRow(Map<String, dynamic> row) =>
      AgentLeadOverride(
        leadKey: row['lead_key']?.toString() ?? '',
        status: row['status']?.toString() ?? 'new',
        lastTouchAt: row['last_touch_at']?.toString() ?? '',
      );
}

AgentLead leadFromViewing(Viewing viewing) {
  final status = viewing.status == 'requested'
      ? 'new'
      : viewing.status == 'completed'
      ? 'qualified'
      : 'contacted';
  final note = viewing.note.trim().isNotEmpty
      ? viewing.note.trim()
      : 'Requested a walk-through on ${formatViewingDate(viewing.dateKey)}.';
  return AgentLead(
    id: 'lead-${viewing.id}',
    name: viewing.contactName,
    email: viewing.contactEmail,
    phone: viewing.contactPhone,
    listingId: viewing.listingId,
    source: 'viewing',
    status: status,
    note: note,
    createdAt: viewing.createdAt,
    reference: viewing.reference,
  );
}

AgentLead leadFromOffer(Offer offer) {
  final status = offer.status == 'submitted' || offer.status == 'countered'
      ? 'new'
      : offer.status == 'accepted'
      ? 'qualified'
      : 'closed';
  final amount = _formatPeso(offer.amount);
  final terms = offerTermsLabel(offer.terms);
  final String note;
  if (offer.status == 'accepted') {
    note = 'Offer accepted · $amount · $terms';
  } else if (offer.status == 'countered' && offer.counterAmount != null) {
    note =
        'Offer $amount · $terms · advisor countered at ${_formatPeso(offer.counterAmount!)}';
  } else if (offer.status == 'declined') {
    note = 'Offer $amount · $terms · declined';
  } else if (offer.status == 'submitted') {
    note = 'Offer $amount · $terms · awaiting your response';
  } else {
    note = 'Offer $amount · $terms';
  }
  return AgentLead(
    id: 'lead-${offer.id}',
    name: offer.buyerName,
    email: offer.buyerEmail,
    phone: offer.buyerPhone,
    listingId: offer.listingId,
    source: 'offer',
    status: status,
    note: note,
    createdAt: offer.createdAt,
    reference: offer.reference,
  );
}

List<AgentLead> deriveAgentLeads({
  required String userId,
  required List<Viewing> viewings,
  required List<Offer> offers,
}) {
  return [
    for (final viewing in viewings)
      if (viewing.status != 'cancelled' && viewing.agentId == userId)
        leadFromViewing(viewing),
    for (final offer in offers)
      if (offer.status != 'withdrawn' && offer.agentId == userId)
        leadFromOffer(offer),
  ];
}

List<AgentLead> mergeLeads({
  required List<AgentLead> stored,
  required List<AgentLead> derived,
  required Map<String, AgentLeadOverride> overrides,
}) {
  return [
    for (final lead in [...stored, ...derived])
      if (overrides[lead.id] case final override?)
        _applyOverride(lead, override)
      else
        lead,
  ];
}

AgentLead _applyOverride(AgentLead lead, AgentLeadOverride override) {
  final nextOrder = kLeadStatusOrder[override.status] ?? -1;
  final currentOrder = kLeadStatusOrder[lead.status] ?? 0;
  return AgentLead(
    id: lead.id,
    name: lead.name,
    email: lead.email,
    phone: lead.phone,
    listingId: lead.listingId,
    source: lead.source,
    status: nextOrder >= currentOrder ? override.status : lead.status,
    note: lead.note,
    createdAt: lead.createdAt,
    reference: lead.reference,
    lastTouchAt: override.lastTouchAt,
  );
}

Map<String, int> leadStatusCounts(List<AgentLead> leads) {
  final counts = <String, int>{
    'new': 0,
    'contacted': 0,
    'qualified': 0,
    'closed': 0,
  };
  for (final lead in leads) {
    counts[lead.status] = (counts[lead.status] ?? 0) + 1;
  }
  return counts;
}

const int kLeadFollowUpHours = 48;

DateTime? _leadActivityStamp(AgentLead lead) =>
    DateTime.tryParse(lead.lastTouchAt ?? lead.createdAt)?.toLocal();

/// Whether an open lead has gone at least 48 hours without a recorded touch.
bool leadNeedsFollowUp(AgentLead lead, {DateTime? now}) {
  if (lead.status == 'closed') return false;
  final stamp = _leadActivityStamp(lead);
  if (stamp == null) return false;
  final current = now ?? DateTime.now();
  return current.difference(stamp) >= const Duration(hours: kLeadFollowUpHours);
}

/// Leads waiting 48h+ for follow-up, oldest first.
List<AgentLead> leadFollowUpQueue(Iterable<AgentLead> leads, {DateTime? now}) {
  final queue = [
    for (final lead in leads)
      if (leadNeedsFollowUp(lead, now: now)) lead,
  ];
  queue.sort((a, b) {
    final sa = _leadActivityStamp(a) ?? DateTime.fromMillisecondsSinceEpoch(0);
    final sb = _leadActivityStamp(b) ?? DateTime.fromMillisecondsSinceEpoch(0);
    return sa.compareTo(sb);
  });
  return queue;
}

typedef ListingReadiness = ({int percent, String label, List<String> missing});

/// Document and verification readiness shown on agent listing cards.
ListingReadiness listingReadiness(Listing listing) {
  final missing = <String>[];
  final detail = <String>[];
  if (!listing.documents.containsKey('tct')) {
    missing.add('tct');
    detail.add('Pending TCT PDF');
  }
  if (!listing.documents.containsKey('rpt')) {
    missing.add('rpt');
    detail.add('Add ${DateTime.now().year} RPT');
  }
  if (!listing.roadRightOfWayVerified) {
    missing.add('road_access');
    detail.add('Add road right-of-way');
  }
  if (!listing.floodFreeElevated) {
    missing.add('flood_free');
    detail.add('Add flood-free check');
  }
  const total = 4;
  final ready = total - missing.length;
  final percent = (ready * 100 / total).round();
  if (missing.isEmpty) {
    return (percent: 100, label: '100% Verified Ready', missing: missing);
  }
  return (
    percent: percent,
    label: '$percent% Ready · ${detail.first}',
    missing: missing,
  );
}

class AgentVerificationFile {
  const AgentVerificationFile({
    required this.name,
    required this.path,
    this.uploadedAt,
  });

  final String name, path;
  final String? uploadedAt;

  static String _s(dynamic v) => v is String ? v : (v == null ? '' : '$v');

  factory AgentVerificationFile.fromRow(Map<String, dynamic> row) {
    final name = _s(row['original_name']).trim();
    final uploaded = _s(row['uploaded_at']).trim();
    return AgentVerificationFile(
      name: name.isEmpty ? 'Uploaded document' : name,
      path: _s(row['storage_path']).trim(),
      uploadedAt: uploaded.isEmpty ? null : uploaded,
    );
  }
}

class AgentVerification {
  const AgentVerification({
    required this.status,
    required this.documents,
    this.files = const {},
    this.submittedAt,
    this.reviewedAt,
    this.reviewNote,
  });

  final String status;
  final Map<String, bool> documents;
  final Map<String, AgentVerificationFile> files;
  final String? submittedAt, reviewedAt, reviewNote;

  factory AgentVerification.initial() => const AgentVerification(
    status: 'action_required',
    documents: {
      'identity': false,
      'license': false,
      'authority': false,
      'tax_dec': false,
    },
  );

  factory AgentVerification.fromRow(
    Map<String, dynamic> row, {
    List<Map<String, dynamic>> docs = const [],
  }) {
    String? stamp(dynamic v) =>
        v is String && v.trim().isNotEmpty ? v.trim() : null;
    final files = <String, AgentVerificationFile>{};
    for (final doc in docs) {
      final id = doc['doc']?.toString() ?? '';
      final file = AgentVerificationFile.fromRow(doc);
      if (id.isNotEmpty && file.path.isNotEmpty) files[id] = file;
    }
    return AgentVerification(
      status: row['status']?.toString() ?? 'action_required',
      documents: {
        'identity': row['doc_identity'] == true,
        'license': row['doc_license'] == true,
        'authority': row['doc_authority'] == true,
        'tax_dec': row['doc_tax_dec'] == true,
      },
      files: files,
      submittedAt: stamp(row['submitted_at']),
      reviewedAt: stamp(row['reviewed_at']),
      reviewNote: stamp(row['review_note']),
    );
  }

  bool attached(String docId) => documents[docId] == true;
  bool hasFile(String docId) => files.containsKey(docId);
  AgentVerificationFile? fileFor(String docId) => files[docId];
}

const String kVerificationBucket = 'verification-docs';
const int kVerificationDocMaxBytes = 5 * 1024 * 1024;
const String kVerificationDocHint = 'JPEG, PNG, WebP, or PDF, up to 5 MB.';

typedef VerificationDocSpec = ({
  String id,
  String label,
  String description,
});

/// Required verification documents for advisors (broker / salesperson) and the
/// legacy default when no seller type has been chosen yet.
const List<VerificationDocSpec> kVerificationDocs = [
  (
    id: 'identity',
    label: 'Government ID',
    description:
        'A clear copy of your passport, driver’s licence, UMID, or PRC ID.',
  ),
  (
    id: 'license',
    label: 'PRC broker licence',
    description:
        'Current real estate broker licence, if you practise under a PRC licence.',
  ),
  (
    id: 'authority',
    label: 'Seller authority',
    description:
        'Signed authority to sell, or proof you own the parcel you are listing.',
  ),
];

/// Direct owners verify with a government ID and the lot’s title instead of a
/// PRC licence. The title is stored in the existing authority slot.
const List<VerificationDocSpec> kOwnerVerificationDocs = [
  (
    id: 'identity',
    label: 'Government ID',
    description:
        'A clear copy of your PhilSys ID, passport, driver’s licence, or UMID.',
  ),
  (
    id: 'authority',
    label: 'Transfer Certificate of Title (TCT)',
    description:
        'Title for the lot you own. Required per lot to earn the Verified badge.',
  ),
];

const List<VerificationDocSpec> kOptionalVerificationDocs = [
  (
    id: 'tax_dec',
    label: 'Latest Tax Declaration / RPT',
    description: 'Optional proof of tax standing. Clear photo or PDF.',
  ),
];

List<VerificationDocSpec> verificationDocsForSellerType(String sellerType) =>
    sellerType == kSellerTypeOwner
    ? kOwnerVerificationDocs
    : kVerificationDocs;

const Map<String, ({String label, String note})> kVerificationStatusMeta = {
  'action_required': (
    label: 'Action needed',
    note: 'Upload the remaining documents, then submit for KSN review.',
  ),
  'in_review': (
    label: 'In review',
    note:
        'Your documents are submitted and waiting for a KSN admin to review them.',
  ),
  'verified': (
    label: 'Verified',
    note:
        'A KSN admin reviewed and approved your documents. Your advisor profile is verified.',
  ),
};

class BillingPlan {
  const BillingPlan({
    required this.id,
    required this.name,
    required this.tagline,
    required this.priceMonthly,
    required this.listingLimit,
    required this.features,
  });

  final String id, name, tagline;
  final int priceMonthly;
  /// `-1` means unlimited live listings.
  final int listingLimit;
  final List<String> features;

  bool get isUnlimited => listingLimit < 0;

  bool allowsLiveCount(int count) => isUnlimited || count <= listingLimit;

  String get listingLimitLabel =>
      isUnlimited ? 'Unlimited' : '$listingLimit';
}

const List<BillingPlan> kBillingPlans = [
  BillingPlan(
    id: 'starter',
    name: 'Free',
    tagline: 'For a small, focused portfolio.',
    priceMonthly: 0,
    listingLimit: 3,
    features: [
      'Up to 3 live listings',
      'Standard listing placement',
      'Buyer inquiry inbox',
    ],
  ),
  BillingPlan(
    id: 'pro',
    name: 'Pro',
    tagline: 'For active independent advisors.',
    priceMonthly: 499,
    listingLimit: -1,
    features: [
      'Unlimited active lot listings',
      '20% off Featured listing boosts',
      'Priority PRC Verified badge in search',
    ],
  ),
];

BillingPlan planById(String id) {
  for (final plan in kBillingPlans) {
    if (plan.id == id) return plan;
  }
  return kBillingPlans.first;
}

int planPrice(BillingPlan plan, String cycle) =>
    cycle == 'annual' ? plan.priceMonthly * 10 : plan.priceMonthly;

String billingCycleLabel(String cycle) =>
    cycle == 'annual' ? 'Annual' : 'Monthly';

const List<({String value, String label})> kPaymentMethodKinds = [
  (value: 'gcash', label: 'GCash'),
  (value: 'card', label: 'Card'),
  (value: 'bank', label: 'Bank transfer'),
];

String paymentMethodLabel(String kind) {
  for (final option in kPaymentMethodKinds) {
    if (option.value == kind) return option.label;
  }
  return 'Payment method';
}

class SavedPaymentMethod {
  const SavedPaymentMethod({
    required this.id,
    required this.kind,
    required this.label,
    required this.detail,
  });

  final String id, kind, label, detail;

  static SavedPaymentMethod? fromBilling(AgentBilling billing) {
    final kind = billing.paymentKind?.trim() ?? '';
    final detail = billing.paymentDetail?.trim() ?? '';
    if (kind.isEmpty || detail.isEmpty) return null;
    final clean = detail.replaceAll(RegExp(r'[^0-9A-Za-z]'), '');
    final lastFour = clean.isEmpty
        ? '0000'
        : clean.length <= 4
        ? clean
        : clean.substring(clean.length - 4);
    return SavedPaymentMethod(
      id: 'pm-$kind-$lastFour',
      kind: kind,
      label: paymentMethodLabel(kind),
      detail: detail,
    );
  }
}

class AgentBilling {
  const AgentBilling({
    required this.planId,
    required this.cycle,
    required this.renewalOn,
    required this.paymentKind,
    required this.paymentDetail,
    required this.updatedAt,
  });

  final String planId, cycle, renewalOn, updatedAt;
  final String? paymentKind, paymentDetail;

  static String _s(dynamic v) => v is String ? v : (v == null ? '' : '$v');

  static String? _nullable(dynamic v) {
    final text = _s(v).trim();
    return text.isEmpty ? null : text;
  }

  factory AgentBilling.fromRow(Map<String, dynamic> row) {
    final plan = _s(row['plan_id']).trim();
    final cycle = _s(row['billing_cycle']).trim();
    return AgentBilling(
      planId: plan.isEmpty ? 'starter' : plan,
      cycle: cycle.isEmpty ? 'monthly' : cycle,
      renewalOn: _s(row['renewal_on']),
      paymentKind: _nullable(row['payment_kind']),
      paymentDetail: _nullable(row['payment_detail']),
      updatedAt: _s(row['updated_at']),
    );
  }
}

class AgentBillingInvoice {
  const AgentBillingInvoice({
    required this.id,
    required this.issuedAt,
    required this.description,
    required this.amount,
    required this.status,
    this.paidAt,
    this.paymentReference,
    this.submittedAt,
    this.planId,
    this.billingCycle,
  });

  final String id, issuedAt, description, status;
  final int amount;
  final String? paidAt, paymentReference, submittedAt, planId, billingCycle;

  static String _s(dynamic v) => v is String ? v : (v == null ? '' : '$v');

  static String? _nullable(dynamic v) {
    final text = _s(v).trim();
    return text.isEmpty ? null : text;
  }

  factory AgentBillingInvoice.fromRow(Map<String, dynamic> row) {
    final rawAmount = row['amount'];
    return AgentBillingInvoice(
      id: _s(row['id']),
      issuedAt: _s(row['issued_at']),
      description: _s(row['description']),
      amount: rawAmount is num
          ? rawAmount.toInt()
          : int.tryParse('${rawAmount ?? ''}') ?? 0,
      status: _s(row['status']).isEmpty ? 'due' : _s(row['status']),
      paidAt: _nullable(row['paid_at']),
      paymentReference: _nullable(row['payment_reference']),
      submittedAt: _nullable(row['submitted_at']),
      planId: _nullable(row['plan_id']),
      billingCycle: _nullable(row['billing_cycle']),
    );
  }

  bool get isPaid => status == 'paid';

  bool get awaitingVerification => status != 'paid' && submittedAt != null;
}

class BoostPackage {
  const BoostPackage({
    required this.id,
    required this.name,
    required this.days,
    required this.price,
    required this.tagline,
    required this.placement,
    this.badge = '',
    this.estimatedReach = '',
  });

  final String id, name, tagline, placement;
  final int days, price;
  final String badge, estimatedReach;
}

const List<BoostPackage> kBoostPackages = [
  BoostPackage(
    id: 'spotlight',
    name: '7-Day Spotlight',
    days: 7,
    price: 299,
    tagline: 'Top of Bacong & Dauin search',
    placement: 'Top of Bacong & Dauin search · ~1,500 views',
    estimatedReach: '3x views (~1,500 buyers)',
  ),
  BoostPackage(
    id: 'featured',
    name: '14-Day Featured',
    days: 14,
    price: 549,
    tagline: 'Home carousel + Map pin',
    placement: 'Home carousel + Map pin · ~3,200 views',
    badge: 'Popular',
    estimatedReach: '4x views (~3,200 buyers)',
  ),
  BoostPackage(
    id: 'top',
    name: '30-Day Negros Wide',
    days: 30,
    price: 990,
    tagline: 'All Negros feeds + push alert',
    placement: 'All Negros feeds + push alert · ~6,500 views',
    estimatedReach: '6x views (~6,500 buyers)',
  ),
];

BoostPackage boostPackageById(String id) {
  for (final item in kBoostPackages) {
    if (item.id == id) return item;
  }
  return kBoostPackages[0];
}

/// Manual payment channels offered on the boost payment sheet.
const List<({String value, String label})> kBoostPaymentOptions = [
  (value: 'gcash', label: 'GCash'),
  (value: 'maya', label: 'Maya'),
  (value: 'card', label: 'Card'),
];

String boostPaymentLabel(String value) {
  for (final option in kBoostPaymentOptions) {
    if (option.value == value) return option.label;
  }
  return 'GCash';
}

class AgentBoost {
  const AgentBoost({
    required this.id,
    required this.listingId,
    required this.packageId,
    required this.startedAt,
    required this.expiresAt,
    required this.status,
  });

  final String id, listingId, packageId, startedAt, expiresAt, status;

  static String _s(dynamic v) => v is String ? v : (v == null ? '' : '$v');

  factory AgentBoost.fromRow(Map<String, dynamic> row) => AgentBoost(
    id: _s(row['id']),
    listingId: _s(row['listing_id']),
    packageId: _s(row['package_id']).isEmpty
        ? 'spotlight'
        : _s(row['package_id']),
    startedAt: _s(row['started_at']),
    expiresAt: _s(row['expires_at']),
    status: _s(row['status']).isEmpty ? 'active' : _s(row['status']),
  );

  bool get isActive => status == 'active';
}

class AgentBoostRequest {
  const AgentBoostRequest({
    required this.id,
    required this.listingId,
    required this.packageId,
    required this.amount,
    required this.status,
    required this.createdAt,
    this.paymentReference,
    this.submittedAt,
  });

  final String id, listingId, packageId, status, createdAt;
  final int amount;
  final String? paymentReference, submittedAt;

  static String _s(dynamic v) => v is String ? v : (v == null ? '' : '$v');

  static String? _nullable(dynamic v) {
    final text = _s(v).trim();
    return text.isEmpty ? null : text;
  }

  static int _i(dynamic v) =>
      v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

  factory AgentBoostRequest.fromRow(Map<String, dynamic> row) =>
      AgentBoostRequest(
        id: _s(row['id']),
        listingId: _s(row['listing_id']),
        packageId: _s(row['package_id']).isEmpty
            ? 'spotlight'
            : _s(row['package_id']),
        amount: row['amount'] == null
            ? boostPackageById(
                _s(row['package_id']).isEmpty
                    ? 'spotlight'
                    : _s(row['package_id']),
              ).price
            : _i(row['amount']),
        status: _s(row['status']).isEmpty
            ? 'pending_payment'
            : _s(row['status']),
        paymentReference: _nullable(row['payment_reference']),
        submittedAt: _nullable(row['submitted_at']),
        createdAt: _s(row['created_at']),
      );

  bool get isPendingPayment => status == 'pending_payment';
  bool get isAwaitingVerification => status == 'awaiting_verification';
  bool get isOpen => isPendingPayment || isAwaitingVerification;
  bool get isClosed => !isOpen;
}

/// Lifecycle labels for a boost payment request.
String boostRequestStatusLabel(String status) => switch (status) {
  'pending_payment' => 'Payment needed',
  'awaiting_verification' => 'Awaiting verification',
  'approved' => 'Approved',
  'rejected' => 'Rejected',
  'cancelled' => 'Cancelled',
  _ => status,
};

class AgentServicesState {
  const AgentServicesState({
    required this.verification,
    required this.planId,
    required this.cycle,
    required this.renewalOn,
    required this.paymentMethod,
    required this.invoices,
    required this.boosts,
    this.boostRequests = const [],
    this.sellerType = '',
  });

  static const Object _unset = Object();

  final AgentVerification verification;
  final String planId, cycle, renewalOn;
  final SavedPaymentMethod? paymentMethod;
  final List<AgentBillingInvoice> invoices;
  final List<AgentBoost> boosts;
  final List<AgentBoostRequest> boostRequests;
  final String sellerType;

  factory AgentServicesState.initial({String sellerType = ''}) =>
      AgentServicesState(
        verification: AgentVerification.initial(),
        planId: 'starter',
        cycle: 'monthly',
        renewalOn: toDateKey(addDays(DateTime.now(), 15)),
        paymentMethod: null,
        invoices: const [],
        boosts: const [],
        boostRequests: const [],
        sellerType: sellerType,
      );

  AgentServicesState copyWith({
    AgentVerification? verification,
    String? planId,
    String? cycle,
    String? renewalOn,
    Object? paymentMethod = _unset,
    List<AgentBillingInvoice>? invoices,
    List<AgentBoost>? boosts,
    List<AgentBoostRequest>? boostRequests,
    String? sellerType,
  }) {
    return AgentServicesState(
      verification: verification ?? this.verification,
      planId: planId ?? this.planId,
      cycle: cycle ?? this.cycle,
      renewalOn: renewalOn ?? this.renewalOn,
      paymentMethod: identical(paymentMethod, _unset)
          ? this.paymentMethod
          : paymentMethod as SavedPaymentMethod?,
      invoices: invoices ?? this.invoices,
      boosts: boosts ?? this.boosts,
      boostRequests: boostRequests ?? this.boostRequests,
      sellerType: sellerType ?? this.sellerType,
    );
  }

  BillingPlan get plan => planById(planId);

  List<VerificationDocSpec> get requiredDocs =>
      verificationDocsForSellerType(sellerType);

  int get missingDocCount =>
      requiredDocs.where((doc) => !verification.hasFile(doc.id)).length;

  Set<String> get boostedListingIds => {
    for (final boost in boosts)
      if (boost.isActive) boost.listingId,
  };

  int get activeBoostCount => boostedListingIds.length;

  bool isListingBoosted(String listingId) => boostedListingIds.contains(listingId);

  AgentBoost? activeBoostFor(String listingId) {
    for (final boost in boosts) {
      if (boost.isActive && boost.listingId == listingId) return boost;
    }
    return null;
  }

  List<AgentBoostRequest> get openBoostRequests => [
    for (final request in boostRequests)
      if (request.isOpen) request,
  ];

  int get openBoostRequestCount => openBoostRequests.length;

  AgentBoostRequest? openBoostRequestFor(String listingId) {
    for (final request in boostRequests) {
      if (request.isOpen && request.listingId == listingId) return request;
    }
    return null;
  }

  /// Invoices that still need a payment reference submitted.
  int get dueInvoiceCount =>
      invoices.where((invoice) => !invoice.isPaid && !invoice.awaitingVerification).length;

  /// Invoices with a submitted reference waiting for KSN admin confirmation.
  int get awaitingInvoiceCount =>
      invoices.where((invoice) => invoice.awaitingVerification).length;
}
