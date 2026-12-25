// SCENE — Login / Signup (reel-inspired animation, NO OTP)
// Inspired by the DailyFlutterUI reel's motion ideas (wave header morph,
// floating labels, blob-ring loader, success seal, error shake) — rebuilt
// original in SCENE cream/red. No packages needed.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/catalogue/catalogue_repository.dart';

typedef LoginFn = Future<String?> Function(String email, String password);
typedef SignupFn = Future<String?> Function(
    String name, String email, String password);

/// Riverpod-wired wrapper so callers like [ProfileSettingsScreen] can push
/// [LoginScreen] and update [userProfileProvider] on login, signup, or guest.
class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key, this.onAuthenticated});

  final VoidCallback? onAuthenticated;

  void _finish(BuildContext context) {
    if (onAuthenticated != null) {
      onAuthenticated!();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SceneAuthScreen(
      onLogin: (email, password) async {
        final displayName = email.contains('@')
            ? email.split('@').first
            : 'Cinema Member';
        ref.read(userProfileProvider.notifier).state = UserProfile(
          name: displayName,
          email: email,
          isGuest: false,
        );
        return null;
      },
      onSignup: (name, email, password) async {
        ref.read(userProfileProvider.notifier).state = UserProfile(
          name: name,
          email: email,
          isGuest: false,
        );
        return null;
      },
      onGuest: () {
        ref.read(userProfileProvider.notifier).state = const UserProfile(
          name: 'Guest Viewer',
          email: 'guest@scene.film',
          isGuest: true,
        );
        _finish(context);
      },
      onSuccess: () => _finish(context),
    );
  }
}

class SceneAuthScreen extends StatefulWidget {
  final LoginFn onLogin;
  final SignupFn onSignup;
  final VoidCallback? onGuest;
  final VoidCallback? onSuccess;
  const SceneAuthScreen({
    super.key,
    required this.onLogin,
    required this.onSignup,
    this.onGuest,
    this.onSuccess,
  });

  @override
  State<SceneAuthScreen> createState() => _SceneAuthScreenState();
}

enum _Phase { form, checking, success }

class _SceneAuthScreenState extends State<SceneAuthScreen>
    with TickerProviderStateMixin {
  static const paper = Color(0xFF120E0B);
  static const paperRaised = Color(0xFF1C1612);
  static const ink = Color(0xFFF7EFE4);
  static const inkMuted = Color(0xFFAE9C88);
  static const hairline = Color(0xFF332820);
  static const red = Color(0xFFF5A623);
  static const onAccent = Color(0xFF140F0B);

  bool _isLogin = true;
  _Phase _phase = _Phase.form;
  bool _obscure = true;
  String? _error;

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  late final AnimationController _wave; // header ribbon drift
  late final AnimationController _morph; // login<->signup / checking morph
  late final AnimationController _shake; // error wave shake
  late final AnimationController _loader; // blob ring rotation
  late final AnimationController _seal; // success seal + check draw

  @override
  void initState() {
    super.initState();
    _wave =
        AnimationController(vsync: this, duration: const Duration(seconds: 6))
          ..repeat();
    _morph = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 650));
    _shake = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 550));
    _loader = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1100))
      ..repeat();
    _seal = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 700));
  }

  @override
  void dispose() {
    _wave.dispose();
    _morph.dispose();
    _shake.dispose();
    _loader.dispose();
    _seal.dispose();
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _toggleMode() {
    setState(() {
      _isLogin = !_isLogin;
      _error = null;
    });
    _morph.forward(from: 0);
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final password = _password.text;
    String? err;
    if (!_isLogin && _name.text.trim().isEmpty) err = 'Naam likho';
    if (err == null && !email.contains('@')) err = 'Sahi email likho';
    if (err == null && password.length < 6) {
      err = 'Password kam se kam 6 akshar';
    }
    if (err != null) {
      setState(() => _error = err);
      _shake.forward(from: 0);
      return;
    }
    setState(() {
      _phase = _Phase.checking;
      _error = null;
    });
    _morph.forward(from: 0);
    final result = _isLogin
        ? await widget.onLogin(email, password)
        : await widget.onSignup(_name.text.trim(), email, password);
    if (!mounted) return;
    if (result == null) {
      setState(() => _phase = _Phase.success);
      _seal.forward(from: 0);
      await Future.delayed(const Duration(milliseconds: 1400));
      if (mounted) widget.onSuccess?.call();
    } else {
      setState(() {
        _phase = _Phase.form;
        _error = result;
      });
      _shake.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: paper,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: Listenable.merge([_wave, _morph, _shake, _loader, _seal]),
          builder: (context, _) {
            final shakeX =
                math.sin(_shake.value * math.pi * 4) * 8 * (1 - _shake.value);
            return Column(
              children: [
                _header(),
                Expanded(
                  child: _phase == _Phase.form
                      ? Transform.translate(
                          offset: Offset(shakeX, 0), child: _form())
                      : _status(),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  // Dark ink header with flowing red/amber ribbons (reel's wave header,
  // SCENE colours). Height shrinks during checking/success (morph feel).
  Widget _header() {
    final shrink = _phase == _Phase.form ? 0.0 : 1.0;
    final height = 230 - 90 * Curves.easeOutCubic.transform(shrink);
    final canPop = Navigator.of(context).canPop();
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _RibbonPainter(_wave.value, _morph.value),
        child: Stack(
          children: [
            if (canPop && _phase == _Phase.form)
              Positioned(
                top: 8,
                right: 8,
                child: IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, color: paper),
                ),
              ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'PanFlix',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 40 - 10 * shrink,
                      letterSpacing: 6,
                      color: paper,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'REWIND • STREAM • REPEAT',
                    style: TextStyle(
                      fontSize: 10,
                      letterSpacing: 3,
                      color: paper.withValues(alpha: 0.75),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _form() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 30, 28, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            child: Text(
              _isLogin ? 'Welcome back' : 'Join PanFlix',
              key: ValueKey(_isLogin),
              style: const TextStyle(
                fontFamily: 'serif',
                fontSize: 32,
                fontWeight: FontWeight.w600,
                color: ink,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _isLogin
                ? 'Pick up right where you left off.'
                : 'Your shelf is waiting.',
            style: const TextStyle(color: inkMuted, fontSize: 14),
          ),
          const SizedBox(height: 28),
          AnimatedSize(
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeOutCubic,
            child: _isLogin
                ? const SizedBox.shrink()
                : Column(children: [
                    _field(_name, 'Name', Icons.person_outline),
                    const SizedBox(height: 20),
                  ]),
          ),
          _field(_email, 'Email', Icons.mail_outline,
              keyboard: TextInputType.emailAddress),
          const SizedBox(height: 20),
          _field(_password, 'Password', Icons.lock_outline,
              obscure: _obscure,
              suffix: IconButton(
                icon: Icon(
                    _obscure ? Icons.visibility_off : Icons.visibility,
                    color: inkMuted,
                    size: 20),
                onPressed: () => setState(() => _obscure = !_obscure),
              )),
          if (_isLogin)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Use your email & password or Continue as guest'),
                    ),
                  );
                },
                child: const Text('Forgot password?',
                    style: TextStyle(color: red, fontSize: 13)),
              ),
            ),
          if (_error != null) ...[
            const SizedBox(height: 4),
            Text(_error!, style: const TextStyle(color: red, fontSize: 13)),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton(
              onPressed: _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: red,
                foregroundColor: onAccent,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
              child: Text(_isLogin ? 'Log in' : 'Create account',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w600)),
            ),
          ),
          const SizedBox(height: 22),
          const Row(children: [
            Expanded(child: Divider(color: hairline)),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Text('or continue with',
                  style: TextStyle(color: inkMuted, fontSize: 12)),
            ),
            Expanded(child: Divider(color: hairline)),
          ]),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: widget.onGuest,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ink,
                    side: const BorderSide(color: hairline),
                    backgroundColor: paperRaised,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('Continue as guest'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 26),
          Center(
            child: GestureDetector(
              onTap: _toggleMode,
              child: RichText(
                text: TextSpan(
                  style: const TextStyle(color: inkMuted, fontSize: 14),
                  children: [
                    TextSpan(
                        text: _isLogin
                            ? 'New here? '
                            : 'Already have an account? '),
                    TextSpan(
                      text: _isLogin ? 'Sign up' : 'Log in',
                      style: const TextStyle(
                          color: red, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Underline field with floating label (reel style), red when focused.
  Widget _field(TextEditingController c, String label, IconData icon,
      {bool obscure = false, Widget? suffix, TextInputType? keyboard}) {
    return TextField(
      controller: c,
      obscureText: obscure,
      keyboardType: keyboard,
      style: const TextStyle(color: ink, fontSize: 16),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: inkMuted),
        floatingLabelStyle: const TextStyle(color: red),
        prefixIcon: Icon(icon, color: inkMuted, size: 20),
        suffixIcon: suffix,
        enabledBorder: const UnderlineInputBorder(
            borderSide: BorderSide(color: hairline)),
        focusedBorder: const UnderlineInputBorder(
            borderSide: BorderSide(color: red, width: 1.6)),
        errorBorder:
            const UnderlineInputBorder(borderSide: BorderSide(color: red)),
      ),
    );
  }

  // Checking = six blobs in a rotating ring (reel's loader, SCENE colours).
  // Success = scalloped red seal with check drawing in.
  Widget _status() {
    final checking = _phase == _Phase.checking;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 150,
            height: 150,
            child: CustomPaint(
              painter: checking
                  ? _BlobRingPainter(_loader.value)
                  : _SealPainter(_seal.value),
            ),
          ),
          const SizedBox(height: 28),
          Text(
            checking
                ? (_isLogin ? 'Checking your details' : 'Creating your shelf')
                : "You're in",
            style: const TextStyle(
              fontFamily: 'serif',
              fontSize: 26,
              fontWeight: FontWeight.w600,
              color: ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            checking ? 'Ek pal…' : "That's it — you're all set.",
            style: const TextStyle(color: inkMuted, fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class _RibbonPainter extends CustomPainter {
  final double t; // drift 0..1
  final double morph; // twist amount on mode change
  _RibbonPainter(this.t, this.morph);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
        Offset.zero & size, Paint()..color = const Color(0xFF120E0B));
    final ribbons = [
      (const Color(0xFFF5A623), 0.30, 46.0),
      (const Color(0xFFE85D4A), 0.55, 34.0),
      (const Color(0xFF6B4214), 0.78, 52.0),
    ];
    for (int i = 0; i < ribbons.length; i++) {
      final (color, baseY, amp) = ribbons[i];
      final path = Path()..moveTo(0, size.height);
      for (double x = 0; x <= size.width; x += 8) {
        final y = size.height * baseY +
            math.sin((x / size.width * 2 + t * 2 + i) * math.pi) * amp * 0.4 +
            math.sin(morph * math.pi) * 18 * math.sin(x / size.width * math.pi);
        path.lineTo(x, y);
      }
      path
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(
          path, Paint()..color = color.withValues(alpha: 0.55));
    }
    // sprocket dots along bottom edge (film strip nod)
    final dot = Paint()..color = const Color(0xFFF7EFE4).withValues(alpha: 0.45);
    for (double x = 14; x < size.width; x += 26) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(x, size.height - 14, 10, 6),
            const Radius.circular(2)),
        dot,
      );
    }
  }

  @override
  bool shouldRepaint(_RibbonPainter old) => old.t != t || old.morph != morph;
}

class _BlobRingPainter extends CustomPainter {
  final double t;
  _BlobRingPainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height / 2);
    for (int i = 0; i < 6; i++) {
      final angle = (i / 6 + t) * 2 * math.pi;
      final pos = centre + Offset(math.cos(angle), math.sin(angle)) * 46;
      final isHead = i == 0;
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(angle + math.pi / 2);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 26, height: 40),
        Paint()
          ..color = isHead
              ? const Color(0xFFF5A623)
              : const Color(0xFFF5A623).withValues(alpha: 0.25 + i * 0.09),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BlobRingPainter old) => old.t != t;
}

class _SealPainter extends CustomPainter {
  final double t;
  _SealPainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height / 2);
    final scale = Curves.elasticOut.transform(t.clamp(0.0, 1.0));
    final path = Path();
    const bumps = 12;
    for (int i = 0; i <= bumps * 2; i++) {
      final angle = i / (bumps * 2) * 2 * math.pi;
      final r = (i.isEven ? 62.0 : 54.0) * scale;
      final p = centre + Offset(math.cos(angle), math.sin(angle)) * r;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = const Color(0xFFF5A623));
    // check draws in during second half
    final draw = ((t - 0.35) / 0.65).clamp(0.0, 1.0);
    if (draw > 0) {
      final check = Path()
        ..moveTo(centre.dx - 26, centre.dy + 2)
        ..lineTo(centre.dx - 8, centre.dy + 20)
        ..lineTo(centre.dx + 30, centre.dy - 22);
      final metric = check.computeMetrics().first;
      canvas.drawPath(
        metric.extractPath(0, metric.length * draw),
        Paint()
          ..color = const Color(0xFF140F0B)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(_SealPainter old) => old.t != t;
}
