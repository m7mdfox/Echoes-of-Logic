import 'dart:async';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/loaders/asset_scene_loader.dart';
import '../../app/providers/game_providers.dart';
import '../../core/constants/app_routes.dart';
import '../../core/errors/app_failure.dart';
import '../../core/events/game_event.dart';
import '../../features/exploration/domain/world_definition.dart';
import '../../game/characters/character_animation_resources.dart';
import '../../game/echoes_game.dart';
import '../theme/app_theme.dart';

enum _EngineLifecycle { starting, ready, failed }

/// Hosts the Flame engine inside Flutter and owns the screen-level lifecycle.
///
/// The world definition is loaded through the application providers before the
/// engine is constructed. Loading and content failures are rendered here; the
/// engine itself is built only from a ready [WorldDefinition]. The widget never
/// reaches into Flame components.
class GameScreen extends ConsumerWidget {
  const GameScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final definition = ref.watch(worldDefinitionProvider);

    return Scaffold(
      backgroundColor: AppColors.voidBlack,
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: definition.when(
              loading: () => const _WorldLoadingView(),
              error: (error, stackTrace) => _WorldErrorView(
                detail: error is AppFailure ? error.message : null,
              ),
              data: (world) => _WorldGameView(
                key: ValueKey<String>(world.id),
                definition: world,
              ),
            ),
          ),
          const SafeArea(
            child: Align(alignment: Alignment.topLeft, child: _BackButton()),
          ),
        ],
      ),
    );
  }
}

/// Hosts the engine for one loaded definition and tracks engine lifecycle
/// events until it is disposed.
class _WorldGameView extends ConsumerStatefulWidget {
  const _WorldGameView({super.key, required this.definition});

  /// The definition this view plays; the definition is loaded once by the
  /// provider, so this state keeps it for the screen's lifetime.
  final WorldDefinition definition;

  @override
  ConsumerState<_WorldGameView> createState() => _WorldGameViewState();
}

class _WorldGameViewState extends ConsumerState<_WorldGameView> {
  StreamSubscription<GameEvent>? _eventSubscription;
  _EngineLifecycle _lifecycle = _EngineLifecycle.starting;

  Object? _resourceError;
  bool _resourcesLoading = true;

  // The engine this state created, kept so `dispose` can release protagonist
  // resources for a game that never reached a `GameWidget`.
  EchoesGame? _game;

  @override
  void initState() {
    super.initState();
    _loadResources();
  }

  Future<void> _loadResources() async {
    try {
      final loader = ref.read(characterAnimationResourcesLoaderProvider);
      final mapLoader = ref.read(mapImageLoaderProvider);
      // Ownership before transfer: this state owns the returned resources and
      // must release them on every path that does not hand them to the game.
      ui.Image? mapImage;
      if (widget.definition.backgroundImageAsset != null) {
        mapImage = await mapLoader.loadMapImage(
          widget.definition.backgroundImageAsset!,
        );
        if (!mounted) {
          mapImage.dispose();
          return;
        }
      }

      final protagonistResources = await loader.loadCharacter('protagonist');

      if (!mounted) {
        mapImage?.dispose();
        protagonistResources.dispose();
        return;
      }

      CharacterAnimationResources? turinResources;
      try {
        turinResources = await loader.loadCharacter('turin');
      } catch (_) {
        mapImage?.dispose();
        protagonistResources.dispose();
        rethrow;
      }

      if (!mounted) {
        mapImage?.dispose();
        protagonistResources.dispose();
        turinResources.dispose();
        return;
      }

      // Ownership transfer point.
      final eventBus = ref.read(gameEventBusProvider);
      final EchoesGame game;
      try {
        game = EchoesGame(
          eventBus: eventBus,
          worldDefinition: widget.definition,
          protagonistResources: protagonistResources,
          turinResources: turinResources,
          worldMapImage: mapImage,
          sceneLoader: ref.read(sceneLoaderProvider),
          sceneLinks: pathmereSceneLinks,
        );
      } catch (_) {
        mapImage?.dispose();
        protagonistResources.dispose();
        turinResources.dispose();
        rethrow;
      }

      _game = game;
      _eventSubscription = eventBus.events.listen(_onGameEvent);
      setState(() {
        _resourcesLoading = false;
      });
    } catch (error) {
      // Anything already transferred is released through the game's own API;
      // resources this state still owned were released where they were created.
      _game?.disposeProtagonistResources();
      _game?.disposeTurinResources();
      _game?.disposeWorldMapImage();
      _game = null;
      if (!mounted) {
        return;
      }
      setState(() {
        _resourceError = error;
        _resourcesLoading = false;
      });
    }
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
    _eventSubscription?.cancel();
    // Reaches only a game that never got a `GameWidget`. In the normal path the
    // game widget is already disposed here — children unmount before their
    // parent — and Flame 1.35.1 removes the game then
    // (`game_widget.dart:305-307`), so its `onRemove` already released the
    // resources and this call is a no-op.
    _game?.disposeProtagonistResources();
    _game?.disposeTurinResources();
    _game?.disposeWorldMapImage();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_resourcesLoading) {
      return const ColoredBox(
        color: AppColors.voidBlack,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_resourceError != null) {
      return _WorldErrorView(
        detail: _resourceError is AppFailure
            ? (_resourceError as AppFailure).message
            : null,
      );
    }
    final game = _game!;
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: GameWidget<EchoesGame>(
            game: game,
            loadingBuilder: (context) => const ColoredBox(
              color: AppColors.voidBlack,
              child: Center(child: CircularProgressIndicator()),
            ),
            errorBuilder: (context, error) => const _EngineErrorView(),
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
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton();

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Back',
      onPressed: () => context.go(AppRoutes.home),
      icon: const Icon(Icons.arrow_back),
    );
  }
}

class _WorldLoadingView extends StatelessWidget {
  const _WorldLoadingView();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.voidBlack,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              'LOADING WORLD',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.mist),
            ),
          ],
        ),
      ),
    );
  }
}

class _WorldErrorView extends StatelessWidget {
  const _WorldErrorView({this.detail});

  /// Non-sensitive diagnostic text from the content failure, when available.
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ColoredBox(
      color: AppColors.voidBlack,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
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
                'WORLD CONTENT FAILED TO LOAD',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
              if (detail != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  detail!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => context.go(AppRoutes.home),
                child: const Text('RETURN HOME'),
              ),
            ],
          ),
        ),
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
