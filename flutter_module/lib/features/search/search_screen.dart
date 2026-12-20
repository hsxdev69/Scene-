import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/scene_tokens.dart';
import '../../data/bridge/bridge_error.dart';
import '../../data/bridge/scene_bridge.g.dart';
import '../../data/catalogue/catalogue_repository.dart';
import '../../shared/widgets/scene_poster.dart';
import '../detail/detail_screen.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key, required this.sections});

  final List<HomeSection> sections;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  List<MediaItem>? _results;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _results = null;
        _error = null;
        _loading = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () {
      _executeSearch(trimmed);
    });
  }

  Future<void> _executeSearch(String query) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    ref.read(searchHistoryProvider.notifier).update((list) {
      final next = [query, ...list.where((q) => q != query)];
      return next.take(8).toList();
    });
    try {
      final items =
          await ref.read(catalogueRepositoryProvider).search(query);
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
    final history = ref.watch(searchHistoryProvider);
    final trending = widget.sections.isNotEmpty
        ? widget.sections.first.items.take(12).toList()
        : <MediaItem>[];

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              SceneDimens.screenPadding,
              16,
              SceneDimens.screenPadding,
              12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Search', style: textTheme.displayMedium),
                const SizedBox(height: 12),
                TextField(
                  controller: _controller,
                  onChanged: _onQueryChanged,
                  onSubmitted: (v) {
                    if (v.trim().isNotEmpty) _executeSearch(v.trim());
                  },
                  style: const TextStyle(color: SceneColors.cream),
                  decoration: InputDecoration(
                    hintText: 'Movies, series, anime…',
                    hintStyle: const TextStyle(color: SceneColors.creamMuted),
                    filled: true,
                    fillColor: SceneColors.surface,
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: SceneColors.creamMuted,
                    ),
                    suffixIcon: _controller.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(
                              Icons.clear_rounded,
                              color: SceneColors.creamMuted,
                            ),
                            onPressed: () {
                              _controller.clear();
                              _onQueryChanged('');
                            },
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(SceneDimens.radiusButton),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: SceneColors.butter),
                  )
                : _error != null
                    ? Center(child: Text(_error!, style: textTheme.bodyMedium))
                    : _results != null
                        ? _results!.isEmpty
                            ? Center(
                                child: Text(
                                  'No titles matched your search.',
                                  style: textTheme.bodyMedium,
                                ),
                              )
                            : GridView.builder(
                                padding: const EdgeInsets.all(
                                  SceneDimens.screenPadding,
                                ),
                                itemCount: _results!.length,
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  childAspectRatio: 0.62,
                                  crossAxisSpacing: 10,
                                  mainAxisSpacing: 12,
                                ),
                                itemBuilder: (_, idx) {
                                  final item = _results![idx];
                                  return _SearchTile(item: item);
                                },
                              )
                        : ListView(
                            padding: const EdgeInsets.symmetric(
                              horizontal: SceneDimens.screenPadding,
                            ),
                            children: [
                              if (history.isNotEmpty) ...[
                                Text('Recent', style: textTheme.titleLarge),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  children: history
                                      .map(
                                        (q) => ActionChip(
                                          label: Text(q),
                                          backgroundColor:
                                              SceneColors.surfaceRaised,
                                          labelStyle: const TextStyle(
                                            color: SceneColors.cream,
                                          ),
                                          onPressed: () {
                                            _controller.text = q;
                                            _executeSearch(q);
                                          },
                                        ),
                                      )
                                      .toList(),
                                ),
                                const SizedBox(height: 20),
                              ],
                              if (trending.isNotEmpty) ...[
                                Text('Trending Now', style: textTheme.titleLarge),
                                const SizedBox(height: 12),
                                GridView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  itemCount: trending.length,
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 3,
                                    childAspectRatio: 0.62,
                                    crossAxisSpacing: 10,
                                    mainAxisSpacing: 12,
                                  ),
                                  itemBuilder: (_, idx) =>
                                      _SearchTile(item: trending[idx]),
                                ),
                              ],
                            ],
                          ),
          ),
        ],
      ),
    );
  }
}

class _SearchTile extends StatelessWidget {
  const _SearchTile({required this.item});

  final MediaItem item;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(SceneDimens.radiusPoster),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => DetailScreen(item: item)),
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
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: SceneColors.cream,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}
