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
  Future<void> openLegacyExtensions();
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
  Future<void> openLegacyExtensions() => _guard(_api.openLegacyExtensions);
}

final sceneBridgeClientProvider = Provider<SceneBridgeClient>(
  (ref) => PigeonSceneBridgeClient(),
);
