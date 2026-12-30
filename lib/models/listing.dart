import '../config/supabase_config.dart';

class ListingDocumentRef {
  const ListingDocumentRef({required this.path, required this.name});

  final String path, name;

  Map<String, dynamic> toJson() => {'path': path, 'name': name};

  static ListingDocumentRef? fromJson(dynamic raw, {required String ownerId}) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    final path = map['path'] is String ? (map['path'] as String).trim() : '';
    if (!isValidListingDocPath(path, ownerId)) return null;
    final rawName = map['name'] is String ? (map['name'] as String).trim() : '';
    final name = rawName.isEmpty ? 'listing-document' : rawName;
    return ListingDocumentRef(path: path, name: name);
  }
}

final RegExp _listingDocPathShape = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/'
  r'[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.'
  r'(pdf|jpg|png|webp)$',
);

bool isValidListingDocPath(String path, String ownerId) {
  final lowered = path.trim().toLowerCase();
  final owner = ownerId.trim().toLowerCase();
  if (owner.isEmpty) return false;
  return _listingDocPathShape.hasMatch(lowered) &&
      lowered.startsWith('$owner/');
}

class ListingAmenities {
  const ListingAmenities({
    this.existing = const [],
    this.advertisedOrUnconfirmed = const [],
    this.planned = const [],
  });

  final List<String> existing;
  final List<String> advertisedOrUnconfirmed;
  final List<String> planned;

  static List<String> _list(dynamic raw) =>
      raw is List ? raw.map((e) => e.toString()).toList() : const [];

  factory ListingAmenities.fromJson(dynamic raw) {
    if (raw is! Map) return const ListingAmenities();
    final map = Map<String, dynamic>.from(raw);
    return ListingAmenities(
      existing: _list(map['existing']),
      advertisedOrUnconfirmed: _list(map['advertisedOrUnconfirmed']),
      planned: _list(map['planned']),
    );
  }

  bool get isEmpty =>
      existing.isEmpty && advertisedOrUnconfirmed.isEmpty && planned.isEmpty;
}

class Listing {
  const Listing({
    required this.id,
    required this.slug,
    required this.agentId,
    required this.status,
    required this.title,
    required this.city,
    required this.province,
    required this.propertyType,
    required this.description,
    required this.areaSqm,
    required this.images,
    required this.features,
    required this.featured,
    required this.isNew,
    required this.accessibility,
    required this.legalDetails,
    required this.financialDetails,
    required this.paymentTerms,
    required this.amenities,
    required this.alternativeReportedValues,
    required this.verificationNotes,
    required this.verificationStatus,
    this.barangay,
    this.price,
    this.pricePerSqm,
    this.titleStatus,
    this.zoning,
    this.terrain,
    this.roadAccess,
    this.utilities,
    this.view,
    this.listedAt,
    this.latitude,
    this.longitude,
    this.roadRightOfWayVerified = false,
    this.floodFreeElevated = false,
    this.documents = const {},
  });

  final String id, slug, agentId, status, title, city, province;
  final String propertyType, description;
  final String? barangay;
  final int? price;
  final double? pricePerSqm;
  final double areaSqm;
  final String? titleStatus, zoning, terrain, roadAccess, utilities, view;
  final String? listedAt;
  final List<String> images, features;
  final bool featured, isNew;
  final List<String> accessibility, legalDetails, financialDetails;
  final List<String> paymentTerms;
  final ListingAmenities amenities;
  final List<String> alternativeReportedValues, verificationNotes;
  final String verificationStatus;
  final double? latitude, longitude;
  final bool roadRightOfWayVerified, floodFreeElevated;
  final Map<String, ListingDocumentRef> documents;

  static String _str(dynamic v) => v is String ? v : (v == null ? '' : '$v');
  static String? _nstr(dynamic v) {
    final s = v is String ? v.trim() : '';
    return s.isEmpty ? null : s;
  }

  static List<String> _list(dynamic v) =>
      v is List ? v.map((e) => e.toString()).toList() : const [];
  static double? _num(dynamic v) => v is num ? v.toDouble() : null;
  static int? _int(dynamic v) => v is num ? v.toInt() : null;

  factory Listing.fromRow(Map<String, dynamic> row) {
    final rawArea = row['area_sqm'];
    return Listing(
      id: _str(row['id']),
      slug: _str(row['slug']),
      agentId: _str(row['agent_id']),
      status: _str(row['status']).isEmpty ? 'active' : _str(row['status']),
      title: _str(row['title']),
      city: _str(row['city']),
      barangay: _nstr(row['barangay']),
      province: _str(row['province']),
      price: _int(row['price']),
      pricePerSqm: _num(row['price_per_sqm']),
      areaSqm: rawArea is num ? rawArea.toDouble() : 0,
      propertyType: _str(row['property_type']),
      description: _str(row['description']),
      features: _list(row['features']),
      images: _list(row['images']),
      featured: row['featured'] == true,
      isNew: row['is_new'] == true,
      titleStatus: _nstr(row['title_status']),
      zoning: _nstr(row['zoning']),
      terrain: _nstr(row['terrain']),
      roadAccess: _nstr(row['road_access']),
      utilities: _nstr(row['utilities']),
      view: _nstr(row['view']),
      listedAt: _nstr(row['listed_at']),
      accessibility: _list(row['accessibility']),
      legalDetails: _list(row['legal_details']),
      financialDetails: _list(row['financial_details']),
      paymentTerms: _list(row['payment_terms']),
      amenities: ListingAmenities.fromJson(row['amenities']),
      alternativeReportedValues: _list(row['alternative_reported_values']),
      verificationNotes: _list(row['verification_notes']),
      verificationStatus: _str(row['verification_status']).isEmpty
          ? 'needs_verification'
          : _str(row['verification_status']),
      latitude: _num(row['latitude']),
      longitude: _num(row['longitude']),
      roadRightOfWayVerified: row['road_right_of_way_verified'] == true,
      floodFreeElevated: row['flood_free_elevated'] == true,
      documents: _documents(row['listing_docs'], _str(row['agent_id'])),
    );
  }

  static Map<String, ListingDocumentRef> _documents(dynamic raw, String owner) {
    if (raw is! Map) return const {};
    final out = <String, ListingDocumentRef>{};
    for (final entry in raw.entries) {
      final ref = ListingDocumentRef.fromJson(entry.value, ownerId: owner);
      if (ref != null) out['${entry.key}'] = ref;
    }
    return out;
  }

  String get coverPath => images.isNotEmpty ? images.first : '';
  String get cover => SupabaseConfig.listingPhotoUrl(coverPath);
  List<String> get photoUrls =>
      images.map(SupabaseConfig.listingPhotoUrl).toList();

  String get locationLine {
    final b = barangay;
    if (b != null && b.trim().isNotEmpty) return 'Brgy. $b, $city';
    return city;
  }

  String get cityShort => city.replaceAll(' City', '');

  bool get hasPrice => price != null;

  double? get effectivePricePerSqm {
    if (pricePerSqm != null && pricePerSqm! > 0) return pricePerSqm;
    if (price != null && areaSqm > 0) return price! / areaSqm;
    return null;
  }

  bool get isVerified => verificationStatus == 'verified';

  String get titleLabel {
    final t = titleStatus;
    if (t == null || t.trim().isEmpty) return propertyType;
    return t;
  }
}

const String kVisitFormatInPerson = 'in_person';
const String kVisitFormatLiveVideo = 'live_video';

String visitFormatLabel(String value) =>
    value == kVisitFormatLiveVideo ? 'Live video walk' : 'In-person';

class Viewing {
  const Viewing({
    required this.id,
    required this.reference,
    required this.listingId,
    required this.buyerId,
    required this.agentId,
    required this.dateKey,
    required this.time,
    required this.status,
    required this.contactName,
    required this.contactEmail,
    required this.contactPhone,
    required this.note,
    required this.createdAt,
    this.rescheduledBy,
    this.visitFormat = kVisitFormatInPerson,
    this.localRepresentative = '',
  });

  final String id, reference, listingId, buyerId, agentId;
  final String dateKey, time, status;
  final String contactName, contactEmail, contactPhone, note, createdAt;
  final String? rescheduledBy;
  final String visitFormat, localRepresentative;

  static String _s(dynamic v) => v is String ? v : (v == null ? '' : '$v');

  factory Viewing.fromRow(Map<String, dynamic> row) {
    final format = _s(row['visit_format']);
    return Viewing(
      id: _s(row['id']),
      reference: _s(row['reference']),
      listingId: _s(row['listing_id']),
      buyerId: _s(row['buyer_id']),
      agentId: _s(row['agent_id']),
      dateKey: _s(row['date_key']),
      time: _s(row['time_slot']),
      status: _s(row['status']),
      contactName: _s(row['contact_name']),
      contactEmail: _s(row['contact_email']),
      contactPhone: _s(row['contact_phone']),
      note: _s(row['note']),
      createdAt: _s(row['created_at']),
      rescheduledBy: row['rescheduled_by'] is String
          ? row['rescheduled_by'] as String
          : null,
      visitFormat: format == kVisitFormatLiveVideo
          ? kVisitFormatLiveVideo
          : kVisitFormatInPerson,
      localRepresentative: _s(row['local_representative']),
    );
  }

  bool get isLiveVideo => visitFormat == kVisitFormatLiveVideo;

  bool get isRequested => status == 'requested';
  bool get isConfirmed => status == 'confirmed';
  bool get isCompleted => status == 'completed';
  bool get isCancelled => status == 'cancelled';
  bool get isActive => isRequested || isConfirmed;

  /// Local wall-clock date/time for the requested slot.
  DateTime get scheduledAt {
    final parts = dateKey.split('-').map(int.tryParse).toList();
    final year = parts.isNotEmpty ? parts[0] ?? 1970 : 1970;
    final month = parts.length > 1 ? parts[1] ?? 1 : 1;
    final day = parts.length > 2 ? parts[2] ?? 1 : 1;
    final t = time.split(':').map(int.tryParse).toList();
    final hour = t.isNotEmpty ? t[0] ?? 0 : 0;
    final minute = t.length > 1 ? t[1] ?? 0 : 0;
    return DateTime(year, month, day, hour, minute);
  }
}

class InquiryMessage {
  const InquiryMessage({
    required this.id,
    required this.author,
    required this.body,
    required this.sentAt,
  });

  final String id;

  /// `buyer` or `advisor`.
  final String author;
  final String body;
  final String sentAt;

  bool get fromBuyer => author == 'buyer';
  bool get fromAdvisor => author != 'buyer';
}

class InquiryThread {
  const InquiryThread({
    required this.id,
    required this.listingId,
    required this.buyerId,
    required this.agentId,
    required this.createdAt,
    required this.messages,
    required this.unread,
    required this.advisorUnread,
    this.buyerName = '',
  });

  final String id, listingId, buyerId, agentId, createdAt;
  final List<InquiryMessage> messages;
  final int unread, advisorUnread;
  final String buyerName;

  InquiryMessage? get lastMessage => messages.isEmpty ? null : messages.last;

  String get lastMessageAt => lastMessage?.sentAt ?? createdAt;

  /// Rebuilds a thread from `inquiry_threads` + `inquiry_messages` rows the
  /// same way the web client does.
  factory InquiryThread.fromRows(
    Map<String, dynamic> thread,
    List<Map<String, dynamic>> messageRows,
  ) {
    String s(dynamic v) => v is String ? v : (v == null ? '' : '$v');
    final buyerId = s(thread['buyer_id']);
    final buyerRead = thread['buyer_last_read_at'] is String
        ? thread['buyer_last_read_at'] as String
        : null;
    final agentRead = thread['agent_last_read_at'] is String
        ? thread['agent_last_read_at'] as String
        : null;

    final sorted = [...messageRows]
      ..sort((a, b) => s(a['created_at']).compareTo(s(b['created_at'])));
    bool after(String stamp, String? marker) {
      if (marker == null || marker.isEmpty) return true;
      return DateTime.tryParse(stamp)?.isAfter(
            DateTime.tryParse(marker) ?? DateTime.fromMillisecondsSinceEpoch(0),
          ) ??
          false;
    }

    final messages = [
      for (final m in sorted)
        InquiryMessage(
          id: s(m['id']),
          author: s(m['sender_id']) == buyerId ? 'buyer' : 'advisor',
          body: s(m['body']),
          sentAt: s(m['created_at']),
        ),
    ];

    final unread = sorted
        .where(
          (m) =>
              s(m['sender_id']) != buyerId &&
              after(s(m['created_at']), buyerRead),
        )
        .length;
    final advisorUnread = sorted
        .where(
          (m) =>
              s(m['sender_id']) == buyerId &&
              after(s(m['created_at']), agentRead),
        )
        .length;

    return InquiryThread(
      id: s(thread['id']),
      listingId: s(thread['listing_id']),
      buyerId: buyerId,
      agentId: s(thread['agent_id']),
      createdAt: s(thread['created_at']),
      messages: messages,
      unread: unread,
      advisorUnread: advisorUnread,
      buyerName: s(thread['buyer_name']),
    );
  }

  InquiryThread copyWith({
    List<InquiryMessage>? messages,
    int? unread,
    int? advisorUnread,
  }) => InquiryThread(
    id: id,
    listingId: listingId,
    buyerId: buyerId,
    agentId: agentId,
    createdAt: createdAt,
    messages: messages ?? this.messages,
    unread: unread ?? this.unread,
    advisorUnread: advisorUnread ?? this.advisorUnread,
    buyerName: buyerName,
  );
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.read,
    this.href,
  });

  final String id, type, title, body, createdAt;
  final bool read;
  final String? href;

  factory AppNotification.fromRow(Map<String, dynamic> row) {
    String s(dynamic v) => v is String ? v : (v == null ? '' : '$v');
    final href = row['href'];
    return AppNotification(
      id: s(row['id']),
      type: s(row['type']).isEmpty ? 'system' : s(row['type']),
      title: s(row['title']),
      body: s(row['body']),
      createdAt: s(row['created_at']),
      read: row['read_at'] != null,
      href: href is String && href.trim().isNotEmpty ? href : null,
    );
  }

  AppNotification copyWith({bool? read}) => AppNotification(
    id: id,
    type: type,
    title: title,
    body: body,
    createdAt: createdAt,
    read: read ?? this.read,
    href: href,
  );
}
