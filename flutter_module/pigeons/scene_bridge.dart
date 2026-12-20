import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/data/bridge/scene_bridge.g.dart',
    dartOptions: DartOptions(),
    kotlinOut:
        '../app/src/main/java/com/lagradost/cloudstream3/scene/bridge/SceneBridge.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'com.lagradost.cloudstream3.scene.bridge',
    ),
  ),
)
enum MediaType {
  movie,
  tv,
  anime,
  live,
  other,
}

class CoreInfo {
  CoreInfo({
    required this.coreVersion,
    required this.pluginCount,
    required this.bridgeVersion,
  });

  String coreVersion;
  int pluginCount;
  int bridgeVersion;
}

class ProviderInfo {
  ProviderInfo({
    required this.id,
    required this.name,
    required this.lang,
    required this.supportedTypes,
    required this.hasMainPage,
    required this.hasQuickSearch,
  });

  String id;
  String name;
  String lang;
  List<MediaType> supportedTypes;
  bool hasMainPage;
  bool hasQuickSearch;
}

class MediaItem {
  MediaItem({
    required this.id,
    required this.providerId,
    required this.title,
    this.posterUrl,
    this.posterHeaders,
    this.year,
    required this.type,
    this.quality,
    this.score,
  });

  String id;
  String providerId;
  String title;
  String? posterUrl;
  Map<String, String>? posterHeaders;
  int? year;
  MediaType type;
  String? quality;
  double? score;
}

class HomeSection {
  HomeSection({
    required this.providerId,
    required this.name,
    required this.items,
    required this.horizontalImages,
  });

  String providerId;
  String name;
  List<MediaItem> items;
  bool horizontalImages;
}

class HomePageResult {
  HomePageResult({
    required this.sections,
    required this.hasNext,
  });

  List<HomeSection> sections;
  bool hasNext;
}

class Actor {
  Actor({
    required this.name,
    this.imageUrl,
    this.role,
  });

  String name;
  String? imageUrl;
  String? role;
}

class Episode {
  Episode({
    required this.id,
    this.season,
    this.number,
    this.title,
    this.posterUrl,
    this.plot,
    this.runtimeMin,
  });

  String id;
  int? season;
  int? number;
  String? title;
  String? posterUrl;
  String? plot;
  int? runtimeMin;
}

class Season {
  Season({
    required this.number,
    required this.episodes,
  });

  int number;
  List<Episode> episodes;
}

class MediaDetail {
  MediaDetail({
    required this.item,
    this.backdropUrl,
    this.logoUrl,
    this.plot,
    this.durationMin,
    required this.tags,
    this.contentRating,
    required this.comingSoon,
    required this.actors,
    required this.trailerUrls,
    required this.recommendations,
    required this.seasons,
  });

  MediaItem item;
  String? backdropUrl;
  String? logoUrl;
  String? plot;
  int? durationMin;
  List<String> tags;
  String? contentRating;
  bool comingSoon;
  List<Actor> actors;
  List<String> trailerUrls;
  List<MediaItem> recommendations;
  List<Season> seasons;
}

class StreamSource {
  StreamSource({
    required this.id,
    required this.name,
    this.quality,
    this.language,
    this.sizeLabel,
    required this.isDownloadable,
  });

  String id;
  String name;
  String? quality;
  String? language;
  String? sizeLabel;
  bool isDownloadable;
}

class PlaybackResult {
  PlaybackResult({
    required this.mediaId,
    this.episodeId,
    required this.positionMs,
    required this.durationMs,
    required this.completed,
  });

  String mediaId;
  String? episodeId;
  int positionMs;
  int durationMs;
  bool completed;
}

class RepoInfo {
  RepoInfo({
    required this.name,
    required this.url,
    this.iconUrl,
  });

  String name;
  String url;
  String? iconUrl;
}

class ExtensionPluginInfo {
  ExtensionPluginInfo({
    required this.name,
    required this.internalName,
    required this.repoUrl,
    required this.pluginUrl,
    this.description,
    this.iconUrl,
    this.language,
    this.fileHash,
    required this.version,
    required this.isInstalled,
  });

  String name;
  String internalName;
  String repoUrl;
  String pluginUrl;
  String? description;
  String? iconUrl;
  String? language;
  String? fileHash;
  int version;
  bool isInstalled;
}

@HostApi()
abstract class SceneBridgeApi {
  @async
  CoreInfo getCoreInfo();

  @async
  List<ProviderInfo> listProviders();

  @async
  HomePageResult getHomeSections(String providerId, int page);

  @async
  List<MediaItem> search(String query, String? providerId);

  @async
  MediaDetail loadDetail(String mediaId);

  @async
  List<StreamSource> loadSources(String mediaId, String? episodeId);

  @async
  PlaybackResult play(
    String mediaId,
    String? episodeId,
    String? sourceId,
    int? resumePositionMs,
  );

  @async
  List<RepoInfo> listRepositories();

  @async
  List<RepoInfo> addRepository(String url, String? name);

  @async
  void removeRepository(String url);

  @async
  List<ExtensionPluginInfo> listRepoPlugins(String repoUrl);

  @async
  bool installPlugin(
    String repoUrl,
    String internalName,
    String pluginUrl,
    String? fileHash,
  );

  @async
  bool uninstallPlugin(String internalName);

  @async
  String? readCache(String key);

  @async
  void writeCache(String key, String value);
}
