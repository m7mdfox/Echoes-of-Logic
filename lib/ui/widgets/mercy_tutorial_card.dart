import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Non-blocking first-battle hint about ACT, MERCY and the Spare Bar.
class MercyTutorialCard extends StatelessWidget {
  const MercyTutorialCard({super.key, required this.onDismiss});

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: DecoratedBox(
          key: const Key('battle-mercy-tutorial'),
          decoration: BoxDecoration(
            color: AppColors.deepSlate.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.ember.withValues(alpha: 0.7)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
            child: Row(
              children: <Widget>[
                const Icon(Icons.lightbulb_outline, color: AppColors.ember),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'ACT and MERCY fill the Spare Bar. Fill it to end the '
                    'battle peacefully. You can still win with FIGHT.',
                    style: TextStyle(
                      color: AppColors.parchment,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('battle-mercy-tutorial-close'),
                  onPressed: onDismiss,
                  icon: const Icon(Icons.close, size: 18),
                  color: AppColors.mist,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
