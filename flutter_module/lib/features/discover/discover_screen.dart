import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/scene_tokens.dart';
import '../../data/bridge/bridge_error.dart';
import '../../data/bridge/scene_bridge.g.dart';
import '../../data/catalogue/catalogue_repository.dart';
import '../../shared/widgets/scene_poster.dart';
import '../detail/detail_screen.dart';

class _MoodSpec {
  const _MoodSpec(this.label, this.query, this.icon);
  final String label;
  final String query;
  final IconData icon;
}

const _moods = [
  _MoodSpec('Adrenaline', 'action', Icons.bolt_rounded),
  _MoodSpec('Feel-Good', 'comedy', Icons.wb_sunny_rounded),
  _MoodSpec('Mind-Bending', 'thriller', Icons.psychology_rounded),
  _MoodSpec('Romance', 'romance', Icons.favorite_rounded),
  _MoodSpec('Dark', 'horror', Icons.nights_stay_rounded),
  _MoodSpec('Sci-Fi', 'sci-fi', Icons.rocket_launch_rounded),
];

class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key, required this.sections});

  final List<HomeSection> sections;

  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen> {
  String _selectedMood = _moods.first.label;
  List<MediaItem> _results = const [];
  bool _loading = false;
  String? _error;
  final _rng = Random();

  @override
  void initState() {
    super.initState();
    _loadMood(_moods.first);
  }

  Future<void> _loadMood(_MoodSpec mood) async {
    setState(() {
      _selectedMood = mood.label;
      _loading = true;
      _error = null;
    });
    try {
      final items =
          await ref.read(catalogueRepositoryProvider).search(mood.query);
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

  void _pickForMe() {
    final pool = _results.isNotEmpty
        ? _results
        : widget.sections.expand((s) => s.items).toList();
    if (pool.isEmpty) return;
    final picked = pool[_rng.nextInt(pool.length)];
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => DetailScreen(item: picked)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                SceneDimens.screenPadding,
                16,
                SceneDimens.screenPadding,
                16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Discover', style: textTheme.displayMedium),
                  const SizedBox(height: 6),
                  Text(
                    'Pick a mood or let PanFlix choose tonight’s watch.',
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _pickForMe,
                    icon: const Icon(Icons.casino_rounded),
                    label: const Text('Pick for Me'),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: _moods.map((mood) {
                      final active = mood.label == _selectedMood;
                      return ChoiceChip(
                        avatar: Icon(
                          mood.icon,
                          size: 16,
                          color: active ? SceneColors.bg : SceneColors.butter,
                        ),
                        label: Text(mood.label),
                        selected: active,
                        selectedColor: SceneColors.butter,
                        backgroundColor: SceneColors.surfaceRaised,
                        labelStyle: TextStyle(
                          color: active ? SceneColors.bg : SceneColors.cream,
                          fontWeight: FontWeight.w600,
                        ),
                        onSelected: (_) => _loadMood(mood),
                      );
                    }).toList(),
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
              child: Center(
                child: Text(_error!, style: textTheme.bodyMedium),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: SceneDimens.screenPadding,
                vertical: 8,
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
