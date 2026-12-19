import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers/game_providers.dart';
import '../../features/puzzles/application/puzzle_controller.dart';
import '../../features/puzzles/domain/circuit_evaluation.dart';
import '../../features/puzzles/domain/circuit_piece_type.dart';
import '../../features/puzzles/domain/navigation_station_sequence.dart';
import '../../features/puzzles/domain/puzzle_definition.dart';
import '../../features/settings/application/settings_controller.dart';
import '../theme/app_theme.dart';
import '../theme/game_ui.dart';
import '../theme/pixel_text.dart';
import 'circuit_board.dart';
import 'circuit_piece_icon.dart';

const Color _energizedColor = Color(0xFF6EF7D2);

/// Landscape-friendly modal panel for the active grid circuit puzzle.
///
/// Presentation only: it renders [PuzzleState] and reports piece selection,
/// cell taps, rotate, remove, submit, reset and close intent. It has no Flame
/// imports and never touches game components.
class PuzzleOverlay extends ConsumerWidget {
  const PuzzleOverlay({
    super.key,
    required this.state,
    required this.onSubmit,
    required this.onReset,
    required this.onClose,
    this.onSelectPieceType,
    this.onTapCell,
    this.onRotateSelected,
    this.onRemoveSelected,
  });

  final PuzzleState state;

  final VoidCallback onSubmit;
  final VoidCallback onReset;
  final VoidCallback onClose;
  final void Function(CircuitPieceType type)? onSelectPieceType;
  final void Function(int row, int col)? onTapCell;
  final VoidCallback? onRotateSelected;
  final VoidCallback? onRemoveSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final puzzle = state.activePuzzle;
    final controller = ref.read(puzzleControllerProvider.notifier);
    final fontScale = ref.watch(settingsControllerProvider).dialogueFontScale;
    return GameScrim(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final panelHeight = (constraints.maxHeight - 16)
                  .clamp(300.0, 560.0)
                  .toDouble();
              return Center(
                child: GamePanel(
                  key: const Key('puzzle-overlay'),
                  maxWidth: 1120,
                  borderColor: AppColors.ember.withValues(alpha: 0.75),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: SizedBox(
                    height: panelHeight,
                    child: puzzle == null
                        ? _missingBody(context)
                        : _puzzleBody(context, puzzle, controller, fontScale),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _missingBody(BuildContext context) {
    final message = state.errorMessage ?? 'Puzzle content is unavailable.';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'PUZZLE FAILED TO LOAD',
          style: PixelText.of(
            size: 10,
            color: Theme.of(context).colorScheme.error,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          message,
          key: const Key('puzzle-feedback'),
          style: PixelText.of(size: 11, color: AppColors.parchment),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            key: const Key('puzzle-close-button'),
            onPressed: onClose,
            child: const Text('CLOSE'),
          ),
        ),
      ],
    );
  }

  Widget _puzzleBody(
    BuildContext context,
    PuzzleDefinition puzzle,
    PuzzleController controller,
    double fontScale,
  ) {
    final stage = state.navigationStationStage;
    final progress = [
      for (final id in navigationStationPuzzleIds)
        state.solvedPuzzleIds.contains(id) ? '✓' : '○',
    ].join(' ');
    final header = GamePanelHeader(
      title: puzzle.title.toUpperCase(),
      trailing: stage == null
          ? '${puzzle.rows} × ${puzzle.cols}'
          : 'STAGE $stage/${navigationStationPuzzleIds.length}  $progress',
      titleKey: const Key('puzzle-title'),
    );
    if (stage != null && state.navigationStationAllSolved) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          Expanded(
            child: Center(
              child: Text(
                'STATION REPAIRED',
                key: const Key('puzzle-repaired-status'),
                style: PixelText.of(
                  size: 14 * fontScale,
                  color: _energizedColor,
                ),
              ),
            ),
          ),
          Align(alignment: Alignment.centerRight, child: _closeButton()),
        ],
      );
    }
    final evaluation = state.evaluation ?? puzzle.evaluate(state.placedPieces);
    final selectedPiece = state.selectedPiece;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        header,
        const SizedBox(height: 4),
        Text(
          puzzle.description,
          key: const Key('puzzle-description'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: PixelText.of(
            size: 10 * fontScale,
            color: AppColors.parchment,
            letterSpacing: 0.3,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 8),
        _topBar(evaluation),
        const SizedBox(height: 10),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SizedBox(
                width: 168,
                child: _inventoryPanel(context, puzzle, controller),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CircuitBoard(
                  puzzle: puzzle,
                  placedPieces: state.placedPieces,
                  evaluation: evaluation,
                  selectedCell: state.selectedCell,
                  onTapCell: (row, col) =>
                      (onTapCell ?? controller.tapCell)(row, col),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _feedback(context, evaluation),
        const SizedBox(height: 6),
        _bottomBar(controller, selectedPiece != null),
      ],
    );
  }

  Widget _topBar(CircuitEvaluation evaluation) {
    return Row(
      children: <Widget>[
        _signalBadge(
          const Key('puzzle-actual-signal'),
          'ACTUAL SIGNAL',
          evaluation.actualSignal,
          evaluation.isSolved ? AppColors.ember : _energizedColor,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _SignalProgressBar(
            key: const Key('puzzle-signal-bar'),
            actual: evaluation.actualSignal,
            target: evaluation.targetSignal,
          ),
        ),
        const SizedBox(width: 10),
        _signalBadge(
          const Key('puzzle-target-signal'),
          'TARGET SIGNAL',
          evaluation.targetSignal,
          AppColors.ember,
        ),
      ],
    );
  }

  Widget _signalBadge(Key key, String label, int value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.deepSlate.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: color.withValues(alpha: 0.75), width: 2),
      ),
      child: Text(
        '$label $value',
        key: key,
        style: PixelText.of(size: 9, color: color),
      ),
    );
  }

  Widget _inventoryPanel(
    BuildContext context,
    PuzzleDefinition puzzle,
    PuzzleController controller,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('INVENTORY', style: PixelText.of(size: 9, color: AppColors.mist)),
        const SizedBox(height: 6),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              children: <Widget>[
                for (final entry in puzzle.inventory.entries)
                  _inventoryTile(context, entry.key, controller),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _inventoryTile(
    BuildContext context,
    CircuitPieceType type,
    PuzzleController controller,
  ) {
    final remaining = state.remainingCount(type);
    final selected = state.selectedPieceType == type;
    final enabled = remaining > 0;
    return GestureDetector(
      key: Key('puzzle-inventory-${type.jsonName}'),
      onTap: enabled
          ? () => (onSelectPieceType ?? controller.selectPieceType)(type)
          : null,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.ember.withValues(alpha: 0.18)
              : AppColors.deepSlate.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(2),
          border: Border.all(
            color: selected ? AppColors.ember : AppColors.border,
            width: 2,
          ),
        ),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 24,
              height: 24,
              child: CircuitPieceIcon(type: type),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                type.jsonName.toUpperCase(),
                style: PixelText.of(
                  size: 8,
                  color: enabled
                      ? AppColors.parchment
                      : AppColors.mist.withValues(alpha: 0.5),
                ),
              ),
            ),
            Text(
              'x$remaining',
              key: Key('puzzle-inventory-count-${type.jsonName}'),
              style: PixelText.of(
                size: 8,
                color: enabled
                    ? AppColors.ember
                    : Theme.of(context).colorScheme.error,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _feedback(BuildContext context, CircuitEvaluation evaluation) {
    final String text;
    final Color color;
    if (state.errorMessage != null) {
      text = state.errorMessage!;
      color = Theme.of(context).colorScheme.error;
    } else if (state.submitAttempted) {
      if (evaluation.isSolved) {
        text = 'CIRCUIT RESTORED — SIGNAL CALIBRATED';
        color = AppColors.ember;
      } else if (!evaluation.isConnected) {
        text = 'SIGNAL MISMATCH — ROUTE THE CABLE TO THE TARGET';
        color = Theme.of(context).colorScheme.error;
      } else {
        text =
            'SIGNAL MISMATCH — ACTUAL ${evaluation.actualSignal}, '
            'TARGET ${evaluation.targetSignal}';
        color = Theme.of(context).colorScheme.error;
      }
    } else if (evaluation.isSolved) {
      text = 'CIRCUIT COMPLETE — TEST CIRCUIT TO CONFIRM';
      color = AppColors.ember;
    } else {
      text = 'SELECT A PIECE, TAP THE GRID TO PLACE IT, TAP AGAIN TO ROTATE';
      color = AppColors.mist;
    }
    return Text(
      text,
      key: const Key('puzzle-feedback'),
      style: PixelText.of(size: 9, color: color),
    );
  }

  Widget _bottomBar(PuzzleController controller, bool hasSelectedPiece) {
    return Row(
      children: <Widget>[
        FilledButton(
          key: const Key('puzzle-rotate-button'),
          onPressed: hasSelectedPiece
              ? (onRotateSelected ?? controller.rotateSelected)
              : null,
          style: _compactButtonStyle(),
          child: const Text('ROTATE'),
        ),
        const SizedBox(width: 6),
        FilledButton(
          key: const Key('puzzle-remove-button'),
          onPressed: hasSelectedPiece
              ? (onRemoveSelected ?? controller.removeSelected)
              : null,
          style: _compactButtonStyle(),
          child: const Text('REMOVE'),
        ),
        const SizedBox(width: 6),
        TextButton(
          key: const Key('puzzle-reset-button'),
          onPressed: onReset,
          child: const Text('RESET CIRCUIT'),
        ),
        const Spacer(),
        if (state.canAdvanceNavigationStation)
          FilledButton(
            key: const Key('puzzle-next-button'),
            onPressed: controller.openNextNavigationPuzzle,
            style: _compactButtonStyle(),
            child: const Text('NEXT PUZZLE'),
          )
        else
          FilledButton(
            key: const Key('puzzle-submit-button'),
            onPressed: onSubmit,
            style: _compactButtonStyle(),
            child: const Text('TEST CIRCUIT'),
          ),
        const SizedBox(width: 6),
        _closeButton(),
      ],
    );
  }

  Widget _closeButton() => TextButton(
    key: const Key('puzzle-close-button'),
    onPressed: onClose,
    child: const Text('CLOSE'),
  );

  ButtonStyle _compactButtonStyle() {
    return FilledButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      minimumSize: const Size(0, 34),
    );
  }
}

class _SignalProgressBar extends StatelessWidget {
  const _SignalProgressBar({
    super.key,
    required this.actual,
    required this.target,
  });

  final int actual;
  final int target;

  @override
  Widget build(BuildContext context) {
    final errorColor = Theme.of(context).colorScheme.error;
    final maxValue = actual > target ? actual : (target < 1 ? 1 : target);
    return SizedBox(
      height: 14,
      child: Row(
        children: <Widget>[
          for (var index = 0; index < maxValue; index++) ...<Widget>[
            if (index > 0) const SizedBox(width: 3),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: index < actual
                      ? (index < target ? AppColors.ember : errorColor)
                      : AppColors.deepSlate.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(2),
                  border: Border.all(
                    color: index < target
                        ? AppColors.ember.withValues(alpha: 0.6)
                        : AppColors.border,
                    width: 1,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
