import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers/game_providers.dart';
import '../../core/constants/app_routes.dart';
import '../../core/events/game_event.dart';
import '../../game/echoes_game.dart';
import '../theme/app_theme.dart';

enum _EngineLifecycle { starting, ready, failed }

/// Hosts the Flame engine inside Flutter and owns the screen-level lifecycle.
///
/// The widget subscribes to engine events for its own lifetime and never
/// reaches into Flame components. Only the placeholder world shell is rendered
/// at this phase.
class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  late final EchoesGame _game;
  late final StreamSubscription<GameEvent> _eventSubscription;
  _EngineLifecycle _lifecycle = _EngineLifecycle.starting;

  @override
  void initState() {
    super.initState();
    final eventBus = ref.read(gameEventBusProvider);
    _game = EchoesGame(eventBus: eventBus);
    _eventSubscription = eventBus.events.listen(_onGameEvent);
  }

  void _onGameEvent(GameEvent event) {
    if (!mounted) {
      return;
    }

    final nextLifecycle = switch (event) {
      GameReady() => _EngineLifecycle.ready,
      GameLoadFailed() => _EngineLifecycle.failed,
    };

    if (nextLifecycle != _lifecycle) {
      setState(() => _lifecycle = nextLifecycle);
    }
  }

  @override
  void dispose() {
    _eventSubscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
              errorBuilder: (context, error) => const _EngineErrorView(),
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
                child: _EngineStatusIndicator(lifecycle: _lifecycle),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EngineStatusIndicator extends StatelessWidget {
  const _EngineStatusIndicator({required this.lifecycle});

  final _EngineLifecycle lifecycle;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final (label, color) = switch (lifecycle) {
      _EngineLifecycle.starting => ('STARTING ENGINE', AppColors.mist),
      _EngineLifecycle.ready => ('ENGINE READY', AppColors.ember),
      _EngineLifecycle.failed => ('ENGINE FAILED', colorScheme.error),
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.deepSlate.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }
}

class _EngineErrorView extends StatelessWidget {
  const _EngineErrorView();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ColoredBox(
      color: AppColors.voidBlack,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.warning_amber_rounded,
              size: 32,
              color: theme.colorScheme.error,
            ),
            const SizedBox(height: 12),
            Text(
              'ENGINE FAILED TO START',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => context.go(AppRoutes.home),
              child: const Text('RETURN HOME'),
            ),
          ],
        ),
      ),
    );
  }
}
