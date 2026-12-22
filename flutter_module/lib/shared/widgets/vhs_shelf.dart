import 'package:flutter/material.dart';
import '../../app/theme/scene_tokens.dart';
import '../../data/bridge/scene_bridge.g.dart';
import 'scene_poster.dart';

/// Horizontal VHS Tape Shelf hero matching 02-home.png:
/// - Side tapes scaled down with vertical spine title + SCENE• / VHS marks
/// - Centre tape pulled forward, tilted -4° (-0.07 rad), with plastic sheen
/// - Warm wooden shelf plank underneath
class VhsShelf extends StatefulWidget {
  const VhsShelf({
    super.key,
    required this.items,
    required this.onCenterChanged,
    required this.onTapItem,
  });

  final List<MediaItem> items;
  final ValueChanged<MediaItem> onCenterChanged;
  final ValueChanged<MediaItem> onTapItem;

  @override
  State<VhsShelf> createState() => _VhsShelfState();
}

class _VhsShelfState extends State<VhsShelf> {
  late final PageController _ctrl;
  int _activeIndex = 0;

  @override
  void initState() {
    super.initState();
    _ctrl = PageController(viewportFraction: 0.48, initialPage: 0);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    if (widget.items.isEmpty) return const SizedBox.shrink();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 274,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              // Wooden shelf plank at bottom of tapes
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 24,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [p.shelfWoodLight, p.shelfWoodDark],
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x2817130E),
                        blurRadius: 16,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned.fill(
                bottom: 12,
                child: PageView.builder(
                  controller: _ctrl,
                  itemCount: widget.items.length,
                  onPageChanged: (idx) {
                    setState(() => _activeIndex = idx);
                    widget.onCenterChanged(widget.items[idx]);
                  },
                  itemBuilder: (ctx, idx) {
                    return AnimatedBuilder(
                      animation: _ctrl,
                      builder: (_, __) {
                        double delta = 0.0;
                        if (_ctrl.position.haveDimensions) {
                          delta = (_ctrl.page ?? _activeIndex.toDouble()) - idx;
                        } else {
                          delta = (_activeIndex - idx).toDouble();
                        }
                        final absDelta = delta.abs().clamp(0.0, 1.0);
                        final scale = 1.0 - (0.18 * absDelta);
                        final tilt = -0.07 * (1.0 - absDelta);
                        final yOffset = 10.0 * absDelta;
                        final isCenter = absDelta < 0.35;
                        final item = widget.items[idx];

                        return Transform.translate(
                          offset: Offset(0, yOffset),
                          child: Transform.rotate(
                            angle: tilt,
                            child: Transform.scale(
                              scale: scale,
                              child: GestureDetector(
                                onTap: () {
                                  if (isCenter) {
                                    widget.onTapItem(item);
                                  } else {
                                    _ctrl.animateToPage(
                                      idx,
                                      duration:
                                          const Duration(milliseconds: 350),
                                      curve: Curves.easeOutCubic,
                                    );
                                  }
                                },
                                child: _VhsTapeCase(
                                  item: item,
                                  isCenter: isCenter,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        // Page indicator dots
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            widget.items.length.clamp(0, 8),
            (idx) {
              final active = idx == _activeIndex;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: active ? 18 : 6,
                height: 5,
                decoration: BoxDecoration(
                  color: active ? p.cinemaRed : p.hairline,
                  borderRadius: BorderRadius.circular(99),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _VhsTapeCase extends StatelessWidget {
  const _VhsTapeCase({
    required this.item,
    required this.isCenter,
  });

  final MediaItem item;
  final bool isCenter;

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: p.paperRaised,
        boxShadow: [
          BoxShadow(
            color: const Color(0x3317130E),
            blurRadius: isCenter ? 24 : 10,
            offset: Offset(0, isCenter ? 10 : 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ScenePoster(item: item, borderRadius: 10),
            // Left spine strip for authentic VHS sleeve feel
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 24,
              child: Container(
                color: const Color(0xCC17130E),
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'PanFlix',
                      style: TextStyle(
                        color: Color(0xFFF4EDE1),
                        fontSize: 6,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: RotatedBox(
                          quarterTurns: 1,
                          child: Text(
                            item.title.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFF4EDE1),
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 3,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: const Color(0x99F4EDE1),
                          width: 0.8,
                        ),
                        borderRadius: BorderRadius.circular(2),
                      ),
                      child: const Text(
                        'VHS',
                        style: TextStyle(
                          color: Color(0xFFF4EDE1),
                          fontSize: 6,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Plastic-case diagonal sheen overlay
            if (isCenter)
              const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      stops: [0.0, 0.38, 0.55, 1.0],
                      colors: [
                        Color(0x18FFFFFF),
                        Color(0x05FFFFFF),
                        Color(0x14FFFFFF),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
