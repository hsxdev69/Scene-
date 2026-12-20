import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../bridge/scene_bridge.g.dart';
import '../bridge/scene_bridge_client.dart';

class _CacheEntry<T> {
  _CacheEntry(this.value, this.fetchedAt);
  final T value;
  final DateTime fetchedAt;
}

/// Catalogue layer over the Pigeon bridge: handles caching, Stage queue
/// selection, deduplication, and ranking without exposing provider names.
class CatalogueRepository {
  CatalogueRepository(this._bridge);

  final SceneBridgeClient _bridge;

  static const Duration _homeTtl = Duration(hours: 3);
  static const Duration _detailTtl = Duration(hours: 24);

  _CacheEntry<List<HomeSection>>? _homeCache;
  final Map<String, _CacheEntry<MediaDetail>> _detailCache = {};
  final Map<String, List<MediaItem>> _searchCache = {};

  Future<List<HomeSection>> getHomeSections({bool forceRefresh = false}) async {
    final cached = _homeCache;
    if (!forceRefresh &&
        cached != null &&
        DateTime.now().difference(cached.fetchedAt) < _homeTtl) {
      return cached.value;
    }

    final providers = await _bridge.listProviders();
    final sections = <HomeSection>[];
    for (final p in providers.where((p) => p.hasMainPage)) {
      try {
        final res = await _bridge.getHomeSections(p.id, page: 1);
        sections.addAll(res.sections);
      } catch (_) {
        // Isolate per-provider home failures.
      }
    }

    if (sections.isNotEmpty) {
      _homeCache = _CacheEntry(sections, DateTime.now());
    }
    return sections;
  }

  List<MediaItem> buildStageQueue(
    List<HomeSection> sections, {
    Set<String> excludedIds = const {},
    int limit = 10,
  }) {
    final seenTitles = <String>{};
    final queue = <MediaItem>[];

    for (final section in sections) {
      for (final item in section.items) {
        if (excludedIds.contains(item.id)) continue;
        final hasArt = item.posterUrl != null && item.posterUrl!.isNotEmpty;
        if (!hasArt) continue;
        final norm = _normalize(item.title);
        if (seenTitles.add(norm)) {
          queue.add(item);
          if (queue.length >= limit) return queue;
        }
      }
    }
    return queue;
  }

  Future<MediaDetail> loadDetail(String mediaId, {bool forceRefresh = false}) async {
    final cached = _detailCache[mediaId];
    if (!forceRefresh &&
        cached != null &&
        DateTime.now().difference(cached.fetchedAt) < _detailTtl) {
      return cached.value;
    }
    final detail = await _bridge.loadDetail(mediaId);
    _detailCache[mediaId] = _CacheEntry(detail, DateTime.now());
    return detail;
  }

  Future<List<MediaItem>> search(String query) async {
    final key = _normalize(query);
    if (key.isEmpty) return const [];
    final cached = _searchCache[key];
    if (cached != null) return cached;

    final raw = await _bridge.search(query.trim());
    final deduped = dedupeAndRank(raw, query: query);
    _searchCache[key] = deduped;
    return deduped;
  }

  List<MediaItem> dedupeAndRank(List<MediaItem> items, {String query = ''}) {
    final normQuery = _normalize(query);
    final byKey = <String, MediaItem>{};

    for (final item in items) {
      final key = '${_normalize(item.title)}::${item.year ?? 0}::${item.type.name}';
      final existing = byKey[key];
      if (existing == null || _metadataScore(item) > _metadataScore(existing)) {
        byKey[key] = item;
      }
    }

    final list = byKey.values.toList();
    list.sort((a, b) {
      if (normQuery.isNotEmpty) {
        final aExact = _normalize(a.title) == normQuery ? 1 : 0;
        final bExact = _normalize(b.title) == normQuery ? 1 : 0;
        if (aExact != bExact) return bExact.compareTo(aExact);
      }
      final scoreCmp = (b.score ?? 0).compareTo(a.score ?? 0);
      if (scoreCmp != 0) return scoreCmp;
      final aPoster = (a.posterUrl?.isNotEmpty ?? false) ? 1 : 0;
      final bPoster = (b.posterUrl?.isNotEmpty ?? false) ? 1 : 0;
      return bPoster.compareTo(aPoster);
    });
    return list;
  }

  int _metadataScore(MediaItem item) =>
      ((item.posterUrl?.isNotEmpty ?? false) ? 2 : 0) +
      (item.score != null ? 1 : 0) +
      (item.year != null ? 1 : 0);

  String _normalize(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
}

final catalogueRepositoryProvider = Provider<CatalogueRepository>(
  (ref) => CatalogueRepository(ref.watch(sceneBridgeClientProvider)),
);

/// Local My List (in-memory for Phase 2; persisted in Drift in Phase 3).
final myListProvider = StateProvider<Map<String, MediaItem>>((ref) => {});

/// Titles marked "Not interested" in Stage.
final stageExcludedProvider = StateProvider<Set<String>>((ref) => {});

/// Recent search queries.
final searchHistoryProvider = StateProvider<List<String>>((ref) => []);
