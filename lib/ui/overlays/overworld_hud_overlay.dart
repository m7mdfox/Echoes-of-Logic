import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Top-right overworld HUD: the current region objective and the inventory
/// entry point.
///
/// Presentation only. The objective text is authored world content and the
/// widget reports taps; it owns no state and has no Flame imports.
class OverworldHudOverlay extends StatelessWidget {
  const OverworldHudOverlay({
    super.key,
    required this.displayName,
    required this.objectiveLabel,
    required this.onOpenInventory,
  });

  /// Authored region name, when the world defines one.
  final String? displayName;

  /// Authored objective line, when the world defines one.
  final String? objectiveLabel;

  final VoidCallback onOpenInventory;

  /// `Region — Objective`, or whichever of the two is authored.
  String? get _objectiveText {
    final region = displayName?.trim();
    final objective = objectiveLabel?.trim();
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
          _ObjectivePill(label: objective),
          const SizedBox(width: 12),
        ],
        FilledButton.icon(
          key: const Key('inventory-button'),
          onPressed: onOpenInventory,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          icon: const Icon(Icons.inventory_2_outlined, size: 18),
          label: const Text('INVENTORY'),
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
              decoration: const BoxDecoration(
                color: AppColors.ember,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.parchment),
            ),
          ],
        ),
      ),
    );
  }
}
