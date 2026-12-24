import 'package:intl/intl.dart';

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

const List<({String name, String source, String note})> kSampleLeads = [
  (
    name: 'Paolo Benitez',
    source: 'direct',
    note: 'Asked for the survey plan and a weekend walk-through.',
  ),
  (
    name: 'Hannah Lim',
    source: 'inquiry',
    note: 'Comparing two coastal parcels — wants payment terms in writing.',
  ),
  (
    name: 'Miguel & Anna Sison',
    source: 'viewing',
    note: 'Relocating from Manila; asked about school access and road conditions.',
  ),
  (
    name: 'Marco Rossi',
    source: 'direct',
    note: 'Looking for farm land with a reliable water source.',
  ),
];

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
        'Offer $amount · $terms · seller countered at ${_formatPeso(offer.counterAmount!)}';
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

class AgentVerification {
  const AgentVerification({
    required this.status,
    required this.documents,
    this.submittedAt,
    this.reviewedAt,
  });

  final String status;
  final Map<String, bool> documents;
  final String? submittedAt, reviewedAt;

  factory AgentVerification.initial() => const AgentVerification(
    status: 'action_required',
    documents: {'identity': false, 'license': false, 'authority': false},
  );

  factory AgentVerification.fromRow(Map<String, dynamic> row) {
    String? stamp(dynamic v) =>
        v is String && v.trim().isNotEmpty ? v : null;
    return AgentVerification(
      status: row['status']?.toString() ?? 'action_required',
      documents: {
        'identity': row['doc_identity'] == true,
        'license': row['doc_license'] == true,
        'authority': row['doc_authority'] == true,
      },
      submittedAt: stamp(row['submitted_at']),
      reviewedAt: stamp(row['reviewed_at']),
    );
  }

  bool attached(String docId) => documents[docId] == true;
}

const List<({String id, String label, String description})> kVerificationDocs =
    [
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

const Map<String, ({String label, String note})> kVerificationStatusMeta = {
  'action_required': (
    label: 'Action needed',
    note:
        'Mark the remaining documents as attached, then submit for KSN review.',
  ),
  'in_review': (
    label: 'In review',
    note:
        'Your submission is saved to your account and is waiting for a KSN admin to review it.',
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
  final int priceMonthly, listingLimit;
  final List<String> features;
}

const List<BillingPlan> kBillingPlans = [
  BillingPlan(
    id: 'starter',
    name: 'Starter',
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
    priceMonthly: 1499,
    listingLimit: 15,
    features: [
      'Up to 15 live listings',
      'Priority listing review',
      'Lead inbox & visit tracker',
    ],
  ),
  BillingPlan(
    id: 'brokerage',
    name: 'Brokerage',
    tagline: 'For teams and multi-agent offices.',
    priceMonthly: 3999,
    listingLimit: 60,
    features: [
      'Up to 60 live listings',
      'Team lead routing',
      'Priority advisor support',
    ],
  ),
];

BillingPlan planById(String id) {
  for (final plan in kBillingPlans) {
    if (plan.id == id) return plan;
  }
  return kBillingPlans[1];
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

  static SavedPaymentMethod fromBilling(AgentBilling billing) {
    final clean = billing.paymentDetail.replaceAll(
      RegExp(r'[^0-9A-Za-z]'),
      '',
    );
    final lastFour = clean.isEmpty
        ? '0000'
        : clean.length <= 4
        ? clean
        : clean.substring(clean.length - 4);
    return SavedPaymentMethod(
      id: 'pm-${billing.paymentKind}-$lastFour',
      kind: billing.paymentKind,
      label: paymentMethodLabel(billing.paymentKind),
      detail: billing.paymentDetail,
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

  final String planId, cycle, renewalOn, paymentKind, paymentDetail, updatedAt;

  static String _s(dynamic v) => v is String ? v : (v == null ? '' : '$v');

  factory AgentBilling.fromRow(Map<String, dynamic> row) {
    final plan = _s(row['plan_id']);
    final cycle = _s(row['billing_cycle']);
    final kind = _s(row['payment_kind']);
    final detail = _s(row['payment_detail']);
    return AgentBilling(
      planId: plan.isEmpty ? 'pro' : plan,
      cycle: cycle.isEmpty ? 'monthly' : cycle,
      renewalOn: _s(row['renewal_on']),
      paymentKind: kind.isEmpty ? 'gcash' : kind,
      paymentDetail: detail.isEmpty ? '•••• 0142' : detail,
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
  });

  final String id, issuedAt, description, status;
  final int amount;
  final String? paidAt;

  static String _s(dynamic v) => v is String ? v : (v == null ? '' : '$v');

  factory AgentBillingInvoice.fromRow(Map<String, dynamic> row) {
    final rawAmount = row['amount'];
    final paid = row['paid_at'];
    return AgentBillingInvoice(
      id: _s(row['id']),
      issuedAt: _s(row['issued_at']),
      description: _s(row['description']),
      amount: rawAmount is num
          ? rawAmount.toInt()
          : int.tryParse('${rawAmount ?? ''}') ?? 0,
      status: _s(row['status']).isEmpty ? 'due' : _s(row['status']),
      paidAt: paid is String && paid.trim().isNotEmpty ? paid : null,
    );
  }

  bool get isPaid => status == 'paid';
}

class BoostPackage {
  const BoostPackage({
    required this.id,
    required this.name,
    required this.days,
    required this.price,
    required this.tagline,
    required this.placement,
  });

  final String id, name, tagline, placement;
  final int days, price;
}

const List<BoostPackage> kBoostPackages = [
  BoostPackage(
    id: 'spotlight',
    name: 'Spotlight',
    days: 3,
    price: 499,
    tagline: 'A short push for a new listing.',
    placement: 'Highlighted card · 3 days',
  ),
  BoostPackage(
    id: 'featured',
    name: 'Featured',
    days: 7,
    price: 1199,
    tagline: 'A full week near the front of results.',
    placement: 'Featured placement · 7 days',
  ),
  BoostPackage(
    id: 'top',
    name: 'Top of search',
    days: 14,
    price: 2499,
    tagline: 'Two weeks at the top of matching searches.',
    placement: 'Top placement · 14 days',
  ),
];

BoostPackage boostPackageById(String id) {
  for (final item in kBoostPackages) {
    if (item.id == id) return item;
  }
  return kBoostPackages[0];
}

class AgentBoost {
  const AgentBoost({
    required this.id,
    required this.listingId,
    required this.packageId,
    required this.startedAt,
    required this.expiresAt,
    required this.status,
    required this.impressions,
    required this.clicks,
  });

  final String id, listingId, packageId, startedAt, expiresAt, status;
  final int impressions, clicks;

  static String _s(dynamic v) => v is String ? v : (v == null ? '' : '$v');
  static int _i(dynamic v) =>
      v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

  factory AgentBoost.fromRow(Map<String, dynamic> row) => AgentBoost(
    id: _s(row['id']),
    listingId: _s(row['listing_id']),
    packageId: _s(row['package_id']).isEmpty
        ? 'spotlight'
        : _s(row['package_id']),
    startedAt: _s(row['started_at']),
    expiresAt: _s(row['expires_at']),
    status: _s(row['status']).isEmpty ? 'active' : _s(row['status']),
    impressions: _i(row['impressions']),
    clicks: _i(row['clicks']),
  );

  bool get isActive => status == 'active';
}

class AgentServicesState {
  const AgentServicesState({
    required this.verification,
    required this.planId,
    required this.cycle,
    required this.renewalOn,
    required this.paymentMethod,
    required this.invoices,
    required this.boosts,
  });

  final AgentVerification verification;
  final String planId, cycle, renewalOn;
  final SavedPaymentMethod paymentMethod;
  final List<AgentBillingInvoice> invoices;
  final List<AgentBoost> boosts;

  factory AgentServicesState.initial() => AgentServicesState(
    verification: AgentVerification.initial(),
    planId: 'pro',
    cycle: 'monthly',
    renewalOn: toDateKey(addDays(DateTime.now(), 15)),
    paymentMethod: const SavedPaymentMethod(
      id: 'pm-gcash-0142',
      kind: 'gcash',
      label: 'GCash',
      detail: '•••• 0142',
    ),
    invoices: const [],
    boosts: const [],
  );

  AgentServicesState copyWith({
    AgentVerification? verification,
    String? planId,
    String? cycle,
    String? renewalOn,
    SavedPaymentMethod? paymentMethod,
    List<AgentBillingInvoice>? invoices,
    List<AgentBoost>? boosts,
  }) {
    return AgentServicesState(
      verification: verification ?? this.verification,
      planId: planId ?? this.planId,
      cycle: cycle ?? this.cycle,
      renewalOn: renewalOn ?? this.renewalOn,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      invoices: invoices ?? this.invoices,
      boosts: boosts ?? this.boosts,
    );
  }

  BillingPlan get plan => planById(planId);

  int get missingDocCount =>
      kVerificationDocs.where((doc) => !verification.attached(doc.id)).length;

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

  int get dueInvoiceCount => invoices.where((invoice) => !invoice.isPaid).length;
}
