import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/listing_filters.dart';

const int kMaxRecentSearches = 8;

class RecentSearch {
  const RecentSearch({
    required this.query,
    this.subtitle = '',
    this.at = 0,
  });

  final String query;
  final String subtitle;
  final int at;

  Map<String, dynamic> toJson() => {
    'query': query,
    'subtitle': subtitle,
    'at': at,
  };

  static RecentSearch? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final query = raw['query'] is String ? (raw['query'] as String).trim() : '';
    if (query.isEmpty) return null;
    return RecentSearch(
      query: query,
      subtitle: raw['subtitle'] is String ? raw['subtitle'] as String : '',
      at: raw['at'] is num ? (raw['at'] as num).toInt() : 0,
    );
  }
}

class SavedSearch {
  const SavedSearch({
    required this.id,
    required this.filters,
    required this.createdAt,
  });

  final String id;
  final ListingFilters filters;
  final int createdAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'filters': filters.toJson(),
    'createdAt': createdAt,
  };

  static SavedSearch? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    final id = map['id'] is String ? map['id'] as String : '';
    if (id.isEmpty) return null;
    final rawFilters = map['filters'];
    return SavedSearch(
      id: id,
      filters: ListingFilters.fromJson(
        rawFilters is Map
            ? Map<String, dynamic>.from(rawFilters)
            : const <String, dynamic>{},
      ),
      createdAt: map['createdAt'] is num
          ? (map['createdAt'] as num).toInt()
          : 0,
    );
  }
}

class SearchHistoryState {
  const SearchHistoryState({
    this.recents = const [],
    this.saved = const [],
  });

  final List<RecentSearch> recents;
  final List<SavedSearch> saved;

  bool hasSavedSignature(String signature) =>
      saved.any((s) => s.filters.signature == signature);

  Map<String, dynamic> toJson() => {
    'recents': recents.map((r) => r.toJson()).toList(),
    'saved': saved.map((s) => s.toJson()).toList(),
  };

  factory SearchHistoryState.fromJson(Map<String, dynamic> raw) {
    List<T> parse<T>(dynamic items, T? Function(dynamic) convert) => items is List
        ? items.map(convert).whereType<T>().toList()
        : <T>[];
    return SearchHistoryState(
      recents: parse(raw['recents'], RecentSearch.fromJson),
      saved: parse(raw['saved'], SavedSearch.fromJson),
    );
  }
}

abstract class SearchStore {
  Future<Map<String, dynamic>?> read();
  Future<void> write(Map<String, dynamic> data);
}

class SharedPreferencesSearchStore implements SearchStore {
  static const _key = 'ksn_search_history_v1';

  @override
  Future<Map<String, dynamic>?> read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw);
    return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
  }

  @override
  Future<void> write(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(data));
  }
}

class MemorySearchStore implements SearchStore {
  MemorySearchStore([Map<String, dynamic>? seed])
    : _data = seed == null ? null : jsonDecode(jsonEncode(seed));

  Map<String, dynamic>? _data;

  @override
  Future<Map<String, dynamic>?> read() async => _data == null
      ? null
      : Map<String, dynamic>.from(jsonDecode(jsonEncode(_data)) as Map);

  @override
  Future<void> write(Map<String, dynamic> data) async {
    _data = Map<String, dynamic>.from(jsonDecode(jsonEncode(data)) as Map);
  }
}

final searchStoreProvider = Provider<SearchStore>(
  (_) => SharedPreferencesSearchStore(),
);

class SearchHistoryNotifier extends AsyncNotifier<SearchHistoryState> {
  SearchStore get _store => ref.read(searchStoreProvider);

  @override
  Future<SearchHistoryState> build() async {
    final store = ref.watch(searchStoreProvider);
    try {
      final raw = await store.read();
      if (raw == null) return const SearchHistoryState();
      return SearchHistoryState.fromJson(raw);
    } catch (_) {
      return const SearchHistoryState();
    }
  }

  SearchHistoryState get _current =>
      state.valueOrNull ?? const SearchHistoryState();

  Future<void> _commit(SearchHistoryState next) async {
    state = AsyncData(next);
    try {
      await _store.write(next.toJson());
    } catch (_) {
      // Search history is a convenience; failed persistence must not break search.
    }
  }

  Future<void> addRecent(String query, {String subtitle = ''}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    final current = _current;
    final recents = [
      RecentSearch(
        query: trimmed,
        subtitle: subtitle,
        at: DateTime.now().millisecondsSinceEpoch,
      ),
      ...current.recents.where(
        (r) => r.query.toLowerCase() != trimmed.toLowerCase(),
      ),
    ];
    if (recents.length > kMaxRecentSearches) {
      recents.removeRange(kMaxRecentSearches, recents.length);
    }
    await _commit(SearchHistoryState(recents: recents, saved: current.saved));
  }

  Future<void> removeRecent(String query) async {
    final current = _current;
    final recents = current.recents
        .where((r) => r.query != query)
        .toList(growable: false);
    await _commit(SearchHistoryState(recents: recents, saved: current.saved));
  }

  Future<void> clearRecents() async {
    final current = _current;
    await _commit(SearchHistoryState(saved: current.saved));
  }

  Future<bool> saveSearch(ListingFilters filters) async {
    if (filters.isEmpty) return false;
    final current = _current;
    final signature = filters.signature;
    if (current.hasSavedSignature(signature)) return false;
    final now = DateTime.now().millisecondsSinceEpoch;
    final saved = [
      SavedSearch(id: 'saved-$now', filters: filters, createdAt: now),
      ...current.saved,
    ];
    await _commit(SearchHistoryState(recents: current.recents, saved: saved));
    return true;
  }

  Future<void> removeSaved(String id) async {
    final current = _current;
    final saved = current.saved.where((s) => s.id != id).toList(growable: false);
    await _commit(SearchHistoryState(recents: current.recents, saved: saved));
  }
}

final searchHistoryProvider =
    AsyncNotifierProvider<SearchHistoryNotifier, SearchHistoryState>(
      SearchHistoryNotifier.new,
    );
