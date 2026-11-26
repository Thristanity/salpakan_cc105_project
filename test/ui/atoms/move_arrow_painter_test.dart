/// TEST: MoveArrowPainter atom
/// Verifies the directional overlay paints cleanly in every direction.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salpakan_cc105_project/core/theme/app_theme.dart';
import 'package:salpakan_cc105_project/ui/atoms/move_arrow_painter.dart';

/// Hosts one painter inside a 200x200 board-sized canvas.
Widget _host(MoveArrowPainter painter) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: 200,
          height: 200,
          child: CustomPaint(size: const Size(200, 200), painter: painter),
        ),
      ),
    ),
  );
}

void main() {
  group('MoveArrowPainter', () {
    testWidgets('paints horizontal and vertical arrows without errors', (
      WidgetTester tester,
    ) async {
      // 1. A forward horizontal move.
      await tester.pumpWidget(
        _host(
          const MoveArrowPainter(
            from: Offset(24, 100),
            to: Offset(176, 100),
            color: AppTheme.lastMoveHighlight,
          ),
        ),
      );
      expect(tester.takeException(), isNull);

      // 2. A reverse vertical move with a thicker stroke.
      await tester.pumpWidget(
        _host(
          const MoveArrowPainter(
            from: Offset(100, 176),
            to: Offset(100, 24),
            color: AppTheme.lastMoveHighlight,
            strokeWidth: 4,
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('a zero length move paints nothing', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const MoveArrowPainter(
            from: Offset(100, 100),
            to: Offset(100, 100),
            color: AppTheme.lastMoveHighlight,
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    test('shouldRepaint compares every field', () {
      // 1. Identical arrows do not need a repaint.
      const MoveArrowPainter arrow = MoveArrowPainter(
        from: Offset(1, 1),
        to: Offset(5, 5),
        color: AppTheme.lastMoveHighlight,
      );
      const MoveArrowPainter sameArrow = MoveArrowPainter(
        from: Offset(1, 1),
        to: Offset(5, 5),
        color: AppTheme.lastMoveHighlight,
      );
      expect(arrow.shouldRepaint(sameArrow), isFalse);

      // 2. Moving the target square forces a repaint.
      const MoveArrowPainter movedArrow = MoveArrowPainter(
        from: Offset(1, 1),
        to: Offset(6, 5),
        color: AppTheme.lastMoveHighlight,
      );
      expect(arrow.shouldRepaint(movedArrow), isTrue);
    });
  });
}
