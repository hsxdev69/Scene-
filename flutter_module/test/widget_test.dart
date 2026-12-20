import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scene_flutter_module/data/bridge/bridge_error.dart';
import 'package:scene_flutter_module/data/bridge/scene_bridge.g.dart';
import 'package:scene_flutter_module/data/bridge/scene_bridge_client.dart';
import 'package:scene_flutter_module/main.dart';

class _FakeBridgeClient implements SceneBridgeClient {
  _FakeBridgeClient({this.offline = false});

  final bool offline;

  @override
  Future<CoreInfo> getCoreInfo() async => CoreInfo(
        coreVersion: '4.9.1',
        pluginCount: offline ? 0 : 1,
        bridgeVersion: 1,
      );

  @override
  Future<List<ProviderInfo>> listProviders() async {
    if (offline) {
      throw const BridgeError(
        code: BridgeErrorCode.noExtensions,
        message: 'Offline',
      );
    }
    return [
      ProviderInfo(
        id: 'internal-provider',
        name: 'AniVortex',
        lang: 'en',
        supportedTypes: [MediaType.movie, MediaType.anime],
        hasMainPage: true,
        hasQuickSearch: false,
      ),
    ];
  }

  @override
  Future<HomePageResult> getHomeSections(
    String providerId, {
    int page = 1,
  }) async =>
      HomePageResult(
        sections: [
          HomeSection(
            providerId: providerId,
            name: 'Trending',
            horizontalImages: false,
            items: [
              MediaItem(
                id: 'media-1',
                providerId: providerId,
                title: 'Sample Film',
                posterUrl: 'https://example.com/poster.jpg',
                year: 2026,
                score: 8.4,
                type: MediaType.movie,
              ),
            ],
          ),
        ],
        hasNext: false,
      );

  @override
  Future<MediaDetail> loadDetail(String mediaId) async => MediaDetail(
        item: MediaItem(
          id: mediaId,
          providerId: 'internal-provider',
          title: 'Sample Film',
          year: 2026,
          score: 8.4,
          type: MediaType.movie,
        ),
        plot: 'A cinematic test plot.',
        durationMin: 118,
        tags: const ['Action', 'Drama'],
        comingSoon: false,
        actors: [Actor(name: 'Test Actor')],
        trailerUrls: const [],
        recommendations: const [],
        seasons: const [],
      );

  @override
  Future<List<StreamSource>> loadSources(
    String mediaId, {
    String? episodeId,
  }) async =>
      [
        StreamSource(
          id: 'src-1',
          name: '1080p Stream',
          quality: '1080p',
          isDownloadable: true,
        ),
      ];

  @override
  Future<PlaybackResult> play(
    String mediaId, {
    String? episodeId,
    String? sourceId,
    int? resumePositionMs,
  }) async =>
      PlaybackResult(
        mediaId: mediaId,
        episodeId: episodeId,
        positionMs: 42000,
        durationMs: 120000,
        completed: false,
      );

  @override
  Future<List<MediaItem>> search(String query, {String? providerId}) async => [
        MediaItem(
          id: 'media-1',
          providerId: 'internal-provider',
          title: 'Sample Film',
          type: MediaType.movie,
        ),
      ];

  @override
  Future<List<RepoInfo>> listRepositories() async => const [];

  @override
  Future<List<RepoInfo>> addRepository(String url, {String? name}) async =>
      const [];

  @override
  Future<void> removeRepository(String url) async {}

  @override
  Future<List<ExtensionPluginInfo>> listRepoPlugins(String repoUrl) async =>
      const [];

  @override
  Future<bool> installPlugin({
    required String repoUrl,
    required String internalName,
    required String pluginUrl,
    String? fileHash,
  }) async =>
      true;

  @override
  Future<bool> uninstallPlugin(String internalName) async => true;

  final Map<String, String> _cache = {};

  @override
  Future<String?> readCache(String key) async => _cache[key];

  @override
  Future<void> writeCache(String key, String value) async {
    _cache[key] = value;
  }
}

void main() {
  testWidgets('Shows clean retry state without extension/AniVortex mentions',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sceneBridgeClientProvider.overrideWithValue(
            _FakeBridgeClient(offline: true),
          ),
        ],
        child: const SceneApp(),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 3));

    expect(find.text('Retry'), findsOneWidget);
    expect(find.textContaining('AniVortex'), findsNothing);
    expect(find.textContaining('Extension'), findsNothing);
  });

  testWidgets('Stage -> Browse -> Detail -> Source picker without AniVortex UI',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sceneBridgeClientProvider.overrideWithValue(
            _FakeBridgeClient(offline: false),
          ),
        ],
        child: const SceneApp(),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 3));

    // Stage renders title uppercase and hides provider name
    expect(find.text('SAMPLE FILM'), findsOneWidget);
    expect(find.textContaining('AniVortex'), findsNothing);

    // Switch to Browse mode
    await tester.tap(find.text('Browse'));
    await tester.pumpAndSettle();
    expect(find.text('Trending'), findsOneWidget);
    expect(find.text('Sample Film'), findsWidgets);

    // Open Detail -> Play -> Source Picker
    await tester.tap(find.text('Sample Film').first);
    await tester.pumpAndSettle();
    expect(find.text('A cinematic test plot.'), findsOneWidget);
    expect(find.textContaining('AniVortex'), findsNothing);

    await tester.tap(find.widgetWithText(FilledButton, 'Play'));
    await tester.pumpAndSettle();
    expect(find.text('1080p Stream'), findsOneWidget);
  });
}
