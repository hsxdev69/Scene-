import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scene_flutter_module/data/bridge/bridge_error.dart';
import 'package:scene_flutter_module/data/bridge/scene_bridge.g.dart';
import 'package:scene_flutter_module/data/bridge/scene_bridge_client.dart';
import 'package:scene_flutter_module/features/login/login_screen.dart';
import 'package:scene_flutter_module/features/search/search_screen.dart';
import 'package:scene_flutter_module/main.dart';
import 'package:scene_flutter_module/shared/widgets/scene_components.dart';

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
          name: 'Stream English',
          quality: '1080p',
          language: 'English',
          isDownloadable: true,
        ),
        StreamSource(
          id: 'src-2',
          name: 'Stream Hindi',
          quality: '1080p',
          language: 'Hindi',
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
    await tester.pumpAndSettle(const Duration(seconds: 4));

    expect(find.text('Retry'), findsOneWidget);
    expect(find.textContaining('AniVortex'), findsNothing);
    expect(find.textContaining('Extension'), findsNothing);
  });

  testWidgets(
      'Cream VHS Home -> Browse -> Detail -> Source picker -> Profile Appearance toggle',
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
    await tester.pumpAndSettle(const Duration(seconds: 4));

    // Cream VHS Home renders title and hides provider name
    expect(find.text('Sample Film'), findsWidgets);
    expect(find.textContaining('AniVortex'), findsNothing);
    expect(find.textContaining('Extension'), findsNothing);

    // Switch to Browse tab
    await tester.tap(find.text('Browse'));
    await tester.pumpAndSettle();
    expect(find.text('Browse by Mood'), findsOneWidget);
    expect(find.text('Sample Film'), findsWidgets);

    // Open Detail -> Play -> Source Picker
    await tester.ensureVisible(find.text('Sample Film').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sample Film').first);
    await tester.pumpAndSettle();
    expect(find.text('A cinematic test plot.'), findsOneWidget);
    expect(find.textContaining('AniVortex'), findsNothing);

    await tester.tap(find.text('Sources'));
    await tester.pumpAndSettle();
    expect(find.text('Select Stream'), findsOneWidget);
    expect(find.text('Hindi · 1'), findsOneWidget);
    expect(find.text('RECOMMENDED'), findsOneWidget);
    expect(find.text('Stream Hindi'), findsOneWidget);

    // Close source picker & go back to shell
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded).first);
    await tester.pumpAndSettle();

    // Switch to Profile tab & toggle Appearance to Dark Teal
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Cream Paper'), findsOneWidget);
    expect(find.textContaining('AniVortex'), findsNothing);
    expect(find.textContaining('Extension'), findsNothing);

    await tester.ensureVisible(find.text('Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark Teal'));
    await tester.pumpAndSettle();
    expect(find.text('Dark Teal'), findsOneWidget);
  });

  testWidgets('SceneAuthScreen renders login and signup modes', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SceneAuthScreen(
          onLogin: (_, __) async => null,
          onSignup: (_, __, ___) async => null,
        ),
      ),
    );
    await tester.pump();
    expect(find.text('PanFlix'), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Log in'), findsOneWidget);
  });

  testWidgets('Micro-transitions: segmented pill, liquid heart, hold to confirm, squash switch',
      (tester) async {
    var selected = 0;
    var fav = false;
    var confirmed = false;
    var toggled = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Column(
              children: [
                SceneSegmentedPillBar(
                  labels: const ['Hindi · 1', 'English · 1', 'All · 2'],
                  selectedIndex: selected,
                  onSelected: (i) => setState(() => selected = i),
                ),
                LiquidHeartButton(
                  isFavorite: fav,
                  onToggle: () => setState(() => fav = !fav),
                ),
                HoldToConfirmButton(
                  label: 'Hold to delete',
                  onConfirmed: () => confirmed = true,
                ),
                SceneSquashSwitch(
                  value: toggled,
                  onChanged: (v) => setState(() => toggled = v),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('English · 1'));
    await tester.pumpAndSettle();
    expect(selected, 1);

    await tester.tap(find.byType(LiquidHeartButton));
    await tester.pumpAndSettle();
    expect(fav, true);

    await tester.tap(find.byType(SceneSquashSwitch));
    await tester.pumpAndSettle();
    expect(toggled, true);

    final holdFinder = find.text('Hold to delete');
    final gesture = await tester.startGesture(tester.getCenter(holdFinder));
    await tester.pump(const Duration(milliseconds: 950));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(confirmed, true);
  });

  testWidgets('Search Expand unrolls from icon, filters live, and rolls back on Cancel',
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
    await tester.pumpAndSettle(const Duration(seconds: 4));

    await tester.tap(find.byIcon(Icons.search_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text('Search films, series, actors'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Sample');
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();
    expect(find.text('Sample Film'), findsAtLeastNWidgets(1));

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Search films, series, actors'), findsNothing);
  });

  test('Actor name variants, source priority, and 5 panda avatars', () {
    final repo = CatalogueRepository(_FakeBridgeClient(offline: false));
    expect(
      repo.buildActorNameVariants('Robert Downey Jr.'),
      equals(['Robert Downey Jr.', 'Robert Downey']),
    );
    expect(
      repo.buildActorNameVariants('Priyanka Chopra Jonas'),
      equals(['Priyanka Chopra Jonas', 'Priyanka Jonas']),
    );

    final sorted = sortPreferredSources([
      StreamSource(id: 'en_4k', name: 'English 4K', quality: '2160p', language: 'English'),
      StreamSource(id: 'hi_720', name: 'Hindi 720p', quality: '720p', language: 'Hindi'),
      StreamSource(id: 'hi_1080', name: 'Hindi Fast 1080p', quality: '1080p', language: 'Hindi'),
    ]);
    expect(sorted.first.id, equals('hi_1080'));

    expect(kPanFlixAvatars.length, equals(5));
    expect(kPanFlixAvatars.first.id, equals('male_popcorn'));
  });
}
