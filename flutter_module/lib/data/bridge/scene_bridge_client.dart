import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'bridge_error.dart';
import 'scene_bridge.g.dart';

abstract class SceneBridgeClient {
  Future<CoreInfo> getCoreInfo();
  Future<List<ProviderInfo>> listProviders();
  Future<HomePageResult> getHomeSections(String providerId, {int page = 1});
  Future<List<MediaItem>> search(String query, {String? providerId});
  Future<MediaDetail> loadDetail(String mediaId);
  Future<List<StreamSource>> loadSources(String mediaId, {String? episodeId});
  Future<PlaybackResult> play(
    String mediaId, {
    String? episodeId,
    String? sourceId,
    int? resumePositionMs,
  });
  Future<List<RepoInfo>> listRepositories();
  Future<List<RepoInfo>> addRepository(String url, {String? name});
  Future<void> removeRepository(String url);
  Future<List<ExtensionPluginInfo>> listRepoPlugins(String repoUrl);
  Future<bool> installPlugin({
    required String repoUrl,
    required String internalName,
    required String pluginUrl,
    String? fileHash,
  });
  Future<bool> uninstallPlugin(String internalName);
  Future<String?> readCache(String key);
  Future<void> writeCache(String key, String value);
}

class PigeonSceneBridgeClient implements SceneBridgeClient {
  PigeonSceneBridgeClient({SceneBridgeApi? api})
      : _api = api ?? SceneBridgeApi();

  final SceneBridgeApi _api;

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on PlatformException catch (e) {
      throw BridgeError.fromPlatformException(e);
    }
  }

  @override
  Future<CoreInfo> getCoreInfo() => _guard(_api.getCoreInfo);

  @override
  Future<List<ProviderInfo>> listProviders() => _guard(_api.listProviders);

  @override
  Future<HomePageResult> getHomeSections(String providerId, {int page = 1}) =>
      _guard(() => _api.getHomeSections(providerId, page));

  @override
  Future<List<MediaItem>> search(String query, {String? providerId}) =>
      _guard(() => _api.search(query, providerId));

  @override
  Future<MediaDetail> loadDetail(String mediaId) =>
      _guard(() => _api.loadDetail(mediaId));

  @override
  Future<List<StreamSource>> loadSources(String mediaId, {String? episodeId}) =>
      _guard(() => _api.loadSources(mediaId, episodeId));

  @override
  Future<PlaybackResult> play(
    String mediaId, {
    String? episodeId,
    String? sourceId,
    int? resumePositionMs,
  }) =>
      _guard(() => _api.play(mediaId, episodeId, sourceId, resumePositionMs));

  @override
  Future<List<RepoInfo>> listRepositories() => _guard(_api.listRepositories);

  @override
  Future<List<RepoInfo>> addRepository(String url, {String? name}) =>
      _guard(() => _api.addRepository(url, name));

  @override
  Future<void> removeRepository(String url) =>
      _guard(() => _api.removeRepository(url));

  @override
  Future<List<ExtensionPluginInfo>> listRepoPlugins(String repoUrl) =>
      _guard(() => _api.listRepoPlugins(repoUrl));

  @override
  Future<bool> installPlugin({
    required String repoUrl,
    required String internalName,
    required String pluginUrl,
    String? fileHash,
  }) =>
      _guard(
        () => _api.installPlugin(repoUrl, internalName, pluginUrl, fileHash),
      );

  @override
  Future<bool> uninstallPlugin(String internalName) =>
      _guard(() => _api.uninstallPlugin(internalName));

  @override
  Future<String?> readCache(String key) => _guard(() => _api.readCache(key));

  @override
  Future<void> writeCache(String key, String value) =>
      _guard(() => _api.writeCache(key, value));
}

final sceneBridgeClientProvider = Provider<SceneBridgeClient>(
  (ref) => PigeonSceneBridgeClient(),
);
