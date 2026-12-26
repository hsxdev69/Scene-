import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DownloadRecord {
  const DownloadRecord({
    required this.id,
    required this.mediaId,
    this.episodeId,
    required this.title,
    required this.subtitle,
    this.posterUrl,
    required this.status,
    required this.downloadedBytes,
    required this.totalBytes,
    required this.progress,
    this.error,
  });

  final String id;
  final String mediaId;
  final String? episodeId;
  final String title;
  final String subtitle;
  final String? posterUrl;
  final String status; // downloading | paused | completed | failed
  final int downloadedBytes;
  final int totalBytes;
  final double progress;
  final String? error;

  bool get isCompleted => status == 'completed';
  bool get isDownloading => status == 'downloading';
  bool get isPaused => status == 'paused';
  bool get isFailed => status == 'failed';

  factory DownloadRecord.fromMap(Map<Object?, Object?> m) {
    return DownloadRecord(
      id: (m['id'] ?? '').toString(),
      mediaId: (m['mediaId'] ?? '').toString(),
      episodeId: m['episodeId']?.toString(),
      title: (m['title'] ?? '').toString(),
      subtitle: (m['subtitle'] ?? '').toString(),
      posterUrl: m['posterUrl']?.toString(),
      status: (m['status'] ?? 'downloading').toString(),
      downloadedBytes: (m['downloadedBytes'] as num?)?.toInt() ?? 0,
      totalBytes: (m['totalBytes'] as num?)?.toInt() ?? 0,
      progress: (m['progress'] as num?)?.toDouble() ?? 0.0,
      error: m['error']?.toString(),
    );
  }
}

class DownloadsNotifier extends StateNotifier<List<DownloadRecord>> {
  DownloadsNotifier() : super(const []) {
    refresh();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (state.any((d) => d.isDownloading)) {
        refresh();
      }
    });
  }

  static const MethodChannel _ch = MethodChannel('com.harshal.panflix/downloads');
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    try {
      final raw = await _ch.invokeMethod<List<dynamic>>('listDownloads');
      if (raw == null || !mounted) return;
      state = raw
          .whereType<Map<Object?, Object?>>()
          .map(DownloadRecord.fromMap)
          .toList();
    } catch (_) {}
  }

  Future<String?> startDownload({
    required String mediaId,
    String? episodeId,
    required String title,
    required String subtitle,
    String? posterUrl,
  }) async {
    try {
      await _ch.invokeMethod<String>('startDownload', {
        'mediaId': mediaId,
        'episodeId': episodeId,
        'title': title,
        'subtitle': subtitle,
        'posterUrl': posterUrl,
      });
      await refresh();
      return null;
    } on PlatformException catch (e) {
      return e.message ?? 'Could not start download';
    } catch (e) {
      return e.toString();
    }
  }

  Future<void> pause(String id) async {
    try {
      await _ch.invokeMethod('pauseDownload', {'id': id});
      await refresh();
    } catch (_) {}
  }

  Future<void> resume(String id) async {
    try {
      await _ch.invokeMethod('resumeDownload', {'id': id});
      await refresh();
    } catch (_) {}
  }

  Future<void> cancel(String id) async {
    try {
      await _ch.invokeMethod('cancelDownload', {'id': id});
      await refresh();
    } catch (_) {}
  }

  Future<void> delete(String id) async {
    try {
      await _ch.invokeMethod('deleteDownload', {'id': id});
      await refresh();
    } catch (_) {}
  }

  Future<String?> playOffline(String id) async {
    try {
      await _ch.invokeMethod('playOffline', {'id': id});
      return null;
    } on PlatformException catch (e) {
      return e.message ?? 'Unable to play downloaded file';
    } catch (e) {
      return e.toString();
    }
  }
}

final downloadsProvider =
    StateNotifierProvider<DownloadsNotifier, List<DownloadRecord>>(
  (ref) => DownloadsNotifier(),
);

String formatBytes(int bytes) {
  if (bytes <= 0) return '0 MB';
  final mb = bytes / (1024 * 1024);
  if (mb >= 1024) {
    return '${(mb / 1024).toStringAsFixed(2)} GB';
  }
  return '${mb.toStringAsFixed(1)} MB';
}
