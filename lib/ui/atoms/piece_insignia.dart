/// ATOM: PieceInsigniaPainter
/// CustomPainter drawing the fifteen classic Philippine Army insignia.
/// Used by PieceTile on board cells and by the legend and tray tiles.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/models/piece_rank.dart';

/// Paints every Salpakan rank insignia inside a centred square.
class PieceInsigniaPainter extends CustomPainter {
  /// Creates a painter for one rank using a single ink colour.
  const PieceInsigniaPainter({required this.rank, required this.color});

  /// Rank whose insignia is painted (stars, suns, triangles, chevrons...).
  final PieceRank rank;

  /// Ink colour chosen by the tile so both themes stay readable.
  final Color color;

  /// General ranks, strongest first: 5 stars down to 1 star.
  static const List<PieceRank> _generalRanks = <PieceRank>[
    PieceRank.fiveStarGeneral,
    PieceRank.fourStarGeneral,
    PieceRank.threeStarGeneral,
    PieceRank.twoStarGeneral,
    PieceRank.oneStarGeneral,
  ];

  /// Field-grade ranks: 3 Magdalo suns down to 1 sun.
  static const List<PieceRank> _sunRanks = <PieceRank>[
    PieceRank.colonel,
    PieceRank.lieutenantColonel,
    PieceRank.major,
  ];

  /// Company-grade ranks: 3 triangles down to 1 triangle.
  static const List<PieceRank> _triangleRanks = <PieceRank>[
    PieceRank.captain,
    PieceRank.firstLieutenant,
    PieceRank.secondLieutenant,
  ];

  /// Enlisted ranks: Sergeant first (3 chevrons), then Private (1 chevron).
  static const List<PieceRank> _chevronRanks = <PieceRank>[
    PieceRank.sergeant,
    PieceRank.private,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Draw inside a centred square so board cells and tray tiles match.
    final double side = size.shortestSide;
    final Rect box = Rect.fromLTWH(
      (size.width - side) / 2,
      (size.height - side) / 2,
      side,
      side,
    );

    // 2. One shared fill paint keeps every insignia visually identical.
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // 3. General officers use five to one stars.
    final int generalIndex = _generalRanks.indexOf(rank);
    if (generalIndex >= 0) {
      _paintStars(canvas, box, paint, 5 - generalIndex);
      return;
    }

    // 4. Colonel to Major use one to three Magdalo suns.
    final int sunIndex = _sunRanks.indexOf(rank);
    if (sunIndex >= 0) {
      _paintSuns(canvas, box, paint, 3 - sunIndex);
      return;
    }

    // 5. Captain to Second Lieutenant use one to three triangles.
    final int triangleIndex = _triangleRanks.indexOf(rank);
    if (triangleIndex >= 0) {
      _paintTriangles(canvas, box, paint, 3 - triangleIndex);
      return;
    }

    // 6. Sergeant has three chevrons and Private has a single chevron.
    final int chevronIndex = _chevronRanks.indexOf(rank);
    if (chevronIndex >= 0) {
      _paintChevrons(canvas, box, paint, chevronIndex == 0 ? 3 : 1);
      return;
    }

    // 7. Spy and Flag keep their own classic emblems.
    if (rank.isSpy) {
      _paintSpyEyes(canvas, box, paint);
      return;
    }
    _paintPhilippineFlag(canvas, box, paint);
  }

  /// Paints one to five five-point stars for the general ranks.
  void _paintStars(Canvas canvas, Rect box, Paint paint, int count) {
    // 1. Up to three stars fit in one row; four or five need two rows.
    final bool stacked = count > 3;
    final int topCount = stacked ? 3 : count;
    final int bottomCount = stacked ? count - 3 : 0;
    final double radius = box.width * (stacked ? 0.14 : 0.19);
    final double spacing = radius * 2.3;

    // 2. The bottom row is centred underneath the top row.
    final double topY = stacked ? box.center.dy - radius * 1.25 : box.center.dy;
    _paintStarRow(
      canvas,
      paint,
      box.center.dx,
      topY,
      radius,
      spacing,
      topCount,
    );
    if (bottomCount > 0) {
      _paintStarRow(
        canvas,
        paint,
        box.center.dx,
        box.center.dy + radius * 1.25,
        radius,
        spacing,
        bottomCount,
      );
    }
  }

  /// Draws [count] stars in one horizontally centred row.
  void _paintStarRow(
    Canvas canvas,
    Paint paint,
    double centerX,
    double centerY,
    double radius,
    double spacing,
    int count,
  ) {
    for (int index = 0; index < count; index += 1) {
      final double dx = (index - (count - 1) / 2) * spacing;
      _paintStar(canvas, Offset(centerX + dx, centerY), radius, paint);
    }
  }

  /// Paints one five-point star with a solid fill.
  void _paintStar(Canvas canvas, Offset center, double radius, Paint paint) {
    // 1. Alternate outer and inner radii around the circle.
    final Path path = Path();
    for (int point = 0; point < 10; point += 1) {
      final double pointRadius = point.isEven ? radius : radius * 0.45;
      final double angle = -math.pi / 2 + point * math.pi / 5;
      final Offset dot = _polar(center, angle, pointRadius);
      if (point == 0) {
        path.moveTo(dot.dx, dot.dy);
      } else {
        path.lineTo(dot.dx, dot.dy);
      }
    }

    // 2. Close and fill so the star still reads on a small cell.
    path.close();
    canvas.drawPath(path, paint);
  }

  /// Paints one to three Magdalo suns for the field-grade officers.
  void _paintSuns(Canvas canvas, Rect box, Paint paint, int count) {
    // 1. Suns share one row and shrink when all three are needed.
    final double radius = box.width * (count == 1 ? 0.2 : 0.13);
    final double spacing = radius * 2.6;
    final Paint rays = Paint()
      ..color = paint.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * 0.18
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    // 2. Each sun is a filled disc with eight short rays around it.
    for (int index = 0; index < count; index += 1) {
      final double dx = (index - (count - 1) / 2) * spacing;
      final Offset center = Offset(box.center.dx + dx, box.center.dy);
      canvas.drawCircle(center, radius * 0.62, paint);
      for (int ray = 0; ray < 8; ray += 1) {
        final double angle = ray * math.pi / 4;
        canvas.drawLine(
          _polar(center, angle, radius * 0.76),
          _polar(center, angle, radius),
          rays,
        );
      }
    }
  }

  /// Paints one to three filled triangles for the company officers.
  void _paintTriangles(Canvas canvas, Rect box, Paint paint, int count) {
    // 1. Triangles share one row and shrink when three are shown.
    final double height = box.width * (count == 1 ? 0.4 : 0.24);
    final double halfWidth = height * 0.6;
    final double spacing = halfWidth * 2.2;

    // 2. Every triangle points up toward the enemy back rank.
    for (int index = 0; index < count; index += 1) {
      final double dx = (index - (count - 1) / 2) * spacing;
      final double centerX = box.center.dx + dx;
      final Path triangle = Path()
        ..moveTo(centerX, box.center.dy - height / 2)
        ..lineTo(centerX + halfWidth, box.center.dy + height / 2)
        ..lineTo(centerX - halfWidth, box.center.dy + height / 2)
        ..close();
      canvas.drawPath(triangle, paint);
    }
  }

  /// Paints the Sergeant three chevrons and the Private single chevron.
  void _paintChevrons(Canvas canvas, Rect box, Paint paint, int count) {
    // 1. Chevrons are stroked V shapes stacked from the top down.
    final double halfWidth = box.width * 0.26;
    final double height = box.width * 0.16;
    final double spacing = height * 1.35;
    final double topY = box.center.dy - (count * spacing) / 2 + spacing / 2;
    final Paint stroke = Paint()
      ..color = paint.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = box.width * 0.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    // 2. Each chevron opens downward, like the printed insignia.
    for (int index = 0; index < count; index += 1) {
      final double y = topY + index * spacing;
      final Path chevron = Path()
        ..moveTo(box.center.dx - halfWidth, y)
        ..lineTo(box.center.dx, y + height)
        ..lineTo(box.center.dx + halfWidth, y);
      canvas.drawPath(chevron, stroke);
    }
  }

  /// Paints the Spy emblem: two prying almond-shaped eyes.
  void _paintSpyEyes(Canvas canvas, Rect box, Paint paint) {
    // 1. Two eyes sit side by side with a small gap between them.
    final double width = box.width * 0.3;
    final double height = box.width * 0.2;
    final double gap = box.width * 0.36;
    final Paint outline = Paint()
      ..color = paint.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = box.width * 0.045
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    // 2. Each eye is an almond outline with a filled pupil.
    for (int index = 0; index < 2; index += 1) {
      final double dx = (index == 0 ? -1 : 1) * gap / 2;
      final Offset center = Offset(box.center.dx + dx, box.center.dy);
      final Path eye = Path()
        ..moveTo(center.dx - width / 2, center.dy)
        ..quadraticBezierTo(
          center.dx,
          center.dy - height,
          center.dx + width / 2,
          center.dy,
        )
        ..quadraticBezierTo(
          center.dx,
          center.dy + height,
          center.dx - width / 2,
          center.dy,
        )
        ..close();
      canvas.drawPath(eye, outline);
      canvas.drawCircle(center, height * 0.34, paint);
    }
  }

  /// Paints the Philippine Flag used by the single Flag piece.
  void _paintPhilippineFlag(Canvas canvas, Rect box, Paint paint) {
    // 1. A landscape flag sits in the middle of the tile.
    final double width = box.width * 0.78;
    final double height = width * 0.55;
    final Rect flag = Rect.fromCenter(
      center: box.center,
      width: width,
      height: height,
    );

    // 2. The blue upper band uses the ink colour at full strength.
    canvas.drawRect(
      Rect.fromLTWH(flag.left, flag.top, width, height / 2),
      paint,
    );

    // 3. The red lower band is the same ink at half strength, so both
    //    bands stay distinguishable even with a single ink colour.
    final Paint softPaint = Paint()
      ..color = paint.color.withValues(alpha: 0.45)
      ..isAntiAlias = true;
    canvas.drawRect(
      Rect.fromLTWH(flag.left, flag.center.dy, width, height / 2),
      softPaint,
    );

    // 4. The white hoist triangle is outlined and carries a small sun.
    final Path hoist = Path()
      ..moveTo(flag.left, flag.top)
      ..lineTo(flag.left + width * 0.42, flag.center.dy)
      ..lineTo(flag.left, flag.bottom)
      ..close();
    final Paint outline = Paint()
      ..color = paint.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = height * 0.08
      ..isAntiAlias = true;
    canvas.drawPath(hoist, outline);
    canvas.drawCircle(
      Offset(flag.left + width * 0.16, flag.center.dy),
      height * 0.09,
      paint,
    );

    // 5. A thin border keeps the flag readable on a parchment tile.
    canvas.drawRect(flag, outline);
  }

  /// Point on a circle around [center], shared by stars, suns and eyes.
  Offset _polar(Offset center, double angle, double radius) => Offset(
    center.dx + math.cos(angle) * radius,
    center.dy + math.sin(angle) * radius,
  );

  @override
  bool shouldRepaint(covariant PieceInsigniaPainter oldDelegate) =>
      oldDelegate.rank != rank || oldDelegate.color != color;
}
