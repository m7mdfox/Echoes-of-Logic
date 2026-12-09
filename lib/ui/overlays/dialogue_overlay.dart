import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/dialogue/application/dialogue_controller.dart';
import '../../features/settings/application/settings_controller.dart';
import '../theme/app_theme.dart';

/// Landscape-friendly dialogue panel layered above the Flame game.
///
/// This widget is presentation only: it renders dialogue state and reports
/// Next/Close intent. It has no Flame imports and never touches game
/// components.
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
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: DecoratedBox(
              key: const Key('dialogue-overlay'),
              decoration: BoxDecoration(
                color: AppColors.deepSlate.withValues(alpha: 0.96),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.ember.withValues(alpha: 0.6),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
                child: _body(
                  context,
                  ref.watch(settingsControllerProvider).dialogueFontScale,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, double fontScale) {
    if (state.isLoading) {
      return const Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(width: 12),
          Text('LOADING DIALOGUE'),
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
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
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
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppColors.ember,
                  fontWeight: FontWeight.w600,
                  fontSize: 16 * fontScale,
                ),
              ),
            ),
            Text(
              '${session.lineIndex + 1} / $lineCount',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.mist),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          session.currentLine,
          key: const Key('dialogue-current-line'),
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            color: AppColors.parchment,
            height: 1.35,
            fontSize: 16 * fontScale,
          ),
        ),
        const SizedBox(height: 12),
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
