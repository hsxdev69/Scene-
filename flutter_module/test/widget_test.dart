import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scene_flutter_module/data/bridge/bridge_error.dart';
import 'package:scene_flutter_module/data/bridge/scene_bridge.g.dart';
import 'package:scene_flutter_module/data/bridge/scene_bridge_client.dart';
import 'package:scene_flutter_module/main.dart';

class _FakeBridgeClient implements SceneBridgeClient {
  _FakeBridgeClient({this.noExtensions = false});

  final bool noExtensions;

  @override
  Future<CoreInfo> getCoreInfo() async => CoreInfo(
        coreVersion: '4.9.1',
        pluginCount: noExtensions ? 0 : 1,
        bridgeVersion: 1,
      );

  @override
  Future<List<ProviderInfo>> listProviders() async {
    if (noExtensions) {
      throw const BridgeError(
        code: BridgeErrorCode.noExtensions,
        message: 'No extensions installed.',
      );
    }
    return [
      ProviderInfo(
        id: 'AniVortex',
        name: 'AniVortex',
        lang: 'en',
        supportedTypes: [MediaType.anime],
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
                title: 'Sample Title',
                type: MediaType.anime,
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
          providerId: 'AniVortex',
          title: 'Sample Title',
          type: MediaType.anime,
        ),
        plot: 'Test plot from provider.',
        tags: const ['Action'],
        comingSoon: false,
        actors: const [],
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
          name: '1080p MP4',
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
  Future<List<MediaItem>> search(String query, {String? providerId}) async =>
      const [];

  @override
  Future<List<RepoInfo>> listRepositories() async => [
        RepoInfo(
          name: 'Phisher Repo',
          url: 'https://example.com/phisher/repo.json',
        ),
      ];

  @override
  Future<List<RepoInfo>> addRepository(String url, {String? name}) async =>
      listRepositories();

  @override
  Future<void> removeRepository(String url) async {}

  @override
  Future<List<ExtensionPluginInfo>> listRepoPlugins(String repoUrl) async => [
        ExtensionPluginInfo(
          name: 'AniVortex',
          internalName: 'AniVortex',
          repoUrl: repoUrl,
          pluginUrl: 'https://example.com/AniVortex.cs3',
          version: 20,
          isInstalled: !noExtensions,
        ),
      ];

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
}

void main() {
  testWidgets('Shows designed no-extensions state when no plugins installed',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sceneBridgeClientProvider.overrideWithValue(
            _FakeBridgeClient(noExtensions: true),
          ),
        ],
        child: const SceneApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Add Repository / Install Extension'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Add Repository / Install Extension'));
    await tester.pumpAndSettle();
    expect(find.text('Extensions'), findsOneWidget);
    expect(find.text('Phisher Repo'), findsOneWidget);
    expect(find.text('AniVortex'), findsOneWidget);
  });

  testWidgets('Renders provider home section and reaches source picker + play',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sceneBridgeClientProvider.overrideWithValue(
            _FakeBridgeClient(noExtensions: false),
          ),
        ],
        child: const SceneApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Trending'), findsOneWidget);
    expect(find.text('Sample Title'), findsWidgets);

    await tester.tap(find.text('Sample Title').first);
    await tester.pumpAndSettle();
    expect(find.text('Play'), findsOneWidget);

    await tester.tap(find.text('Play'));
    await tester.pumpAndSettle();
    expect(find.text('1080p MP4'), findsOneWidget);

    await tester.tap(find.text('1080p MP4'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Played Sample Title: 42s'), findsOneWidget);
  });
}
