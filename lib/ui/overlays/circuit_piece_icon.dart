import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../features/puzzles/domain/circuit_piece_type.dart';
import '../../features/puzzles/domain/direction.dart';
import '../theme/app_theme.dart';

/// Small mini tile icon for a placeable cable piece in the inventory panel.
class CircuitPieceIcon extends StatelessWidget {
  const CircuitPieceIcon({super.key, required this.type});

  final CircuitPieceType type;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _PieceIconPainter(type),
      size: const Size(24, 24),
    );
  }
}

class _PieceIconPainter extends CustomPainter {
  const _PieceIconPainter(this.type);

  final CircuitPieceType type;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final reach = math.min(size.width, size.height) / 2 - 4;
    final paint = Paint()
      ..color = AppColors.parchment
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final side in type.baseSides) {
      final endpoint = switch (side) {
        Direction.north => center.translate(0, -reach),
        Direction.east => center.translate(reach, 0),
        Direction.south => center.translate(0, reach),
        Direction.west => center.translate(-reach, 0),
      };
      canvas.drawLine(center, endpoint, paint);
    }
    canvas.drawCircle(center, 2.5, Paint()..color = AppColors.ember);
  }

  @override
  bool shouldRepaint(_PieceIconPainter oldDelegate) => oldDelegate.type != type;
}
