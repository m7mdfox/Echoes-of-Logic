import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers/game_providers.dart';
import '../../core/commands/movement_gate.dart';
import '../../core/constants/app_routes.dart';
import '../../core/events/game_event.dart';
import '../../core/events/game_event_bus.dart';
import '../../features/combat/domain/combat_phase.dart';
import '../../features/combat/domain/dodge_simulation.dart';
import '../../features/inventory/application/inventory_controller.dart';
import '../../game/combat/dodge_arena_game.dart';
import '../theme/app_theme.dart';
import '../widgets/battle_hud.dart';

/// Full-screen battle route for the Phase 7A.1 vertical slice.
///
/// It owns the battle-scoped event bus and pauses overworld movement through
/// the shared [MovementGate] while mounted. It never reads or mutates Flame
/// components directly.
class BattleScreen extends ConsumerStatefulWidget {
  const BattleScreen({super.key});

  @override
  ConsumerState<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends ConsumerState<BattleScreen> {
  late final GameEventBus _eventBus;
  late final MovementGate _movementGate;
  StreamSubscription<GameEvent>? _eventSubscription;
  DodgeArenaGame? _arena;
  String? _arenaPatternId;

  @override
  void initState() {
    super.initState();
    _eventBus = GameEventBus();
    _movementGate = ref.read(movementGateProvider);
    _movementGate.pause(this);
    _eventSubscription = _eventBus.events.listen(_onBattleEvent);
    Future<void>.microtask(_ensureEncounter);
  }

  void _ensureEncounter() {
    if (!mounted) {
      return;
    }
    if (ref.read(combatControllerProvider) == null) {
      ref.read(combatControllerProvider.notifier).startDebugEncounter();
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

  void _returnToPathmere() {
    // The encounter is cleared here, so the terminal phase is captured first and
    // handed back to whoever pushed this route: an overworld encounter needs it
    // to decide whether the enemy that started it is removed or re-armed.
    final outcome = ref.read(combatControllerProvider)?.phase;
    ref.read(combatControllerProvider.notifier).endEncounter();
    if (context.canPop()) {
      context.pop<CombatPhase?>(outcome);
    } else {
      context.go(AppRoutes.game);
    }
  }

  @override
  void dispose() {
    _eventSubscription?.cancel();
    _eventBus.dispose();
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
    if (pattern == null) {
      _arena = null;
      _arenaPatternId = null;
    } else if (_arenaPatternId != pattern.id) {
      _arenaPatternId = pattern.id;
      _arena = DodgeArenaGame(
        simulation: DodgeSimulation.fromPattern(pattern),
        eventBus: _eventBus,
      );
    }

    return Scaffold(
      backgroundColor: AppColors.voidBlack,
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: _arena == null
                ? const _BattleBackdrop()
                : GameWidget<DodgeArenaGame>(
                    key: ValueKey<String>(_arenaPatternId!),
                    game: _arena!,
                    loadingBuilder: (context) => const _BattleBackdrop(),
                    errorBuilder: (context, error) => const _BattleBackdrop(),
                  ),
          ),
          Positioned.fill(
            child: BattleHud(
              state: state,
              inventory: inventory,
              onFight: () => ref
                  .read(combatControllerProvider.notifier)
                  .performBasicFight(),
              onSkill: (skillId) => ref
                  .read(combatControllerProvider.notifier)
                  .performSkill(skillId),
              onItem: (itemId) => ref
                  .read(combatControllerProvider.notifier)
                  .performItem(itemId),
              onMercy: () =>
                  ref.read(combatControllerProvider.notifier).performMercy(),
              onReturn: _returnToPathmere,
            ),
          ),
        ],
      ),
    );
  }
}

class _BattleBackdrop extends StatelessWidget {
  const _BattleBackdrop();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[AppColors.voidBlack, AppColors.deepSlate],
        ),
      ),
    );
  }
}
