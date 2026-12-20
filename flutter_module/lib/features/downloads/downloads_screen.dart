import 'package:flutter/material.dart';

import '../../app/theme/scene_tokens.dart';
import '../../shared/widgets/scene_components.dart';

class DownloadsScreen extends StatelessWidget {
  const DownloadsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scene = context.scene;
    return Scaffold(
      backgroundColor: scene.paper,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text(
                    'Downloads',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: scene.ink,
                      letterSpacing: -0.6,
                    ),
                  ),
                  Text(
                    '•',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: scene.cinemaRed,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: scene.paperRaised,
                  borderRadius: BorderRadius.circular(SceneDimens.radiusCard),
                  border: Border.all(color: scene.hairline),
                  boxShadow: const [SceneDimens.warmShadow],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          'Offline Tape Storage',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: scene.ink,
                          ),
                        ),
                        Text(
                          '0.0 GB used',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: scene.inkMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: 0.04,
                        minHeight: 7,
                        backgroundColor: scene.hairline,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(scene.cinemaRed),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Ready for offline viewing when you save titles.',
                      style: TextStyle(
                        fontSize: 12,
                        color: scene.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              const Expanded(
                child: Center(
                  child: SceneEmptyState(
                    icon: Icons.download_for_offline_outlined,
                    title: 'No offline tapes yet',
                    subtitle:
                        'Titles you download for flights or commutes will sit neatly right here.',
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
