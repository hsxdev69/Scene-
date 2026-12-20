import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/scene_tokens.dart';
import '../../data/bridge/bridge_error.dart';
import '../../data/bridge/scene_bridge.g.dart';
import '../../data/catalogue/catalogue_repository.dart';
import '../../shared/widgets/scene_poster.dart';
import '../detail/detail_screen.dart';

class PersonScreen extends ConsumerStatefulWidget {
  const PersonScreen({super.key, required this.actor});

  final Actor actor;

  @override
  ConsumerState<PersonScreen> createState() => _PersonScreenState();
}

class _PersonScreenState extends ConsumerState<PersonScreen> {
  List<MediaItem> _results = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMore();
  }

  Future<void> _loadMore() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items =
          await ref.read(catalogueRepositoryProvider).search(widget.actor.name);
      if (!mounted) return;
      setState(() {
        _results = items;
        _loading = false;
      });
    } on BridgeError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.humanMessage;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final initial = widget.actor.name.isNotEmpty
        ? widget.actor.name[0].toUpperCase()
        : '?';

    return Scaffold(
      backgroundColor: SceneColors.bg,
      appBar: AppBar(
        backgroundColor: SceneColors.bg,
        foregroundColor: SceneColors.cream,
        title: Text(widget.actor.name),
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(SceneDimens.screenPadding),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: SceneColors.surfaceRaised,
                    backgroundImage: widget.actor.imageUrl != null &&
                            widget.actor.imageUrl!.isNotEmpty
                        ? CachedNetworkImageProvider(widget.actor.imageUrl!)
                        : null,
                    child: (widget.actor.imageUrl == null ||
                            widget.actor.imageUrl!.isEmpty)
                        ? Text(
                            initial,
                            style: textTheme.titleLarge?.copyWith(
                              color: SceneColors.butter,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.actor.name, style: textTheme.titleLarge),
                        const SizedBox(height: 4),
                        Text(
                          'Search results for "${widget.actor.name}"',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_loading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: CircularProgressIndicator(color: SceneColors.butter),
              ),
            )
          else if (_error != null)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: Text(_error!, style: textTheme.bodyMedium)),
            )
          else if (_results.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Text(
                  'No matching titles found.',
                  style: textTheme.bodyMedium,
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: SceneDimens.screenPadding,
              ),
              sliver: SliverGrid(
                delegate: SliverChildBuilderDelegate(
                  (ctx, idx) {
                    final item = _results[idx];
                    return InkWell(
                      borderRadius:
                          BorderRadius.circular(SceneDimens.radiusPoster),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => DetailScreen(item: item),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: ScenePoster(item: item)),
                          const SizedBox(height: 6),
                          Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: SceneColors.cream,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                  childCount: _results.length,
                ),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  childAspectRatio: 0.62,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 12,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
