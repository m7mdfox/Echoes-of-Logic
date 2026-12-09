import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/pixel_text.dart';

/// Non-blocking first-battle hint about MERCY and the Spare Bar.
///
/// The battle screen places it inside [BattleLayout.tutorial], a free block of
/// the battlefield, so it never covers a health bar, a command button or the
/// dodge box. It is compact on purpose: the reserved block is a narrow column.
class MercyTutorialCard extends StatelessWidget {
  const MercyTutorialCard({super.key, required this.onDismiss});

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      key: const Key('battle-mercy-tutorial'),
      decoration: gamePanelDecoration(
        borderColor: AppColors.ember,
        radius: 2,
        color: AppColors.panel.withValues(alpha: 0.97),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'TIP',
                    style: PixelText.of(
                      size: 8,
                      color: AppColors.ember,
                      letterSpacing: 2,
                    ),
                  ),
                ),
                GestureDetector(
                  key: const Key('battle-mercy-tutorial-close'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onDismiss,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      'X',
                      style: PixelText.of(size: 8, color: AppColors.mist),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              'MERCY fills the Spare Bar. Fill it to end the battle '
              'peacefully.',
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: PixelText.of(
                size: 7,
                color: AppColors.parchment,
                letterSpacing: 0.5,
                height: 1.7,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
