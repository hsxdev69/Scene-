import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/scene_tokens.dart';
import '../../data/catalogue/catalogue_repository.dart';
import '../../shared/widgets/scene_components.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.onAuthenticated});

  final VoidCallback? onAuthenticated;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _createAccount = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    final email = _emailController.text.trim();
    final nameInput = _nameController.text.trim();
    final displayName = nameInput.isNotEmpty
        ? nameInput
        : (email.contains('@')
            ? email.split('@').first
            : 'Cinema Member');

    ref.read(userProfileProvider.notifier).state = UserProfile(
      name: displayName,
      email: email.isNotEmpty ? email : 'member@scene.film',
      isGuest: false,
    );
    _finish();
  }

  void _continueAsGuest() {
    ref.read(userProfileProvider.notifier).state = const UserProfile(
      name: 'Guest Viewer',
      email: 'guest@scene.film',
      isGuest: true,
    );
    _finish();
  }

  void _finish() {
    if (widget.onAuthenticated != null) {
      widget.onAuthenticated!();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scene = context.scene;
    return Scaffold(
      backgroundColor: scene.paper,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (Navigator.of(context).canPop())
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, color: scene.ink),
                  ),
                ),
              const SizedBox(height: 12),
              const SceneWordmark(fontSize: 28),
              const SizedBox(height: 28),
              Text(
                _createAccount ? 'Create your\nshelf.' : 'Welcome\nback.',
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 38,
                  height: 1.05,
                  fontWeight: FontWeight.w800,
                  color: scene.ink,
                  letterSpacing: -0.8,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _createAccount
                    ? 'Keep your saved tapes, ratings, and watch journal in one place.'
                    : 'Sign in to sync your saved tapes and film journal.',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.4,
                  color: scene.inkMuted,
                ),
              ),
              const SizedBox(height: 28),
              if (_createAccount) ...<Widget>[
                _AuthField(
                  controller: _nameController,
                  label: 'Display name',
                  hint: 'Alex Mercer',
                ),
                const SizedBox(height: 14),
              ],
              _AuthField(
                controller: _emailController,
                label: 'Email',
                hint: 'you@example.com',
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 14),
              _AuthField(
                controller: _passwordController,
                label: 'Password',
                hint: '••••••••',
                obscureText: true,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: PrimaryButton(
                  label: _createAccount ? 'Create account' : 'Sign In',
                  onPressed: _submit,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: SceneOutlineButton(
                  label: 'Continue as guest',
                  onPressed: _continueAsGuest,
                ),
              ),
              const SizedBox(height: 20),
              Center(
                child: TextButton(
                  onPressed: () =>
                      setState(() => _createAccount = !_createAccount),
                  child: RichText(
                    text: TextSpan(
                      style: TextStyle(fontSize: 13, color: scene.inkMuted),
                      children: <TextSpan>[
                        TextSpan(
                          text: _createAccount
                              ? 'Already have an account? '
                              : 'New to SCENE? ',
                        ),
                        TextSpan(
                          text: _createAccount ? 'Sign In' : 'Create account',
                          style: TextStyle(
                            color: scene.cinemaRed,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AuthField extends StatelessWidget {
  const _AuthField({
    required this.controller,
    required this.label,
    required this.hint,
    this.obscureText = false,
    this.keyboardType,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final bool obscureText;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    final scene = context.scene;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: scene.ink,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          style: TextStyle(color: scene.ink, fontSize: 15),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: scene.inkMuted.withOpacity(0.7)),
            filled: true,
            fillColor: scene.paperRaised,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(SceneDimens.radiusMd),
              borderSide: BorderSide(color: scene.hairline),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(SceneDimens.radiusMd),
              borderSide: BorderSide(color: scene.hairline),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(SceneDimens.radiusMd),
              borderSide: BorderSide(color: scene.cinemaRed, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}
