import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/shell/scene_shell.dart';
import 'app/theme/scene_theme.dart';
import 'app/theme/scene_tokens.dart';
import 'features/splash/splash_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: SceneApp()));
}

class SceneApp extends ConsumerWidget {
  const SceneApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(appearanceProvider);
    final palette = switch (appearance) {
      SceneAppearance.warmNoir => ScenePalette.warmNoir,
      SceneAppearance.cream => ScenePalette.cream,
      SceneAppearance.teal => ScenePalette.teal,
    };

    return MaterialApp(
      title: 'PanFlix',
      debugShowCheckedModeBanner: false,
      theme: buildSceneTheme(palette),
      home: Builder(
        builder: (context) => PanFlixSplashScreen(
          onDone: () {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => const SceneShell(),
              ),
            );
          },
        ),
      ),
    );
  }
}
