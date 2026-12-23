import 'package:ksn_stitch_design_12_06_2026/data/repositories/favorites_repository.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/listings_repository.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/messages_repository.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/notifications_repository.dart';
import 'package:ksn_stitch_design_12_06_2026/data/repositories/viewings_repository.dart';
import 'package:ksn_stitch_design_12_06_2026/models/listing.dart';

Listing testListing({
  String id = 'KSN01',
  String slug = 'ksn01',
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
  double? latitude,
  double? longitude,
}) => Listing(
  id: id,
  slug: slug,
  agentId: 'agent-1',
  status: 'active',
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
  accessibility: const [],
  legalDetails: const [],
  financialDetails: const [],
  paymentTerms: const [],
  amenities: const ListingAmenities(),
  alternativeReportedValues: const [],
  verificationNotes: const [],
  verificationStatus: verificationStatus,
  listedAt: listedAt,
  latitude: latitude,
  longitude: longitude,
);

Viewing testViewing({
  String id = 'v1',
  String reference = 'KSN-V-1',
  String listingId = 'KSN01',
  String dateKey = '2027-01-06',
  String time = '09:00',
  String status = 'requested',
  String note = '',
}) => Viewing(
  id: id,
  reference: reference,
  listingId: listingId,
  buyerId: 'buyer-1',
  agentId: 'agent-1',
  dateKey: dateKey,
  time: time,
  status: status,
  contactName: 'Maria Santos',
  contactEmail: 'maria@example.com',
  contactPhone: '+639171234567',
  note: note,
  createdAt: '2026-12-20T01:00:00Z',
);

InquiryThread testThread({
  String id = 't1',
  String listingId = 'KSN01',
  List<InquiryMessage> messages = const [],
  int unread = 0,
}) => InquiryThread(
  id: id,
  listingId: listingId,
  buyerId: 'buyer-1',
  agentId: 'agent-1',
  createdAt: '2026-12-20T01:00:00Z',
  messages: messages,
  unread: unread,
  advisorUnread: 0,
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
  }) : viewings = List.of(viewings),
       slots = {
         for (final e in slots.entries) e.key: List.of(e.value),
       },
       super(null);

  List<Viewing> viewings;
  Map<String, List<String>> slots;
  final List<String> log = [];
  Object? requestError;

  @override
  Future<List<Viewing>> fetchMine() async => List.of(viewings);

  @override
  Future<Map<String, List<String>>> availableSlots({
    required String listingId,
    required String from,
    required String to,
  }) async => {
    for (final e in slots.entries) e.key: List.of(e.value),
  };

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
            status: 'requested',
            contactName: request.contactName,
            contactEmail: request.contactEmail,
            contactPhone: request.contactPhone,
            note: request.note,
            createdAt: v.createdAt,
            rescheduledBy: 'buyer',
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
          )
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
      author: 'buyer',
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
        if (t.id == threadId) t.copyWith(unread: 0) else t,
    ];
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
