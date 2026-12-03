import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers/game_providers.dart';
import '../../core/constants/app_routes.dart';
import '../../core/events/game_event.dart';
import '../../core/events/game_event_bus.dart';
import '../../game/echoes_game.dart';
import '../theme/app_theme.dart';

/// Hosts the Flame engine inside Flutter and demonstrates the communication
/// boundary: the widget owns lifecycle/overlays, the engine publishes events.
///
/// Only an empty world shell is rendered at this phase.
class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  late final EchoesGame _game;

  @override
  void initState() {
    super.initState();
    _game = EchoesGame(eventBus: ref.read(gameEventBusProvider));
  }

  @override
  Widget build(BuildContext context) {
    final eventBus = ref.watch(gameEventBusProvider);

    return Scaffold(
      backgroundColor: AppColors.voidBlack,
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: GameWidget<EchoesGame>(
              game: _game,
              loadingBuilder: (context) => const ColoredBox(
                color: AppColors.voidBlack,
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: IconButton(
                tooltip: 'Back',
                onPressed: () => context.go(AppRoutes.home),
                icon: const Icon(Icons.arrow_back),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _EngineStatus(eventBus: eventBus),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EngineStatus extends StatelessWidget {
  const _EngineStatus({required this.eventBus});

  final GameEventBus eventBus;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<GameEvent>(
      stream: eventBus.events,
      builder: (context, snapshot) {
        final isReady = snapshot.data is GameReady;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.deepSlate.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(
              isReady ? 'ENGINE READY' : 'STARTING ENGINE',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        );
      },
    );
  }
}
