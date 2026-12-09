import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../features/combat/domain/combat_phase.dart';
import '../../features/combat/domain/combat_state.dart';
import '../../features/combat/domain/status_effect.dart';
import '../../features/inventory/application/inventory_controller.dart';
import '../../features/inventory/domain/item_effect.dart';
import '../theme/app_theme.dart';
import '../theme/pixel_text.dart';
import 'battle_move_pad.dart';
import 'battle_visuals.dart';

/// Name shown for the player's side of the battle.
///
/// The protagonist is deliberately unnamed in the story content (their
/// appearance is customizable), so the battle HUD uses the project's own term.
const String kBattleProtagonistName = 'PROTAGONIST';
const String kBattleGuardianName = 'GUARDIAN';

/// The battle commands, in the reference's left-to-right order.
///
/// ACT is only offered by enemies that declare authored act choices, so normal
/// encounters keep the familiar four-button row.
enum _BattleCommand { fight, act, skill, item, mercy }

/// Presentation-only battle HUD.
///
/// It renders a [CombatState] over a [BattleLayout] and reports player intent;
/// combat rules stay in the domain/controller and Flame is never touched here.
/// Every value shown is read from the live state, so the TP meter, HP bar and
/// Spare bar are never decorative.
class BattleHud extends StatefulWidget {
  const BattleHud({
    super.key,
    required this.layout,
    required this.state,
    required this.inventory,
    required this.onFight,
    required this.onAct,
    required this.onSkill,
    required this.onItem,
    required this.onMercy,
    required this.onReturn,
    required this.onMove,
  });

  final BattleLayout layout;
  final CombatState state;
  final InventoryState inventory;
  final VoidCallback onFight;
  final ValueChanged<String> onAct;
  final ValueChanged<String> onSkill;
  final ValueChanged<String> onItem;
  final VoidCallback onMercy;
  final VoidCallback onReturn;

  /// Analog dodge input from the HUD's movement pad.
  final ValueChanged<Offset> onMove;

  @override
  State<BattleHud> createState() => _BattleHudState();
}

class _BattleHudState extends State<BattleHud> {
  _BattleCommand _selected = _BattleCommand.fight;
  _BattleCommand? _openMenu;

  @override
  void didUpdateWidget(covariant BattleHud oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state.phase != CombatPhase.playerTurn && _openMenu != null) {
      _openMenu = null;
    }
  }

  void _select(_BattleCommand command) {
    setState(() {
      _selected = command;
      _openMenu = switch (command) {
        _BattleCommand.act =>
          widget.state.enemy.acts.isEmpty ? null : _BattleCommand.act,
        _BattleCommand.skill =>
          widget.state.skills.isEmpty ? null : _BattleCommand.skill,
        _BattleCommand.item =>
          !widget.inventory.stacks.any((stack) => stack.item.isUsable)
              ? null
              : _BattleCommand.item,
        _BattleCommand.fight || _BattleCommand.mercy => null,
      };
    });
    switch (command) {
      case _BattleCommand.fight:
        widget.onFight();
      case _BattleCommand.mercy:
        widget.onMercy();
      case _BattleCommand.act:
      case _BattleCommand.skill:
      case _BattleCommand.item:
        break;
    }
  }

  void _closeMenu() {
    setState(() => _openMenu = null);
  }

  @override
  Widget build(BuildContext context) {
    final layout = widget.layout;
    final state = widget.state;
    final unit = layout.unit;
    final gap = 6 * unit;
    final terminal = state.isTerminal;
    final menu = _openMenu;
    final activeActor = state.activePartyMember == CombatPartyMember.guardian
        ? state.guardianStats
        : state.playerStats;
    final commandHeight = (layout.hud.height * 0.44)
        .clamp(44 * unit, 96 * unit)
        .toDouble();

    return Stack(
      children: <Widget>[
        Positioned.fromRect(
          rect: layout.enemyPlate,
          child: _EnemyPanel(state: state, unit: unit),
        ),
        Positioned.fromRect(
          rect: layout.turnPlate,
          child: _TurnPanel(state: state, unit: unit),
        ),
        Positioned.fromRect(
          rect: layout.tpMeter,
          child: _TpMeter(
            value: activeActor.stamina,
            max: activeActor.maxStamina,
            unit: unit,
          ),
        ),
        Positioned.fromRect(
          rect: layout.hud,
          child: Row(
            children: <Widget>[
              // Reserved touch region: the movement pad never overlaps the
              // battlefield, the soul or a projectile.
              SizedBox(
                width: layout.padSide,
                height: layout.padSide,
                child: BattleMovePad(
                  active: state.phase == CombatPhase.enemyDodge,
                  onChanged: widget.onMove,
                ),
              ),
              SizedBox(width: gap),
              Expanded(
                child: Column(
                  children: <Widget>[
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          Flexible(
                            flex: 3,
                            child: _PlayerPanel(state: state, unit: unit),
                          ),
                          SizedBox(width: gap),
                          Flexible(
                            flex: 7,
                            child: _DescriptionPanel(
                              text: _descriptionFor(state),
                              accent: state.phase == CombatPhase.enemyDodge,
                              unit: unit,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: gap),
                    SizedBox(
                      height: commandHeight,
                      child: terminal || state.phase != CombatPhase.playerTurn
                          ? const SizedBox.shrink()
                          : _CommandPanel(
                              state: state,
                              inventory: widget.inventory,
                              selected: _selected,
                              unit: unit,
                              onSelect: _select,
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (menu != null)
          Positioned.fromRect(
            rect: layout.choice,
            child: _ChoicePanel(
              title: menu == _BattleCommand.act
                  ? 'ACT'
                  : menu == _BattleCommand.skill
                  ? 'SKILL'
                  : 'ITEMS',
              unit: unit,
              entries: switch (menu) {
                _BattleCommand.act => <_ChoiceEntry>[
                  for (final act in state.enemy.acts)
                    _ChoiceEntry(
                      id: act.id,
                      label: act.label,
                      detail: '+${act.mercyGain} MERCY',
                      enabled: true,
                      onSelected: () {
                        _closeMenu();
                        widget.onAct(act.id);
                      },
                    ),
                ],
                _BattleCommand.skill => <_ChoiceEntry>[
                  for (final skill in state.skills)
                    _ChoiceEntry(
                      id: skill.id,
                      label: skill.name,
                      detail: '${skill.staminaCost} TP',
                      enabled:
                          (state.activePartyMember == CombatPartyMember.guardian
                              ? state.guardianStats.stamina
                              : state.playerStats.stamina) >=
                          skill.staminaCost,
                      onSelected: () {
                        _closeMenu();
                        widget.onSkill(skill.id);
                      },
                    ),
                ],
                _ => <_ChoiceEntry>[
                  for (final stack in widget.inventory.stacks.where(
                    (stack) => stack.item.isUsable,
                  ))
                    _ChoiceEntry(
                      id: stack.item.id,
                      label: stack.item.name,
                      detail:
                          '${_restoreLabel(stack.item.effect)} '
                          'x${stack.quantity}',
                      enabled: true,
                      onSelected: () {
                        _closeMenu();
                        widget.onItem(stack.item.id);
                      },
                    ),
                ],
              },
              emptyLabel: menu == _BattleCommand.act
                  ? 'NO ACT OPTIONS'
                  : menu == _BattleCommand.skill
                  ? 'NO SKILLS AVAILABLE'
                  : 'NO USABLE ITEMS',
              onClose: _closeMenu,
            ),
          ),
        if (terminal)
          Positioned.fromRect(
            rect: layout.outcome,
            child: _OutcomePanel(
              state: state,
              unit: unit,
              onReturn: widget.onReturn,
            ),
          ),
      ],
    );
  }

  /// The line shown in the description box.
  ///
  /// During the enemy's turn the reference gives that phase its own call-out, so
  /// the authored status message is replaced by DODGE! and the rest of the turn
  /// feedback comes back with the command panel.
  String _descriptionFor(CombatState state) {
    if (state.phase == CombatPhase.enemyDodge) {
      return 'DODGE!';
    }
    final menu = _openMenu;
    if (menu == _BattleCommand.skill && state.skills.isEmpty) {
      return 'No skills available.';
    }
    if (menu == _BattleCommand.item &&
        !widget.inventory.stacks.any((stack) => stack.item.isUsable)) {
      return 'No usable items.';
    }
    return state.statusMessage;
  }

  static String _restoreLabel(ItemEffect? effect) => switch (effect) {
    RestoreHealthEffect(:final amount) => '+$amount HP',
    RestoreStaminaEffect(:final amount) => '+$amount TP',
    null => '',
  };
}

class _EnemyPanel extends StatelessWidget {
  const _EnemyPanel({required this.state, required this.unit});

  final CombatState state;
  final double unit;

  @override
  Widget build(BuildContext context) {
    final enemy = state.enemyStats;
    return _Panel(
      unit: unit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: <Widget>[
          Text(
            state.enemy.name.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PixelText.of(size: 10 * unit, color: AppColors.parchment),
          ),
          _StatBar(
            keyName: 'enemy-hp-bar',
            value: enemy.hp,
            max: enemy.maxHp,
            color: const Color(0xFFC9584A),
            height: 6 * unit,
          ),
          _StatBar(
            keyName: 'enemy-spare-bar',
            value: enemy.spare,
            max: enemy.spareThreshold,
            color: AppColors.ember,
            height: 6 * unit,
          ),
          _StatusBadgeLine(
            effects: state.enemyStatusEffects,
            unit: unit,
            semanticPrefix: 'enemy',
          ),
        ],
      ),
    );
  }
}

class _TurnPanel extends StatelessWidget {
  const _TurnPanel({required this.state, required this.unit});

  final CombatState state;
  final double unit;

  @override
  Widget build(BuildContext context) {
    final label = switch (state.phase) {
      CombatPhase.playerTurn =>
        state.activePartyMember == CombatPartyMember.guardian
            ? 'GUARDIAN TURN'
            : 'YOUR TURN',
      CombatPhase.enemyDodge => 'ENEMY ATTACK',
      CombatPhase.victory ||
      CombatPhase.spared ||
      CombatPhase.defeat => 'BATTLE OVER',
    };
    return _Panel(
      unit: unit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            'TURN ${state.turnNumber}',
            style: PixelText.of(size: 9 * unit, color: AppColors.ember),
          ),
          SizedBox(height: 2 * unit),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PixelText.of(size: 7 * unit, color: AppColors.mist),
          ),
        ],
      ),
    );
  }
}

class _PlayerPanel extends StatelessWidget {
  const _PlayerPanel({required this.state, required this.unit});

  final CombatState state;
  final double unit;

  @override
  Widget build(BuildContext context) {
    final protagonist = state.playerStats;
    final guardian = state.guardianStats;
    final protagonistActive =
        state.activePartyMember == CombatPartyMember.protagonist;
    final guardianActive =
        state.activePartyMember == CombatPartyMember.guardian;
    return _Panel(
      unit: unit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: <Widget>[
          _PartyMemberRow(
            name: kBattleProtagonistName,
            hp: protagonist.hp,
            maxHp: protagonist.maxHp,
            active: protagonistActive,
            barKey: 'player-hp-bar',
            unit: unit,
            effects: state.playerStatusEffects,
            semanticPrefix: 'player',
          ),
          if (state.guardianRecruited)
            _PartyMemberRow(
              name: kBattleGuardianName,
              hp: guardian.hp,
              maxHp: guardian.maxHp,
              active: guardianActive,
              barKey: 'guardian-hp-bar',
              unit: unit,
              effects: state.guardianStatusEffects,
              semanticPrefix: 'guardian',
            ),
        ],
      ),
    );
  }
}

class _PartyMemberRow extends StatelessWidget {
  const _PartyMemberRow({
    required this.name,
    required this.hp,
    required this.maxHp,
    required this.active,
    required this.barKey,
    required this.unit,
    this.effects = const <StatusEffectInstance>[],
    this.semanticPrefix = 'player',
  });

  final String name;
  final int hp;
  final int maxHp;
  final bool active;
  final String barKey;
  final double unit;
  final List<StatusEffectInstance> effects;
  final String semanticPrefix;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.ember : AppColors.parchment;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Flexible(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PixelText.of(size: 7 * unit, color: color),
              ),
            ),
            Text(
              '$hp/$maxHp',
              style: PixelText.of(size: 7 * unit, color: color),
            ),
          ],
        ),
        _StatBar(
          keyName: barKey,
          value: hp,
          max: maxHp,
          color: active ? const Color(0xFF7FBF8A) : const Color(0xFF5F8F6A),
          height: 4 * unit,
        ),
        _StatusBadgeLine(
          effects: effects,
          unit: unit,
          semanticPrefix: semanticPrefix,
        ),
      ],
    );
  }
}

/// Vertical TP (Stamina) indicator on the left of the battlefield.
class _TpMeter extends StatelessWidget {
  const _TpMeter({required this.value, required this.max, required this.unit});

  final int value;
  final int max;
  final double unit;

  @override
  Widget build(BuildContext context) {
    final fraction = max == 0 ? 0.0 : (value / max).clamp(0.0, 1.0);
    return Column(
      children: <Widget>[
        Text(
          'TP',
          style: PixelText.of(size: 8 * unit, color: AppColors.ember),
        ),
        SizedBox(height: 2 * unit),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '$value',
            style: PixelText.of(size: 8 * unit, color: AppColors.parchment),
          ),
        ),
        SizedBox(height: 4 * unit),
        Expanded(
          child: Container(
            key: const Key('player-stamina-bar'),
            width: 14 * unit,
            decoration: BoxDecoration(
              color: AppColors.voidBlack.withValues(alpha: 0.85),
              border: Border.all(color: AppColors.mist.withValues(alpha: 0.5)),
            ),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                heightFactor: fraction,
                widthFactor: 1,
                child: const ColoredBox(color: AppColors.ember),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatusBadgeLine extends StatelessWidget {
  const _StatusBadgeLine({
    required this.effects,
    required this.unit,
    required this.semanticPrefix,
  });

  final List<StatusEffectInstance> effects;
  final double unit;
  final String semanticPrefix;

  @override
  Widget build(BuildContext context) {
    if (effects.isEmpty) {
      return const SizedBox.shrink();
    }
    final label = effects.map((effect) => effect.badgeLabel).join('  ');
    return Text(
      label,
      key: Key('$semanticPrefix-status-effects'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: PixelText.of(size: 5.5 * unit, color: AppColors.ember),
    );
  }
}

class _StatBar extends StatelessWidget {
  const _StatBar({
    required this.keyName,
    required this.value,
    required this.max,
    required this.color,
    required this.height,
  });

  final String keyName;
  final int value;
  final int max;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final fraction = max == 0 ? 0.0 : (value / max).clamp(0.0, 1.0);
    return SizedBox(
      height: height,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.voidBlack,
          border: Border.all(color: AppColors.mist.withValues(alpha: 0.35)),
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            key: Key(keyName),
            widthFactor: fraction,
            heightFactor: 1,
            child: ColoredBox(color: color),
          ),
        ),
      ),
    );
  }
}

class _CommandPanel extends StatelessWidget {
  const _CommandPanel({
    required this.state,
    required this.inventory,
    required this.selected,
    required this.unit,
    required this.onSelect,
  });

  final CombatState state;
  final InventoryState inventory;
  final _BattleCommand selected;
  final double unit;
  final ValueChanged<_BattleCommand> onSelect;

  String _label(_BattleCommand command) => switch (command) {
    _BattleCommand.fight => 'FIGHT',
    _BattleCommand.act => 'ACT',
    _BattleCommand.skill => 'SKILL',
    _BattleCommand.item => 'ITEMS',
    _BattleCommand.mercy => 'MERCY',
  };

  String _key(_BattleCommand command) => switch (command) {
    _BattleCommand.fight => 'battle-fight-button',
    _BattleCommand.act => 'battle-act-button',
    _BattleCommand.skill => 'battle-skill-button',
    _BattleCommand.item => 'battle-items-button',
    _BattleCommand.mercy => 'battle-mercy-button',
  };

  List<_BattleCommand> get _visibleCommands => <_BattleCommand>[
    for (final command in _BattleCommand.values)
      if (command != _BattleCommand.act || state.enemy.acts.isNotEmpty) command,
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        for (final command in _visibleCommands) ...<Widget>[
          if (command != _visibleCommands.first) SizedBox(width: 6 * unit),
          Expanded(
            child: _CommandButton(
              actionKey: _key(command),
              label: _label(command),
              icon: command,
              unit: unit,
              selected: selected == command,
              onTap: () => onSelect(command),
            ),
          ),
        ],
      ],
    );
  }
}

class _CommandButton extends StatelessWidget {
  const _CommandButton({
    required this.actionKey,
    required this.label,
    required this.icon,
    required this.unit,
    required this.selected,
    required this.onTap,
  });

  final String actionKey;
  final String label;
  final _BattleCommand icon;
  final double unit;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: Key(actionKey),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.ember.withValues(alpha: 0.14)
              : AppColors.voidBlack.withValues(alpha: 0.82),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: selected
                ? AppColors.ember
                : AppColors.mist.withValues(alpha: 0.35),
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            SizedBox(
              width: 20 * unit,
              height: 20 * unit,
              child: CustomPaint(
                painter: _PixelIconPainter(
                  command: icon,
                  color: selected ? AppColors.ember : AppColors.parchment,
                ),
              ),
            ),
            SizedBox(height: 5 * unit),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: PixelText.of(
                  size: 10 * unit,
                  color: selected ? AppColors.ember : AppColors.parchment,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Blocky command glyphs drawn on a 16x16 pixel grid.
class _PixelIconPainter extends CustomPainter {
  const _PixelIconPainter({required this.command, required this.color});

  final _BattleCommand command;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 16;
    final paint = Paint()..color = color;
    void rect(double x, double y, double w, double h) {
      canvas.drawRect(
        Rect.fromLTWH(x * unit, y * unit, w * unit, h * unit),
        paint,
      );
    }

    switch (command) {
      case _BattleCommand.fight:
        canvas.save();
        canvas.translate(size.width / 2, size.height / 2);
        canvas.rotate(-math.pi / 4);
        canvas.translate(-size.width / 2, -size.height / 2);
        rect(7, 1, 2, 11);
        rect(5, 11, 6, 2);
        rect(7, 13, 2, 2);
        canvas.restore();
      case _BattleCommand.act:
        rect(2, 5, 12, 6);
        rect(7, 7, 2, 2);
        rect(2, 11, 3, 2);
      case _BattleCommand.skill:
        rect(7, 2, 2, 12);
        rect(2, 7, 12, 2);
        rect(5, 5, 6, 6);
      case _BattleCommand.item:
        rect(3, 5, 10, 9);
        rect(5, 2, 6, 2);
        rect(5, 4, 1, 2);
        rect(10, 4, 1, 2);
        rect(5, 8, 6, 3);
      case _BattleCommand.mercy:
        rect(2, 3, 5, 5);
        rect(9, 3, 5, 5);
        rect(2, 8, 12, 2);
        rect(4, 10, 8, 2);
        rect(6, 12, 4, 2);
    }
  }

  @override
  bool shouldRepaint(_PixelIconPainter oldDelegate) =>
      oldDelegate.command != command || oldDelegate.color != color;
}

class _ChoicePanel extends StatelessWidget {
  const _ChoicePanel({
    required this.title,
    required this.entries,
    required this.emptyLabel,
    required this.unit,
    required this.onClose,
  });

  final String title;
  final List<_ChoiceEntry> entries;
  final String emptyLabel;
  final double unit;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      unit: unit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                title,
                style: PixelText.of(size: 9 * unit, color: AppColors.ember),
              ),
              GestureDetector(
                key: const Key('battle-menu-back-button'),
                behavior: HitTestBehavior.opaque,
                onTap: onClose,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4 * unit),
                  child: Text(
                    'BACK',
                    style: PixelText.of(size: 8 * unit, color: AppColors.mist),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 4 * unit),
          Expanded(
            child: entries.isEmpty
                ? Center(
                    child: Text(
                      emptyLabel,
                      style: PixelText.of(
                        size: 8 * unit,
                        color: AppColors.mist,
                      ),
                    ),
                  )
                : ListView(
                    padding: EdgeInsets.zero,
                    children: <Widget>[
                      for (final entry in entries)
                        GestureDetector(
                          key: Key('battle-choice-${entry.id}'),
                          behavior: HitTestBehavior.opaque,
                          onTap: entry.enabled ? entry.onSelected : null,
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 3 * unit),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                Flexible(
                                  child: Text(
                                    entry.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: PixelText.of(
                                      size: 8 * unit,
                                      color: entry.enabled
                                          ? AppColors.parchment
                                          : AppColors.mist.withValues(
                                              alpha: 0.5,
                                            ),
                                    ),
                                  ),
                                ),
                                SizedBox(width: 8 * unit),
                                Text(
                                  entry.detail,
                                  style: PixelText.of(
                                    size: 8 * unit,
                                    color: AppColors.mist,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _ChoiceEntry {
  const _ChoiceEntry({
    required this.id,
    required this.label,
    required this.detail,
    required this.enabled,
    required this.onSelected,
  });

  final String id;
  final String label;
  final String detail;
  final bool enabled;
  final VoidCallback onSelected;
}

class _DescriptionPanel extends StatelessWidget {
  const _DescriptionPanel({
    required this.text,
    required this.accent,
    required this.unit,
  });

  final String text;
  final bool accent;
  final double unit;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      unit: unit,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          text,
          key: const Key('battle-status'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: PixelText.of(
            size: 11 * unit,
            color: accent ? AppColors.ember : AppColors.parchment,
            letterSpacing: accent ? 3 : 0.6,
            height: 1.5,
          ),
        ),
      ),
    );
  }
}

/// Animated victory/spared/defeat presentation.
///
/// The panel scales and fades in so the result reads as a beat rather than a
/// state flip; the closing curtain then plays on RETURN.
class _OutcomePanel extends StatefulWidget {
  const _OutcomePanel({
    required this.state,
    required this.unit,
    required this.onReturn,
  });

  final CombatState state;
  final double unit;
  final VoidCallback onReturn;

  @override
  State<_OutcomePanel> createState() => _OutcomePanelState();
}

class _OutcomePanelState extends State<_OutcomePanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  )..forward();

  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final unit = widget.unit;
    final state = widget.state;
    final label = switch (state.phase) {
      CombatPhase.victory => 'VICTORY',
      CombatPhase.spared => 'SPARED',
      CombatPhase.defeat => 'DEFEATED',
      CombatPhase.playerTurn || CombatPhase.enemyDodge => '',
    };
    return FadeTransition(
      opacity: _curve,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.88, end: 1).animate(_curve),
        child: _Panel(
          unit: unit,
          borderColor: AppColors.ember.withValues(alpha: 0.6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  key: const Key('battle-outcome-banner'),
                  style: PixelText.of(
                    size: 20 * unit,
                    color: AppColors.ember,
                    letterSpacing: 3,
                  ),
                ),
              ),
              SizedBox(height: 8 * unit),
              Flexible(
                child: Text(
                  state.statusMessage,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: PixelText.of(size: 8 * unit, color: AppColors.mist),
                ),
              ),
              SizedBox(height: 10 * unit),
              GestureDetector(
                key: const Key('battle-return-button'),
                behavior: HitTestBehavior.opaque,
                onTap: widget.onReturn,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 18 * unit,
                    vertical: 8 * unit,
                  ),
                  decoration: battlePanelDecoration(
                    borderColor: AppColors.ember,
                    radius: 4,
                  ),
                  child: Text(
                    'RETURN',
                    style: PixelText.of(
                      size: 10 * unit,
                      color: AppColors.ember,
                    ),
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

class _Panel extends StatelessWidget {
  const _Panel({required this.child, required this.unit, this.borderColor});

  final Widget child;
  final double unit;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: battlePanelDecoration(borderColor: borderColor, radius: 4),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 10 * unit,
          vertical: 4 * unit,
        ),
        child: child,
      ),
    );
  }
}
