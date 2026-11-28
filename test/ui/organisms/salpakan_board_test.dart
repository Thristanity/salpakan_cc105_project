/// TEST: SalpakanBoard organism
/// Verifies row orientation, rank/file labels, highlights and the move arrow.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salpakan_cc105_project/core/models/board_cell.dart';
import 'package:salpakan_cc105_project/core/models/board_coordinate.dart';
import 'package:salpakan_cc105_project/core/models/last_move_summary.dart';
import 'package:salpakan_cc105_project/core/models/match_side.dart';
import 'package:salpakan_cc105_project/core/models/piece_rank.dart';
import 'package:salpakan_cc105_project/core/theme/app_theme.dart';
import 'package:salpakan_cc105_project/ui/atoms/board_square.dart';
import 'package:salpakan_cc105_project/ui/atoms/move_arrow_painter.dart';
import 'package:salpakan_cc105_project/ui/atoms/piece_tile.dart';
import 'package:salpakan_cc105_project/ui/organisms/board_grid.dart';
import 'package:salpakan_cc105_project/ui/organisms/salpakan_board.dart';

/// Builds an empty 8x9 board in stored row order.
List<List<BoardCell>> _emptyBoard() {
  final List<List<BoardCell>> rows = <List<BoardCell>>[];
  for (int row = 0; row < BoardCoordinate.boardRows; row += 1) {
    rows.add(
      List<BoardCell>.filled(
        BoardCoordinate.boardCols,
        const BoardCell.empty(),
      ),
    );
  }
  return rows;
}

/// Places one piece on a stored square.
void _place(
  List<List<BoardCell>> board,
  int row,
  int col,
  MatchSide owner,
  PieceRank rank,
) {
  board[row][col] = BoardCell(
    owner: owner,
    rank: rank,
    pieceId: '${owner.wireValue}-${rank.code}',
  );
}

/// Hosts one board at a fixed phone width so the cell size stays predictable.
Widget _host(SalpakanBoard board) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(
      body: Center(child: SizedBox(width: 360, child: board)),
    ),
  );
}

/// Reads the square widget at one display coordinate.
BoardSquare _square(WidgetTester tester, int displayRow, int displayCol) {
  return tester.widget<BoardSquare>(
    find.byKey(
      SalpakanBoard.cellKey(displayRow: displayRow, displayCol: displayCol),
    ),
  );
}

/// Reads the piece tile painted inside one display square.
PieceTile _tile(WidgetTester tester, int displayRow, int displayCol) {
  return tester.widget<PieceTile>(
    find.descendant(
      of: find.byKey(
        SalpakanBoard.cellKey(displayRow: displayRow, displayCol: displayCol),
      ),
      matching: find.byType(PieceTile),
    ),
  );
}

void main() {
  group('SalpakanBoard', () {
    testWidgets('flips the stored rows for each viewer', (
      WidgetTester tester,
    ) async {
      final List<List<BoardCell>> board = _emptyBoard();
      _place(board, 0, 0, MatchSide.sideA, PieceRank.firstLieutenant);

      // 1. Player A sees its own back rank on the bottom display row.
      await tester.pumpWidget(
        _host(SalpakanBoard(board: board, viewer: MatchSide.sideA)),
      );
      expect(_tile(tester, 7, 0).rank, PieceRank.firstLieutenant);

      // 2. Player B sees the same stored row at the top of the board.
      await tester.pumpWidget(
        _host(SalpakanBoard(board: board, viewer: MatchSide.sideB)),
      );
      expect(_tile(tester, 0, 0).rank, PieceRank.firstLieutenant);
      expect(tester.takeException(), isNull);
    });

    testWidgets('prints rank and file labels for both viewers', (
      WidgetTester tester,
    ) async {
      // 1. Player A prints stored row + 1, so its bottom row is rank 1.
      await tester.pumpWidget(
        _host(SalpakanBoard(board: _emptyBoard(), viewer: MatchSide.sideA)),
      );
      expect(
        tester.widget<Text>(find.byKey(BoardGrid.rankLabelKey(7))).data,
        '1',
      );
      expect(
        tester.widget<Text>(find.byKey(BoardGrid.rankLabelKey(0))).data,
        '8',
      );

      // 2. Files never flip: A stays left-most and I stays right-most.
      expect(
        tester.widget<Text>(find.byKey(BoardGrid.fileLabelKey(0))).data,
        'A',
      );
      expect(
        tester.widget<Text>(find.byKey(BoardGrid.fileLabelKey(8))).data,
        'I',
      );

      // 3. Player B bottom row is stored row 7, so it prints rank 8.
      await tester.pumpWidget(
        _host(SalpakanBoard(board: _emptyBoard(), viewer: MatchSide.sideB)),
      );
      expect(
        tester.widget<Text>(find.byKey(BoardGrid.rankLabelKey(7))).data,
        '8',
      );
    });

    testWidgets('highlights the selected piece and its legal targets', (
      WidgetTester tester,
    ) async {
      final List<List<BoardCell>> board = _emptyBoard();
      _place(board, 4, 4, MatchSide.sideA, PieceRank.colonel);

      // 1. Stored (4,4) is display (3,4) for Player A.
      await tester.pumpWidget(
        _host(
          SalpakanBoard(board: board, viewer: MatchSide.sideA, isMyTurn: true),
        ),
      );
      await tester.tap(
        find.byKey(SalpakanBoard.cellKey(displayRow: 3, displayCol: 4)),
      );
      await tester.pump();

      // 2. The piece is selected and the four neighbours are highlighted.
      expect(_square(tester, 3, 4).isSelected, isTrue);
      expect(_square(tester, 2, 4).isLegalTarget, isTrue);
      expect(_square(tester, 4, 4).isLegalTarget, isTrue);
      expect(_square(tester, 3, 3).isLegalTarget, isTrue);
      expect(_square(tester, 3, 5).isLegalTarget, isTrue);

      // 3. Diagonal squares are never offered.
      expect(_square(tester, 2, 3).isLegalTarget, isFalse);
    });

    testWidgets('reports a tapped move in stored coordinates', (
      WidgetTester tester,
    ) async {
      final List<List<BoardCell>> board = _emptyBoard();
      _place(board, 4, 4, MatchSide.sideA, PieceRank.colonel);
      BoardCoordinate? movedFrom;
      BoardCoordinate? movedTo;

      await tester.pumpWidget(
        _host(
          SalpakanBoard(
            board: board,
            viewer: MatchSide.sideA,
            isMyTurn: true,
            onMove: (BoardCoordinate from, BoardCoordinate to) {
              movedFrom = from;
              movedTo = to;
            },
          ),
        ),
      );

      // 1. Select the piece, then tap the square above it.
      await tester.tap(
        find.byKey(SalpakanBoard.cellKey(displayRow: 3, displayCol: 4)),
      );
      await tester.pump();
      await tester.tap(
        find.byKey(SalpakanBoard.cellKey(displayRow: 2, displayCol: 4)),
      );
      await tester.pump();

      // 2. Display rows are converted back into stored rows for the payload.
      expect(movedFrom, const BoardCoordinate(row: 4, col: 4));
      expect(movedTo, const BoardCoordinate(row: 5, col: 4));

      // 3. The highlight is cleared once the move is reported.
      expect(_square(tester, 3, 4).isSelected, isFalse);
    });

    testWidgets('draws the arrow between the flipped cell centres', (
      WidgetTester tester,
    ) async {
      final List<List<BoardCell>> board = _emptyBoard();
      _place(board, 4, 4, MatchSide.sideA, PieceRank.colonel);
      const LastMoveSummary summary = LastMoveSummary(
        from: BoardCoordinate(row: 4, col: 4),
        to: BoardCoordinate(row: 5, col: 4),
        outcome: 'MOVED',
        movedBy: 'user-a',
      );

      await tester.pumpWidget(
        _host(
          SalpakanBoard(
            board: board,
            viewer: MatchSide.sideA,
            lastMove: summary,
          ),
        ),
      );

      // 1. The overlay exists and carries the painter built from cell centres.
      final CustomPaint overlay = tester.widget<CustomPaint>(
        find.byKey(SalpakanBoard.arrowKey),
      );
      final MoveArrowPainter arrow = overlay.painter! as MoveArrowPainter;

      // 2. Stored row 4 is display row 3, stored row 5 is display row 2.
      final Size cell = tester.getSize(
        find.byKey(SalpakanBoard.cellKey(displayRow: 0, displayCol: 0)),
      );
      expect(arrow.from.dx, closeTo((4 + 0.5) * cell.width, 0.5));
      expect(arrow.from.dy, closeTo((3 + 0.5) * cell.height, 0.5));
      expect(arrow.to.dy, closeTo((2 + 0.5) * cell.height, 0.5));
      expect(tester.takeException(), isNull);
    });

    testWidgets('dims rows and hides every enemy rank', (
      WidgetTester tester,
    ) async {
      final List<List<BoardCell>> board = _emptyBoard();
      board[1][1] = const BoardCell(owner: MatchSide.sideB);

      await tester.pumpWidget(
        _host(
          SalpakanBoard(
            board: board,
            viewer: MatchSide.sideA,
            isMyTurn: true,
            dimmedRows: <int>{0, 1},
          ),
        ),
      );

      // 1. A dimmed row is painted dimmed and is not tappable.
      expect(_square(tester, 0, 0).isDimmed, isTrue);
      expect(_square(tester, 0, 0).onTap, isNull);

      // 2. A hidden enemy piece keeps the blank back, never a rank.
      expect(_tile(tester, 6, 1).isHidden, isTrue);
      expect(_tile(tester, 6, 1).rank, isNull);
    });
  });
}
