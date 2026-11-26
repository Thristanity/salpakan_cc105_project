/// ATOM: MoveArrowPainter
/// CustomPainter drawing the directional overlay for the last move.
/// Used by SalpakanBoard on top of the 8x9 grid.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Draws an origin dot, a trimmed shaft and an arrowhead between two points.
class MoveArrowPainter extends CustomPainter {
  /// Creates the arrow overlay for one move.
  const MoveArrowPainter({
    required this.from,
    required this.to,
    required this.color,
    this.strokeWidth = 3,
  });

  /// Pixel centre of the square the piece left.
  final Offset from;

  /// Pixel centre of the square the piece moved to.
  final Offset to;

  /// Arrow colour, normally AppTheme.lastMoveHighlight.
  final Color color;

  /// Shaft thickness in logical pixels.
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Measure the move and skip anything shorter than the stroke.
    final Offset delta = to - from;
    final double distance = delta.distance;
    if (distance <= strokeWidth) {
      return;
    }
    final Offset direction = delta / distance;

    // 2. Trim both ends so the dot and the target insignia stay readable.
    final double gap = strokeWidth * 1.6;
    final Offset shaftStart = from + direction * gap;
    final Offset shaftEnd = to - direction * gap;
    if ((shaftEnd - shaftStart).distance <= 1) {
      return;
    }

    // 3. Paint a soft origin dot and the shaft with rounded caps.
    final Paint shaftPaint = Paint()
      ..color = color.withValues(alpha: 0.9)
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true;
    final Paint dotPaint = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..isAntiAlias = true;
    canvas.drawCircle(from, strokeWidth * 0.85, dotPaint);
    canvas.drawLine(shaftStart, shaftEnd, shaftPaint);

    // 4. The arrowhead is two strokes at 30 degrees from the shaft.
    final double headLength = strokeWidth * 3.4;
    final double headAngle = math.pi / 6;
    final double shaftAngle = math.atan2(direction.dy, direction.dx);
    final Offset leftDirection = Offset(
      math.cos(shaftAngle - headAngle),
      math.sin(shaftAngle - headAngle),
    );
    final Offset rightDirection = Offset(
      math.cos(shaftAngle + headAngle),
      math.sin(shaftAngle + headAngle),
    );
    final Offset leftTip = shaftEnd - leftDirection * headLength;
    final Offset rightTip = shaftEnd - rightDirection * headLength;
    canvas.drawLine(shaftEnd, leftTip, shaftPaint);
    canvas.drawLine(shaftEnd, rightTip, shaftPaint);
  }

  @override
  bool shouldRepaint(covariant MoveArrowPainter oldDelegate) =>
      oldDelegate.from != from ||
      oldDelegate.to != to ||
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth;
}
