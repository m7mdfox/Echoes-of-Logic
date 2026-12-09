import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/pixel_text.dart';

/// Top-right overworld HUD: the current region objective and the inventory
/// entry point.
///
/// Presentation only. The objective text is authored world content or the
/// active quest step supplied by the screen, and the widget reports taps; it
/// owns no state and has no Flame imports. The pill and the button use the same
/// chrome and type as the battle HUD and the menus.
class OverworldHudOverlay extends StatelessWidget {
  const OverworldHudOverlay({
    super.key,
    required this.displayName,
    required this.objectiveLabel,
    required this.onOpenInventory,
    this.onOpenSettings,
    this.activeObjectiveLabel,
  });

  /// Authored region name, when the world defines one.
  final String? displayName;

  /// Authored objective line, when the world defines one.
  final String? objectiveLabel;

  /// Objective of the active quest's current step, when a quest is active.
  ///
  /// Takes precedence over [objectiveLabel] so the HUD tracks quest progress,
  /// and falls back to the authored world objective when no quest is active.
  final String? activeObjectiveLabel;

  final VoidCallback onOpenInventory;

  final VoidCallback? onOpenSettings;

  /// `Region — Objective`, or whichever parts are authored.
  String? get _objectiveText {
    final region = displayName?.trim();
    final active = activeObjectiveLabel?.trim();
    final objective = active != null && active.isNotEmpty
        ? active
        : objectiveLabel?.trim();
    final hasRegion = region != null && region.isNotEmpty;
    final hasObjective = objective != null && objective.isNotEmpty;
    if (hasRegion && hasObjective) {
      return '$region — $objective';
    }
    if (hasRegion) {
      return region;
    }
    if (hasObjective) {
      return objective;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final objective = _objectiveText;
    return Row(
      key: const Key('overworld-hud'),
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (objective != null) ...<Widget>[
          Flexible(child: _ObjectivePill(label: objective)),
          const SizedBox(width: 10),
        ],
        FilledButton.icon(
          key: const Key('hud-inventory-button'),
          onPressed: onOpenInventory,
          icon: const Icon(Icons.inventory_2_outlined, size: 16),
          label: const Text('INVENTORY'),
        ),
        const SizedBox(width: 6),
        IconButton(
          key: const Key('hud-settings-button'),
          onPressed: onOpenSettings,
          tooltip: 'Settings',
          icon: const Icon(Icons.settings_outlined, size: 20),
          color: AppColors.parchment,
        ),
      ],
    );
  }
}

class _ObjectivePill extends StatelessWidget {
  const _ObjectivePill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      key: const Key('hud-objective'),
      decoration: gamePanelDecoration(
        borderColor: AppColors.border,
        color: AppColors.panel.withValues(alpha: 0.85),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: AppColors.ember,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PixelText.of(size: 8, color: AppColors.parchment),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
