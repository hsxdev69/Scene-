import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app/theme/scene_theme.dart';
import 'features/stage/phase1_proof_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: SceneApp()));
}

class SceneApp extends StatelessWidget {
  const SceneApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SCENE',
      debugShowCheckedModeBanner: false,
      theme: buildSceneTheme(),
      home: const Phase1ProofScreen(),
    );
  }
}
