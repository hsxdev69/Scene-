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
  late final Animation<double> _ringScale;
  late final Animation<double> _markScale;
  late final Animation<double> _markRotate;
  late final Animation<double> _markOpacity;
  late final Animation<double> _wordSlide;
  late final Animation<double> _wordOpacity;
  late final Animation<double> _sweepWidth;
  late final Animation<double> _taglineOpacity;
  late final Animation<double> _cueProgress;
  late final Animation<double> _fadeOut;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );

    _beamAnim = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.04, 0.48, curve: Curves.easeOutCubic),
    );
    _ringScale = Tween<double>(begin: 0.4, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.05, 0.38, curve: Curves.easeOutCubic),
      ),
    );
    _markScale = Tween<double>(begin: 0.52, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.08, 0.40, curve: Curves.easeOutCubic),
      ),
    );
    _markRotate = Tween<double>(begin: -0.22, end: 0.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.08, 0.40, curve: Curves.easeOutCubic),
      ),
    );
    _markOpacity = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.08, 0.30, curve: Curves.easeOut),
    );
    _wordSlide = Tween<double>(begin: 44.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.22, 0.52, curve: Curves.easeOutCubic),
      ),
    );
    _wordOpacity = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.22, 0.46, curve: Curves.easeOut),
    );
    _sweepWidth = Tween<double>(begin: 0.0, end: 170.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.38, 0.68, curve: Curves.easeOutCubic),
      ),
    );
    _taglineOpacity = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.42, 0.64, curve: Curves.easeOut),
    );
    _cueProgress = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.45, 0.88, curve: Curves.easeInOut),
    );
    _fadeOut = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.88, 1.0, curve: Curves.easeInOut),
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
                  top: -90,
                  left: -90,
                  right: -90,
                  bottom: 60,
                  child: Opacity(
                    opacity: _beamAnim.value,
                    child: Transform.scale(
                      scaleY: 0.18 + 0.82 * _beamAnim.value,
                      alignment: Alignment.topCenter,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: const Alignment(0, -1),
                            radius: 1.15,
                            colors: [
                              SceneColors.butter.withValues(alpha: 0.34),
                              SceneColors.butter.withValues(alpha: 0.09),
                              SceneColors.coral.withValues(alpha: 0.03),
                              Colors.transparent,
                            ],
                            stops: const [0.0, 0.40, 0.60, 0.80],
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
                    opacity: _taglineOpacity.value * 0.75,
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
                    opacity: _taglineOpacity.value * 0.75,
                    child: CustomPaint(
                      painter: _SprocketRailPainter(_ctrl.value),
                    ),
                  ),
                ),
                // Center Aperture Ring + Emblem + Wordmark + Sweep
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 108,
                        height: 108,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Opacity(
                              opacity: _markOpacity.value * 0.65,
                              child: Container(
                                width: 104,
                                height: 104,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      SceneColors.butter.withValues(alpha: 0.34),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Opacity(
                              opacity: _markOpacity.value,
                              child: Transform.scale(
                                scale: _ringScale.value,
                                child: Container(
                                  width: 100,
                                  height: 100,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: SceneColors.butter
                                          .withValues(alpha: 0.45),
                                      width: 2,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Opacity(
                              opacity: _markOpacity.value,
                              child: Transform.rotate(
                                angle: _markRotate.value,
                                child: Transform.scale(
                                  scale: _markScale.value,
                                  child: Container(
                                    width: 68,
                                    height: 68,
                                    decoration: BoxDecoration(
                                      color: SceneColors.surface,
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: SceneColors.butter,
                                        width: 1.5,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: SceneColors.butter
                                              .withValues(alpha: 0.28),
                                          blurRadius: 32,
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
                          ],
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
                                fontSize: 54,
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
                      const SizedBox(height: 12),
                      Container(
                        width: _sweepWidth.value,
                        height: 2.5,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(99),
                          gradient: const LinearGradient(
                            colors: [
                              Colors.transparent,
                              SceneColors.butter,
                              SceneColors.coral,
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Opacity(
                        opacity: _taglineOpacity.value,
                        child: const Text(
                          'EVERY FILM IS A STAGE',
                          style: TextStyle(
                            color: SceneColors.creamMuted,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 3.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Bottom CURTAIN RISING progress bar
                Positioned(
                  bottom: 52,
                  left: 0,
                  right: 0,
                  child: Opacity(
                    opacity: _taglineOpacity.value,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 140,
                          height: 3,
                          decoration: BoxDecoration(
                            color: SceneColors.surfaceRaised,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: _cueProgress.value,
                            child: Container(
                              decoration: BoxDecoration(
                                color: SceneColors.butter,
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'CURTAIN RISING',
                          style: TextStyle(
                            color: SceneColors.creamMuted,
                            fontSize: 11,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ],
                    ),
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
