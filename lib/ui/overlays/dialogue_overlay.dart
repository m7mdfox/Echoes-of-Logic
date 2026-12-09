import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/dialogue/application/dialogue_controller.dart';
import '../../features/settings/application/settings_controller.dart';
import '../theme/app_theme.dart';
import '../theme/game_ui.dart';
import '../theme/pixel_text.dart';

/// Landscape-friendly dialogue panel layered above the Flame game.
///
/// This widget is presentation only: it renders dialogue state and reports
/// Next/Close intent. It has no Flame imports and never touches game
/// components. The chrome comes from the shared [GamePanel], so a dialogue box
/// belongs to the same visual family as the inventory and the battle HUD.
class DialogueOverlay extends ConsumerWidget {
  const DialogueOverlay({
    super.key,
    required this.state,
    required this.onAdvance,
    required this.onClose,
  });

  final AsyncValue<DialogueSession?> state;
  final VoidCallback onAdvance;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (state.value == null && !state.isLoading && !state.hasError) {
      return const SizedBox.shrink();
    }

    return SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: GamePanel(
            key: const Key('dialogue-overlay'),
            maxWidth: 760,
            borderColor: AppColors.ember.withValues(alpha: 0.75),
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
            child: _body(
              context,
              ref.watch(settingsControllerProvider).dialogueFontScale,
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, double fontScale) {
    if (state.isLoading) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 12),
          Text(
            'LOADING DIALOGUE',
            style: PixelText.of(size: 9, color: AppColors.mist),
          ),
        ],
      );
    }

    if (state.hasError) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'DIALOGUE FAILED TO LOAD',
            style: PixelText.of(
              size: 9,
              color: Theme.of(context).colorScheme.error,
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(onPressed: onClose, child: const Text('CLOSE')),
          ),
        ],
      );
    }

    final session = state.value!;
    final lineCount = session.sequence.lines.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                session.sequence.speaker,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PixelText.of(
                  size: 12 * fontScale,
                  color: AppColors.ember,
                  letterSpacing: 2,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '${session.lineIndex + 1} / $lineCount',
              style: PixelText.of(size: 9, color: AppColors.mist),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(height: 2, color: AppColors.border),
        const SizedBox(height: 10),
        Text(
          session.currentLine,
          key: const Key('dialogue-current-line'),
          // The base size follows the dialogue accessibility contract: the
          // player's text-size setting multiplies this exact value.
          style: PixelText.of(
            size: 16 * fontScale,
            color: AppColors.parchment,
            letterSpacing: 0.4,
            height: 1.6,
          ),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            key: const Key('dialogue-action-button'),
            onPressed: onAdvance,
            child: Text(session.isLastLine ? 'CLOSE' : 'NEXT'),
          ),
        ),
      ],
    );
  }
}
