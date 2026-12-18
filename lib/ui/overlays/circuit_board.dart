import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../features/puzzles/domain/circuit_cell.dart';
import '../../features/puzzles/domain/circuit_evaluation.dart';
import '../../features/puzzles/domain/direction.dart';
import '../../features/puzzles/domain/placed_piece.dart';
import '../../features/puzzles/domain/puzzle_definition.dart';
import '../theme/app_theme.dart';

const Color _energizedColor = Color(0xFF6EF7D2);
const Color _energizedGlow = Color(0xFF2DE0B0);
const Color _boostGreen = Color(0xFF4CD97B);
const Color _drainRed = Color(0xFFE5534B);

/// Responsive landscape grid board drawn with a crisp custom painter.
///
/// Tapping a cell reports its `(row, col)` through [onTapCell]; the controller
/// decides whether that places or rotates a piece.
class CircuitBoard extends StatelessWidget {
  const CircuitBoard({
    super.key,
    required this.puzzle,
    required this.placedPieces,
    required this.evaluation,
    required this.selectedCell,
    required this.onTapCell,
  });

  final PuzzleDefinition puzzle;
  final Map<CircuitCoordinate, PlacedPiece> placedPieces;
  final CircuitEvaluation evaluation;
  final CircuitCoordinate? selectedCell;
  final void Function(int row, int col) onTapCell;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final aspect = puzzle.cols / puzzle.rows;
        var width = constraints.maxWidth;
        var height = width / aspect;
        if (height > constraints.maxHeight) {
          height = constraints.maxHeight;
          width = height * aspect;
        }
        final boardSize = Size(width, height);
        return Center(
          child: SizedBox(
            width: width,
            height: height,
            child: GestureDetector(
              key: const Key('puzzle-board'),
              behavior: HitTestBehavior.opaque,
              onTapDown: (details) {
                final cellWidth = width / puzzle.cols;
                final cellHeight = height / puzzle.rows;
                final col = (details.localPosition.dx / cellWidth)
                    .floor()
                    .clamp(0, puzzle.cols - 1);
                final row = (details.localPosition.dy / cellHeight)
                    .floor()
                    .clamp(0, puzzle.rows - 1);
                onTapCell(row, col);
              },
              child: CustomPaint(
                size: boardSize,
                painter: _CircuitBoardPainter(
                  puzzle: puzzle,
                  placedPieces: placedPieces,
                  evaluation: evaluation,
                  selectedCell: selectedCell,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CircuitBoardPainter extends CustomPainter {
  const _CircuitBoardPainter({
    required this.puzzle,
    required this.placedPieces,
    required this.evaluation,
    required this.selectedCell,
  });

  final PuzzleDefinition puzzle;
  final Map<CircuitCoordinate, PlacedPiece> placedPieces;
  final CircuitEvaluation evaluation;
  final CircuitCoordinate? selectedCell;

  @override
  void paint(Canvas canvas, Size size) {
    final cellWidth = size.width / puzzle.cols;
    final cellHeight = size.height / puzzle.rows;
    for (var row = 0; row < puzzle.rows; row++) {
      for (var col = 0; col < puzzle.cols; col++) {
        final rect = Rect.fromLTWH(
          col * cellWidth,
          row * cellHeight,
          cellWidth,
          cellHeight,
        );
        _paintCell(
          canvas,
          rect,
          puzzle.cellAt(row, col),
          placedPieces[(row, col)],
          evaluation.isCellPowered(row, col),
        );
      }
    }
    final selected = selectedCell;
    if (selected != null) {
      final rect = Rect.fromLTWH(
        selected.$2 * cellWidth,
        selected.$1 * cellHeight,
        cellWidth,
        cellHeight,
      ).deflate(2);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(4)),
        Paint()
          ..color = AppColors.ember
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
  }

  void _paintCell(
    Canvas canvas,
    Rect cellRect,
    CircuitCell? cell,
    PlacedPiece? placed,
    bool powered,
  ) {
    final rect = cellRect.deflate(2);
    final radius = Radius.circular(math.min(rect.width, rect.height) * 0.14);
    final rounded = RRect.fromRectAndRadius(rect, radius);

    if (cell != null && cell.isObstacle) {
      canvas.drawRRect(rounded, Paint()..color = const Color(0xFF0A0E12));
      canvas.drawRRect(
        rounded,
        Paint()
          ..color = AppColors.border.withValues(alpha: 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      _paintLock(canvas, rect);
      return;
    }

    if (cell != null && cell.isSource) {
      _paintBase(canvas, rounded, AppColors.deepSlate, AppColors.ember);
      _paintCable(
        canvas,
        rect,
        cell.sides,
        powered: powered,
        idleColor: AppColors.ember,
      );
      _paintBolt(canvas, rect);
      return;
    }

    if (cell != null && cell.isTarget) {
      _paintBase(canvas, rounded, AppColors.deepSlate, AppColors.ember);
      _paintCable(
        canvas,
        rect,
        cell.sides,
        powered: powered,
        idleColor: AppColors.ember,
      );
      _paintSocket(canvas, rect);
      return;
    }

    if (cell != null && cell.isFixedPiece) {
      final delta = cell.signalDelta ?? 0;
      final accent = delta > 0
          ? _boostGreen
          : (delta < 0 ? _drainRed : AppColors.mist);
      _paintBase(
        canvas,
        rounded,
        Color.alphaBlend(accent.withValues(alpha: 0.16), AppColors.panel),
        accent.withValues(alpha: 0.8),
      );
      _paintCable(
        canvas,
        rect,
        cell.sides,
        powered: powered,
        idleColor: accent,
      );
      _paintDeltaLabel(canvas, rect, delta, accent);
      return;
    }

    if (placed != null) {
      _paintBase(
        canvas,
        rounded,
        AppColors.deepSlate.withValues(alpha: 0.85),
        powered ? _energizedColor : AppColors.border,
      );
      _paintCable(
        canvas,
        rect,
        placed.openSides,
        powered: powered,
        idleColor: AppColors.parchment.withValues(alpha: 0.85),
      );
      return;
    }

    _paintBase(
      canvas,
      rounded,
      AppColors.panel.withValues(alpha: 0.85),
      AppColors.border.withValues(alpha: 0.8),
    );
  }

  void _paintBase(Canvas canvas, RRect rounded, Color fill, Color border) {
    canvas.drawRRect(rounded, Paint()..color = fill);
    canvas.drawRRect(
      rounded,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  void _paintCable(
    Canvas canvas,
    Rect rect,
    Set<Direction> sides, {
    required bool powered,
    required Color idleColor,
  }) {
    if (sides.isEmpty) {
      return;
    }
    final center = rect.center;
    final reachX = rect.width / 2 - 4;
    final reachY = rect.height / 2 - 4;
    final strokeWidth = (math.min(rect.width, rect.height) * 0.13).clamp(
      3.0,
      9.0,
    );
    Offset endpoint(Direction side) => switch (side) {
      Direction.north => center.translate(0, -reachY),
      Direction.east => center.translate(reachX, 0),
      Direction.south => center.translate(0, reachY),
      Direction.west => center.translate(-reachX, 0),
    };
    if (powered) {
      final glow = Paint()
        ..color = _energizedGlow.withValues(alpha: 0.55)
        ..strokeWidth = strokeWidth * 2.2
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
      for (final side in sides) {
        canvas.drawLine(center, endpoint(side), glow);
      }
    }
    final paint = Paint()
      ..color = powered ? _energizedColor : idleColor
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final side in sides) {
      canvas.drawLine(center, endpoint(side), paint);
    }
    canvas.drawCircle(
      center,
      strokeWidth * 0.7,
      Paint()..color = powered ? _energizedColor : idleColor,
    );
  }

  void _paintLock(Canvas canvas, Rect rect) {
    final color = AppColors.mist.withValues(alpha: 0.6);
    final center = rect.center;
    final body = Rect.fromCenter(
      center: center.translate(0, rect.height * 0.08),
      width: rect.width * 0.32,
      height: rect.height * 0.24,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(body, const Radius.circular(2)),
      Paint()..color = color,
    );
    final shackle = Path()
      ..addArc(
        Rect.fromCenter(
          center: center.translate(0, -rect.height * 0.10),
          width: rect.width * 0.22,
          height: rect.height * 0.26,
        ),
        math.pi,
        math.pi,
      );
    canvas.drawPath(
      shackle,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  void _paintBolt(Canvas canvas, Rect rect) {
    final center = rect.center;
    final s = math.min(rect.width, rect.height);
    final path = Path()
      ..moveTo(center.dx + s * 0.04, center.dy - s * 0.20)
      ..lineTo(center.dx - s * 0.12, center.dy + s * 0.02)
      ..lineTo(center.dx - s * 0.01, center.dy + s * 0.02)
      ..lineTo(center.dx - s * 0.06, center.dy + s * 0.20)
      ..lineTo(center.dx + s * 0.13, center.dy - s * 0.04)
      ..lineTo(center.dx + s * 0.02, center.dy - s * 0.04)
      ..close();
    canvas.drawPath(path, Paint()..color = AppColors.ember);
  }

  void _paintSocket(Canvas canvas, Rect rect) {
    final center = rect.center;
    final s = math.min(rect.width, rect.height);
    canvas.drawCircle(
      center,
      s * 0.18,
      Paint()
        ..color = AppColors.ember
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.drawCircle(center, s * 0.07, Paint()..color = AppColors.ember);
  }

  void _paintDeltaLabel(Canvas canvas, Rect rect, int delta, Color accent) {
    final label = delta > 0 ? '+$delta' : '$delta';
    final size = (math.min(rect.width, rect.height) * 0.22).clamp(7.0, 14.0);
    final textPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontFamily: kPixelFontFamily,
          fontSize: size,
          color: accent,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
      canvas,
      rect.center - Offset(textPainter.width / 2, textPainter.height / 2),
    );
  }

  @override
  bool shouldRepaint(_CircuitBoardPainter oldDelegate) =>
      oldDelegate.puzzle != puzzle ||
      oldDelegate.placedPieces != placedPieces ||
      oldDelegate.evaluation != evaluation ||
      oldDelegate.selectedCell != selectedCell;
}
