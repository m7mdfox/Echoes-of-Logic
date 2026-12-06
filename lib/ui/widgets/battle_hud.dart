import 'package:flutter/material.dart';

import '../../features/combat/domain/combat_phase.dart';
import '../../features/combat/domain/combat_state.dart';
import '../../features/inventory/application/inventory_controller.dart';
import '../theme/app_theme.dart';

/// Presentation-only combat HUD.
///
/// It renders a [CombatState] and reports player intent; combat rules stay in
/// the domain/controller and Flame is never touched here.
class BattleHud extends StatelessWidget {
  const BattleHud({
    super.key,
    required this.state,
    required this.inventory,
    required this.onFight,
    required this.onSkill,
    required this.onItem,
    required this.onMercy,
    required this.onReturn,
  });

  final CombatState state;
  final InventoryState inventory;
  final VoidCallback onFight;
  final ValueChanged<String> onSkill;
  final ValueChanged<String> onItem;
  final VoidCallback onMercy;
  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _CombatantPanel(state: state),
            const SizedBox(height: 10),
            _PlayerPanel(state: state),
            const Spacer(),
            _StatusBanner(text: state.statusMessage),
            const SizedBox(height: 12),
            if (state.phase == CombatPhase.playerTurn)
              _ActionPanel(
                state: state,
                inventory: inventory,
                onFight: onFight,
                onSkill: onSkill,
                onItem: onItem,
                onMercy: onMercy,
              )
            else if (state.phase == CombatPhase.enemyDodge)
              const _DodgeBanner()
            else
              _OutcomePanel(state: state, onReturn: onReturn),
          ],
        ),
      ),
    );
  }
}

class _CombatantPanel extends StatelessWidget {
  const _CombatantPanel({required this.state});

  final CombatState state;

  @override
  Widget build(BuildContext context) {
    final enemy = state.enemyStats;
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            state.enemy.name.toUpperCase(),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: AppColors.parchment,
              letterSpacing: 3,
            ),
          ),
          const SizedBox(height: 6),
          _StatBar(
            keyName: 'enemy-hp-bar',
            label: 'ENEMY HP',
            value: enemy.hp,
            max: enemy.maxHp,
            color: const Color(0xFFC9584A),
          ),
          const SizedBox(height: 6),
          _StatBar(
            keyName: 'enemy-spare-bar',
            label:
                'SPARE ${((enemy.spare / enemy.spareThreshold) * 100).round()}%',
            value: enemy.spare,
            max: enemy.spareThreshold,
            color: AppColors.ember,
          ),
        ],
      ),
    );
  }
}

class _PlayerPanel extends StatelessWidget {
  const _PlayerPanel({required this.state});

  final CombatState state;

  @override
  Widget build(BuildContext context) {
    final player = state.playerStats;
    return _Panel(
      child: Row(
        children: <Widget>[
          Expanded(
            child: _StatBar(
              keyName: 'player-hp-bar',
              label: 'HP',
              value: player.hp,
              max: player.maxHp,
              color: const Color(0xFF7FBF8A),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: _StatBar(
              keyName: 'player-stamina-bar',
              label: 'STAMINA',
              value: player.stamina,
              max: player.maxStamina,
              color: const Color(0xFF6E9ED8),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatBar extends StatelessWidget {
  const _StatBar({
    required this.keyName,
    required this.label,
    required this.value,
    required this.max,
    required this.color,
  });

  final String keyName;
  final String label;
  final int value;
  final int max;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.mist),
            ),
            Text(
              '$value/$max',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.parchment),
            ),
          ],
        ),
        const SizedBox(height: 3),
        LinearProgressIndicator(
          key: Key(keyName),
          value: max == 0 ? 0 : value / max,
          minHeight: 7,
          backgroundColor: AppColors.voidBlack,
          valueColor: AlwaysStoppedAnimation<Color>(color),
        ),
      ],
    );
  }
}

class _ActionPanel extends StatelessWidget {
  const _ActionPanel({
    required this.state,
    required this.inventory,
    required this.onFight,
    required this.onSkill,
    required this.onItem,
    required this.onMercy,
  });

  final CombatState state;
  final InventoryState inventory;
  final VoidCallback onFight;
  final ValueChanged<String> onSkill;
  final ValueChanged<String> onItem;
  final VoidCallback onMercy;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      alignment: WrapAlignment.center,
      children: <Widget>[
        FilledButton(
          key: const Key('battle-fight-button'),
          onPressed: onFight,
          child: const Text('FIGHT'),
        ),
        PopupMenuButton<String>(
          key: const Key('battle-skill-button'),
          tooltip: 'SKILL',
          enabled: state.skills.isNotEmpty,
          onSelected: onSkill,
          itemBuilder: (context) => <PopupMenuEntry<String>>[
            for (final skill in state.skills)
              PopupMenuItem<String>(
                value: skill.id,
                child: Text('${skill.name} (${skill.staminaCost} STA)'),
              ),
          ],
          child: _MenuButton(label: 'SKILL'),
        ),
        PopupMenuButton<String>(
          key: const Key('battle-items-button'),
          tooltip: 'ITEMS',
          enabled: inventory.stacks.isNotEmpty,
          onSelected: onItem,
          itemBuilder: (context) => <PopupMenuEntry<String>>[
            for (final stack in inventory.stacks)
              PopupMenuItem<String>(
                value: stack.item.id,
                child: Text('${stack.item.name} x${stack.quantity}'),
              ),
          ],
          child: _MenuButton(label: 'ITEMS'),
        ),
        FilledButton(
          key: const Key('battle-mercy-button'),
          onPressed: onMercy,
          child: const Text('MERCY'),
        ),
      ],
    );
  }
}

class _MenuButton extends StatelessWidget {
  const _MenuButton({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.mist),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        child: Text(label),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.deepSlate.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            text,
            key: const Key('battle-status'),
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: AppColors.parchment),
          ),
        ),
      ),
    );
  }
}

class _DodgeBanner extends StatelessWidget {
  const _DodgeBanner();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        'DODGE!',
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: AppColors.ember,
          letterSpacing: 5,
        ),
      ),
    );
  }
}

class _OutcomePanel extends StatelessWidget {
  const _OutcomePanel({required this.state, required this.onReturn});

  final CombatState state;
  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context) {
    final label = switch (state.phase) {
      CombatPhase.victory => 'VICTORY',
      CombatPhase.spared => 'SPARED',
      CombatPhase.defeat => 'DEFEATED',
      CombatPhase.playerTurn || CombatPhase.enemyDodge => '',
    };
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            key: const Key('battle-outcome-banner'),
            style: Theme.of(context).textTheme.displayLarge?.copyWith(
              color: AppColors.ember,
              fontSize: 34,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('battle-return-button'),
            onPressed: onReturn,
            child: const Text('RETURN'),
          ),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.deepSlate.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.mist.withValues(alpha: 0.35)),
      ),
      child: Padding(padding: const EdgeInsets.all(12), child: child),
    );
  }
}
