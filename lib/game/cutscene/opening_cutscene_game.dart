import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/game.dart';

import '../../features/characters/domain/body_animation_state.dart';
import '../../features/characters/domain/character_facing.dart';
import '../../features/cutscene/domain/opening_cutscene.dart';
import '../characters/character_animation_resources.dart';
import '../components/cutscene_character_component.dart';
import 'opening_cutscene_background.dart';
import 'portal_effect_component.dart';

/// Flame game for the opening cutscene.
///
/// The game renders the authored `opening.png` scene, plays Turin's existing
/// charge reaction, animates a procedural portal, reveals the protagonist, and
/// walks both characters LEFT to the Pathmere entrance. Dialogue presentation
/// stays outside the engine: the game reports `onDialogueReady` when the portal
/// has closed and waits until the application calls [beginWalking] after the
/// conversation completes. `onArrived` reports that the walk reached the
/// entrance. Resources and the background image are owned by this game once
/// transferred and are released in [onRemove].
class OpeningCutsceneGame extends FlameGame {
  OpeningCutsceneGame({
    required ui.Image backgroundImage,
    required CharacterAnimationResources protagonistResources,
    required CharacterAnimationResources turinResources,
    this.onDialogueReady,
    this.onArrived,
  }) : _backgroundImage = backgroundImage,
       _protagonistResources = protagonistResources,
       _turinResources = turinResources;

  /// Called once, when the portal has closed and the dialogue may start.
  void Function()? onDialogueReady;

  /// Called once, when both characters reach the Pathmere entrance.
  void Function()? onArrived;

  ui.Image? _backgroundImage;
  CharacterAnimationResources? _protagonistResources;
  CharacterAnimationResources? _turinResources;

  PortalEffectComponent? _portal;
  CutsceneCharacterComponent? _turin;
  CutsceneCharacterComponent? _protagonist;

  OpeningCutscenePhase _phase = OpeningCutscenePhase.turinCharge;
  double _phaseElapsed = 0;
  bool _dialogueNotified = false;
  bool _arrivedNotified = false;
  bool _walkingStarted = false;

  /// Current cutscene phase.
  OpeningCutscenePhase get phase => _phase;

  /// Whether the conversation phase is active.
  bool get isDialoguePhase => _phase == OpeningCutscenePhase.dialogue;

  /// Portal effect component, exposed for tests and diagnostics.
  PortalEffectComponent? get portal => _portal;

  /// Turin actor component, exposed for tests and diagnostics.
  CutsceneCharacterComponent? get turin => _turin;

  /// Protagonist actor component, exposed for tests and diagnostics.
  CutsceneCharacterComponent? get protagonist => _protagonist;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final background = _backgroundImage;
    final protagonistResources = _protagonistResources;
    final turinResources = _turinResources;
    if (background == null ||
        protagonistResources == null ||
        turinResources == null) {
      throw StateError('Opening cutscene resources are not available.');
    }

    final backdrop = OpeningCutsceneBackground(image: background);
    final portal = PortalEffectComponent(
      position: Vector2(
        OpeningCutsceneTimeline.portalX,
        OpeningCutsceneTimeline.turinCenterY,
      ),
    );
    final turin = CutsceneCharacterComponent(
      resources: turinResources,
      position: Vector2(
        OpeningCutsceneTimeline.turinStartX,
        OpeningCutsceneTimeline.turinCenterY,
      ),
      size: Vector2(64, 64),
      priority: 8,
    );
    final protagonist = CutsceneCharacterComponent(
      resources: protagonistResources,
      position: Vector2(
        OpeningCutsceneTimeline.protagonistStartX,
        OpeningCutsceneTimeline.protagonistCenterY,
      ),
      size: Vector2(30, 42),
      priority: 10,
      isVisible: false,
    );

    _portal = portal;
    _turin = turin;
    _protagonist = protagonist;
    await world.add(backdrop);
    await world.add(portal);
    await world.add(turin);
    await world.add(protagonist);

    _phase = OpeningCutscenePhase.turinCharge;
    _phaseElapsed = 0;
    turin.playReaction('charge');
    portal.setOpen(0);
    protagonist.isVisible = false;
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (size.x <= 0 || size.y <= 0) {
      return;
    }
    final scale = math.min(
      size.x / OpeningCutsceneTimeline.sceneWidth,
      size.y / OpeningCutsceneTimeline.sceneHeight,
    );
    camera.viewfinder.zoom = scale;
    camera.viewfinder.position = Vector2(
      OpeningCutsceneTimeline.sceneWidth / 2,
      OpeningCutsceneTimeline.sceneHeight / 2,
    );
  }

  /// Starts the walk-left sequence after the dialogue has completed.
  ///
  /// Returns `false` before the dialogue phase or when walking already began,
  /// so an early or duplicate request cannot skip the cinematic sequence.
  bool beginWalking() {
    if (_phase != OpeningCutscenePhase.dialogue || _walkingStarted) {
      return false;
    }
    _walkingStarted = true;
    _enterPhase(OpeningCutscenePhase.walking);
    _turin?.playBody(BodyAnimationState.walk, CharacterFacing.left);
    _protagonist?.playBody(BodyAnimationState.walk, CharacterFacing.left);
    return true;
  }

  @override
  void update(double dt) {
    super.update(dt);
    final turin = _turin;
    final protagonist = _protagonist;
    final portal = _portal;
    if (turin == null || protagonist == null || portal == null) {
      return;
    }
    if (dt <= 0) {
      _applyPhaseProgress();
      return;
    }

    var remaining = dt;
    // A long frame can cross several timed phases; consume the whole delta so
    // the sequence stays deterministic in tests and after a frame hitch.
    for (var step = 0; step < 8 && remaining > 0; step++) {
      final duration = _durationOf(_phase);
      if (duration == null) {
        break;
      }
      final left = duration - _phaseElapsed;
      if (remaining < left) {
        _phaseElapsed += remaining;
        remaining = 0;
      } else {
        _phaseElapsed = duration;
        remaining -= left;
        _completePhase();
      }
      _applyPhaseProgress();
    }
  }

  static double? _durationOf(OpeningCutscenePhase phase) => switch (phase) {
    OpeningCutscenePhase.turinCharge =>
      OpeningCutsceneTimeline.turinChargeSeconds,
    OpeningCutscenePhase.portalOpening =>
      OpeningCutsceneTimeline.portalOpeningSeconds,
    OpeningCutscenePhase.protagonistEmerging =>
      OpeningCutsceneTimeline.protagonistEmergingSeconds,
    OpeningCutscenePhase.portalClosing =>
      OpeningCutsceneTimeline.portalClosingSeconds,
    OpeningCutscenePhase.walking => OpeningCutsceneTimeline.walkingSeconds,
    OpeningCutscenePhase.dialogue || OpeningCutscenePhase.arrived => null,
  };

  void _enterPhase(OpeningCutscenePhase next) {
    _phase = next;
    _phaseElapsed = 0;
  }

  void _applyPhaseProgress() {
    final portal = _portal;
    final turin = _turin;
    final protagonist = _protagonist;
    if (portal == null || turin == null || protagonist == null) {
      return;
    }
    switch (_phase) {
      case OpeningCutscenePhase.portalOpening:
        portal.setOpen(
          _phaseElapsed / OpeningCutsceneTimeline.portalOpeningSeconds,
        );
      case OpeningCutscenePhase.protagonistEmerging:
        portal.setOpen(1);
      case OpeningCutscenePhase.portalClosing:
        portal.setOpen(
          1 - _phaseElapsed / OpeningCutsceneTimeline.portalClosingSeconds,
        );
      case OpeningCutscenePhase.walking:
        final progress = OpeningCutsceneTimeline.clampProgress(
          _phaseElapsed / OpeningCutsceneTimeline.walkingSeconds,
        );
        protagonist.position.setValues(
          OpeningCutsceneTimeline.protagonistXAt(progress),
          OpeningCutsceneTimeline.protagonistCenterY,
        );
        turin.position.setValues(
          OpeningCutsceneTimeline.turinXAt(progress),
          OpeningCutsceneTimeline.turinCenterY,
        );
      case OpeningCutscenePhase.turinCharge ||
          OpeningCutscenePhase.dialogue ||
          OpeningCutscenePhase.arrived:
        break;
    }
  }

  void _completePhase() {
    final portal = _portal;
    final turin = _turin;
    final protagonist = _protagonist;
    if (portal == null || turin == null || protagonist == null) {
      return;
    }
    switch (_phase) {
      case OpeningCutscenePhase.turinCharge:
        portal.setOpen(0);
        _enterPhase(OpeningCutscenePhase.portalOpening);
      case OpeningCutscenePhase.portalOpening:
        portal.setOpen(1);
        protagonist.isVisible = true;
        protagonist.playBody(BodyAnimationState.idle, CharacterFacing.down);
        _enterPhase(OpeningCutscenePhase.protagonistEmerging);
      case OpeningCutscenePhase.protagonistEmerging:
        protagonist.playBody(BodyAnimationState.idle, CharacterFacing.left);
        _enterPhase(OpeningCutscenePhase.portalClosing);
      case OpeningCutscenePhase.portalClosing:
        portal.setOpen(0);
        turin.playBody(BodyAnimationState.idle, CharacterFacing.right);
        protagonist.playBody(BodyAnimationState.idle, CharacterFacing.left);
        _enterPhase(OpeningCutscenePhase.dialogue);
        if (!_dialogueNotified) {
          _dialogueNotified = true;
          onDialogueReady?.call();
        }
      case OpeningCutscenePhase.walking:
        protagonist.position.setValues(
          OpeningCutsceneTimeline.protagonistFinalX,
          OpeningCutsceneTimeline.protagonistCenterY,
        );
        turin.position.setValues(
          OpeningCutsceneTimeline.turinFinalX,
          OpeningCutsceneTimeline.turinCenterY,
        );
        protagonist.playBody(BodyAnimationState.idle, CharacterFacing.left);
        turin.playBody(BodyAnimationState.idle, CharacterFacing.left);
        _enterPhase(OpeningCutscenePhase.arrived);
        if (!_arrivedNotified) {
          _arrivedNotified = true;
          onArrived?.call();
        }
      case OpeningCutscenePhase.dialogue || OpeningCutscenePhase.arrived:
        break;
    }
  }

  /// Releases protagonist resources owned by this game. Idempotent.
  void disposeProtagonistResources() {
    _protagonistResources?.dispose();
    _protagonistResources = null;
  }

  /// Releases Turin resources owned by this game. Idempotent.
  void disposeTurinResources() {
    _turinResources?.dispose();
    _turinResources = null;
  }

  /// Releases the background image owned by this game. Idempotent.
  void disposeBackgroundImage() {
    _backgroundImage?.dispose();
    _backgroundImage = null;
  }

  @override
  void onRemove() {
    super.onRemove();
    disposeProtagonistResources();
    disposeTurinResources();
    disposeBackgroundImage();
  }
}
