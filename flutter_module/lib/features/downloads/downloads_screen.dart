import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/scene_tokens.dart';
import '../../data/downloads/download_repository.dart';
import '../../shared/widgets/scene_components.dart';

class DownloadsScreen extends ConsumerWidget {
  const DownloadsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scene = context.scene;
    final items = ref.watch(downloadsProvider);
    final notifier = ref.read(downloadsProvider.notifier);
    final totalBytes =
        items.fold<int>(0, (sum, it) => sum + it.downloadedBytes);

    return Scaffold(
      backgroundColor: scene.paper,
      body: SafeArea(
        child: RefreshIndicator(
          color: scene.cinemaRed,
          backgroundColor: scene.paperRaised,
          onRefresh: notifier.refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text(
                    'Downloads',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: scene.ink,
                      letterSpacing: -0.6,
                    ),
                  ),
                  Text(
                    '•',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: scene.cinemaRed,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: scene.paperRaised,
                  borderRadius: BorderRadius.circular(SceneDimens.radiusCard),
                  border: Border.all(color: scene.hairline),
                  boxShadow: const [SceneDimens.warmShadow],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          'Offline Tape Storage',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: scene.ink,
                          ),
                        ),
                        Text(
                          '${formatBytes(totalBytes)} used',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: scene.inkMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: totalBytes == 0
                            ? 0.0
                            : (items.where((e) => e.isCompleted).length /
                                    items.length)
                                .clamp(0.05, 1.0),
                        minHeight: 7,
                        backgroundColor: scene.hairline,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(scene.cinemaRed),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      items.isEmpty
                          ? 'Ready for offline viewing when you save titles.'
                          : '${items.where((e) => e.isCompleted).length} of ${items.length} ready offline in app storage.',
                      style: TextStyle(
                        fontSize: 12,
                        color: scene.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (items.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 40),
                  child: SceneEmptyState(
                    icon: Icons.download_for_offline_outlined,
                    title: 'No offline tapes yet',
                    subtitle:
                        'Titles you download for flights or commutes will sit neatly right here.',
                  ),
                )
              else
                ...items.map((rec) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: InkWell(
                      onTap: rec.isCompleted
                          ? () async {
                              final err = await notifier.playOffline(rec.id);
                              if (err != null && context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    backgroundColor: scene.paperRaised,
                                    content: Text(
                                      err,
                                      style: TextStyle(color: scene.ink),
                                    ),
                                  ),
                                );
                              }
                            }
                          : null,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: scene.paperRaised,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: scene.hairline),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  rec.isCompleted
                                      ? Icons.play_circle_filled_rounded
                                      : (rec.isPaused
                                          ? Icons.pause_circle_outline_rounded
                                          : Icons.downloading_rounded),
                                  color: rec.isFailed
                                      ? scene.inkMuted
                                      : scene.cinemaRed,
                                  size: 28,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        rec.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: 'serif',
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15,
                                          color: scene.ink,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        rec.isCompleted
                                            ? 'Offline • ${formatBytes(rec.downloadedBytes)}'
                                            : (rec.isFailed
                                                ? (rec.error ?? 'Failed')
                                                : '${rec.status.toUpperCase()} • ${(rec.progress * 100).round()}% • ${formatBytes(rec.downloadedBytes)}'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: scene.inkMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (rec.isDownloading)
                                  IconButton(
                                    tooltip: 'Pause',
                                    icon: Icon(Icons.pause_rounded,
                                        color: scene.ink),
                                    onPressed: () => notifier.pause(rec.id),
                                  )
                                else if (rec.isPaused || rec.isFailed)
                                  IconButton(
                                    tooltip: 'Resume',
                                    icon: Icon(Icons.play_arrow_rounded,
                                        color: scene.cinemaRed),
                                    onPressed: () => notifier.resume(rec.id),
                                  ),
                                IconButton(
                                  tooltip: rec.isCompleted ? 'Delete' : 'Cancel',
                                  icon: Icon(Icons.delete_outline_rounded,
                                      color: scene.inkMuted),
                                  onPressed: () => rec.isCompleted
                                      ? notifier.delete(rec.id)
                                      : notifier.cancel(rec.id),
                                ),
                              ],
                            ),
                            if (!rec.isCompleted) ...[
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: rec.progress > 0 ? rec.progress : null,
                                  minHeight: 4,
                                  backgroundColor: scene.hairline,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    scene.cinemaRed,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}
