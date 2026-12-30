import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/listing_uploads.dart';
import '../data/repositories/agent_listings_repository.dart';
import '../data/repositories/repo_errors.dart';
import '../models/listing.dart';
import 'listings_providers.dart';
import 'providers.dart';

class AgentListingsNotifier extends AsyncNotifier<List<Listing>> {
  Timer? _timer;
  bool _disposed = false;

  @override
  Future<List<Listing>> build() async {
    _disposed = false;
    _timer?.cancel();
    ref.onDispose(() {
      _disposed = true;
      _timer?.cancel();
    });
    final userId = ref.watch(authUserIdProvider);
    final isAgent = ref.watch(isActiveAgentProvider);
    if (userId == null || !isAgent) return const [];
    final repo = ref.watch(agentListingsRepositoryProvider);
    final live = ref.watch(supabaseClientProvider) != null;
    if (live) {
      final channel = repo.watchChanges(userId, _silentRefresh);
      ref.onDispose(() => repo.unwatch(channel));
      _timer = Timer.periodic(
        const Duration(seconds: 30),
        (_) => _silentRefresh(),
      );
    }
    return repo.fetchMine(userId);
  }

  Future<void> _silentRefresh() async {
    if (_disposed) return;
    final userId = ref.read(authUserIdProvider);
    if (userId == null) return;
    try {
      final items = await ref
          .read(agentListingsRepositoryProvider)
          .fetchMine(userId);
      if (!_disposed) state = AsyncData(items);
    } catch (_) {}
  }

  Future<void> refresh() async {
    final userId = ref.read(authUserIdProvider);
    if (userId == null) {
      state = const AsyncData([]);
      return;
    }
    final repo = ref.read(agentListingsRepositoryProvider);
    state = await AsyncValue.guard(() => repo.fetchMine(userId));
  }

  void _upsert(Listing listing) {
    final current = state.valueOrNull ?? const <Listing>[];
    final exists = current.any((item) => item.id == listing.id);
    state = AsyncData(
      exists
          ? [
              for (final item in current)
                if (item.id == listing.id) listing else item,
            ]
          : [listing, ...current],
    );
    ref.invalidate(listingsProvider);
  }

  Future<Listing> create(
    AgentListingInput input, {
    String status = 'active',
  }) async {
    final repo = ref.read(agentListingsRepositoryProvider);
    final Listing listing;
    try {
      listing = await repo.create(input, status: status);
    } catch (error) {
      throw KsnActionException(agentListingErrorMessage(error));
    }
    _upsert(listing);
    return listing;
  }

  Future<Listing> updateListing(String id, AgentListingInput input) async {
    final repo = ref.read(agentListingsRepositoryProvider);
    final Listing listing;
    try {
      listing = await repo.update(id, input);
    } catch (error) {
      throw KsnActionException(agentListingErrorMessage(error));
    }
    _upsert(listing);
    return listing;
  }

  Future<Listing> setStatus(String id, String status) async {
    final repo = ref.read(agentListingsRepositoryProvider);
    final Listing listing;
    try {
      listing = await repo.setStatus(id, status);
    } catch (error) {
      throw KsnActionException(agentListingErrorMessage(error));
    }
    _upsert(listing);
    return listing;
  }

  Future<String> uploadPhoto({
    required Uint8List bytes,
    required String fileName,
    required String mime,
    required String extension,
  }) async {
    final uid = ref.read(authUserIdProvider);
    if (uid == null) {
      throw const KsnActionException('Please sign in to manage listings.');
    }
    try {
      return await ref
          .read(agentListingsRepositoryProvider)
          .uploadPhoto(
            uid: uid,
            bytes: bytes,
            fileName: fileName,
            mime: mime,
            extension: extension,
          );
    } catch (error) {
      throw KsnActionException(agentListingErrorMessage(error));
    }
  }

  Future<ListingDocumentRef> uploadDocument({
    required Uint8List bytes,
    required String fileName,
    required String mime,
    required String extension,
  }) async {
    final uid = ref.read(authUserIdProvider);
    if (uid == null) {
      throw const KsnActionException('Please sign in to manage listings.');
    }
    try {
      return await ref
          .read(agentListingsRepositoryProvider)
          .uploadDocument(
            uid: uid,
            bytes: bytes,
            fileName: fileName,
            mime: mime,
            extension: extension,
          );
    } catch (error) {
      throw KsnActionException(agentListingErrorMessage(error));
    }
  }

  Future<void> remove(String id) async {
    final repo = ref.read(agentListingsRepositoryProvider);
    try {
      await repo.remove(id);
    } catch (error) {
      throw KsnActionException(agentListingErrorMessage(error));
    }
    final current = state.valueOrNull ?? const <Listing>[];
    state = AsyncData([
      for (final item in current)
        if (item.id != id) item,
    ]);
    ref.invalidate(listingsProvider);
  }
}

final agentListingsProvider =
    AsyncNotifierProvider<AgentListingsNotifier, List<Listing>>(
      AgentListingsNotifier.new,
    );

final agentListingByIdProvider = Provider.family<Listing?, String>((ref, id) {
  final items =
      ref.watch(agentListingsProvider).valueOrNull ?? const <Listing>[];
  for (final item in items) {
    if (item.id == id) return item;
  }
  return null;
});

final liveAgentListingsProvider = Provider<List<Listing>>((ref) {
  final items =
      ref.watch(agentListingsProvider).valueOrNull ?? const <Listing>[];
  return items.where((listing) => listing.status == 'active').toList();
});

final liveAgentListingsCountProvider = Provider<int>(
  (ref) => ref.watch(liveAgentListingsProvider).length,
);

final listingPhotoPickerProvider = Provider<ListingPhotoPicker>(
  (ref) => pickListingPhotos,
);

final listingDocumentPickerProvider = Provider<ListingDocPicker>(
  (ref) => pickListingDocument,
);
