import 'dart:typed_data';

import 'package:ksn_stitch_design_12_06_2026/data/repositories/agent_applications_repository.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/agent_leads_repository.dart';
import 'package:ksn_stitch_design_12_06_2026/data/listing_uploads.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/agent_growth_repository.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/agent_listings_repository.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/agent_services_repository.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/favorites_repository.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/handover_repository.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/listings_repository.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/messages_repository.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/notifications_repository.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/offers_repository.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/reservations_repository.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/viewings_repository.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/workspace_repository.dart';
import 'package:ksn_stitch_design_12_06_2026/data/verification_docs.dart';
import 'package:ksn_stitch_design_12_06_2026/models/agent_application.dart';
import 'package:ksn_stitch_design_12_06_2026/models/agent_availability.dart';
import 'package:ksn_stitch_design_12_06_2026/models/agent_growth.dart';
import 'package:ksn_stitch_design_12_06_2026/models/agent_services.dart';
import 'package:ksn_stitch_design_12_06_2026/models/handover.dart';
import 'package:ksn_stitch_design_12_06_2026/models/listing.dart';
import 'package:ksn_stitch_design_12_06_2026/models/negotiation.dart';
import 'package:ksn_stitch_design_12_06_2026/models/workspace.dart';

Listing testListing({
  String id = 'KSN01',
  String slug = 'ksn01',
  String agentId = 'agent-1',
  String status = 'active',
  String title = 'Bunga coastal lot',
  String city = 'Dauin',
  String province = 'Negros Oriental',
  String? barangay = 'Bunga',
  String propertyType = 'Residential Lot',
  String description = 'Flat lot near the national road.',
  int? price = 2500000,
  double? pricePerSqm,
  double areaSqm = 1000,
  List<String> images = const ['/images/listings/ksn01.jpg'],
  bool featured = false,
  bool isNew = false,
  String? listedAt,
  String verificationStatus = 'verified',
  String? titleStatus,
  String? roadAccess,
  String? terrain,
  String? utilities,
  List<String> accessibility = const [],
  List<String> legalDetails = const [],
  List<String> paymentTerms = const [],
  double? latitude,
  double? longitude,
  bool roadRightOfWayVerified = false,
  bool floodFreeElevated = false,
  Map<String, ListingDocumentRef> documents = const {},
}) => Listing(
  id: id,
  slug: slug,
  agentId: agentId,
  status: status,
  title: title,
  city: city,
  province: province,
  barangay: barangay,
  propertyType: propertyType,
  description: description,
  price: price,
  pricePerSqm: pricePerSqm,
  areaSqm: areaSqm,
  images: images,
  features: const [],
  featured: featured,
  isNew: isNew,
  titleStatus: titleStatus,
  roadAccess: roadAccess,
  terrain: terrain,
  utilities: utilities,
  accessibility: accessibility,
  legalDetails: legalDetails,
  financialDetails: const [],
  paymentTerms: paymentTerms,
  amenities: const ListingAmenities(),
  alternativeReportedValues: const [],
  verificationNotes: const [],
  verificationStatus: verificationStatus,
  listedAt: listedAt,
  latitude: latitude,
  longitude: longitude,
  roadRightOfWayVerified: roadRightOfWayVerified,
  floodFreeElevated: floodFreeElevated,
  documents: documents,
);

Viewing testViewing({
  String id = 'v1',
  String reference = 'KSN-V-1',
  String listingId = 'KSN01',
  String buyerId = 'buyer-1',
  String agentId = 'agent-1',
  String dateKey = '2027-01-06',
  String time = '09:00',
  String status = 'requested',
  String contactName = 'Maria Santos',
  String contactEmail = 'maria@example.com',
  String contactPhone = '+639171234567',
  String note = '',
  String createdAt = '2026-12-20T01:00:00Z',
  String? rescheduledBy,
  String visitFormat = kVisitFormatInPerson,
  String localRepresentative = '',
}) => Viewing(
  id: id,
  reference: reference,
  listingId: listingId,
  buyerId: buyerId,
  agentId: agentId,
  dateKey: dateKey,
  time: time,
  status: status,
  contactName: contactName,
  contactEmail: contactEmail,
  contactPhone: contactPhone,
  note: note,
  createdAt: createdAt,
  rescheduledBy: rescheduledBy,
  visitFormat: visitFormat,
  localRepresentative: localRepresentative,
);

InquiryThread testThread({
  String id = 't1',
  String listingId = 'KSN01',
  List<InquiryMessage> messages = const [],
  int unread = 0,
  int advisorUnread = 0,
  String buyerId = 'buyer-1',
  String agentId = 'agent-1',
  String buyerName = '',
}) => InquiryThread(
  id: id,
  listingId: listingId,
  buyerId: buyerId,
  agentId: agentId,
  buyerName: buyerName,
  createdAt: '2026-12-20T01:00:00Z',
  messages: messages,
  unread: unread,
  advisorUnread: advisorUnread,
);

InquiryMessage testMessage({
  required String body,
  bool fromBuyer = true,
  String sentAt = '2026-12-20T01:05:00Z',
  String id = 'm1',
}) => InquiryMessage(
  id: id,
  author: fromBuyer ? 'buyer' : 'advisor',
  body: body,
  sentAt: sentAt,
);

Offer testOffer({
  String id = 'o1',
  String reference = 'KSN-O-1',
  String listingId = 'KSN01',
  String buyerId = 'buyer-1',
  String agentId = 'agent-1',
  int amount = 2300000,
  String terms = 'bank',
  String message = '',
  String status = 'submitted',
  int? counterAmount,
  String buyerName = 'Maria Santos',
  String buyerEmail = 'maria@example.com',
  String buyerPhone = '+639171234567',
  String createdAt = '2026-12-22T01:00:00Z',
  String? respondedAt,
  String? expiresAt,
  List<OfferEvent> history = const [
    OfferEvent(at: '2026-12-22T01:00:00Z', label: 'Offer submitted'),
  ],
}) => Offer(
  id: id,
  reference: reference,
  listingId: listingId,
  buyerId: buyerId,
  agentId: agentId,
  amount: amount,
  terms: terms,
  message: message,
  status: status,
  counterAmount: counterAmount,
  buyerName: buyerName,
  buyerEmail: buyerEmail,
  buyerPhone: buyerPhone,
  createdAt: createdAt,
  respondedAt: respondedAt,
  expiresAt: expiresAt,
  history: history,
);

Reservation testReservation({
  String id = 'r1',
  String reference = 'KSN-R-1',
  String listingId = 'KSN01',
  String buyerId = 'buyer-1',
  String agentId = 'agent-1',
  int fee = 20000,
  String method = 'gcash',
  String status = 'reserved',
  String contactName = 'Maria Santos',
  String contactEmail = 'maria@example.com',
  String contactPhone = '+639171234567',
  String reservedAt = '2026-12-22T01:00:00Z',
  String holdExpiresAt = '2026-12-29T01:00:00Z',
}) => Reservation(
  id: id,
  reference: reference,
  listingId: listingId,
  buyerId: buyerId,
  agentId: agentId,
  fee: fee,
  method: method,
  status: status,
  contactName: contactName,
  contactEmail: contactEmail,
  contactPhone: contactPhone,
  reservedAt: reservedAt,
  holdExpiresAt: holdExpiresAt,
);

HandoverDocument testHandoverDocument({
  required String id,
  required String reservationId,
  bool ready = true,
  String detail = '',
  String? fileName,
}) {
  final index = kHandoverDocumentDefs.indexWhere((def) => def.id == id);
  final def = index >= 0
      ? kHandoverDocumentDefs[index]
      : kHandoverDocumentDefs.first;
  final suffix =
      '2222222222${(index < 0 ? 0 : index).toString().padLeft(2, '0')}';
  final safeName = '$id.pdf';
  return HandoverDocument(
    id: def.id,
    title: def.title,
    detail: detail,
    status: ready
        ? HandoverDocumentStatus.ready
        : HandoverDocumentStatus.pending,
    storagePath: ready ? '$reservationId/$suffix.pdf' : '',
    fileName: ready ? (fileName ?? safeName) : '',
  );
}

List<HandoverDocument> testHandoverDocuments({
  required String reservationId,
  Set<String>? readyIds,
  Map<String, String> details = const {},
}) => [
  for (final def in kHandoverDocumentDefs)
    testHandoverDocument(
      id: def.id,
      reservationId: reservationId,
      ready: readyIds == null || readyIds.contains(def.id),
      detail: details[def.id] ?? '',
    ),
];

HandoverPacket testHandoverPacket({
  required String reservationId,
  String listingId = 'KSN01',
  String buyerId = 'buyer-1',
  String agentId = 'agent-1',
  List<HandoverDocument>? documents,
  Map<String, bool> checklist = const {},
  bool checkInScheduled = false,
  String? handoverSentAt,
}) => HandoverPacket(
  reservationId: reservationId,
  listingId: listingId,
  buyerId: buyerId,
  agentId: agentId,
  documents: documents ?? testHandoverDocuments(reservationId: reservationId),
  checklist: {
    for (final id in kHandoverChecklistIds) id: checklist[id] == true,
  },
  checkInScheduled: checkInScheduled,
  handoverSentAt: handoverSentAt,
);

class FakeListingsRepository extends ListingsRepository {
  FakeListingsRepository([this.listings = const []]) : super(null);
  List<Listing> listings;
  int fetches = 0;

  @override
  Future<List<Listing>> fetchActive() async {
    fetches++;
    return List.of(listings);
  }
}

class FakeFavoritesRepository extends FavoritesRepository {
  FakeFavoritesRepository([Iterable<String> ids = const []])
    : ids = {...ids},
      super(null);
  Set<String> ids;
  final List<String> log = [];

  @override
  Future<Set<String>> fetchIds(String userId) async => {...ids};

  @override
  Future<void> add(String userId, String listingId) async {
    ids.add(listingId);
    log.add('add:$userId:$listingId');
  }

  @override
  Future<void> remove(String userId, String listingId) async {
    ids.remove(listingId);
    log.add('remove:$userId:$listingId');
  }

  @override
  Future<void> clear(String userId) async {
    ids.clear();
    log.add('clear:$userId');
  }
}

class FakeViewingsRepository extends ViewingsRepository {
  FakeViewingsRepository({
    List<Viewing> viewings = const [],
    Map<String, List<String>> slots = const {},
    this.rescheduleActor = 'buyer',
  }) : viewings = List.of(viewings),
       slots = {for (final e in slots.entries) e.key: List.of(e.value)},
       super(null);

  List<Viewing> viewings;
  Map<String, List<String>> slots;
  final String rescheduleActor;
  final List<String> log = [];
  Object? requestError, rescheduleError, cancelError, updateError;

  @override
  Future<List<Viewing>> fetchMine() async => List.of(viewings);

  @override
  Future<Map<String, List<String>>> availableSlots({
    required String listingId,
    required String from,
    required String to,
  }) async => {for (final e in slots.entries) e.key: List.of(e.value)};

  @override
  Future<Viewing> request({
    required String listingId,
    required ViewingRequest request,
  }) async {
    log.add('request:$listingId:${request.dateKey}:${request.time}');
    final error = requestError;
    if (error != null) throw error;
    final v = testViewing(
      id: 'v${viewings.length + 1}',
      reference: 'KSN-V-${viewings.length + 1}',
      listingId: listingId,
      dateKey: request.dateKey,
      time: request.time,
      note: request.note,
      visitFormat: request.visitFormat,
      localRepresentative: request.localRepresentative,
    );
    viewings = [...viewings, v];
    final remaining = [...(slots[request.dateKey] ?? const <String>[])]
      ..remove(request.time);
    slots = {...slots, request.dateKey: remaining};
    return v;
  }

  @override
  Future<Viewing> reschedule({
    required String reference,
    required ViewingRequest request,
  }) async {
    log.add('reschedule:$reference:${request.dateKey}:${request.time}');
    final error = rescheduleError;
    if (error != null) throw error;
    final advisor = rescheduleActor == 'advisor' || rescheduleActor == 'agent';
    Viewing? updated;
    viewings = [
      for (final v in viewings)
        if (v.reference == reference)
          updated = Viewing(
            id: v.id,
            reference: v.reference,
            listingId: v.listingId,
            buyerId: v.buyerId,
            agentId: v.agentId,
            dateKey: request.dateKey,
            time: request.time,
            status: advisor ? v.status : 'requested',
            contactName: request.contactName.trim().isEmpty
                ? v.contactName
                : request.contactName,
            contactEmail: request.contactEmail.trim().isEmpty
                ? v.contactEmail
                : request.contactEmail,
            contactPhone: request.contactPhone.trim().isEmpty
                ? v.contactPhone
                : request.contactPhone,
            note: request.note.trim().isEmpty ? v.note : request.note,
            createdAt: v.createdAt,
            rescheduledBy: advisor ? 'advisor' : 'buyer',
            visitFormat: request.visitFormat,
            localRepresentative: request.localRepresentative,
          )
        else
          v,
    ];
    if (updated == null) throw StateError('VIEWING_NOT_FOUND');
    return updated;
  }

  @override
  Future<Viewing> cancel(String reference) async {
    log.add('cancel:$reference');
    final error = cancelError;
    if (error != null) throw error;
    Viewing? updated;
    viewings = [
      for (final v in viewings)
        if (v.reference == reference)
          updated = Viewing(
            id: v.id,
            reference: v.reference,
            listingId: v.listingId,
            buyerId: v.buyerId,
            agentId: v.agentId,
            dateKey: v.dateKey,
            time: v.time,
            status: 'cancelled',
            contactName: v.contactName,
            contactEmail: v.contactEmail,
            contactPhone: v.contactPhone,
            note: v.note,
            createdAt: v.createdAt,
            rescheduledBy: v.rescheduledBy,
            visitFormat: v.visitFormat,
            localRepresentative: v.localRepresentative,
          )
        else
          v,
    ];
    if (updated == null) throw StateError('VIEWING_NOT_FOUND');
    return updated;
  }

  @override
  Future<Viewing> updateStatus({
    required String reference,
    required String status,
  }) async {
    log.add('status:$reference:$status');
    final error = updateError;
    if (error != null) throw error;
    Viewing? updated;
    viewings = [
      for (final v in viewings)
        if (v.reference == reference)
          updated = switch ((v.status, status)) {
            ('requested', 'confirmed') ||
            ('confirmed', 'completed') ||
            ('requested', 'cancelled') ||
            ('confirmed', 'cancelled') => Viewing(
              id: v.id,
              reference: v.reference,
              listingId: v.listingId,
              buyerId: v.buyerId,
              agentId: v.agentId,
              dateKey: v.dateKey,
              time: v.time,
              status: status,
              contactName: v.contactName,
              contactEmail: v.contactEmail,
              contactPhone: v.contactPhone,
              note: v.note,
              createdAt: v.createdAt,
              rescheduledBy: v.rescheduledBy,
              visitFormat: v.visitFormat,
              localRepresentative: v.localRepresentative,
            ),
            _ => throw StateError('INVALID_STATE'),
          }
        else
          v,
    ];
    if (updated == null) throw StateError('VIEWING_NOT_FOUND');
    return updated;
  }
}

class FakeMessagesRepository extends MessagesRepository {
  FakeMessagesRepository([List<InquiryThread> threads = const []])
    : threads = List.of(threads),
      super(null);
  List<InquiryThread> threads;
  final List<String> log = [];
  int _nextMessage = 100;

  /// Author recorded for messages sent through [sendMessage]; tests switch
  /// this to `advisor` when the signed-in user is the listing's agent.
  String sendAs = 'buyer';

  @override
  Future<List<InquiryThread>> fetchThreads() async => List.of(threads);

  @override
  Future<void> sendInquiry({
    required String listingId,
    required String body,
  }) async {
    log.add('inquiry:$listingId:$body');
    final now = DateTime.now().toUtc().toIso8601String();
    final existing = threads.where((t) => t.listingId == listingId).toList();
    final message = InquiryMessage(
      id: 'm${_nextMessage++}',
      author: 'buyer',
      body: body,
      sentAt: now,
    );
    if (existing.isNotEmpty) {
      final t = existing.first;
      threads = [
        for (final item in threads)
          if (item.id == t.id)
            item.copyWith(messages: [...item.messages, message])
          else
            item,
      ];
      return;
    }
    threads = [
      InquiryThread(
        id: 't-new-${threads.length + 1}',
        listingId: listingId,
        buyerId: 'buyer-1',
        agentId: 'agent-1',
        createdAt: now,
        messages: [message],
        unread: 0,
        advisorUnread: 1,
      ),
      ...threads,
    ];
  }

  @override
  Future<void> sendMessage({
    required String threadId,
    required String body,
  }) async {
    log.add('message:$threadId:$body');
    final message = InquiryMessage(
      id: 'm${_nextMessage++}',
      author: sendAs,
      body: body,
      sentAt: DateTime.now().toUtc().toIso8601String(),
    );
    threads = [
      for (final t in threads)
        if (t.id == threadId)
          t.copyWith(messages: [...t.messages, message])
        else
          t,
    ];
  }

  @override
  Future<void> markThreadRead(String threadId) async {
    log.add('read:$threadId');
    threads = [
      for (final t in threads)
        if (t.id == threadId) t.copyWith(unread: 0, advisorUnread: 0) else t,
    ];
  }
}

class FakeOffersRepository extends OffersRepository {
  FakeOffersRepository([List<Offer> offers = const []])
    : offers = List.of(offers),
      super(null);
  List<Offer> offers;
  final List<String> log = [];
  Object? submitError;
  Object? withdrawError;
  Object? agentRespondError;
  Object? respondError;
  Object? buyerCounterError;
  int counterAmount = 2600000;

  @override
  Future<List<Offer>> fetchMine(String userId) async => List.of(offers);

  @override
  Future<List<Offer>> fetchForAgent(String userId) async => [
    for (final offer in offers)
      if (offer.agentId == userId) offer,
  ];

  @override
  Future<Offer> submit({
    required String listingId,
    required int amount,
    required String terms,
    required String message,
    required String name,
    required String email,
    required String phone,
  }) async {
    log.add('submit:$listingId:$amount:$terms');
    final error = submitError;
    if (error != null) throw error;
    final offer = testOffer(
      id: 'o${offers.length + 1}',
      reference: 'KSN-O-${offers.length + 1}',
      listingId: listingId,
      amount: amount,
      terms: terms,
      message: message,
      buyerName: name,
      buyerEmail: email,
      buyerPhone: phone,
    );
    offers = [offer, ...offers];
    return offer;
  }

  @override
  Future<Offer> withdraw(String reference) async {
    log.add('withdraw:$reference');
    final error = withdrawError;
    if (error != null) throw error;
    return _update(
      reference,
      status: 'withdrawn',
      event: const OfferEvent(
        at: '2026-12-23T02:00:00Z',
        label: 'Offer withdrawn',
      ),
    );
  }

  @override
  Future<Offer> agentRespondToOffer(
    String reference,
    String action, {
    int? counterAmount,
    String? note,
  }) async {
    log.add('agent:$reference:$action:${counterAmount ?? ''}:${note ?? ''}');
    final error = agentRespondError;
    if (error != null) throw error;
    Offer? current;
    for (final offer in offers) {
      if (offer.reference == reference) {
        current = offer;
        break;
      }
    }
    if (current == null) throw StateError('OFFER_NOT_FOUND');
    switch (action) {
      case 'accept':
        return _update(
          reference,
          status: 'accepted',
          event: OfferEvent(
            at: '2026-12-23T02:00:00Z',
            label: 'Offer accepted',
            note: note,
          ),
        );
      case 'counter':
        final amount = counterAmount ?? this.counterAmount;
        return _update(
          reference,
          status: 'countered',
          counterAmount: amount,
          event: OfferEvent(
            at: '2026-12-23T02:00:00Z',
            label: 'Advisor countered',
            note: note ?? 'Counter at \u20b1$amount',
          ),
        );
      case 'decline':
        return _update(
          reference,
          status: 'declined',
          event: OfferEvent(
            at: '2026-12-23T02:00:00Z',
            label: current.isAccepted
                ? 'Accepted offer released'
                : 'Offer declined',
            note: note,
          ),
        );
      default:
        throw StateError('INVALID_ACTION');
    }
  }

  @override
  Future<Offer> respond(String reference, {required bool accept}) async {
    log.add('respond:$reference:$accept');
    final error = respondError;
    if (error != null) throw error;
    return _update(
      reference,
      status: accept ? 'accepted' : 'declined',
      event: OfferEvent(
        at: '2026-12-23T03:00:00Z',
        label: accept ? 'Counteroffer accepted' : 'Counteroffer declined',
      ),
    );
  }

  @override
  Future<Offer> buyerCounter(String reference, {required int amount}) async {
    log.add('counter:$reference:$amount');
    final error = buyerCounterError;
    if (error != null) throw error;
    Offer? current;
    for (final offer in offers) {
      if (offer.reference == reference) {
        current = offer;
        break;
      }
    }
    if (current == null) throw StateError('OFFER_NOT_FOUND');
    if (current.status != 'countered' || current.counterAmount == null) {
      throw StateError('OFFER_NOT_COUNTERED');
    }
    if (amount < current.amount ||
        amount > current.counterAmount! ||
        amount < 100000) {
      throw StateError('INVALID_REVISION');
    }
    final updated = Offer(
      id: current.id,
      reference: current.reference,
      listingId: current.listingId,
      buyerId: current.buyerId,
      agentId: current.agentId,
      amount: amount,
      terms: current.terms,
      message: current.message,
      status: 'submitted',
      counterAmount: null,
      buyerName: current.buyerName,
      buyerEmail: current.buyerEmail,
      buyerPhone: current.buyerPhone,
      createdAt: current.createdAt,
      respondedAt: '2026-12-23T04:00:00Z',
      expiresAt: null,
      history: [
        ...current.history,
        OfferEvent(
          at: '2026-12-23T04:00:00Z',
          label: 'Buyer countered at ₱$amount',
        ),
      ],
    );
    offers = [
      for (final offer in offers)
        if (offer.reference == reference) updated else offer,
    ];
    return updated;
  }

  Offer _update(
    String reference, {
    required String status,
    int? counterAmount,
    required OfferEvent event,
  }) {
    Offer? updated;
    final expiresAt = status == 'countered'
        ? DateTime.now().toUtc().add(kOfferCounterWindow).toIso8601String()
        : null;
    offers = [
      for (final offer in offers)
        if (offer.reference == reference)
          updated = Offer(
            id: offer.id,
            reference: offer.reference,
            listingId: offer.listingId,
            buyerId: offer.buyerId,
            agentId: offer.agentId,
            amount: offer.amount,
            terms: offer.terms,
            message: offer.message,
            status: status,
            counterAmount: counterAmount ?? offer.counterAmount,
            buyerName: offer.buyerName,
            buyerEmail: offer.buyerEmail,
            buyerPhone: offer.buyerPhone,
            createdAt: offer.createdAt,
            respondedAt: '2026-12-23T03:00:00Z',
            expiresAt: expiresAt,
            history: [...offer.history, event],
          )
        else
          offer,
    ];
    if (updated == null) throw StateError('OFFER_NOT_FOUND');
    return updated;
  }
}

class FakeReservationsRepository extends ReservationsRepository {
  FakeReservationsRepository({List<Reservation> reservations = const []})
    : reservations = List.of(reservations),
      super(null);
  List<Reservation> reservations;
  final List<String> log = [];
  Object? createError;
  Object? advanceError;
  Object? cancelError;

  @override
  Future<List<Reservation>> fetchMine(String userId) async =>
      List.of(reservations);

  @override
  Future<List<Reservation>> fetchForAgent(String userId) async => [
    for (final reservation in reservations)
      if (reservation.agentId == userId) reservation,
  ];

  @override
  Future<Reservation> create({
    required String listingId,
    required String method,
    required String name,
    required String email,
    required String phone,
  }) async {
    log.add('create:$listingId:$method');
    final error = createError;
    if (error != null) throw error;
    final reservation = testReservation(
      id: 'r${reservations.length + 1}',
      reference: 'KSN-R-${reservations.length + 1}',
      listingId: listingId,
      method: method,
      contactName: name,
      contactEmail: email,
      contactPhone: phone,
    );
    reservations = [reservation, ...reservations];
    return reservation;
  }

  @override
  Future<Reservation> advance(String reference) async {
    log.add('advance:$reference');
    final error = advanceError;
    if (error != null) throw error;
    final current = _find(reference);
    final index = reservationStageIndex(current.status);
    if (index < 0 || index >= kReservationStages.length - 1) {
      throw StateError('RESERVATION_STAGE_LIMIT');
    }
    return _update(reference, status: kReservationStages[index + 1].value);
  }

  @override
  Future<Reservation> cancel(String reference) async {
    log.add('cancel:$reference');
    final error = cancelError;
    if (error != null) throw error;
    return _update(reference, status: 'cancelled');
  }

  Reservation _find(String reference) {
    for (final reservation in reservations) {
      if (reservation.reference == reference) return reservation;
    }
    throw StateError('RESERVATION_NOT_FOUND');
  }

  Reservation _update(String reference, {required String status}) {
    Reservation? updated;
    reservations = [
      for (final reservation in reservations)
        if (reservation.reference == reference)
          updated = Reservation(
            id: reservation.id,
            reference: reservation.reference,
            listingId: reservation.listingId,
            buyerId: reservation.buyerId,
            agentId: reservation.agentId,
            fee: reservation.fee,
            method: reservation.method,
            status: status,
            contactName: reservation.contactName,
            contactEmail: reservation.contactEmail,
            contactPhone: reservation.contactPhone,
            reservedAt: reservation.reservedAt,
            holdExpiresAt: reservation.holdExpiresAt,
          )
        else
          reservation,
    ];
    if (updated == null) throw StateError('RESERVATION_NOT_FOUND');
    return updated;
  }
}

class FakeHandoverRepository extends HandoverRepository {
  FakeHandoverRepository({List<HandoverPacket> packets = const []})
    : packets = List.of(packets),
      super(null);

  List<HandoverPacket> packets;
  final List<String> log = [];
  Object? fetchError;
  Object? saveError;
  Object? downloadError;
  Object? uploadError;
  Object? checkInError;
  Object? sendError;

  HandoverPacket? _find(String userId, String reservationId) {
    for (final packet in packets) {
      if (packet.reservationId == reservationId && packet.buyerId == userId) {
        return packet;
      }
    }
    return null;
  }

  HandoverPacket? _findAgent(String userId, String reservationId) {
    for (final packet in packets) {
      if (packet.reservationId == reservationId && packet.agentId == userId) {
        return packet;
      }
    }
    return null;
  }

  HandoverPacket _pendingAgentPacket(String reservationId, String agentId) {
    return HandoverPacket(
      reservationId: reservationId,
      listingId: '',
      buyerId: '',
      agentId: agentId,
      documents: [
        for (final def in kHandoverDocumentDefs)
          HandoverDocument(
            id: def.id,
            title: def.title,
            detail: '',
            status: HandoverDocumentStatus.pending,
            storagePath: '',
            fileName: '',
          ),
      ],
      checklist: {for (final id in kHandoverChecklistIds) id: false},
    );
  }

  @override
  Future<HandoverPacket?> fetchPacket({
    required String userId,
    required String reservationId,
  }) async {
    log.add('fetch:$userId:$reservationId');
    final error = fetchError;
    if (error != null) throw error;
    return _find(userId, reservationId);
  }

  @override
  Future<HandoverPacket> saveChecklist({
    required String userId,
    required Reservation reservation,
    required Map<String, bool> checklist,
  }) async {
    final done = kHandoverChecklistIds
        .where((id) => checklist[id] == true)
        .join(',');
    log.add('saveChecklist:$userId:${reservation.id}:$done');
    final error = saveError;
    if (error != null) throw error;
    final index = packets.indexWhere(
      (packet) =>
          packet.reservationId == reservation.id && packet.buyerId == userId,
    );
    final base = index >= 0
        ? packets[index]
        : HandoverPacket.pendingFor(reservation);
    final saved = base.copyWithChecklist(checklist);
    if (index >= 0) {
      packets[index] = saved;
    } else {
      packets.add(saved);
    }
    return saved;
  }

  @override
  Future<HandoverPacket?> fetchAgentPacket({
    required String userId,
    required String reservationId,
  }) async {
    log.add('fetchAgent:$userId:$reservationId');
    final error = fetchError;
    if (error != null) throw error;
    return _findAgent(userId, reservationId);
  }

  @override
  Future<HandoverPacket> uploadAgentDocument({
    required Reservation reservation,
    required String docId,
    required Uint8List bytes,
    required String fileName,
    required String mime,
    required String extension,
    required String detail,
    String? previousPath,
  }) async {
    log.add(
      'upload:${reservation.id}:$docId:$fileName:$mime:$detail:'
      '${previousPath ?? '-'}',
    );
    final error = uploadError;
    if (error != null) throw error;
    final index = packets.indexWhere(
      (packet) =>
          packet.reservationId == reservation.id &&
          packet.agentId == reservation.agentId,
    );
    final base = index >= 0
        ? packets[index]
        : HandoverPacket.pendingFor(reservation);
    final def = kHandoverDocumentDefs.firstWhere(
      (item) => item.id == docId,
      orElse: () => (id: docId, title: docId),
    );
    final stamp = DateTime.now().toUtc().toIso8601String();
    final doc = HandoverDocument(
      id: def.id,
      title: def.title,
      detail: detail,
      status: HandoverDocumentStatus.ready,
      storagePath: '${reservation.id}/${def.id}.$extension',
      fileName: fileName,
      updatedAt: stamp,
    );
    final saved = base.copyWithDocument(doc);
    if (index >= 0) {
      packets[index] = saved;
    } else {
      packets.add(saved);
    }
    return saved;
  }

  @override
  Future<HandoverPacket> scheduleCheckIn({
    required String reservationId,
    required bool scheduled,
  }) async {
    log.add('checkIn:$reservationId:$scheduled');
    final error = checkInError;
    if (error != null) throw error;
    final index = packets.indexWhere(
      (packet) => packet.reservationId == reservationId,
    );
    final base = index >= 0
        ? packets[index]
        : _pendingAgentPacket(reservationId, 'agent-1');
    final saved = base.copyWithCheckIn(scheduled);
    if (index >= 0) {
      packets[index] = saved;
    } else {
      packets.add(saved);
    }
    return saved;
  }

  @override
  Future<HandoverPacket> sendPacket({required String reservationId}) async {
    log.add('send:$reservationId');
    final error = sendError;
    if (error != null) throw error;
    final index = packets.indexWhere(
      (packet) => packet.reservationId == reservationId,
    );
    if (index < 0) throw StateError('HANDOVER_NOT_FOUND');
    final base = packets[index];
    if (!base.allReady) throw StateError('HANDOVER_INCOMPLETE');
    final saved = base.copyWithSentAt(
      DateTime.now().toUtc().toIso8601String(),
    );
    packets[index] = saved;
    return saved;
  }

  @override
  Future<List<HandoverFile>> downloadDocuments({
    required String userId,
    required String reservationId,
    required List<String> documentIds,
  }) async {
    log.add('download:$userId:$reservationId:${documentIds.join(',')}');
    final error = downloadError;
    if (error != null) throw error;
    final packet = _find(userId, reservationId);
    if (packet == null) throw StateError('HANDOVER_NOT_FOUND');
    final wanted = documentIds.toSet();
    final selected = packet.documents
        .where((doc) => wanted.contains(doc.id) && doc.isReady)
        .toList();
    if (selected.isEmpty) {
      throw StateError('HANDOVER_DOCUMENT_UNAVAILABLE');
    }
    return [
      for (final doc in selected)
        HandoverFile(
          name: doc.downloadName,
          mime: doc.mime,
          bytes: Uint8List.fromList(const [1, 2, 3]),
        ),
    ];
  }
}

AgentLead testAgentLead({
  String id = '11111111-1111-4111-8111-111111111111',
  String name = 'Paolo Benitez',
  String email = 'paolo@example.com',
  String phone = '+639171234567',
  String listingId = 'KSN01',
  String source = 'direct',
  String status = 'new',
  String note = 'Asked for the survey plan.',
  String createdAt = '2026-12-22T01:00:00Z',
  String reference = 'KSN-L-1',
  String? lastTouchAt,
}) => AgentLead(
  id: id,
  name: name,
  email: email,
  phone: phone,
  listingId: listingId,
  source: source,
  status: status,
  note: note,
  createdAt: createdAt,
  reference: reference,
  lastTouchAt: lastTouchAt,
);

AgentVerification testVerification({
  String status = 'action_required',
  Map<String, bool> documents = const {
    'identity': false,
    'license': false,
    'authority': false,
  },
  Map<String, AgentVerificationFile> files = const {},
  String? submittedAt,
  String? reviewedAt,
  String? reviewNote,
}) => AgentVerification(
  status: status,
  documents: documents,
  files: files,
  submittedAt: submittedAt,
  reviewedAt: reviewedAt,
  reviewNote: reviewNote,
);

Map<String, AgentVerificationFile> testVerificationFiles(
  Iterable<String> docIds, {
  String prefix = 'agent-1',
}) => {
  for (final id in docIds)
    id: AgentVerificationFile(
      name: '$id-document.pdf',
      path: '$prefix/$id-0000-0000-0000-000000000000.pdf',
      uploadedAt: '2026-12-23T06:00:00Z',
    ),
};

AgentBilling testBilling({
  String planId = 'pro',
  String cycle = 'monthly',
  String renewalOn = '2027-01-07',
  String? paymentKind = 'gcash',
  String? paymentDetail = '•••• 0142',
  String updatedAt = '2026-12-23T00:00:00Z',
}) => AgentBilling(
  planId: planId,
  cycle: cycle,
  renewalOn: renewalOn,
  paymentKind: paymentKind,
  paymentDetail: paymentDetail,
  updatedAt: updatedAt,
);

AgentBillingInvoice testInvoice({
  String id = 'INV-3001',
  String issuedAt = '2026-12-20T00:00:00Z',
  String description = 'Pro plan · December 2026',
  int amount = 499,
  String status = 'due',
  String? paidAt,
  String? paymentReference,
  String? submittedAt,
  String? planId,
  String? billingCycle,
}) => AgentBillingInvoice(
  id: id,
  issuedAt: issuedAt,
  description: description,
  amount: amount,
  status: status,
  paidAt: paidAt,
  paymentReference: paymentReference,
  submittedAt: submittedAt,
  planId: planId,
  billingCycle: billingCycle,
);

AgentBoost testBoost({
  String id = 'BST-2001',
  String listingId = 'KSN01',
  String packageId = 'featured',
  String startedAt = '2026-12-22',
  String expiresAt = '2026-12-29',
  String status = 'active',
}) => AgentBoost(
  id: id,
  listingId: listingId,
  packageId: packageId,
  startedAt: startedAt,
  expiresAt: expiresAt,
  status: status,
);

AgentBoostRequest testBoostRequest({
  String id = 'BR-4001',
  String listingId = 'KSN01',
  String packageId = 'featured',
  int? amount,
  String status = 'pending_payment',
  String? paymentReference,
  String? submittedAt,
  String createdAt = '2026-12-23T00:00:00Z',
}) => AgentBoostRequest(
  id: id,
  listingId: listingId,
  packageId: packageId,
  amount: amount ?? boostPackageById(packageId).price,
  status: status,
  paymentReference: paymentReference,
  submittedAt: submittedAt,
  createdAt: createdAt,
);

class FakeAgentListingsRepository extends AgentListingsRepository {
  FakeAgentListingsRepository([List<Listing> listings = const []])
    : listings = List.of(listings),
      super(null);

  List<Listing> listings;
  final List<String> log = [];
  Object? createError;
  Object? updateError;
  Object? statusError;
  Object? removeError;
  Object? uploadPhotoError;
  Object? uploadDocError;

  Listing _find(String id) {
    for (final listing in listings) {
      if (listing.id == id) return listing;
    }
    throw StateError('LISTING_NOT_FOUND');
  }

  @override
  Future<List<Listing>> fetchMine(String userId) async => List.of(listings);

  @override
  Future<Listing> create(
    AgentListingInput input, {
    required String status,
  }) async {
    log.add('create:${input.title}:$status');
    final error = createError;
    if (error != null) throw error;
    final id = 'KSN${100 + listings.length}';
    final listing = testListing(
      id: id,
      slug: id.toLowerCase(),
      title: input.title,
      city: input.city,
      barangay: input.barangay,
      propertyType: input.propertyType,
      price: input.price,
      areaSqm: input.areaSqm,
      description: input.description,
      province: input.province ?? 'Negros Oriental',
      titleStatus: input.titleStatus,
      images: input.allImages,
      paymentTerms: input.paymentTerms,
      roadAccess: roadAccessFromTokens(input.utilityAccess),
      utilities: utilitiesFromTokens(input.utilityAccess),
      latitude: input.latitude,
      longitude: input.longitude,
      roadRightOfWayVerified: input.roadRightOfWayVerified,
      floodFreeElevated: input.floodFreeElevated,
      documents: input.documents,
      status: status,
    );
    listings = [listing, ...listings];
    return listing;
  }

  @override
  Future<Listing> update(String id, AgentListingInput input) async {
    log.add('update:$id:${input.title}');
    final error = updateError;
    if (error != null) throw error;
    final existing = _find(id);
    final updated = testListing(
      id: existing.id,
      slug: existing.slug,
      agentId: existing.agentId,
      status: existing.status,
      title: input.title,
      city: input.city,
      barangay: input.barangay,
      propertyType: input.propertyType,
      price: input.price,
      areaSqm: input.areaSqm,
      description: input.description,
      province: input.province ?? existing.province,
      titleStatus: input.titleStatus,
      images: input.allImages,
      paymentTerms: input.paymentTerms,
      roadAccess: roadAccessFromTokens(input.utilityAccess),
      utilities: utilitiesFromTokens(input.utilityAccess),
      latitude: input.latitude ?? existing.latitude,
      longitude: input.longitude ?? existing.longitude,
      roadRightOfWayVerified: input.roadRightOfWayVerified,
      floodFreeElevated: input.floodFreeElevated,
      documents: input.documents,
    );
    listings = [
      for (final listing in listings)
        if (listing.id == id) updated else listing,
    ];
    return updated;
  }

  @override
  Future<String> uploadPhoto({
    required String uid,
    required Uint8List bytes,
    required String fileName,
    required String mime,
    required String extension,
  }) async {
    log.add('uploadPhoto:$fileName');
    final error = uploadPhotoError;
    if (error != null) throw error;
    return 'https://storage.test/$kListingPhotoBucket/${newListingPhotoPath(uid, extension)}';
  }

  @override
  Future<ListingDocumentRef> uploadDocument({
    required String uid,
    required Uint8List bytes,
    required String fileName,
    required String mime,
    required String extension,
  }) async {
    log.add('uploadDoc:$fileName');
    final error = uploadDocError;
    if (error != null) throw error;
    return ListingDocumentRef(
      path: newListingDocPath(uid, extension),
      name: fileName,
    );
  }

  @override
  Future<Listing> setStatus(String id, String status) async {
    log.add('status:$id:$status');
    final error = statusError;
    if (error != null) throw error;
    final existing = _find(id);
    final updated = Listing(
      id: existing.id,
      slug: existing.slug,
      agentId: existing.agentId,
      status: status,
      title: existing.title,
      city: existing.city,
      province: existing.province,
      barangay: existing.barangay,
      propertyType: existing.propertyType,
      description: existing.description,
      price: existing.price,
      pricePerSqm: existing.pricePerSqm,
      areaSqm: existing.areaSqm,
      images: existing.images,
      features: existing.features,
      featured: existing.featured,
      isNew: existing.isNew,
      titleStatus: existing.titleStatus,
      accessibility: existing.accessibility,
      legalDetails: existing.legalDetails,
      financialDetails: existing.financialDetails,
      paymentTerms: existing.paymentTerms,
      amenities: existing.amenities,
      alternativeReportedValues: existing.alternativeReportedValues,
      verificationNotes: existing.verificationNotes,
      verificationStatus: existing.verificationStatus,
      listedAt: existing.listedAt,
      latitude: existing.latitude,
      longitude: existing.longitude,
      roadRightOfWayVerified: existing.roadRightOfWayVerified,
      floodFreeElevated: existing.floodFreeElevated,
      documents: existing.documents,
    );
    listings = [
      for (final listing in listings)
        if (listing.id == id) updated else listing,
    ];
    return updated;
  }

  @override
  Future<void> remove(String id) async {
    log.add('remove:$id');
    final error = removeError;
    if (error != null) throw error;
    listings = [
      for (final listing in listings)
        if (listing.id != id) listing,
    ];
  }
}

class FakeAgentLeadsRepository extends AgentLeadsRepository {
  FakeAgentLeadsRepository({
    List<AgentLead> stored = const [],
    List<AgentLeadOverride> overrides = const [],
  }) : stored = List.of(stored),
       overrides = {for (final item in overrides) item.leadKey: item},
       super(null);

  List<AgentLead> stored;
  Map<String, AgentLeadOverride> overrides;
  final List<String> log = [];
  Object? fetchError;
  Object? statusError;
  Object? overrideError;

  @override
  Future<List<AgentLead>> fetchStored() async {
    final error = fetchError;
    if (error != null) throw error;
    return List.of(stored);
  }

  @override
  Future<List<AgentLeadOverride>> fetchOverrides() async =>
      overrides.values.toList();

  @override
  Future<AgentLead> updateLeadStatus(String id, String status) async {
    log.add('status:$id:$status');
    final error = statusError;
    if (error != null) throw error;
    AgentLead? updated;
    stored = [
      for (final lead in stored)
        if (lead.id == id)
          updated = testAgentLead(
            id: lead.id,
            name: lead.name,
            email: lead.email,
            phone: lead.phone,
            listingId: lead.listingId,
            source: lead.source,
            status: status,
            note: lead.note,
            createdAt: lead.createdAt,
            reference: lead.reference,
            lastTouchAt: '2026-12-23T05:00:00Z',
          )
        else
          lead,
    ];
    if (updated == null) throw StateError('LEAD_NOT_FOUND');
    return updated;
  }

  @override
  Future<AgentLeadOverride> setOverride(String leadKey, String status) async {
    log.add('override:$leadKey:$status');
    final error = overrideError;
    if (error != null) throw error;
    final override = AgentLeadOverride(
      leadKey: leadKey,
      status: status,
      lastTouchAt: '2026-12-23T05:00:00Z',
    );
    overrides = {...overrides, leadKey: override};
    return override;
  }
}

class FakeAgentServicesRepository extends AgentServicesRepository {
  FakeAgentServicesRepository({
    AgentVerification? verification,
    AgentBilling? billing,
    List<AgentBillingInvoice> invoices = const [],
    List<AgentBoost> boosts = const [],
    List<AgentBoostRequest> boostRequests = const [],
    this.availability,
    this.requiredDocIds = const ['identity', 'license', 'authority'],
  }) : verification = verification ?? testVerification(),
       billing = billing ?? testBilling(),
       invoices = List.of(invoices),
       boosts = List.of(boosts),
       boostRequests = List.of(boostRequests),
       super(null);

  AgentVerification verification;
  AgentBilling billing;
  List<AgentBillingInvoice> invoices;
  List<AgentBoost> boosts;
  List<AgentBoostRequest> boostRequests;
  AgentAvailability? availability;
  List<String> requiredDocIds;
  final List<String> log = [];
  Object? ensureError;
  Object? uploadError;
  Object? removeError;
  Object? submitError;
  Object? planError;
  Object? submitInvoiceError;
  Object? paymentMethodError;
  Object? requestBoostError;
  Object? submitBoostPaymentError;
  Object? cancelBoostRequestError;
  Object? endBoostError;
  Object? availabilityError;
  Object? saveAvailabilityError;

  @override
  Future<void> ensure() async {
    log.add('ensure');
    final error = ensureError;
    if (error != null) throw error;
  }

  @override
  Future<AgentVerification?> fetchVerification() async => verification;

  @override
  Future<AgentBilling?> fetchBilling() async => billing;

  @override
  Future<List<AgentBillingInvoice>> fetchInvoices() async => List.of(invoices);

  @override
  Future<List<AgentBoost>> fetchBoosts() async => List.of(boosts);

  @override
  Future<List<AgentBoostRequest>> fetchBoostRequests() async =>
      List.of(boostRequests);

  @override
  Future<AgentAvailability?> fetchAvailability() async {
    log.add('fetchAvailability');
    final error = availabilityError;
    if (error != null) throw error;
    return availability;
  }

  @override
  Future<AgentAvailability> saveAvailability(
    AgentAvailability next,
  ) async {
    final days = (next.openWeekdays.toList()..sort()).join(',');
    log.add(
      'saveAvailability:$days:${next.morning}:${next.afternoon}:${next.liveVideoWalkthroughs}',
    );
    final error = saveAvailabilityError;
    if (error != null) throw error;
    if (next.openWeekdays.isEmpty) {
      throw StateError('AVAILABILITY_DAYS_REQUIRED');
    }
    if (!next.hasTimeWindow) {
      throw StateError('AVAILABILITY_WINDOWS_REQUIRED');
    }
    final saved = next.copyWith(updatedAt: '2026-12-30T06:00:00Z');
    availability = saved;
    return saved;
  }

  @override
  Future<AgentVerification> uploadVerificationDocument({
    required String uid,
    required String docId,
    required Uint8List bytes,
    required String fileName,
    required String mime,
    required String extension,
    String? previousPath,
  }) async {
    log.add('upload:$docId');
    final error = uploadError;
    if (error != null) throw error;
    final trimmed = fileName.trim();
    final name = trimmed.length > 160 ? trimmed.substring(0, 160) : trimmed;
    verification = testVerification(
      status: verification.status,
      documents: {...verification.documents, docId: true},
      files: {
        ...verification.files,
        docId: AgentVerificationFile(
          name: name.isEmpty ? 'Uploaded document' : name,
          path: newVerificationDocPath(uid, extension),
          uploadedAt: '2026-12-23T06:00:00Z',
        ),
      },
      submittedAt: verification.submittedAt,
      reviewedAt: verification.reviewedAt,
      reviewNote: verification.reviewNote,
    );
    return verification;
  }

  @override
  Future<AgentVerification> removeVerificationDocument({
    required String uid,
    required String docId,
    String? previousPath,
  }) async {
    log.add('remove:$docId');
    final error = removeError;
    if (error != null) throw error;
    verification = testVerification(
      status: verification.status,
      documents: {...verification.documents, docId: false},
      files: {...verification.files}..remove(docId),
      submittedAt: verification.submittedAt,
      reviewedAt: verification.reviewedAt,
      reviewNote: verification.reviewNote,
    );
    return verification;
  }

  @override
  Future<AgentVerification> submitVerification() async {
    log.add('submit');
    final error = submitError;
    if (error != null) throw error;
    final allUploaded = requiredDocIds.every(
      (docId) =>
          verification.attached(docId) && verification.hasFile(docId),
    );
    if (!allUploaded) throw StateError('VERIFICATION_INCOMPLETE');
    verification = testVerification(
      status: 'in_review',
      documents: verification.documents,
      files: verification.files,
      submittedAt: '2026-12-23T06:00:00Z',
    );
    return verification;
  }

  @override
  Future<AgentBilling> changePlan(String planId, {String? cycle}) async {
    log.add('plan:$planId:${cycle ?? ''}');
    final error = planError;
    if (error != null) throw error;
    billing = AgentBilling(
      planId: planId,
      cycle: cycle ?? billing.cycle,
      renewalOn: '2027-01-23',
      paymentKind: billing.paymentKind,
      paymentDetail: billing.paymentDetail,
      updatedAt: '2026-12-23T06:00:00Z',
    );
    return billing;
  }

  @override
  Future<AgentBilling> updatePaymentMethod(
    String kind,
    String reference,
  ) async {
    log.add('method:$kind:$reference');
    final error = paymentMethodError;
    if (error != null) throw error;
    billing = AgentBilling(
      planId: billing.planId,
      cycle: billing.cycle,
      renewalOn: billing.renewalOn,
      paymentKind: kind,
      paymentDetail: '•••• $reference',
      updatedAt: '2026-12-23T06:00:00Z',
    );
    return billing;
  }

  @override
  Future<AgentBillingInvoice> submitInvoicePayment(
    String invoiceId,
    String reference,
  ) async {
    final clean = reference.trim();
    log.add('submitInvoice:$invoiceId:$clean');
    final error = submitInvoiceError;
    if (error != null) throw error;
    if (clean.length < 4 || clean.length > 64) {
      throw StateError('INVALID_REFERENCE');
    }
    final next = <AgentBillingInvoice>[];
    AgentBillingInvoice? updated;
    for (final invoice in invoices) {
      if (invoice.id != invoiceId) {
        next.add(invoice);
        continue;
      }
      if (invoice.isPaid) throw StateError('INVALID_STATE');
      final item = AgentBillingInvoice(
        id: invoice.id,
        issuedAt: invoice.issuedAt,
        description: invoice.description,
        amount: invoice.amount,
        status: invoice.status,
        paidAt: invoice.paidAt,
        paymentReference: clean,
        submittedAt: '2026-12-23T06:00:00Z',
        planId: invoice.planId,
        billingCycle: invoice.billingCycle,
      );
      updated = item;
      next.add(item);
    }
    if (updated == null) throw StateError('INVOICE_NOT_FOUND');
    invoices = next;
    return updated;
  }

  @override
  Future<AgentBoostRequest> requestBoost(
    String listingId,
    String packageId,
  ) async {
    log.add('requestBoost:$listingId:$packageId');
    final error = requestBoostError;
    if (error != null) throw error;
    if (!kBoostPackages.any((pkg) => pkg.id == packageId)) {
      throw StateError('INVALID_PACKAGE');
    }
    if (boosts.any((boost) => boost.isActive && boost.listingId == listingId)) {
      throw StateError('BOOST_ALREADY_ACTIVE');
    }
    if (boostRequests.any(
      (request) => request.isOpen && request.listingId == listingId,
    )) {
      throw StateError('BOOST_REQUEST_OPEN');
    }
    final pkg = boostPackageById(packageId);
    final request = testBoostRequest(
      id: 'BR-${4000 + boostRequests.length + 1}',
      listingId: listingId,
      packageId: packageId,
      amount: pkg.price,
      status: 'pending_payment',
      createdAt: '2026-12-23T06:00:00Z',
    );
    boostRequests = [request, ...boostRequests];
    return request;
  }

  @override
  Future<AgentBoostRequest> submitBoostPayment(
    String requestId,
    String reference,
  ) async {
    final clean = reference.trim();
    log.add('submitBoostPayment:$requestId:$clean');
    final error = submitBoostPaymentError;
    if (error != null) throw error;
    if (clean.length < 4 || clean.length > 64) {
      throw StateError('INVALID_REFERENCE');
    }
    final next = <AgentBoostRequest>[];
    AgentBoostRequest? updated;
    for (final request in boostRequests) {
      if (request.id != requestId) {
        next.add(request);
        continue;
      }
      if (!request.isPendingPayment) throw StateError('INVALID_STATE');
      final item = AgentBoostRequest(
        id: request.id,
        listingId: request.listingId,
        packageId: request.packageId,
        amount: request.amount,
        status: 'awaiting_verification',
        paymentReference: clean,
        submittedAt: '2026-12-23T06:00:00Z',
        createdAt: request.createdAt,
      );
      updated = item;
      next.add(item);
    }
    if (updated == null) throw StateError('BOOST_NOT_FOUND');
    boostRequests = next;
    return updated;
  }

  @override
  Future<AgentBoostRequest> cancelBoostRequest(String requestId) async {
    log.add('cancelBoostRequest:$requestId');
    final error = cancelBoostRequestError;
    if (error != null) throw error;
    final next = <AgentBoostRequest>[];
    AgentBoostRequest? updated;
    for (final request in boostRequests) {
      if (request.id != requestId) {
        next.add(request);
        continue;
      }
      if (!request.isOpen) throw StateError('INVALID_STATE');
      final item = AgentBoostRequest(
        id: request.id,
        listingId: request.listingId,
        packageId: request.packageId,
        amount: request.amount,
        status: 'cancelled',
        paymentReference: request.paymentReference,
        submittedAt: request.submittedAt,
        createdAt: request.createdAt,
      );
      updated = item;
      next.add(item);
    }
    if (updated == null) throw StateError('BOOST_NOT_FOUND');
    boostRequests = next;
    return updated;
  }

  @override
  Future<AgentBoost> endBoost(String boostId) async {
    log.add('endBoost:$boostId');
    final error = endBoostError;
    if (error != null) throw error;
    AgentBoost? updated;
    boosts = [
      for (final boost in boosts)
        if (boost.id == boostId)
          updated = testBoost(
            id: boost.id,
            listingId: boost.listingId,
            packageId: boost.packageId,
            startedAt: boost.startedAt,
            expiresAt: boost.expiresAt,
            status: 'ended',
          )
        else
          boost,
    ];
    if (updated == null) throw StateError('BOOST_NOT_FOUND');
    return updated;
  }
}

class FakeNotificationsRepository extends NotificationsRepository {
  FakeNotificationsRepository([List<AppNotification> items = const []])
    : items = List.of(items),
      super(null);
  List<AppNotification> items;
  final List<String> log = [];

  @override
  Future<List<AppNotification>> fetch() async => List.of(items);

  @override
  Future<void> markRead(String id, String userId) async {
    log.add('read:$id:$userId');
    items = [
      for (final n in items)
        if (n.id == id) n.copyWith(read: true) else n,
    ];
  }

  @override
  Future<void> markAllRead(String userId) async {
    log.add('readAll:$userId');
    items = [for (final n in items) n.copyWith(read: true)];
  }

  @override
  Future<void> dismiss(String id, String userId) async {
    log.add('dismiss:$id:$userId');
    items = items.where((n) => n.id != id).toList();
  }
}

AgentApplication testAgentApplication({
  String id = 'app-1',
  String userId = 'buyer-1',
  String fullName = 'Maria Santos',
  String email = 'buyer@example.com',
  String phone = '+639171234567',
  String serviceArea = 'Bacolod City',
  String agencyName = '',
  String licenseNumber = '',
  int experienceYears = 3,
  List<String> specialties = const ['Residential Lot'],
  String motivation =
      'I have helped buyers find land across Negros for many years.',
  String status = 'pending',
  String decisionNote = '',
  String submittedAt = '2026-12-23T01:00:00Z',
  String updatedAt = '2026-12-23T01:00:00Z',
  List<AgentApplicationEvent> events = const [],
}) => AgentApplication(
  id: id,
  userId: userId,
  fullName: fullName,
  email: email,
  phone: phone,
  serviceArea: serviceArea,
  agencyName: agencyName,
  licenseNumber: licenseNumber,
  experienceYears: experienceYears,
  specialties: specialties,
  motivation: motivation,
  status: status,
  decisionNote: decisionNote,
  submittedAt: submittedAt,
  createdAt: submittedAt,
  updatedAt: updatedAt,
  events: events.isEmpty
      ? [
          AgentApplicationEvent(
            id: 'e1',
            action: 'submitted',
            note: '',
            createdAt: submittedAt,
          ),
        ]
      : events,
);

class FakeAgentApplicationsRepository extends AgentApplicationsRepository {
  FakeAgentApplicationsRepository({this.application}) : super(null);

  AgentApplication? application;
  final List<Map<String, Object?>> log = [];
  Object? fetchError;
  Object? submitError;

  @override
  Future<AgentApplication?> fetchMine(String userId) async {
    final error = fetchError;
    if (error != null) throw error;
    return application;
  }

  @override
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
    log.add({
      'fullName': fullName,
      'phone': phone,
      'serviceArea': serviceArea,
      'agencyName': agencyName,
      'licenseNumber': licenseNumber,
      'experienceYears': experienceYears,
      'specialties': specialties,
      'motivation': motivation,
    });
    final error = submitError;
    if (error != null) throw error;
    final existing = application;
    final reapply = existing?.status == 'rejected';
    final now = '2026-12-23T02:00:00Z';
    final priorEvents = existing?.events ?? const <AgentApplicationEvent>[];
    final next = testAgentApplication(
      id: existing?.id ?? 'app-1',
      email: existing?.email ?? 'buyer@example.com',
      fullName: fullName,
      phone: phone,
      serviceArea: serviceArea,
      agencyName: agencyName,
      licenseNumber: licenseNumber,
      experienceYears: experienceYears,
      specialties: specialties,
      motivation: motivation,
      submittedAt: now,
      updatedAt: now,
      events: [
        ...priorEvents,
        AgentApplicationEvent(
          id: 'e${priorEvents.length + 1}',
          action: reapply ? 'resubmitted' : 'submitted',
          note: '',
          createdAt: now,
        ),
      ],
    );
    application = next;
    return next;
  }
}

WorkspaceListingRef testWorkspaceListingRef({
  String id = 'KSN01',
  String title = 'Bunga coastal lot',
  String barangay = 'Bunga',
  String city = 'Dauin',
  String province = 'Negros Oriental',
  int pricePhp = 2500000,
  int areaSqm = 1000,
  String slug = 'ksn01',
  String cover = '',
}) => WorkspaceListingRef(
  id: id,
  title: title,
  barangay: barangay,
  city: city,
  province: province,
  pricePhp: pricePhp,
  areaSqm: areaSqm,
  slug: slug,
  cover: cover,
);

class FakeWorkspaceRepository extends WorkspaceRepository {
  FakeWorkspaceRepository({
    List<WorkspaceEvaluation>? evaluations,
    List<WorkspaceChecklist>? checklists,
    List<WorkspaceVisitNote>? visitNotes,
    List<WorkspaceAffordability>? affordability,
    this.preferences,
    List<WorkspaceQuestion>? questions,
    List<WorkspaceLocationNote>? locationNotes,
    List<WorkspaceTask>? tasks,
    Map<String, WorkspaceListingRef>? listingRefs,
  }) : evaluations = List.of(evaluations ?? const []),
       checklists = List.of(checklists ?? const []),
       visitNotes = List.of(visitNotes ?? const []),
       affordability = List.of(affordability ?? const []),
       questions = List.of(questions ?? const []),
       locationNotes = List.of(locationNotes ?? const []),
       tasks = List.of(tasks ?? const []),
       listingRefs = Map.of(listingRefs ?? const {}),
       super(null);

  List<WorkspaceEvaluation> evaluations;
  List<WorkspaceChecklist> checklists;
  List<WorkspaceVisitNote> visitNotes;
  List<WorkspaceAffordability> affordability;
  WorkspacePreferences? preferences;
  List<WorkspaceQuestion> questions;
  List<WorkspaceLocationNote> locationNotes;
  List<WorkspaceTask> tasks;
  final Map<String, WorkspaceListingRef> listingRefs;
  final List<String> log = [];
  int _seq = 0;

  String _nextId(String prefix) => '$prefix-${++_seq}';

  WorkspaceListingRef _ref(String listingId) =>
      listingRefs[listingId] ??
      WorkspaceListingRef(id: listingId, title: 'Property $listingId');

  @override
  Future<List<WorkspaceEvaluation>> fetchEvaluations(String userId) async {
    log.add('fetchEvaluations:$userId');
    return List.of(evaluations);
  }

  @override
  Future<WorkspaceEvaluation> saveEvaluation({
    required String userId,
    required String listingId,
    required EvaluationClassification classification,
    required String remarks,
  }) async {
    log.add('saveEvaluation:$userId:$listingId:${classification.value}');
    final now = DateTime.now().toUtc();
    final index = evaluations.indexWhere(
      (item) => item.listing.id == listingId,
    );
    final existing = index >= 0 ? evaluations[index] : null;
    final saved = WorkspaceEvaluation(
      id: existing?.id ?? _nextId('eval'),
      listing: existing?.listing ?? _ref(listingId),
      classification: classification,
      remarks: remarks.trim(),
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    if (index >= 0) {
      evaluations[index] = saved;
    } else {
      evaluations = [saved, ...evaluations];
    }
    return saved;
  }

  @override
  Future<void> deleteEvaluation(String userId, String id) async {
    log.add('deleteEvaluation:$userId:$id');
    evaluations = evaluations.where((item) => item.id != id).toList();
  }

  @override
  Future<List<WorkspaceChecklist>> fetchChecklists(String userId) async {
    log.add('fetchChecklists:$userId');
    return List.of(checklists);
  }

  @override
  Future<WorkspaceChecklist> saveChecklist({
    required String userId,
    required String listingId,
    required Map<String, WorkspaceChecklistEntry> items,
  }) async {
    log.add('saveChecklist:$userId:$listingId:${items.length}');
    final now = DateTime.now().toUtc();
    final index = checklists.indexWhere((item) => item.listing.id == listingId);
    final existing = index >= 0 ? checklists[index] : null;
    final saved = WorkspaceChecklist(
      listing: existing?.listing ?? _ref(listingId),
      items: Map.of(items),
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    if (index >= 0) {
      checklists[index] = saved;
    } else {
      checklists = [saved, ...checklists];
    }
    return saved;
  }

  @override
  Future<List<WorkspaceVisitNote>> fetchVisitNotes(String userId) async {
    log.add('fetchVisitNotes:$userId');
    return List.of(visitNotes);
  }

  @override
  Future<WorkspaceVisitNote> saveVisitNote({
    required String userId,
    required WorkspaceVisitNote note,
  }) async {
    log.add('saveVisitNote:$userId:${note.id}:${note.listing.id}');
    final now = DateTime.now().toUtc();
    final isNew = note.id.isEmpty;
    final index = isNew
        ? -1
        : visitNotes.indexWhere((item) => item.id == note.id);
    final existing = index >= 0 ? visitNotes[index] : null;
    final saved = WorkspaceVisitNote(
      id: existing?.id ?? _nextId('visit'),
      listing: note.listing,
      visitDate: note.visitDate,
      summary: note.summary.trim(),
      liked: note.liked.trim(),
      concerns: note.concerns.trim(),
      questions: note.questions.trim(),
      notes: note.notes.trim(),
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    if (index >= 0) {
      visitNotes[index] = saved;
    } else {
      visitNotes = [saved, ...visitNotes];
    }
    return saved;
  }

  @override
  Future<void> deleteVisitNote(String userId, String id) async {
    log.add('deleteVisitNote:$userId:$id');
    visitNotes = visitNotes.where((item) => item.id != id).toList();
  }

  @override
  Future<List<WorkspaceAffordability>> fetchAffordabilityPlans(
    String userId,
  ) async {
    log.add('fetchAffordabilityPlans:$userId');
    return List.of(affordability);
  }

  @override
  Future<WorkspaceAffordability> saveAffordabilityPlan({
    required String userId,
    required WorkspaceAffordability plan,
  }) async {
    log.add('saveAffordabilityPlan:$userId:${plan.listing.id}');
    final now = DateTime.now().toUtc();
    final saved = WorkspaceAffordability(
      listing: plan.listing,
      askingPrice: plan.askingPrice,
      availableBudget: plan.availableBudget,
      transferCost: plan.transferCost,
      legalCost: plan.legalCost,
      surveyCost: plan.surveyCost,
      updatedAt: now,
    );
    final index = affordability.indexWhere(
      (item) => item.listing.id == plan.listing.id,
    );
    if (index >= 0) {
      affordability[index] = saved;
    } else {
      affordability = [saved, ...affordability];
    }
    return saved;
  }

  @override
  Future<WorkspacePreferences?> fetchPreferences(String userId) async {
    log.add('fetchPreferences:$userId');
    return preferences;
  }

  @override
  Future<WorkspacePreferences> savePreferences({
    required String userId,
    required WorkspacePreferences preferences,
  }) async {
    log.add('savePreferences:$userId');
    final saved = preferences.copyWith(
      location: preferences.location.trim(),
      updatedAt: DateTime.now().toUtc(),
    );
    this.preferences = saved;
    return saved;
  }

  @override
  Future<List<WorkspaceQuestion>> fetchQuestions(String userId) async {
    log.add('fetchQuestions:$userId');
    return List.of(questions);
  }

  @override
  Future<WorkspaceQuestion> addQuestion({
    required String userId,
    required String listingId,
    required String body,
  }) async {
    log.add('addQuestion:$userId:$listingId');
    final now = DateTime.now().toUtc();
    final added = WorkspaceQuestion(
      id: _nextId('question'),
      listing: _ref(listingId),
      body: body.trim(),
      status: WorkspaceQuestionStatus.toAsk,
      createdAt: now,
      updatedAt: now,
    );
    questions = [added, ...questions];
    return added;
  }

  @override
  Future<WorkspaceQuestion> updateQuestionStatus({
    required String userId,
    required String id,
    required WorkspaceQuestionStatus status,
  }) async {
    log.add('updateQuestionStatus:$userId:$id:${status.value}');
    final index = questions.indexWhere((item) => item.id == id);
    if (index < 0) throw StateError('Question not found');
    final existing = questions[index];
    final updated = WorkspaceQuestion(
      id: existing.id,
      listing: existing.listing,
      body: existing.body,
      status: status,
      createdAt: existing.createdAt,
      updatedAt: DateTime.now().toUtc(),
    );
    questions[index] = updated;
    return updated;
  }

  @override
  Future<void> deleteQuestion(String userId, String id) async {
    log.add('deleteQuestion:$userId:$id');
    questions = questions.where((item) => item.id != id).toList();
  }

  @override
  Future<List<WorkspaceLocationNote>> fetchLocationNotes(String userId) async {
    log.add('fetchLocationNotes:$userId');
    return List.of(locationNotes);
  }

  @override
  Future<WorkspaceLocationNote> saveLocationNote({
    required String userId,
    required WorkspaceLocationNote note,
  }) async {
    log.add('saveLocationNote:$userId:${note.listing.id}');
    final saved = WorkspaceLocationNote(
      listing: note.listing,
      assessments: Map.of(note.assessments),
      privateNote: note.privateNote.trim(),
      updatedAt: DateTime.now().toUtc(),
    );
    final index = locationNotes.indexWhere(
      (item) => item.listing.id == note.listing.id,
    );
    if (index >= 0) {
      locationNotes[index] = saved;
    } else {
      locationNotes = [saved, ...locationNotes];
    }
    return saved;
  }

  @override
  Future<List<WorkspaceTask>> fetchTasks(String userId) async {
    log.add('fetchTasks:$userId');
    return List.of(tasks);
  }

  @override
  Future<WorkspaceTask> addTask({
    required String userId,
    required String title,
    String? listingId,
    DateTime? dueDate,
  }) async {
    log.add('addTask:$userId:${listingId ?? ''}');
    final now = DateTime.now().toUtc();
    final added = WorkspaceTask(
      id: _nextId('task'),
      title: title.trim(),
      listingId: listingId == null || listingId.isEmpty ? null : listingId,
      listingTitle: listingId == null ? '' : _ref(listingId).title,
      dueDate: dueDate,
      done: false,
      createdAt: now,
      updatedAt: now,
    );
    tasks = [added, ...tasks];
    return added;
  }

  @override
  Future<WorkspaceTask> setTaskDone({
    required String userId,
    required String id,
    required bool done,
  }) async {
    log.add('setTaskDone:$userId:$id:$done');
    final index = tasks.indexWhere((item) => item.id == id);
    if (index < 0) throw StateError('Task not found');
    final updated = tasks[index].copyWith(
      done: done,
      updatedAt: DateTime.now().toUtc(),
    );
    tasks[index] = updated;
    return updated;
  }

  @override
  Future<void> deleteTask(String userId, String id) async {
    log.add('deleteTask:$userId:$id');
    tasks = tasks.where((item) => item.id != id).toList();
  }
}

class FakeAgentGrowthRepository extends AgentGrowthRepository {
  FakeAgentGrowthRepository({
    CobrokeState? cobroke,
    ListingAnalyticsReport? analytics,
  }) : cobroke = cobroke ?? CobrokeState.empty,
       analytics = analytics ?? ListingAnalyticsReport.empty(),
       super(null);

  CobrokeState cobroke;
  ListingAnalyticsReport analytics;
  final List<String> tracked = [];
  final List<String> openLog = [];
  Object? fetchError;
  Object? toggleError;
  Object? analyticsError;
  Object? trackError;

  @override
  Future<CobrokeState> fetchCobrokeState() async {
    final error = fetchError;
    if (error != null) throw error;
    return cobroke;
  }

  @override
  Future<CobrokeSetting> setCobrokeOpen(String listingId, bool open) async {
    openLog.add('$listingId:$open');
    final error = toggleError;
    if (error != null) throw error;
    final previous = cobroke.settingOrNull(listingId);
    final updated =
        previous?.copyWith(isOpen: open) ??
        CobrokeSetting(listingId: listingId, isOpen: open);
    cobroke = cobroke.withSetting(updated);
    return updated;
  }

  @override
  Future<ListingAnalyticsReport> fetchAnalytics({int days = 7}) async {
    final error = analyticsError;
    if (error != null) throw error;
    return analytics;
  }

  @override
  Future<bool> trackEvent(String listingId, String eventType) async {
    tracked.add('$listingId:$eventType');
    final error = trackError;
    if (error != null) throw error;
    return true;
  }
}
