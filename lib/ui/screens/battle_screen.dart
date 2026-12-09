import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers/app_providers.dart';
import '../../app/providers/debug_providers.dart';
import '../../app/providers/game_providers.dart';
import '../../core/commands/movement_gate.dart';
import '../../core/constants/app_routes.dart';
import '../../core/events/game_event.dart';
import '../../core/events/game_event_bus.dart';
import '../../features/combat/domain/attack_pattern_definition.dart';
import '../../features/combat/domain/combat_phase.dart';
import '../../features/combat/domain/combat_state.dart';
import '../../features/combat/domain/dodge_simulation.dart';
import '../../features/inventory/application/inventory_controller.dart';
import '../../game/characters/character_animation_resources.dart';
import '../../game/combat/dodge_arena_game.dart';
import '../../services/assets/battle_sequence_frames.dart';
import '../../services/assets/enemy_art.dart';
import '../../services/audio/battle_soundtrack.dart';
import '../../services/audio/looping_soundtrack.dart';
import '../theme/app_theme.dart';
import '../widgets/attack_telegraph.dart';
import '../widgets/battle_hud.dart';
import '../widgets/battle_visuals.dart';
import '../widgets/mercy_tutorial_card.dart';

/// Full-screen battle route.
///
/// Composition only: it owns the battle-scoped event bus, the entrance/exit
/// curtain, the battle art and the battle music, and pauses overworld movement
/// through the shared [MovementGate] while mounted. Damage, turns and outcomes
/// stay in `CombatEngine`/`CombatController`; this screen never reads or mutates
/// Flame components directly.
///
/// The battle fills the whole landscape viewport. [BattleLayout] turns the real
/// screen size into the composition, and the dodge arena is a full-screen
/// `GameWidget` whose camera places the collision box exactly on the visible box.
class BattleScreen extends ConsumerStatefulWidget {
  const BattleScreen({super.key});

  /// How long the black curtain takes to reveal the stage on entry.
  static const Duration entranceDuration = Duration(milliseconds: 420);

  /// How long the closing curtain takes before the route is popped.
  static const Duration exitDuration = Duration(milliseconds: 320);

  @override
  ConsumerState<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends ConsumerState<BattleScreen>
    with TickerProviderStateMixin {
  late final GameEventBus _eventBus;
  late final MovementGate _movementGate;
  late final LoopingSoundtrack _soundtrack;
  late final AnimationController _curtain;

  /// Analog dodge input, written by the HUD pad and read by the arena.
  late final ValueNotifier<Offset> _moveInput;

  StreamSubscription<GameEvent>? _eventSubscription;
  DodgeArenaGame? _arena;
  String? _arenaPatternId;

  BattleSequenceFrames? _backgroundFrames;
  BattleSequenceFrames? _boxFrames;
  CharacterAnimationResources? _protagonistResources;
  CharacterAnimationResources? _guardianResources;
  EnemyArt? _enemyArt;

  /// Restarts the box flourish for each new attack pattern.
  int _flourishKey = 0;

  bool _attacking = false;
  bool _attackingGuardian = false;
  bool _closing = false;
  bool _telegraphVisible = false;
  String? _telegraphPatternId;
  Timer? _telegraphTimer;
  ProviderSubscription<CombatState?>? _combatSubscription;

  @override
  void initState() {
    super.initState();
    _eventBus = GameEventBus();
    _movementGate = ref.read(movementGateProvider);
    _movementGate.pause(this);
    // Boss encounters use the Final Fantasy VII track; ordinary battles keep
    // using Ruder Buster. The enemy is already resolved by the time this route
    // is pushed, so the choice is stable for the whole encounter.
    final isBoss =
        ref.read(combatControllerProvider)?.enemy.id == 'pathmere_boss';
    _soundtrack = ref.read(
      isBoss ? bossSoundtrackProvider : battleSoundtrackProvider,
    );
    _moveInput = ValueNotifier<Offset>(Offset.zero);
    _curtain = AnimationController(
      vsync: this,
      duration: BattleScreen.entranceDuration,
      value: 1,
    );
    // Art preloaded during the opening is taken synchronously, so the
    // protagonist is drawn on the battle's very first frame rather than after
    // the cache future resumes.
    _protagonistResources = ref
        .read(characterAnimationResourcesCacheProvider)
        .peek('protagonist');
    if (ref.read(guardianRecruitedProvider)) {
      _guardianResources = ref
          .read(characterAnimationResourcesCacheProvider)
          .peek('guardian');
    }
    _eventSubscription = _eventBus.events.listen(_onBattleEvent);
    _combatSubscription = ref.listenManual<CombatState?>(
      combatControllerProvider,
      (previous, next) {
        if (next?.phase == CombatPhase.enemyDodge &&
            previous?.phase != CombatPhase.enemyDodge) {
          _startTelegraph(next?.activeAttackPattern?.id);
        }
      },
    );
    Future<void>.microtask(_ensureEncounter);
    WidgetsBinding.instance.addPostFrameCallback((_) => _beginEntrance());
    unawaited(_loadBattleArt());
  }

  void _startTelegraph(String? patternId) {
    _telegraphTimer?.cancel();
    if (!mounted) {
      return;
    }
    setState(() {
      _telegraphVisible = true;
      _telegraphPatternId = patternId;
    });
    _telegraphTimer = Timer(AttackTelegraph.warningDuration, () {
      if (mounted) {
        setState(() => _telegraphVisible = false);
      }
    });
  }

  void _ensureEncounter() {
    if (!mounted) {
      return;
    }
    if (ref.read(combatControllerProvider) == null) {
      ref
          .read(combatControllerProvider.notifier)
          .startDebugEncounter(
            guardianRecruited: ref.read(guardianRecruitedProvider),
          );
    }
  }

  /// Reveals the stage from black and starts the battle music.
  void _beginEntrance() {
    if (!mounted || _closing) {
      return;
    }
    _curtain.reverse();
    unawaited(_soundtrack.start());
  }

  /// Loads every piece of battle art concurrently.
  ///
  /// The four loads are independent, so they run together instead of queueing:
  /// the protagonist and the enemy sprite appear as soon as they are ready and
  /// never wait for the two large authored sequences. Each piece is optional: a
  /// decode failure is logged and the stage falls back to its procedural grid
  /// and box, so missing art can never block a battle.
  Future<void> _loadBattleArt() async {
    await Future.wait<void>([
      _loadBackground(),
      _loadBox(),
      _loadProtagonist(),
      if (ref.read(guardianRecruitedProvider)) _loadGuardian(),
      _loadEnemy(),
    ]);
  }

  Future<void> _loadBackground() async {
    try {
      final background = await ref
          .read(battleSequenceLoaderProvider)
          .loadBattleBackground();
      if (!mounted) {
        background.dispose();
        return;
      }
      setState(() => _backgroundFrames = background);
    } catch (error, stackTrace) {
      debugPrint('Battle background unavailable: $error\n$stackTrace');
    }
  }

  Future<void> _loadBox() async {
    try {
      final box = await ref.read(battleSequenceLoaderProvider).loadBattleBox();
      if (!mounted) {
        box.dispose();
        return;
      }
      setState(() => _boxFrames = box);
    } catch (error, stackTrace) {
      debugPrint('Battle box sequence unavailable: $error\n$stackTrace');
    }
  }

  /// Takes the protagonist from the shared cache instead of decoding again.
  ///
  /// The overworld already preloaded this character, so in the normal flow the
  /// future is complete before the route is even pushed and the sprite is on
  /// screen for the first frame.
  Future<void> _loadProtagonist() async {
    if (_protagonistResources != null) {
      return;
    }
    try {
      final protagonist = await ref
          .read(characterAnimationResourcesCacheProvider)
          .load('protagonist');
      if (!mounted) {
        protagonist.dispose();
        return;
      }
      setState(() => _protagonistResources = protagonist);
    } catch (error, stackTrace) {
      debugPrint('Battle protagonist art unavailable: $error\n$stackTrace');
    }
  }

  Future<void> _loadGuardian() async {
    if (!ref.read(guardianRecruitedProvider) || _guardianResources != null) {
      return;
    }
    try {
      final guardian = await ref
          .read(characterAnimationResourcesCacheProvider)
          .load('guardian');
      if (!mounted) {
        guardian.dispose();
        return;
      }
      setState(() => _guardianResources = guardian);
    } catch (error, stackTrace) {
      debugPrint('Battle guardian art unavailable: $error\n$stackTrace');
    }
  }

  Future<void> _loadEnemy() async {
    try {
      final enemyId = ref.read(combatControllerProvider)?.enemy.id;
      final art = await sharedEnemyArt(
        enemyId ?? 'watercooler',
        loader: ref.read(enemyArtLoaderProvider),
      );
      if (!mounted) {
        art.dispose();
        return;
      }
      setState(() => _enemyArt = art);
    } catch (error, stackTrace) {
      debugPrint('Battle enemy art unavailable: $error\n$stackTrace');
    }
  }

  void _onBattleEvent(GameEvent event) {
    if (event is! DodgeCompleted || !mounted) {
      return;
    }
    final state = ref.read(combatControllerProvider);
    if (state == null || state.phase != CombatPhase.enemyDodge) {
      return;
    }
    ref
        .read(combatControllerProvider.notifier)
        .completeDodge(hitsTaken: event.hitsTaken);
  }

  /// Switches the protagonist from the combat idle to the strike for one
  /// FIGHT/SKILL action.
  ///
  /// The stage's combatants own the clip, so they are also the ones that report
  /// its completion: the idle is restored on the strike's last authored frame,
  /// and only one of the two animations is ever painted.
  void _performAttack(VoidCallback action, {bool guardian = false}) {
    if (!mounted) {
      return;
    }
    setState(() {
      _attacking = true;
      _attackingGuardian = guardian;
    });
    action();
  }

  void _handleAttackFinished() {
    if (mounted && _attacking) {
      setState(() {
        _attacking = false;
        _attackingGuardian = false;
      });
    }
  }

  /// Returns the arena for the active pattern, creating it on the first frame of
  /// a dodge phase and re-mapping its camera whenever the layout changes.
  DodgeArenaGame? _syncArena(
    AttackPatternDefinition? pattern,
    BattleLayout layout,
  ) {
    if (pattern == null) {
      _arena = null;
      _arenaPatternId = null;
      return null;
    }
    var arena = _arena;
    if (arena == null || _arenaPatternId != pattern.id) {
      _arenaPatternId = pattern.id;
      _moveInput.value = Offset.zero;
      arena = DodgeArenaGame(
        simulation: DodgeSimulation.fromPattern(pattern),
        eventBus: _eventBus,
        analogInput: _moveInput,
      );
      _arena = arena;
      _flourishKey++;
    }
    arena.updateViewport(zoom: layout.arenaZoom, center: layout.arena.center);
    return arena;
  }

  /// Closes the battle: the music stops, the curtain falls, then the route pops
  /// with the terminal phase the overworld encounter needs.
  Future<void> _returnToPathmere() async {
    if (_closing) {
      return;
    }
    _closing = true;
    ref.read(firstBattleMercyTutorialSeenProvider.notifier).markSeen();
    final outcome = ref.read(combatControllerProvider)?.phase;
    // Capture the tower-scoped objects before any await: the widget may be
    // disposed while the curtain is falling.
    final combat = ref.read(combatControllerProvider.notifier);
    await _soundtrack.stop();
    if (mounted) {
      _curtain.forward();
      await Future<void>.delayed(BattleScreen.exitDuration);
    }
    combat.endEncounter();
    if (!mounted) {
      return;
    }
    if (context.canPop()) {
      context.pop<CombatPhase?>(outcome);
    } else {
      context.go(AppRoutes.game);
    }
  }

  @override
  void dispose() {
    _eventSubscription?.cancel();
    _combatSubscription?.close();
    _telegraphTimer?.cancel();
    _eventBus.dispose();
    // The route can also be popped by the system back gesture, so the music is
    // stopped here as well as in the explicit return path.
    unawaited(_soundtrack.stop());
    _curtain.dispose();
    _moveInput.dispose();
    _protagonistResources?.dispose();
    _guardianResources?.dispose();
    _enemyArt?.dispose();
    _backgroundFrames?.dispose();
    _boxFrames?.dispose();
    _movementGate.resume(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(combatControllerProvider);
    final inventory = ref.watch(inventoryControllerProvider);

    if (state == null) {
      return const Scaffold(
        backgroundColor: AppColors.voidBlack,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final pattern = state.phase == CombatPhase.enemyDodge
        ? state.activeAttackPattern
        : null;
    final awaitingTelegraph =
        pattern != null &&
        _telegraphVisible &&
        _telegraphPatternId == pattern.id;
    final boxSize = Size(pattern?.boxWidth ?? 240, pattern?.boxHeight ?? 120);
    final safeArea = MediaQuery.paddingOf(context);

    return Scaffold(
      backgroundColor: AppColors.voidBlack,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final layout = BattleLayout.compute(
            size: constraints.biggest,
            safeArea: safeArea,
            boxSize: boxSize,
          );
          final arena = _syncArena(awaitingTelegraph ? null : pattern, layout);
          final showTutorial = !ref.watch(firstBattleMercyTutorialSeenProvider);

          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Positioned.fill(
                child: BattleGridBackground(frames: _backgroundFrames),
              ),
              if (arena != null)
                Positioned.fill(
                  child: GameWidget<DodgeArenaGame>(
                    key: ValueKey<String>(_arenaPatternId!),
                    game: arena,
                    loadingBuilder: (context) => const SizedBox.shrink(),
                    errorBuilder: (context, error) => const SizedBox.shrink(),
                  ),
                ),
              Positioned.fill(
                child: BattleCombatants(
                  layout: layout,
                  protagonist: _protagonistResources,
                  guardian: ref.read(guardianRecruitedProvider)
                      ? _guardianResources
                      : null,
                  enemy: _enemyArt,
                  enemyAttacking: state.phase == CombatPhase.enemyDodge,
                  attacking: _attacking && !_attackingGuardian,
                  guardianAttacking: _attacking && _attackingGuardian,
                  onAttackCompleted: _handleAttackFinished,
                  onGuardianAttackCompleted: _handleAttackFinished,
                  enemyHp: state.enemyStats.hp,
                  playerHp: state.playerStats.hp,
                  guardianHp: state.guardianStats.hp,
                  guardianActive:
                      state.activePartyMember == CombatPartyMember.guardian,
                ),
              ),
              if (arena != null)
                Positioned.fill(
                  child: BattleBoxFlourish(
                    key: ValueKey<int>(_flourishKey),
                    frames: _boxFrames,
                    field: layout.field,
                    arena: layout.arena,
                  ),
                ),
              Positioned.fill(
                child: BattleHud(
                  layout: layout,
                  state: state,
                  inventory: inventory,
                  onMove: (vector) => _moveInput.value = vector,
                  onFight: () => _performAttack(
                    () {
                      ref
                          .read(combatControllerProvider.notifier)
                          .performBasicFight();
                    },
                    guardian:
                        ref.read(combatControllerProvider)?.activePartyMember ==
                        CombatPartyMember.guardian,
                  ),
                  onSkill: (skillId) => _performAttack(
                    () {
                      ref
                          .read(combatControllerProvider.notifier)
                          .performSkill(skillId);
                    },
                    guardian:
                        ref.read(combatControllerProvider)?.activePartyMember ==
                        CombatPartyMember.guardian,
                  ),
                  onItem: (itemId) => ref
                      .read(combatControllerProvider.notifier)
                      .performItem(itemId),
                  onMercy: () => ref
                      .read(combatControllerProvider.notifier)
                      .performMercy(),
                  onReturn: _returnToPathmere,
                ),
              ),
              if (awaitingTelegraph)
                const Positioned.fill(child: AttackTelegraph()),
              // The hint hugs its text inside the reserved block, so it stays a
              // small call-out on a tablet instead of a large empty panel.
              if (showTutorial)
                Positioned(
                  left: layout.tutorial.left,
                  top: layout.tutorial.top,
                  width: layout.tutorial.width,
                  child: MercyTutorialCard(
                    onDismiss: () => ref
                        .read(firstBattleMercyTutorialSeenProvider.notifier)
                        .markSeen(),
                  ),
                ),
              // Entrance/exit curtain. It never blocks input: the battle is
              // already interactive while it falls, which keeps the reveal from
              // swallowing the player's first tap.
              Positioned.fill(
                child: IgnorePointer(
                  child: FadeTransition(
                    opacity: _curtain,
                    child: const ColoredBox(color: AppColors.voidBlack),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
