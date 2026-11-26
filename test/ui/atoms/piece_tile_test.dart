/// TEST: PieceTile atom
/// Verifies face-up insignia, hidden enemy backs, badges and selection.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salpakan_cc105_project/core/models/piece_rank.dart';
import 'package:salpakan_cc105_project/core/theme/app_theme.dart';
import 'package:salpakan_cc105_project/ui/atoms/piece_insignia.dart';
import 'package:salpakan_cc105_project/ui/atoms/piece_tile.dart';

/// Wraps one tile in a realistic 64x64 board cell.
Widget _host(Widget tile, {Brightness brightness = Brightness.light}) {
  return MaterialApp(
    theme: brightness == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
    home: Scaffold(
      body: Center(child: SizedBox(width: 64, height: 64, child: tile)),
    ),
  );
}

/// Matches the CustomPaint that carries the insignia painter.
bool _isInsignia(Widget widget) =>
    widget is CustomPaint && widget.painter is PieceInsigniaPainter;

void main() {
  group('PieceTile', () {
    testWidgets('face-up tile paints the insignia and rank label', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(PieceTile.faceUp(rank: PieceRank.sergeant, showRankLabel: true)),
      );

      // 1. The tile, the painter and the rank code are all present.
      expect(find.byKey(PieceTile.faceUpKey), findsOneWidget);
      expect(find.byWidgetPredicate(_isInsignia), findsOneWidget);
      expect(find.text('SGT'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hidden back never reveals a rank', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(const PieceTile.hidden()));

      // 1. The hidden body is used and no insignia or label is painted.
      expect(find.byKey(PieceTile.hiddenKey), findsOneWidget);
      expect(find.byWidgetPredicate(_isInsignia), findsNothing);
      expect(find.text('SGT'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('count badge shows the remaining pieces', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(PieceTile.faceUp(rank: PieceRank.private, countBadge: 6)),
      );
      expect(find.byKey(PieceTile.badgeKey), findsOneWidget);
      expect(find.text('6'), findsOneWidget);
    });

    testWidgets('selection paints the blue outline', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(PieceTile.faceUp(rank: PieceRank.flag, isSelected: true)),
      );

      // 1. The decorative border switches to the selection colour.
      final Container tile = tester.widget<Container>(
        find.byKey(PieceTile.faceUpKey),
      );
      final BoxDecoration decoration = tile.decoration! as BoxDecoration;
      final Border border = decoration.border! as Border;
      expect(border.top.color, AppTheme.selectionOutline);
      expect(border.top.width, 2.5);
    });

    testWidgets('dark theme still renders every insignia cleanly', (
      WidgetTester tester,
    ) async {
      for (final PieceRank rank in PieceRank.values) {
        await tester.pumpWidget(
          _host(PieceTile.faceUp(rank: rank), brightness: Brightness.dark),
        );
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(
        _host(const PieceTile.hidden(), brightness: Brightness.dark),
      );
      expect(find.byKey(PieceTile.hiddenKey), findsOneWidget);
    });
  });
}
