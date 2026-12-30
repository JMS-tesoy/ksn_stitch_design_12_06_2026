import 'dart:typed_data';

import 'package:supabase/supabase.dart';

import '../../models/listing.dart';
import '../listing_uploads.dart';

class AgentListingInput {
  const AgentListingInput({
    required this.title,
    required this.city,
    required this.barangay,
    required this.propertyType,
    required this.price,
    required this.areaSqm,
    required this.description,
    required this.titleStatus,
    required this.image,
    this.province,
    this.paymentTerms = const [],
    this.utilityAccess = const [],
    this.images = const [],
    this.latitude,
    this.longitude,
    this.documents = const {},
    this.roadRightOfWayVerified = false,
    this.floodFreeElevated = false,
  });

  final String title, city, barangay, propertyType;
  final int price;
  final double areaSqm;
  final String description, titleStatus, image;
  final String? province;
  final List<String> paymentTerms, utilityAccess, images;
  final double? latitude, longitude;
  final Map<String, ListingDocumentRef> documents;
  final bool roadRightOfWayVerified, floodFreeElevated;

  List<String> get allImages => images.isEmpty ? [image] : images;

  Map<String, dynamic> get documentsJson => {
    for (final entry in documents.entries) entry.key: entry.value.toJson(),
  };
}

class AgentListingsRepository {
  AgentListingsRepository(this.client);
  final SupabaseClient? client;

  SupabaseClient _requireClient() {
    final c = client;
    if (c == null) throw StateError('Supabase is not configured.');
    return c;
  }

  Map<String, dynamic> _rpcParams(
    AgentListingInput input, {
    required String listingId,
    required String status,
  }) => {
    'p_listing_id': listingId,
    'p_title': input.title,
    'p_city': input.city,
    'p_barangay': input.barangay,
    'p_property_type': input.propertyType,
    'p_price': input.price,
    'p_area_sqm': input.areaSqm,
    'p_description': input.description,
    'p_title_status': input.titleStatus,
    'p_image': input.image,
    'p_status': status,
    'p_province': input.province,
    'p_payment_terms': input.paymentTerms,
    'p_road_access': roadAccessFromTokens(input.utilityAccess),
    'p_utilities': utilitiesFromTokens(input.utilityAccess),
    'p_latitude': input.latitude,
    'p_longitude': input.longitude,
    'p_images': input.allImages,
    'p_listing_docs': input.documentsJson,
    'p_road_right_of_way': input.roadRightOfWayVerified,
    'p_flood_free': input.floodFreeElevated,
  };

  Future<List<Listing>> fetchMine(String userId) async {
    final c = client;
    if (c == null) return const [];
    final rows = await c
        .from('listings')
        .select('*')
        .eq('agent_id', userId)
        .order('listed_at', ascending: false);
    return (rows as List)
        .map((row) => Listing.fromRow(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  Future<Listing> create(
    AgentListingInput input, {
    required String status,
  }) async {
    final c = _requireClient();
    final data = await c.rpc(
      'upsert_my_listing',
      params: _rpcParams(input, listingId: '', status: status),
    );
    return Listing.fromRow(Map<String, dynamic>.from(data as Map));
  }

  Future<Listing> update(String id, AgentListingInput input) async {
    final c = _requireClient();
    final data = await c.rpc(
      'upsert_my_listing',
      params: _rpcParams(input, listingId: id, status: ''),
    );
    return Listing.fromRow(Map<String, dynamic>.from(data as Map));
  }

  Future<Listing> setStatus(String id, String status) async {
    final c = _requireClient();
    final data = await c.rpc(
      'set_my_listing_status',
      params: {'p_listing_id': id, 'p_status': status},
    );
    return Listing.fromRow(Map<String, dynamic>.from(data as Map));
  }

  Future<String> uploadPhoto({
    required String uid,
    required Uint8List bytes,
    required String fileName,
    required String mime,
    required String extension,
  }) async {
    final c = _requireClient();
    final path = newListingPhotoPath(uid, extension);
    try {
      await c.storage
          .from(kListingPhotoBucket)
          .uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              cacheControl: '300',
              contentType: mime,
              upsert: false,
            ),
          );
    } catch (error) {
      final text = error.toString().toLowerCase();
      if (text.contains('413') ||
          text.contains('too large') ||
          text.contains('maximum allowed size')) {
        throw StateError('LISTING_UPLOAD_TOO_LARGE');
      }
      throw StateError('LISTING_UPLOAD_FAILED');
    }
    return c.storage.from(kListingPhotoBucket).getPublicUrl(path);
  }

  Future<ListingDocumentRef> uploadDocument({
    required String uid,
    required Uint8List bytes,
    required String fileName,
    required String mime,
    required String extension,
  }) async {
    final c = _requireClient();
    final path = newListingDocPath(uid, extension);
    try {
      await c.storage
          .from(kListingDocBucket)
          .uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              cacheControl: '300',
              contentType: mime,
              upsert: false,
            ),
          );
    } catch (error) {
      final text = error.toString().toLowerCase();
      if (text.contains('413') ||
          text.contains('too large') ||
          text.contains('maximum allowed size')) {
        throw StateError('LISTING_UPLOAD_TOO_LARGE');
      }
      throw StateError('LISTING_UPLOAD_FAILED');
    }
    final trimmed = fileName.trim();
    final name = trimmed.length > 160 ? trimmed.substring(0, 160) : trimmed;
    return ListingDocumentRef(
      path: path,
      name: name.isEmpty ? 'listing-document.$extension' : name,
    );
  }

  Future<void> remove(String id) async {
    final c = _requireClient();
    await c.rpc('delete_my_listing', params: {'p_listing_id': id});
  }

  RealtimeChannel? watchChanges(String userId, void Function() onChange) {
    final c = client;
    if (c == null) return null;
    final channel = c.channel(
      'agent-listings-$userId-${DateTime.now().microsecondsSinceEpoch}',
    );
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'listings',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'agent_id',
            value: userId,
          ),
          callback: (_) => onChange(),
        )
        .subscribe();
    return channel;
  }

  Future<void> unwatch(RealtimeChannel? channel) async {
    final c = client;
    if (c == null || channel == null) return;
    await c.removeChannel(channel);
  }
}
