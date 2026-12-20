import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app/shell/scene_shell.dart';
import 'app/theme/scene_theme.dart';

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
      home: const SceneShell(),
    );
  }
}
