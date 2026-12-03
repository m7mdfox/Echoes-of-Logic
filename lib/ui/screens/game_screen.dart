import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers/game_providers.dart';
import '../../core/constants/app_routes.dart';
import '../../core/errors/app_failure.dart';
import '../../core/events/game_event.dart';
import '../../data/repositories/asset_character_animation_repository.dart';
import '../../data/repositories/asset_character_image_repository.dart';
import '../../data/services/asset_byte_source.dart';
import '../../data/services/image_decoder.dart';
import '../../features/exploration/domain/world_definition.dart';
import '../../game/characters/character_animation_resources.dart';
import '../../game/echoes_game.dart';
import '../../services/assets/asset_text_source.dart';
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

  final WorldDefinition definition;

  @override
  ConsumerState<_WorldGameView> createState() => _WorldGameViewState();
}

class _WorldGameViewState extends ConsumerState<_WorldGameView> {
  StreamSubscription<GameEvent>? _eventSubscription;
  _EngineLifecycle _lifecycle = _EngineLifecycle.starting;

  // Temporarily owns successfully loaded resources until ownership is
  // transferred to EchoesGame during construction.
  CharacterAnimationResources? _resources;
  Object? _resourceError;
  bool _resourcesLoading = true;
  EchoesGame? _game;

  @override
  void initState() {
    super.initState();
    _loadResources();
  }

  Future<void> _loadResources() async {
    try {
      final animationRepo = AssetCharacterAnimationRepository(
        textSource: const RootBundleAssetTextSource(),
      );
      final animationSet = await animationRepo.loadCharacterAnimationSet(
        'protagonist',
      );
      final imageRepo = AssetCharacterImageRepository(
        byteSource: const RootBundleAssetByteSource(),
        imageDecoder: const FlutterImageDecoder(),
      );
      final imageSet = await imageRepo.loadImageSet(animationSet);
      final resources = CharacterAnimationResources(
        animationSet: animationSet,
        imageSet: imageSet,
      );
      // Temporary ownership until transfer.
      _resources = resources;
      if (!mounted) {
        _resources?.dispose();
        _resources = null;
        return;
      }
      final eventBus = ref.read(gameEventBusProvider);
      final game = EchoesGame(
        eventBus: eventBus,
        worldDefinition: widget.definition,
        protagonistResources: resources,
      );
      _eventSubscription = eventBus.events.listen(_onGameEvent);
      // Transfer ownership to the game; screen no longer disposes it.
      _resources = null;
      _game = game;
      _resourcesLoading = false;
      if (mounted) {
        setState(() {});
      } else {
        // Mounted failed after construction: dispose via explicit owner API.
        game.disposeProtagonistResources();
        _game = null;
      }
    } catch (error) {
      _resources?.dispose();
      _resources = null;
      _game?.disposeProtagonistResources();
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
    _resources?.dispose();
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
