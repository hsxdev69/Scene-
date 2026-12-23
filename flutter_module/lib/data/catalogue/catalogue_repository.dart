import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../bridge/scene_bridge.g.dart';
import '../bridge/scene_bridge_client.dart';

class _CacheEntry<T> {
  _CacheEntry(this.value, this.fetchedAt);
  final T value;
  final DateTime fetchedAt;
}

class ContinueWatchingEntry {
  const ContinueWatchingEntry({
    required this.item,
    required this.positionMs,
    required this.durationMs,
    this.episodeId,
  });

  final MediaItem item;
  final int positionMs;
  final int durationMs;
  final String? episodeId;

  double get progress =>
      durationMs > 0 ? (positionMs / durationMs).clamp(0.0, 1.0) : 0.1;

  String get remainingLabel {
    if (durationMs <= 0) return 'Resume';
    final leftMin = ((durationMs - positionMs) / 60000).round().clamp(1, 999);
    return '${leftMin}m left';
  }
}

class JournalEntry {
  const JournalEntry({
    required this.item,
    required this.rating,
    required this.review,
    required this.watchedAt,
  });

  final MediaItem item;
  final double rating;
  final String review;
  final DateTime watchedAt;
}

class UserProfile {
  const UserProfile({
    required this.name,
    required this.email,
    required this.isGuest,
  });

  final String name;
  final String email;
  final bool isGuest;
}

/// Catalogue layer over the Pigeon bridge: handles disk + memory caching,
/// Stage/Shelf queue selection, deduplication, and ranking.
class CatalogueRepository {
  CatalogueRepository(this._bridge);

  final SceneBridgeClient _bridge;

  static const Duration _homeTtl = Duration(hours: 3);
  static const Duration _detailTtl = Duration(hours: 24);
  static const String _diskCacheKey = 'scene_home_sections_v1';
  static const String _diskCacheTimeKey = 'scene_home_sections_ts_v1';

  _CacheEntry<List<HomeSection>>? _homeCache;
  final Map<String, _CacheEntry<MediaDetail>> _detailCache = {};
  final Map<String, List<MediaItem>> _searchCache = {};

  Future<List<HomeSection>> getCachedHomeSections() async {
    if (_homeCache != null) return _homeCache!.value;
    try {
      final raw = await _bridge.readCache(_diskCacheKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      final sections = decoded.map((s) {
        final m = s as Map<String, dynamic>;
        final items = (m['items'] as List<dynamic>).map((it) {
          final im = it as Map<String, dynamic>;
          return MediaItem(
            id: im['id'] as String,
            providerId: im['providerId'] as String,
            title: im['title'] as String,
            posterUrl: im['posterUrl'] as String?,
            posterHeaders: (im['posterHeaders'] as Map<String, dynamic>?)?.map(
              (k, v) => MapEntry(k, v.toString()),
            ),
            year: im['year'] as int?,
            type: MediaType.values.firstWhere(
              (t) => t.name == im['type'],
              orElse: () => MediaType.other,
            ),
            quality: im['quality'] as String?,
            score: (im['score'] as num?)?.toDouble(),
          );
        }).toList();
        return HomeSection(
          providerId: m['providerId'] as String,
          name: m['name'] as String,
          items: items,
          horizontalImages: (m['horizontalImages'] as bool?) ?? false,
        );
      }).toList();

      final tsRaw = await _bridge.readCache(_diskCacheTimeKey);
      final tsMs = int.tryParse(tsRaw ?? '') ?? 0;
      _homeCache = _CacheEntry(
        sections,
        DateTime.fromMillisecondsSinceEpoch(tsMs),
      );
      return sections;
    } catch (_) {
      return const [];
    }
  }

  Future<void> _saveHomeToDisk(List<HomeSection> sections) async {
    try {
      final payload = sections
          .map((s) => {
                'providerId': s.providerId,
                'name': s.name,
                'horizontalImages': s.horizontalImages,
                'items': s.items
                    .map((it) => {
                          'id': it.id,
                          'providerId': it.providerId,
                          'title': it.title,
                          'posterUrl': it.posterUrl,
                          'posterHeaders': it.posterHeaders,
                          'year': it.year,
                          'type': it.type.name,
                          'quality': it.quality,
                          'score': it.score,
                        })
                    .toList(),
              })
          .toList();
      await _bridge.writeCache(_diskCacheKey, jsonEncode(payload));
      await _bridge.writeCache(
        _diskCacheTimeKey,
        DateTime.now().millisecondsSinceEpoch.toString(),
      );
    } catch (_) {}
  }

  Future<List<HomeSection>> getHomeSections({bool forceRefresh = false}) async {
    final cached = _homeCache;
    if (!forceRefresh &&
        cached != null &&
        DateTime.now().difference(cached.fetchedAt) < _homeTtl &&
        cached.value.isNotEmpty) {
      return cached.value;
    }

    final providers = await _bridge.listProviders();
    final sections = <HomeSection>[];
    for (final p in providers.where((p) => p.hasMainPage)) {
      try {
        final res = await _bridge.getHomeSections(p.id, page: 1);
        sections.addAll(res.sections);
      } catch (_) {}
    }

    if (sections.isNotEmpty) {
      _homeCache = _CacheEntry(sections, DateTime.now());
      await _saveHomeToDisk(sections);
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

  Future<MediaDetail> loadDetail(
    String mediaId, {
    bool forceRefresh = false,
  }) async {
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

  /// Searches across ALL installed providers, aggregates results, deduplicates,
  /// and ranks exact title matches first.
  Future<List<MediaItem>> searchAllProviders(String query) async {
    final trimmed = query.trim();
    final key = 'all::${_normalize(trimmed)}';
    if (_normalize(trimmed).isEmpty) return const [];
    final cached = _searchCache[key];
    if (cached != null) return cached;

    List<ProviderInfo> providers = const [];
    try {
      providers = await _bridge.listProviders();
    } catch (_) {}

    final collected = <MediaItem>[];
    if (providers.isNotEmpty) {
      final batches = await Future.wait(
        providers.map(
          (p) => _bridge
              .search(trimmed, providerId: p.id)
              .catchError((_) => const <MediaItem>[]),
        ),
      );
      for (final b in batches) {
        collected.addAll(b);
      }
    }
    if (collected.isEmpty) {
      try {
        collected.addAll(await _bridge.search(trimmed));
      } catch (_) {}
    }

    final deduped = dedupeAndRank(collected, query: trimmed);
    _searchCache[key] = deduped;
    return deduped;
  }

  /// Loads a specific page across all installed providers for endless scroll.
  Future<List<HomeSection>> loadMoreHomePage(int page) async {
    final providers = await _bridge.listProviders();
    final out = <HomeSection>[];
    final batches = await Future.wait(
      providers.map(
        (p) => _bridge
            .getHomeSections(p.id, page: page)
            .then((r) => r.sections)
            .catchError((_) => const <HomeSection>[]),
      ),
    );
    for (final s in batches) {
      out.addAll(s);
    }
    return out;
  }

  /// Builds actor name variations (original, without Jr./Sr./II/III, and without middle name).
  List<String> buildActorNameVariants(String name) {
    final trimmed = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (trimmed.isEmpty) return const [];
    final variants = <String>[trimmed];

    final noSuffix = trimmed
        .replaceAll(RegExp(r',?\s+\b(jr|sr|ii|iii|iv)\.?$', caseSensitive: false), '')
        .trim();
    if (noSuffix.isNotEmpty && !variants.contains(noSuffix)) {
      variants.add(noSuffix);
    }

    final parts = noSuffix.split(' ').where((w) => w.isNotEmpty).toList();
    if (parts.length >= 3) {
      final firstLast = '${parts.first} ${parts.last}';
      if (!variants.contains(firstLast)) {
        variants.add(firstLast);
      }
    }
    return variants;
  }

  /// Searches across all installed providers for an actor's filmography using
  /// name variations, deduplicates, and sorts newest-first by year.
  Future<List<MediaItem>> searchActorFilmography(String actorName) async {
    final variants = buildActorNameVariants(actorName);
    if (variants.isEmpty) return const [];

    final collected = <MediaItem>[];

    // 1. Check cached details whose cast includes this actor.
    final normVariants = variants.map(_normalize).toSet();
    for (final entry in _detailCache.values) {
      final detail = entry.value;
      final matchesCast = detail.actors.any(
        (c) => normVariants.contains(_normalize(c.name)),
      );
      if (matchesCast) {
        collected.add(detail.item);
      }
    }

    // 2. Query all installed providers across name variations.
    List<ProviderInfo> providers = const [];
    try {
      providers = await _bridge.listProviders();
    } catch (_) {}

    final futures = <Future<List<MediaItem>>>[];
    if (providers.isNotEmpty) {
      for (final provider in providers) {
        for (final variant in variants) {
          futures.add(
            _bridge
                .search(variant, providerId: provider.id)
                .catchError((_) => const <MediaItem>[]),
          );
        }
      }
    } else {
      for (final variant in variants) {
        futures.add(
          _bridge.search(variant).catchError((_) => const <MediaItem>[]),
        );
      }
    }

    final batches = await Future.wait(futures);
    for (final batch in batches) {
      collected.addAll(batch);
    }

    // 3. Deduplicate keeping richest metadata, then sort newest year first.
    final byKey = <String, MediaItem>{};
    for (final item in collected) {
      final key =
          '${_normalize(item.title)}::${item.year ?? 0}::${item.type.name}';
      final existing = byKey[key];
      if (existing == null || _metadataScore(item) > _metadataScore(existing)) {
        byKey[key] = item;
      }
    }

    final results = byKey.values.toList()
      ..sort((a, b) {
        final yearCmp = (b.year ?? 0).compareTo(a.year ?? 0);
        if (yearCmp != 0) return yearCmp;
        final scoreCmp = (b.score ?? 0).compareTo(a.score ?? 0);
        if (scoreCmp != 0) return scoreCmp;
        final aPoster = (a.posterUrl?.isNotEmpty ?? false) ? 1 : 0;
        final bPoster = (b.posterUrl?.isNotEmpty ?? false) ? 1 : 0;
        return bPoster.compareTo(aPoster);
      });

    return results;
  }

  List<MediaItem> dedupeAndRank(List<MediaItem> items, {String query = ''}) {
    final normQuery = _normalize(query);
    final byKey = <String, MediaItem>{};

    for (final item in items) {
      final key =
          '${_normalize(item.title)}::${item.year ?? 0}::${item.type.name}';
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

  Future<MediaItem?> resolveTmdbItem(MediaItem item) async {
    if (item.providerId != 'tmdb') return item;
    final candidates = await searchAllProviders(item.title);
    if (candidates.isEmpty) return null;
    final targetNorm = _normalize(item.title);
    final exactWithYear = candidates.where((c) =>
        _normalize(c.title) == targetNorm &&
        (item.year == null || c.year == null || c.year == item.year));
    if (exactWithYear.isNotEmpty) return exactWithYear.first;
    final exact = candidates.where((c) => _normalize(c.title) == targetNorm);
    if (exact.isNotEmpty) return exact.first;
    return candidates.first;
  }

  String _normalize(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
}

final catalogueRepositoryProvider = Provider<CatalogueRepository>(
  (ref) => CatalogueRepository(ref.watch(sceneBridgeClientProvider)),
);

final myListProvider = StateProvider<Map<String, MediaItem>>((ref) => {});
final watchedListProvider = StateProvider<Map<String, MediaItem>>((ref) => {});
final continueWatchingProvider =
    StateProvider<List<ContinueWatchingEntry>>((ref) => const []);
final journalProvider = StateProvider<List<JournalEntry>>((ref) => const []);
final stageExcludedProvider = StateProvider<Set<String>>((ref) => {});
final searchHistoryProvider = StateProvider<List<String>>((ref) => const []);
final userProfileProvider = StateProvider<UserProfile>(
  (ref) => const UserProfile(
    name: 'Harshal',
    email: 'guest@scene.app',
    isGuest: true,
  ),
);
class PanFlixAvatar {
  const PanFlixAvatar({
    required this.id,
    required this.label,
    required this.assetPath,
  });

  final String id;
  final String label;
  final String assetPath;
}

const List<PanFlixAvatar> kPanFlixAvatars = <PanFlixAvatar>[
  PanFlixAvatar(
    id: 'male_popcorn',
    label: 'Popcorn',
    assetPath: 'assets/avatars/avatar_male_1_popcorn.webp',
  ),
  PanFlixAvatar(
    id: 'male_3d',
    label: '3D Glasses',
    assetPath: 'assets/avatars/avatar_male_2_3d.webp',
  ),
  PanFlixAvatar(
    id: 'male_director',
    label: 'Director',
    assetPath: 'assets/avatars/avatar_male_3_director.webp',
  ),
  PanFlixAvatar(
    id: 'female_bow',
    label: 'Bow',
    assetPath: 'assets/avatars/avatar_female_1_bow.webp',
  ),
  PanFlixAvatar(
    id: 'female_flower',
    label: 'Flower',
    assetPath: 'assets/avatars/avatar_female_2_flower.webp',
  ),
];

PanFlixAvatar panFlixAvatarById(String id) {
  for (final avatar in kPanFlixAvatars) {
    if (avatar.id == id) return avatar;
  }
  return kPanFlixAvatars.first;
}

class AvatarNotifier extends StateNotifier<String> {
  AvatarNotifier(this._bridge) : super(kPanFlixAvatars.first.id) {
    _load();
  }

  static const String _cacheKey = 'panflix_profile_avatar_v1';
  final SceneBridgeClient _bridge;

  Future<void> _load() async {
    try {
      final saved = await _bridge.readCache(_cacheKey);
      if (saved != null &&
          kPanFlixAvatars.any((avatar) => avatar.id == saved)) {
        state = saved;
      }
    } catch (_) {}
  }

  Future<void> selectAvatar(String id) async {
    state = id;
    try {
      await _bridge.writeCache(_cacheKey, id);
    } catch (_) {}
  }
}

final selectedAvatarIdProvider =
    StateNotifierProvider<AvatarNotifier, String>(
  (ref) => AvatarNotifier(ref.watch(sceneBridgeClientProvider)),
);

final notificationsEnabledProvider = StateProvider<bool>((ref) => true);
final playbackQualityProvider = StateProvider<String>((ref) => 'Auto • Best Available');
final subtitlePrefProvider = StateProvider<String>((ref) => 'English');
final preferredAudioLanguageProvider = StateProvider<String>((ref) => 'Hindi');
final titleLanguageMapProvider = StateProvider<Map<String, String>>((ref) => {});

int parseQualityRank(String? quality) {
  final q = (quality ?? '').toLowerCase();
  if (q.contains('2160') || q.contains('4k')) return 2160;
  if (q.contains('1440') || q.contains('2k')) return 1440;
  if (q.contains('1080')) return 1080;
  if (q.contains('720')) return 720;
  if (q.contains('480')) return 480;
  if (q.contains('360')) return 360;
  return 500;
}

String detectClientLanguage(StreamSource s) {
  final lang = (s.language ?? '').trim();
  if (lang.isNotEmpty) return lang;
  final text = s.name.toLowerCase();
  if (RegExp(r'\b(hindi|hin)\b|dual[\s_-]*audio|\bdual\b').hasMatch(text)) {
    return 'Hindi';
  }
  if (RegExp(r'\b(english|eng)\b').hasMatch(text)) {
    return 'English';
  }
  return 'Other';
}

List<StreamSource> sortPreferredSources(
  List<StreamSource> sources, {
  String preferredLang = 'Hindi',
  String? qualityCap,
}) {
  final capRank = qualityCap != null && qualityCap.contains('720')
      ? 720
      : (qualityCap != null && qualityCap.contains('1080') ? 1080 : 9999);

  int scoreOf(StreamSource s) {
    final rank = parseQualityRank(s.quality);
    return rank <= capRank ? rank : (capRank - (rank - capRank) ~/ 10);
  }

  int speedHintOf(StreamSource s) {
    final text = s.name.toLowerCase();
    var bonus = 0;
    if (text.contains('recommend') || text.contains('fast') || text.contains('direct')) {
      bonus += 2;
    }
    if (text.contains('hls') || text.contains('m3u8') || text.contains('mp4')) {
      bonus += 1;
    }
    return bonus;
  }

  return List<StreamSource>.from(sources)
    ..sort((a, b) {
      final langA = detectClientLanguage(a);
      final langB = detectClientLanguage(b);
      final prefA = langA == preferredLang ? 0 : (langA == 'Hindi' ? 1 : (langA == 'English' ? 2 : 3));
      final prefB = langB == preferredLang ? 0 : (langB == 'Hindi' ? 1 : (langB == 'English' ? 2 : 3));
      if (prefA != prefB) return prefA.compareTo(prefB);
      final qCmp = scoreOf(b).compareTo(scoreOf(a));
      if (qCmp != 0) return qCmp;
      return speedHintOf(b).compareTo(speedHintOf(a));
    });
}

({StreamSource source, String? fallbackToast}) selectPreferredSource(
  List<StreamSource> sources, {
  String preferredLang = 'Hindi',
  String? qualityCap,
}) {
  final sorted = sortPreferredSources(
    sources,
    preferredLang: preferredLang,
    qualityCap: qualityCap,
  );
  final best = sorted.first;
  final bestLang = detectClientLanguage(best);
  String? toast;
  if (preferredLang == 'Hindi' && bestLang != 'Hindi') {
    toast = 'Hindi not available — playing $bestLang';
  }
  return (source: best, fallbackToast: toast);
}
