import 'package:flutter/material.dart';

/// PanFlix splash — static panda image, only the loading bar animates.
/// Asset: assets/images/panflix_splash_clean.webp
class PanFlixSplashScreen extends StatefulWidget {
  final VoidCallback onDone;
  final Duration duration;
  const PanFlixSplashScreen({
    super.key,
    required this.onDone,
    this.duration = const Duration(milliseconds: 2400),
  });

  @override
  State<PanFlixSplashScreen> createState() => _PanFlixSplashScreenState();
}

class _PanFlixSplashScreenState extends State<PanFlixSplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fill;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _fill = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
    _controller.forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Scaffold(
      backgroundColor: const Color(0xFF120E0B),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/panflix_splash_clean.webp',
            fit: BoxFit.cover,
          ),
          Positioned(
            left: size.width * 0.195,
            right: size.width * 0.195,
            bottom: size.height * 0.0935,
            child: AnimatedBuilder(
              animation: _fill,
              builder: (context, _) {
                return Container(
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2E241C),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: _fill.value,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(99),
                        gradient: LinearGradient(
                          colors: const [
                            Color(0xFFD48914),
                            Color(0xFFF5A623),
                            Color(0xFFF7C86A),
                            Color(0xFFF5A623),
                          ],
                          begin: Alignment(-1 + _fill.value * 2, 0),
                          end: Alignment(1 + _fill.value * 2, 0),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
