import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../app/theme/scene_tokens.dart';

/// Style #1 — 35mm Projector Splash Screen.
/// Plays while home catalogue preloads in parallel underneath.
class SceneSplashOverlay extends StatefulWidget {
  const SceneSplashOverlay({super.key, required this.onFinished});

  final VoidCallback onFinished;

  @override
  State<SceneSplashOverlay> createState() => _SceneSplashOverlayState();
}

class _SceneSplashOverlayState extends State<SceneSplashOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _beamAnim;
  late final Animation<double> _markScale;
  late final Animation<double> _markRotate;
  late final Animation<double> _markOpacity;
  late final Animation<double> _wordSlide;
  late final Animation<double> _wordOpacity;
  late final Animation<double> _taglineOpacity;
  late final Animation<double> _fadeOut;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2100),
    );

    _beamAnim = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.05, 0.55, curve: Curves.easeOutCubic),
    );
    _markScale = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.10, 0.48, curve: Curves.easeOutCubic),
      ),
    );
    _markRotate = Tween<double>(begin: -0.24, end: 0.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.10, 0.48, curve: Curves.easeOutCubic),
      ),
    );
    _markOpacity = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.10, 0.35, curve: Curves.easeOut),
    );
    _wordSlide = Tween<double>(begin: 34.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.28, 0.62, curve: Curves.easeOutCubic),
      ),
    );
    _wordOpacity = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.28, 0.56, curve: Curves.easeOut),
    );
    _taglineOpacity = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.48, 0.72, curve: Curves.easeOut),
    );
    _fadeOut = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.84, 1.0, curve: Curves.easeInOut),
      ),
    );

    _ctrl.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        widget.onFinished();
      }
    });
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        return Opacity(
          opacity: _fadeOut.value,
          child: Container(
            color: SceneColors.bg,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 35mm Projector beam from top
                Positioned(
                  top: -80,
                  left: -80,
                  right: -80,
                  bottom: 80,
                  child: Opacity(
                    opacity: _beamAnim.value,
                    child: Transform.scale(
                      scaleY: 0.2 + 0.8 * _beamAnim.value,
                      alignment: Alignment.topCenter,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: const Alignment(0, -1),
                            radius: 1.15,
                            colors: [
                              SceneColors.butter.withValues(alpha: 0.28),
                              SceneColors.butter.withValues(alpha: 0.06),
                              Colors.transparent,
                            ],
                            stops: const [0.0, 0.45, 0.78],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // Film sprocket rails on left & right
                Positioned(
                  left: 10,
                  top: 0,
                  bottom: 0,
                  width: 14,
                  child: Opacity(
                    opacity: _taglineOpacity.value * 0.6,
                    child: CustomPaint(
                      painter: _SprocketRailPainter(_ctrl.value),
                    ),
                  ),
                ),
                Positioned(
                  right: 10,
                  top: 0,
                  bottom: 0,
                  width: 14,
                  child: Opacity(
                    opacity: _taglineOpacity.value * 0.6,
                    child: CustomPaint(
                      painter: _SprocketRailPainter(_ctrl.value),
                    ),
                  ),
                ),
                // Center Emblem + Wordmark
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Opacity(
                        opacity: _markOpacity.value,
                        child: Transform.rotate(
                          angle: _markRotate.value,
                          child: Transform.scale(
                            scale: _markScale.value,
                            child: Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                color: SceneColors.surface,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: SceneColors.butter,
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: SceneColors.butter
                                        .withValues(alpha: 0.25),
                                    blurRadius: 34,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.play_arrow_rounded,
                                color: SceneColors.butter,
                                size: 40,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      Opacity(
                        opacity: _wordOpacity.value,
                        child: Transform.translate(
                          offset: Offset(0, _wordSlide.value),
                          child: RichText(
                            text: const TextSpan(
                              style: TextStyle(
                                fontSize: 52,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 8,
                                color: SceneColors.cream,
                              ),
                              children: [
                                TextSpan(text: 'SCEN'),
                                TextSpan(
                                  text: 'E',
                                  style: TextStyle(color: SceneColors.butter),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Opacity(
                        opacity: _taglineOpacity.value,
                        child: const Text(
                          'EVERY FILM IS A STAGE',
                          style: TextStyle(
                            color: SceneColors.creamMuted,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 3.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SprocketRailPainter extends CustomPainter {
  _SprocketRailPainter(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = SceneColors.cream.withValues(alpha: 0.08);
    const step = 36.0;
    final offset = (progress * step * 2) % step;
    for (var y = -step + offset; y < size.height + step; y += step) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(2, y, math.max(8, size.width - 4), 12),
          const Radius.circular(2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SprocketRailPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
