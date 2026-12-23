import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import '../bridge/scene_bridge.g.dart';

class TmdbActorResult {
  const TmdbActorResult({this.profileUrl, required this.items});
  final String? profileUrl;
  final List<MediaItem> items;
}

class TmdbService {
  TmdbService._();
  static final TmdbService instance = TmdbService._();

  static const MethodChannel _ch = MethodChannel('com.harshal.panflix/downloads');
  static const String _baseUrl = 'https://api.themoviedb.org/3';
  static const String _imgBase = 'https://image.tmdb.org/t/p/w500';
  static const String _profileBase = 'https://image.tmdb.org/t/p/w300';

  String? _cachedKey;

  Future<String> _getApiKey() async {
    if (_cachedKey != null && _cachedKey!.isNotEmpty) return _cachedKey!;
    const envKey = String.fromEnvironment('TMDB_API_KEY');
    if (envKey.isNotEmpty) {
      _cachedKey = envKey;
      return envKey;
    }
    try {
      final k = await _ch.invokeMethod<String>('getTmdbKey');
      if (k != null && k.isNotEmpty) {
        _cachedKey = k;
        return k;
      }
    } catch (_) {}
    return '';
  }

  Future<Map<String, dynamic>?> _getJson(String path, Map<String, String> query) async {
    final key = await _getApiKey();
    if (key.isEmpty) return null;
    final uri = Uri.parse('$_baseUrl$path').replace(
      queryParameters: <String, String>{'api_key': key, ...query},
    );
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final req = await client.getUrl(uri);
      final resp = await req.close();
      if (resp.statusCode != 200) return null;
      final body = await resp.transform(utf8.decoder).join();
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  Future<TmdbActorResult?> fetchActorFilmography(String actorName) async {
    final trimmed = actorName.trim();
    if (trimmed.isEmpty) return null;

    final variants = <String>[trimmed];
    final noSuffix = trimmed
        .replaceAll(RegExp(r',?\s+\b(jr|sr|ii|iii|iv)\.?$', caseSensitive: false), '')
        .trim();
    if (noSuffix.isNotEmpty && !variants.contains(noSuffix)) {
      variants.add(noSuffix);
    }

    Map<String, dynamic>? person;
    for (final q in variants) {
      final searchJson = await _getJson('/search/person', {'query': q});
      final results = searchJson?['results'] as List<dynamic>?;
      if (results != null && results.isNotEmpty) {
        person = results.first as Map<String, dynamic>;
        break;
      }
    }
    if (person == null) return null;

    final personId = person['id'];
    final profilePath = person['profile_path']?.toString();
    final profileUrl = (profilePath != null && profilePath.isNotEmpty)
        ? '$_profileBase$profilePath'
        : null;

    final creditsJson = await _getJson('/person/$personId/combined_credits', {});
    final cast = creditsJson?['cast'] as List<dynamic>?;
    if (cast == null) return TmdbActorResult(profileUrl: profileUrl, items: const []);

    final seen = <String>{};
    final items = <MediaItem>[];
    for (final raw in cast) {
      final m = raw as Map<String, dynamic>;
      final mediaType = (m['media_type'] ?? 'movie').toString();
      if (mediaType != 'movie' && mediaType != 'tv') continue;
      final id = m['id'];
      final uniqueKey = '$mediaType::$id';
      if (!seen.add(uniqueKey)) continue;

      final title = (m['title'] ?? m['name'] ?? '').toString().trim();
      if (title.isEmpty) continue;
      final posterPath = m['poster_path']?.toString();
      final dateStr = (m['release_date'] ?? m['first_air_date'] ?? '').toString();
      final year = dateStr.length >= 4 ? int.tryParse(dateStr.substring(0, 4)) : null;
      final vote = (m['vote_average'] as num?)?.toDouble();

      items.add(
        MediaItem(
          id: 'tmdb::$mediaType::$id',
          providerId: 'tmdb',
          title: title,
          posterUrl: (posterPath != null && posterPath.isNotEmpty)
              ? '$_imgBase$posterPath'
              : null,
          year: year,
          type: mediaType == 'tv' ? MediaType.tv : MediaType.movie,
          score: (vote != null && vote > 0) ? vote : null,
        ),
      );
    }

    items.sort((a, b) {
      final yearCmp = (b.year ?? 0).compareTo(a.year ?? 0);
      if (yearCmp != 0) return yearCmp;
      return (b.score ?? 0).compareTo(a.score ?? 0);
    });

    return TmdbActorResult(profileUrl: profileUrl, items: items);
  }

  Future<List<MediaItem>> fetchGenreCatalog(String genre, {int page = 1}) async {
    final lower = genre.toLowerCase();
    String path = '/discover/movie';
    final query = <String, String>{
      'page': '$page',
      'sort_by': 'popularity.desc',
    };

    switch (lower) {
      case 'anime':
        path = '/discover/tv';
        query['with_genres'] = '16';
        query['with_original_language'] = 'ja';
        break;
      case 'series':
        path = '/discover/tv';
        break;
      case 'hindi':
        query['with_original_language'] = 'hi';
        break;
      case 'action':
        query['with_genres'] = '28';
        break;
      case 'comedy':
        query['with_genres'] = '35';
        break;
      case 'drama':
        query['with_genres'] = '18';
        break;
      case 'horror':
        query['with_genres'] = '27';
        break;
      case 'sci-fi':
        query['with_genres'] = '878';
        break;
      case 'thriller':
        query['with_genres'] = '53';
        break;
      default:
        return const [];
    }

    final json = await _getJson(path, query);
    final results = json?['results'] as List<dynamic>?;
    if (results == null) return const [];

    final isTv = path.endsWith('/tv');
    final out = <MediaItem>[];
    for (final raw in results) {
      final m = raw as Map<String, dynamic>;
      final id = m['id'];
      final title = (m['title'] ?? m['name'] ?? '').toString().trim();
      if (title.isEmpty) continue;
      final posterPath = m['poster_path']?.toString();
      final dateStr = (m['release_date'] ?? m['first_air_date'] ?? '').toString();
      final year = dateStr.length >= 4 ? int.tryParse(dateStr.substring(0, 4)) : null;
      final vote = (m['vote_average'] as num?)?.toDouble();

      out.add(
        MediaItem(
          id: 'tmdb::${isTv ? "tv" : "movie"}::$id',
          providerId: 'tmdb',
          title: title,
          posterUrl: (posterPath != null && posterPath.isNotEmpty)
              ? '$_imgBase$posterPath'
              : null,
          year: year,
          type: lower == 'anime'
              ? MediaType.anime
              : (isTv ? MediaType.tv : MediaType.movie),
          score: (vote != null && vote > 0) ? vote : null,
        ),
      );
    }
    return out;
  }
}
