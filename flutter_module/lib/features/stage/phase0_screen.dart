import 'package:flutter/material.dart';
import '../../app/theme/scene_tokens.dart';

/// Phase 0 launch proof screen rendered inside CloudStream Android host.
class Phase0Screen extends StatelessWidget {
  const Phase0Screen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: SceneColors.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(SceneDimens.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: SceneColors.surfaceRaised,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'PHASE 0 · SHELL',
                      style: TextStyle(
                        color: SceneColors.butter,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.theaters_rounded,
                    color: SceneColors.creamMuted,
                  ),
                ],
              ),
              const Spacer(),
              Text(
                'SCENE',
                style: textTheme.displayLarge,
              ),
              const SizedBox(height: SceneDimens.rowGap),
              Text(
                'Trailer-first cinema over CloudStream Kotlin core.',
                style: textTheme.bodyLarge?.copyWith(
                  color: SceneColors.creamMuted,
                ),
              ),
              const SizedBox(height: SceneDimens.sectionGap),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: SceneColors.surface,
                  borderRadius: BorderRadius.circular(SceneDimens.radiusPoster),
                  border: Border.all(color: SceneColors.surfaceRaised),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Flutter UI + CloudStream Core',
                      style: textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Theme tokens wired. Next: Phase 1 Pigeon bridge to '
                      'connect providers, search, detail, and Media3 playback.',
                      style: textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const Spacer(),
              FilledButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      backgroundColor: SceneColors.surfaceRaised,
                      content: Text(
                        'Phase 0 active — Phase 1 will connect Pigeon bridge.',
                        style: TextStyle(color: SceneColors.cream),
                      ),
                    ),
                  );
                },
                child: const Text('Ready for Phase 1 Bridge'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
