import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/scene_tokens.dart';
import '../../data/catalogue/catalogue_repository.dart';

/// Style #1 — 35mm Projector Splash Screen.
/// Preloads catalogue while playing the intro, then invokes [onDone].
class SceneSplashScreen extends ConsumerStatefulWidget {
  const SceneSplashScreen({
    super.key,
    required this.onDone,
  });

  final VoidCallback onDone;

  @override
  ConsumerState<SceneSplashScreen> createState() => _SceneSplashScreenState();
}

class _SceneSplashScreenState extends ConsumerState<SceneSplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _introCtrl;
  late final AnimationController _loopCtrl;
  late final AnimationController _exitCtrl;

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

  bool _introDone = false;
  bool _dataReady = false;
  bool _exiting = false;

  @override
  void initState() {
    super.initState();
    _introCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    _loopCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();
    _exitCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );

    _beamAnim = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.04, 0.50, curve: Curves.easeOutCubic),
    );
    _ringScale = Tween<double>(begin: 0.4, end: 1.0).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.06, 0.42, curve: Curves.easeOutCubic),
      ),
    );
    _markScale = Tween<double>(begin: 0.52, end: 1.0).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.08, 0.44, curve: Curves.easeOutCubic),
      ),
    );
    _markRotate = Tween<double>(begin: -0.22, end: 0.0).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.08, 0.44, curve: Curves.easeOutCubic),
      ),
    );
    _markOpacity = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.08, 0.34, curve: Curves.easeOut),
    );
    _wordSlide = Tween<double>(begin: 44.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.24, 0.58, curve: Curves.easeOutCubic),
      ),
    );
    _wordOpacity = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.24, 0.52, curve: Curves.easeOut),
    );
    _sweepWidth = Tween<double>(begin: 0.0, end: 170.0).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.42, 0.74, curve: Curves.easeOutCubic),
      ),
    );
    _taglineOpacity = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.48, 0.72, curve: Curves.easeOut),
    );
    _cueProgress = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.50, 0.98, curve: Curves.easeInOut),
    );

    _introCtrl.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _introDone = true;
        _maybeFinish();
      }
    });
    _exitCtrl.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        widget.onDone();
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _introCtrl.forward();
    });
    _preloadCatalogue();
  }

  Future<void> _preloadCatalogue() async {
    final repo = ref.read(catalogueRepositoryProvider);
    try {
      final cached = await repo.getCachedHomeSections();
      if (cached.isEmpty) {
        await repo.getHomeSections();
      }
    } catch (_) {
      // Allow navigation into SceneShell where retry UI handles errors.
    } finally {
      if (mounted) {
        _dataReady = true;
        _maybeFinish();
      }
    }
  }

  void _maybeFinish() {
    if (_introDone && _dataReady && !_exiting && mounted) {
      _exiting = true;
      _exitCtrl.forward();
    }
  }

  @override
  void dispose() {
    _introCtrl.dispose();
    _loopCtrl.dispose();
    _exitCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SceneColors.bg,
      body: AnimatedBuilder(
        animation: Listenable.merge([_introCtrl, _loopCtrl, _exitCtrl]),
        builder: (context, _) {
          return Opacity(
            opacity: 1.0 - _exitCtrl.value,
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
                // Continuously rolling film sprocket rails
                Positioned(
                  left: 10,
                  top: 0,
                  bottom: 0,
                  width: 14,
                  child: Opacity(
                    opacity: _taglineOpacity.value * 0.75,
                    child: CustomPaint(
                      painter: _SprocketRailPainter(_loopCtrl.value),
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
                      painter: _SprocketRailPainter(_loopCtrl.value),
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
                            widthFactor: _dataReady
                                ? _cueProgress.value
                                : (_cueProgress.value * 0.85),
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
          );
        },
      ),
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
    final offset = (progress * step) % step;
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
