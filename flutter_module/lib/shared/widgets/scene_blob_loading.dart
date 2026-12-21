// SCENE — Morphing Blob loading (Flutter, no packages)
import 'dart:math' as math;
import 'package:flutter/material.dart';

class SceneBlobLoading extends StatefulWidget {
  final double size;
  const SceneBlobLoading({super.key, this.size = 25});

  @override
  State<SceneBlobLoading> createState() => _SceneBlobLoadingState();
}

class _SceneBlobLoadingState extends State<SceneBlobLoading>
    with TickerProviderStateMixin {
  late final AnimationController _morph;
  late final AnimationController _spin;

  @override
  void initState() {
    super.initState();
    _morph = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..repeat();
  }

  @override
  void dispose() {
    _morph.dispose();
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final glow = widget.size * 1.95;
    return Container(
      color: Colors.black,
      alignment: Alignment.center,
      child: AnimatedBuilder(
        animation: Listenable.merge([_morph, _spin]),
        builder: (context, _) {
          final pulse = 0.85 + 0.3 * Curves.easeInOut.transform(_morph.value);
          return Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: glow * pulse,
                height: glow * pulse,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0.20),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
              Transform.rotate(
                angle: _spin.value * 2 * math.pi,
                child: CustomPaint(
                  size: Size.square(widget.size),
                  painter: _BlobPainter(_morph.value),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _BlobPainter extends CustomPainter {
  final double t;
  _BlobPainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2;

    double corner(double phase) =>
        r * (0.72 + 0.28 * math.sin((t + phase) * 2 * math.pi));

    final path = Path()
      ..moveTo(c.dx, c.dy - corner(0.0))
      ..quadraticBezierTo(
          c.dx + corner(0.25), c.dy - corner(0.25), c.dx + corner(0.5), c.dy)
      ..quadraticBezierTo(
          c.dx + corner(0.75), c.dy + corner(0.75), c.dx, c.dy + corner(0.5))
      ..quadraticBezierTo(
          c.dx - corner(0.25), c.dy + corner(0.25), c.dx - corner(0.5), c.dy)
      ..quadraticBezierTo(
          c.dx - corner(0.75), c.dy - corner(0.75), c.dx, c.dy - corner(0.0))
      ..close();

    canvas.drawPath(path, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_BlobPainter old) => old.t != t;
}
