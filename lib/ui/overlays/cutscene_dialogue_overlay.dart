import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/dialogue/application/dialogue_controller.dart';
import '../../features/settings/application/settings_controller.dart';
import '../theme/app_theme.dart';
import '../theme/game_ui.dart';
import '../theme/pixel_text.dart';

/// Dialogue box placed above the characters during the opening cutscene.
///
/// Presentation only: it renders [DialogueSession] state and reports advance
/// intent. The panel sits at the top centre and is height-limited with a
/// scrollable line so long text never overflows or covers the characters on
/// the lower grass area. Advance stays disabled unless the caller allows it.
class CutsceneDialogueOverlay extends ConsumerWidget {
  const CutsceneDialogueOverlay({
    super.key,
    required this.state,
    required this.canAdvance,
    required this.onAdvance,
    required this.onClose,
  });

  final AsyncValue<DialogueSession?> state;

  /// Whether the cutscene is in its dialogue phase and may accept an advance.
  final bool canAdvance;

  final VoidCallback onAdvance;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (state.value == null && !state.isLoading && !state.hasError) {
      return const SizedBox.shrink();
    }
    final fontScale = ref.watch(settingsControllerProvider).dialogueFontScale;
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 720,
                  maxHeight: constraints.maxHeight * 0.44,
                ),
                child: GamePanel(
                  key: const Key('cutscene-dialogue-overlay'),
                  borderColor: AppColors.ember.withValues(alpha: 0.75),
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
                  child: _body(context, fontScale),
                ),
              ),
            ),
          );
        },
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
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              key: const Key('cutscene-dialogue-close-button'),
              onPressed: onClose,
              child: const Text('CLOSE'),
            ),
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
                session.currentSpeaker,
                key: const Key('cutscene-dialogue-speaker'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PixelText.of(
                  size: 11 * fontScale,
                  color: AppColors.ember,
                  letterSpacing: 2,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '${session.lineIndex + 1} / $lineCount',
              key: const Key('cutscene-dialogue-progress'),
              style: PixelText.of(size: 8, color: AppColors.mist),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(height: 2, color: AppColors.border),
        const SizedBox(height: 8),
        Flexible(
          child: SingleChildScrollView(
            child: Text(
              session.currentLine,
              key: const Key('cutscene-dialogue-line'),
              style: PixelText.of(
                size: 13 * fontScale,
                color: AppColors.parchment,
                letterSpacing: 0.4,
                height: 1.5,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            key: const Key('cutscene-dialogue-next-button'),
            onPressed: canAdvance ? onAdvance : null,
            child: Text(session.isLastLine ? 'CLOSE' : 'NEXT'),
          ),
        ),
      ],
    );
  }
}
