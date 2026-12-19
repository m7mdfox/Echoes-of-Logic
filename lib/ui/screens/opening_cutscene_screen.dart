import 'dart:async';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers/app_providers.dart';
import '../../app/providers/game_providers.dart';
import '../../core/constants/app_assets.dart';
import '../../core/constants/app_routes.dart';
import '../../features/cutscene/domain/opening_cutscene.dart';
import '../../features/dialogue/application/dialogue_controller.dart';
import '../../game/characters/character_animation_resources.dart';
import '../../game/cutscene/opening_cutscene_game.dart';
import '../overlays/cutscene_dialogue_overlay.dart';
import '../theme/app_theme.dart';

/// Playable cinematic shown before a new game enters Pathmere Village.
///
/// The screen loads the existing opening background and the existing
/// protagonist and Turin animation resources, transfers them to
/// [OpeningCutsceneGame], and keeps all dialogue presentation in Flutter.
/// Player control is absent during the cinematic: there is no joystick, HUD or
/// interact button. After the characters walk to the Pathmere entrance, the
/// screen marks the cutscene complete and replaces itself with the playable
/// game route. Resources are disposed through the game's idempotent API on
/// every ownership path.
class OpeningCutsceneScreen extends ConsumerStatefulWidget {
  const OpeningCutsceneScreen({super.key});

  @override
  ConsumerState<OpeningCutsceneScreen> createState() =>
      _OpeningCutsceneScreenState();
}

class _OpeningCutsceneScreenState extends ConsumerState<OpeningCutsceneScreen> {
  bool _loading = true;
  Object? _error;
  OpeningCutsceneGame? _game;
  bool _dialogueStarted = false;
  bool _dialogueOpen = false;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _loadResources();
  }

  Future<void> _loadResources() async {
    final loader = ref.read(characterAnimationResourcesLoaderProvider);
    final mapLoader = ref.read(mapImageLoaderProvider);

    ui.Image? backgroundImage;
    CharacterAnimationResources? protagonistResources;
    CharacterAnimationResources? turinResources;
    try {
      backgroundImage = await mapLoader.loadMapImage(
        AppAssets.openingCutsceneBackground,
      );
      if (!mounted) {
        backgroundImage.dispose();
        return;
      }
      protagonistResources = await loader.loadCharacter('protagonist');
      if (!mounted) {
        backgroundImage.dispose();
        protagonistResources.dispose();
        return;
      }
      turinResources = await loader.loadCharacter('turin');
      if (!mounted) {
        backgroundImage.dispose();
        protagonistResources.dispose();
        turinResources.dispose();
        return;
      }
      final game = OpeningCutsceneGame(
        backgroundImage: backgroundImage,
        protagonistResources: protagonistResources,
        turinResources: turinResources,
        onDialogueReady: _handleDialogueReady,
        onArrived: _handleArrived,
      );
      _game = game;
      setState(() => _loading = false);
    } catch (error) {
      backgroundImage?.dispose();
      protagonistResources?.dispose();
      turinResources?.dispose();
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  /// Opens the authored opening dialogue after the portal has closed.
  void _handleDialogueReady() {
    if (_dialogueStarted) {
      return;
    }
    _dialogueStarted = true;
    unawaited(_runDialogue());
  }

  Future<void> _runDialogue() async {
    final completed = await ref
        .read(dialogueControllerProvider.notifier)
        .openAndWait(OpeningCutsceneTimeline.dialogueId);
    if (!mounted || !completed) {
      return;
    }
    _game?.beginWalking();
  }

  /// Advances only while the cutscene is in its dialogue phase.
  void _advanceDialogue() {
    if (_game?.phase != OpeningCutscenePhase.dialogue) {
      return;
    }
    ref.read(dialogueControllerProvider.notifier).advance();
  }

  /// Transitions to playable Pathmere gameplay after the walk arrives.
  void _handleArrived() {
    if (_finished) {
      return;
    }
    _finished = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      ref.read(openingCutsceneCompletedProvider.notifier).complete();
      if (GoRouter.maybeOf(context) != null) {
        context.go(AppRoutes.game);
      }
    });
  }

  @override
  void dispose() {
    if (_dialogueOpen) {
      final controller = ref.read(dialogueControllerProvider.notifier);
      Future<void>.microtask(controller.close);
    }
    // In the normal path the GameWidget child is disposed first and its
    // onRemove already released everything; these calls cover a game that
    // never reached a GameWidget. Each game release method is idempotent.
    _game?.disposeProtagonistResources();
    _game?.disposeTurinResources();
    _game?.disposeBackgroundImage();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: AppColors.voidBlack,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null || _game == null) {
      return Scaffold(
        backgroundColor: AppColors.voidBlack,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text(
                'OPENING CUTSCENE FAILED TO LOAD',
                style: TextStyle(color: AppColors.parchment),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => context.go(AppRoutes.home),
                child: const Text('RETURN HOME'),
              ),
            ],
          ),
        ),
      );
    }

    final game = _game!;
    final dialogue = ref.watch(dialogueControllerProvider);
    final dialogueVisible =
        dialogue.isLoading || dialogue.hasError || dialogue.value != null;
    _dialogueOpen = dialogueVisible;
    final canAdvance = !_loading && game.phase == OpeningCutscenePhase.dialogue;

    return Scaffold(
      backgroundColor: AppColors.voidBlack,
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: GameWidget<OpeningCutsceneGame>(
              game: game,
              loadingBuilder: (context) => const ColoredBox(
                color: AppColors.voidBlack,
                child: Center(child: CircularProgressIndicator()),
              ),
              errorBuilder: (context, error) => const ColoredBox(
                color: AppColors.voidBlack,
                child: Center(
                  child: Text(
                    'OPENING CUTSCENE FAILED TO START',
                    style: TextStyle(color: AppColors.parchment),
                  ),
                ),
              ),
            ),
          ),
          if (dialogueVisible)
            CutsceneDialogueOverlay(
              state: dialogue,
              canAdvance: canAdvance,
              onAdvance: _advanceDialogue,
              onClose: () =>
                  ref.read(dialogueControllerProvider.notifier).close(),
            ),
        ],
      ),
    );
  }
}
