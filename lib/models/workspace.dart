import 'listing.dart';

DateTime? _parseTime(Object? raw) {
  if (raw == null) return null;
  return DateTime.tryParse(raw.toString());
}

int _parseInt(Object? raw) {
  if (raw is num) return raw.round();
  return int.tryParse('${raw ?? ''}') ?? 0;
}

double _parseDouble(Object? raw) {
  if (raw is num) return raw.toDouble();
  return double.tryParse('${raw ?? ''}') ?? 0;
}

Map<String, dynamic> _asMap(Object? raw) {
  if (raw is Map) return Map<String, dynamic>.from(raw);
  return const {};
}

String workspaceDateKey(DateTime? date) {
  if (date == null) return '';
  String two(int v) => v.toString().padLeft(2, '0');
  return '${date.year.toString().padLeft(4, '0')}-${two(date.month)}-${two(date.day)}';
}

const _workspaceMonths = [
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

String formatWorkspaceDate(DateTime? date) {
  if (date == null) return '—';
  final local = date.toLocal();
  return '${_workspaceMonths[local.month - 1]} ${local.day}, ${local.year}';
}

class WorkspaceListingRef {
  const WorkspaceListingRef({
    required this.id,
    this.title = '',
    this.barangay = '',
    this.city = '',
    this.province = '',
    this.pricePhp = 0,
    this.areaSqm = 0,
    this.slug = '',
    this.cover = '',
  });

  factory WorkspaceListingRef.fromNested(
    Object? raw, {
    required String fallbackId,
  }) {
    final map = _asMap(raw);
    final images = map['images'];
    final cover = images is List && images.isNotEmpty
        ? images.first?.toString() ?? ''
        : '';
    final id = map['id']?.toString() ?? '';
    return WorkspaceListingRef(
      id: id.isNotEmpty ? id : fallbackId,
      title: map['title']?.toString() ?? '',
      barangay: map['barangay']?.toString() ?? '',
      city: map['city']?.toString() ?? '',
      province: map['province']?.toString() ?? '',
      pricePhp: _parseInt(map['price']),
      areaSqm: _parseDouble(map['area_sqm']).round(),
      slug: map['slug']?.toString() ?? '',
      cover: cover,
    );
  }

  factory WorkspaceListingRef.fromListing(Listing listing) =>
      WorkspaceListingRef(
        id: listing.id,
        title: listing.title,
        barangay: listing.barangay ?? '',
        city: listing.city,
        province: listing.province,
        pricePhp: listing.price ?? 0,
        areaSqm: listing.areaSqm.round(),
        slug: listing.slug,
        cover: listing.cover,
      );

  final String id, title, barangay, city, province, slug, cover;
  final int pricePhp, areaSqm;

  String get titleOrFallback =>
      title.isEmpty ? 'Property ${id.isEmpty ? '' : id}'.trim() : title;
  String get locationLine => barangay.isEmpty ? city : 'Brgy. $barangay, $city';
}

enum EvaluationClassification {
  highPotential(
    'high_potential',
    'High Potential',
    'Properties that strongly match your needs.',
  ),
  considering(
    'considering',
    'Considering',
    'Properties you are still evaluating.',
  ),
  topChoice(
    'top_choice',
    'Top Choice',
    'Properties shortlisted as preferred options.',
  ),
  notSuitable(
    'not_suitable',
    'Not Suitable',
    'Properties you have decided against.',
  );

  const EvaluationClassification(this.value, this.label, this.description);
  final String value, label, description;

  static EvaluationClassification fromValue(String? value) => values.firstWhere(
    (item) => item.value == value,
    orElse: () => considering,
  );
}

class WorkspaceEvaluation {
  const WorkspaceEvaluation({
    required this.id,
    required this.listing,
    required this.classification,
    this.remarks = '',
    this.createdAt,
    this.updatedAt,
  });

  factory WorkspaceEvaluation.fromRow(Map<String, dynamic> row) {
    final listingId = row['listing_id']?.toString() ?? '';
    return WorkspaceEvaluation(
      id: row['id']?.toString() ?? '',
      listing: WorkspaceListingRef.fromNested(
        row['listings'],
        fallbackId: listingId,
      ),
      classification: EvaluationClassification.fromValue(
        row['classification']?.toString(),
      ),
      remarks: row['remarks']?.toString() ?? '',
      createdAt: _parseTime(row['created_at']),
      updatedAt: _parseTime(row['updated_at']),
    );
  }

  final String id, remarks;
  final WorkspaceListingRef listing;
  final EvaluationClassification classification;
  final DateTime? createdAt, updatedAt;

  Map<String, dynamic> toUpsert(String userId) => {
    'user_id': userId,
    'listing_id': listing.id,
    'classification': classification.value,
    'remarks': remarks.trim(),
  };

  WorkspaceEvaluation copyWith({
    EvaluationClassification? classification,
    String? remarks,
    DateTime? updatedAt,
  }) => WorkspaceEvaluation(
    id: id,
    listing: listing,
    classification: classification ?? this.classification,
    remarks: remarks ?? this.remarks,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

enum ChecklistState {
  notChecked('not_checked', 'Not Checked'),
  needsVerification('needs_verification', 'Needs Verification'),
  verified('verified', 'Verified');

  const ChecklistState(this.value, this.label);
  final String value, label;

  static ChecklistState fromValue(String? value) => values.firstWhere(
    (item) => item.value == value,
    orElse: () => notChecked,
  );
}

class WorkspaceChecklistItemDef {
  const WorkspaceChecklistItemDef(this.id, this.label);
  final String id, label;
}

class WorkspaceChecklistCategory {
  const WorkspaceChecklistCategory(this.id, this.title, this.items);
  final String id, title;
  final List<WorkspaceChecklistItemDef> items;
}

const kWorkspaceChecklistCategories = <WorkspaceChecklistCategory>[
  WorkspaceChecklistCategory('ownership', 'A. Ownership & Documentation', [
    WorkspaceChecklistItemDef('title', 'Land title (TCT / OCT)'),
    WorkspaceChecklistItemDef('owner', 'Registered owner information'),
    WorkspaceChecklistItemDef('taxdec', 'Tax declaration & RPT receipts'),
    WorkspaceChecklistItemDef('survey', 'Survey plan'),
    WorkspaceChecklistItemDef('boundaries', 'Property boundaries'),
  ]),
  WorkspaceChecklistCategory('accessibility', 'B. Accessibility', [
    WorkspaceChecklistItemDef('row', 'Legal right-of-way'),
    WorkspaceChecklistItemDef('road-access', 'Road accessibility'),
    WorkspaceChecklistItemDef('road-cond', 'Road condition'),
  ]),
  WorkspaceChecklistCategory('utilities', 'C. Utilities', [
    WorkspaceChecklistItemDef('electricity', 'Electricity (CENECO / NORECO)'),
    WorkspaceChecklistItemDef('water', 'Water supply'),
    WorkspaceChecklistItemDef('internet', 'Internet connectivity'),
  ]),
  WorkspaceChecklistCategory('characteristics', 'D. Land Characteristics', [
    WorkspaceChecklistItemDef('flood', 'Flood exposure'),
    WorkspaceChecklistItemDef('terrain', 'Terrain and slope'),
    WorkspaceChecklistItemDef('drainage', 'Drainage'),
    WorkspaceChecklistItemDef('zoning', 'Zoning and intended land use'),
  ]),
];

final List<WorkspaceChecklistItemDef> kWorkspaceChecklistItems = [
  for (final category in kWorkspaceChecklistCategories) ...category.items,
];

const kWorkspaceLocationCategories = <WorkspaceChecklistItemDef>[
  WorkspaceChecklistItemDef('road', 'Road accessibility'),
  WorkspaceChecklistItemDef('services', 'Nearby essential services'),
  WorkspaceChecklistItemDef('transport', 'Transportation availability'),
  WorkspaceChecklistItemDef('neighborhood', 'Neighborhood characteristics'),
  WorkspaceChecklistItemDef('noise', 'Noise and traffic'),
  WorkspaceChecklistItemDef('drainage', 'Drainage observations'),
  WorkspaceChecklistItemDef('land_use', 'Surrounding land use'),
];

class WorkspaceChecklistEntry {
  const WorkspaceChecklistEntry({
    this.state = ChecklistState.notChecked,
    this.note = '',
  });

  factory WorkspaceChecklistEntry.fromJson(Object? raw) {
    final map = _asMap(raw);
    return WorkspaceChecklistEntry(
      state: ChecklistState.fromValue(map['state']?.toString()),
      note: map['note']?.toString() ?? '',
    );
  }

  final ChecklistState state;
  final String note;

  Map<String, dynamic> toJson() => {'state': state.value, 'note': note.trim()};
}

class WorkspaceChecklist {
  const WorkspaceChecklist({
    required this.listing,
    this.items = const {},
    this.createdAt,
    this.updatedAt,
  });

  factory WorkspaceChecklist.fromRow(Map<String, dynamic> row) {
    final listingId = row['listing_id']?.toString() ?? '';
    final rawItems = _asMap(row['items']);
    return WorkspaceChecklist(
      listing: WorkspaceListingRef.fromNested(
        row['listings'],
        fallbackId: listingId,
      ),
      items: {
        for (final entry in rawItems.entries)
          entry.key: WorkspaceChecklistEntry.fromJson(entry.value),
      },
      createdAt: _parseTime(row['created_at']),
      updatedAt: _parseTime(row['updated_at']),
    );
  }

  final WorkspaceListingRef listing;
  final Map<String, WorkspaceChecklistEntry> items;
  final DateTime? createdAt, updatedAt;

  WorkspaceChecklistEntry entryFor(String itemId) =>
      items[itemId] ?? const WorkspaceChecklistEntry();

  int get verifiedCount => kWorkspaceChecklistItems
      .where((item) => entryFor(item.id).state == ChecklistState.verified)
      .length;

  int get needsVerificationCount => kWorkspaceChecklistItems
      .where(
        (item) => entryFor(item.id).state == ChecklistState.needsVerification,
      )
      .length;

  int get totalCount => kWorkspaceChecklistItems.length;
}

class WorkspaceVisitNote {
  const WorkspaceVisitNote({
    required this.id,
    required this.listing,
    this.visitDate,
    this.summary = '',
    this.liked = '',
    this.concerns = '',
    this.questions = '',
    this.notes = '',
    this.createdAt,
    this.updatedAt,
  });

  factory WorkspaceVisitNote.fromRow(Map<String, dynamic> row) {
    final listingId = row['listing_id']?.toString() ?? '';
    final rawDate = row['visit_date']?.toString() ?? '';
    return WorkspaceVisitNote(
      id: row['id']?.toString() ?? '',
      listing: WorkspaceListingRef.fromNested(
        row['listings'],
        fallbackId: listingId,
      ),
      visitDate: rawDate.isEmpty ? null : DateTime.tryParse(rawDate),
      summary: row['summary']?.toString() ?? '',
      liked: row['liked']?.toString() ?? '',
      concerns: row['concerns']?.toString() ?? '',
      questions: row['questions']?.toString() ?? '',
      notes: row['notes']?.toString() ?? '',
      createdAt: _parseTime(row['created_at']),
      updatedAt: _parseTime(row['updated_at']),
    );
  }

  final String id, summary, liked, concerns, questions, notes;
  final WorkspaceListingRef listing;
  final DateTime? visitDate, createdAt, updatedAt;

  Map<String, dynamic> toUpsert(String userId) {
    final dateKey = workspaceDateKey(visitDate);
    return {
      'user_id': userId,
      'listing_id': listing.id,
      'visit_date': dateKey.isEmpty ? null : dateKey,
      'summary': summary.trim(),
      'liked': liked.trim(),
      'concerns': concerns.trim(),
      'questions': questions.trim(),
      'notes': notes.trim(),
    };
  }
}

const kDefaultTransferCost = 85000;
const kDefaultLegalCost = 35000;
const kDefaultSurveyCost = 25000;

class WorkspaceAffordability {
  const WorkspaceAffordability({
    required this.listing,
    this.askingPrice = 0,
    this.availableBudget = 0,
    this.transferCost = kDefaultTransferCost,
    this.legalCost = kDefaultLegalCost,
    this.surveyCost = kDefaultSurveyCost,
    this.updatedAt,
  });

  factory WorkspaceAffordability.fromRow(Map<String, dynamic> row) {
    final listingId = row['listing_id']?.toString() ?? '';
    return WorkspaceAffordability(
      listing: WorkspaceListingRef.fromNested(
        row['listings'],
        fallbackId: listingId,
      ),
      askingPrice: _parseInt(row['asking_price']),
      availableBudget: _parseInt(row['available_budget']),
      transferCost: _parseInt(row['transfer_cost']),
      legalCost: _parseInt(row['legal_cost']),
      surveyCost: _parseInt(row['survey_cost']),
      updatedAt: _parseTime(row['updated_at']),
    );
  }

  final WorkspaceListingRef listing;
  final int askingPrice, availableBudget, transferCost, legalCost, surveyCost;
  final DateTime? updatedAt;

  int get totalAdditionalExpenses => transferCost + legalCost + surveyCost;
  int get totalPurchaseCost => askingPrice + totalAdditionalExpenses;
  int get remainingBudget => availableBudget - totalPurchaseCost;

  Map<String, dynamic> toUpsert(String userId) => {
    'user_id': userId,
    'listing_id': listing.id,
    'asking_price': askingPrice,
    'available_budget': availableBudget,
    'transfer_cost': transferCost,
    'legal_cost': legalCost,
    'survey_cost': surveyCost,
  };
}

enum PropertyPurpose {
  residential('residential', 'Residential'),
  agricultural('agricultural', 'Agricultural'),
  commercial('commercial', 'Commercial'),
  coastal('coastal', 'Vacation / Coastal');

  const PropertyPurpose(this.value, this.label);
  final String value, label;

  static PropertyPurpose fromValue(String? value) => values.firstWhere(
    (item) => item.value == value,
    orElse: () => residential,
  );
}

enum BudgetRangePreference {
  oneToThree('1m_3m', '₱1M–₱3M'),
  threeToSix('3m_6m', '₱3M–₱6M'),
  sixPlus('6m_plus', '₱6M+');

  const BudgetRangePreference(this.value, this.label);
  final String value, label;

  static BudgetRangePreference fromValue(String? value) => values.firstWhere(
    (item) => item.value == value,
    orElse: () => oneToThree,
  );
}

enum RoadAccessPreference {
  required('required', 'Required'),
  preferred('preferred', 'Preferred'),
  any('any', 'Any');

  const RoadAccessPreference(this.value, this.label);
  final String value, label;

  static RoadAccessPreference fromValue(String? value) =>
      values.firstWhere((item) => item.value == value, orElse: () => required);
}

enum TerrainPreference {
  flat('flat', 'Flat'),
  gentlySloping('gently_sloping', 'Gently Sloping'),
  any('any', 'Any');

  const TerrainPreference(this.value, this.label);
  final String value, label;

  static TerrainPreference fromValue(String? value) =>
      values.firstWhere((item) => item.value == value, orElse: () => flat);
}

enum UtilityRequirement {
  powerWater('power_water', 'Power & Municipal Water'),
  powerOnly('power_only', 'Power Only'),
  offgridReady('offgrid_ready', 'Off-grid Ready');

  const UtilityRequirement(this.value, this.label);
  final String value, label;

  static UtilityRequirement fromValue(String? value) => values.firstWhere(
    (item) => item.value == value,
    orElse: () => powerWater,
  );
}

class WorkspacePreferences {
  const WorkspacePreferences({
    this.purpose = PropertyPurpose.residential,
    this.location = '',
    this.budgetRange = BudgetRangePreference.oneToThree,
    this.minAreaSqm = 200,
    this.roadAccess = RoadAccessPreference.required,
    this.terrain = TerrainPreference.flat,
    this.utilities = UtilityRequirement.powerWater,
    this.updatedAt,
  });

  factory WorkspacePreferences.fromRow(Map<String, dynamic> row) =>
      WorkspacePreferences(
        purpose: PropertyPurpose.fromValue(row['purpose']?.toString()),
        location: row['location']?.toString() ?? '',
        budgetRange: BudgetRangePreference.fromValue(
          row['budget_range']?.toString(),
        ),
        minAreaSqm: _parseInt(row['min_area_sqm']),
        roadAccess: RoadAccessPreference.fromValue(
          row['road_access']?.toString(),
        ),
        terrain: TerrainPreference.fromValue(row['terrain']?.toString()),
        utilities: UtilityRequirement.fromValue(row['utilities']?.toString()),
        updatedAt: _parseTime(row['updated_at']),
      );

  final PropertyPurpose purpose;
  final String location;
  final BudgetRangePreference budgetRange;
  final int minAreaSqm;
  final RoadAccessPreference roadAccess;
  final TerrainPreference terrain;
  final UtilityRequirement utilities;
  final DateTime? updatedAt;

  WorkspacePreferences copyWith({
    PropertyPurpose? purpose,
    String? location,
    BudgetRangePreference? budgetRange,
    int? minAreaSqm,
    RoadAccessPreference? roadAccess,
    TerrainPreference? terrain,
    UtilityRequirement? utilities,
    DateTime? updatedAt,
  }) => WorkspacePreferences(
    purpose: purpose ?? this.purpose,
    location: location ?? this.location,
    budgetRange: budgetRange ?? this.budgetRange,
    minAreaSqm: minAreaSqm ?? this.minAreaSqm,
    roadAccess: roadAccess ?? this.roadAccess,
    terrain: terrain ?? this.terrain,
    utilities: utilities ?? this.utilities,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, dynamic> toUpsert(String userId) => {
    'user_id': userId,
    'purpose': purpose.value,
    'location': location.trim(),
    'budget_range': budgetRange.value,
    'min_area_sqm': minAreaSqm,
    'road_access': roadAccess.value,
    'terrain': terrain.value,
    'utilities': utilities.value,
  };
}

enum WorkspaceQuestionStatus {
  toAsk('to_ask', 'To Ask'),
  asked('asked', 'Asked'),
  answered('answered', 'Answered'),
  needsFollowUp('needs_follow_up', 'Needs Follow-up');

  const WorkspaceQuestionStatus(this.value, this.label);
  final String value, label;

  static WorkspaceQuestionStatus fromValue(String? value) =>
      values.firstWhere((item) => item.value == value, orElse: () => toAsk);
}

class WorkspaceQuestion {
  const WorkspaceQuestion({
    required this.id,
    required this.listing,
    required this.body,
    this.status = WorkspaceQuestionStatus.toAsk,
    this.createdAt,
    this.updatedAt,
  });

  factory WorkspaceQuestion.fromRow(Map<String, dynamic> row) {
    final listingId = row['listing_id']?.toString() ?? '';
    return WorkspaceQuestion(
      id: row['id']?.toString() ?? '',
      listing: WorkspaceListingRef.fromNested(
        row['listings'],
        fallbackId: listingId,
      ),
      body: row['body']?.toString() ?? '',
      status: WorkspaceQuestionStatus.fromValue(row['status']?.toString()),
      createdAt: _parseTime(row['created_at']),
      updatedAt: _parseTime(row['updated_at']),
    );
  }

  final String id, body;
  final WorkspaceListingRef listing;
  final WorkspaceQuestionStatus status;
  final DateTime? createdAt, updatedAt;
}

class LocationAssessmentEntry {
  const LocationAssessmentEntry({this.rating = '', this.note = ''});

  factory LocationAssessmentEntry.fromJson(Object? raw) {
    final map = _asMap(raw);
    return LocationAssessmentEntry(
      rating: map['rating']?.toString() ?? '',
      note: map['note']?.toString() ?? '',
    );
  }

  final String rating, note;

  Map<String, dynamic> toJson() => {
    'rating': rating.trim(),
    'note': note.trim(),
  };
}

class WorkspaceLocationNote {
  const WorkspaceLocationNote({
    required this.listing,
    this.assessments = const {},
    this.privateNote = '',
    this.updatedAt,
  });

  factory WorkspaceLocationNote.fromRow(Map<String, dynamic> row) {
    final listingId = row['listing_id']?.toString() ?? '';
    final raw = _asMap(row['assessments']);
    return WorkspaceLocationNote(
      listing: WorkspaceListingRef.fromNested(
        row['listings'],
        fallbackId: listingId,
      ),
      assessments: {
        for (final entry in raw.entries)
          entry.key: LocationAssessmentEntry.fromJson(entry.value),
      },
      privateNote: row['private_note']?.toString() ?? '',
      updatedAt: _parseTime(row['updated_at']),
    );
  }

  final WorkspaceListingRef listing;
  final Map<String, LocationAssessmentEntry> assessments;
  final String privateNote;
  final DateTime? updatedAt;

  LocationAssessmentEntry entryFor(String id) =>
      assessments[id] ?? const LocationAssessmentEntry();
}

class WorkspaceTask {
  const WorkspaceTask({
    required this.id,
    required this.title,
    this.listingId,
    this.listingTitle = '',
    this.dueDate,
    this.done = false,
    this.createdAt,
    this.updatedAt,
  });

  factory WorkspaceTask.fromRow(Map<String, dynamic> row) {
    final listingId = row['listing_id']?.toString();
    final listing = _asMap(row['listings']);
    final rawDue = row['due_date']?.toString() ?? '';
    return WorkspaceTask(
      id: row['id']?.toString() ?? '',
      title: row['title']?.toString() ?? '',
      listingId: listingId == null || listingId.isEmpty ? null : listingId,
      listingTitle: listing['title']?.toString() ?? '',
      dueDate: rawDue.isEmpty ? null : DateTime.tryParse(rawDue),
      done: row['done'] == true,
      createdAt: _parseTime(row['created_at']),
      updatedAt: _parseTime(row['updated_at']),
    );
  }

  final String id, title, listingTitle;
  final String? listingId;
  final DateTime? dueDate, createdAt, updatedAt;
  final bool done;

  WorkspaceTask copyWith({bool? done, DateTime? updatedAt}) => WorkspaceTask(
    id: id,
    title: title,
    listingId: listingId,
    listingTitle: listingTitle,
    dueDate: dueDate,
    done: done ?? this.done,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}
