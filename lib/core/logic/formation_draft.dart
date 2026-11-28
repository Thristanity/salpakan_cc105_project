/// LOGIC: FormationDraft
/// The editable 3-row by 9-column formation used by the FormationEditor.
/// Used by PresetsPage and SetupPage; rows are normalized 0..2.
library;

import 'dart:math';

import '../models/board_coordinate.dart';
import '../models/formation_placement.dart';
import '../models/match_side.dart';
import '../models/piece_rank.dart';

/// Mutable formation under construction, mirroring the 21-piece roster.
class FormationDraft {
  FormationDraft() : _grid = _emptyGrid();

  /// Rows a player may fill (their three home rows).
  static const int rows = 3;

  /// Columns per row.
  static const int columns = 9;

  /// Pieces in a legal formation.
  static const int pieceCount = 21;

  final List<List<PieceRank?>> _grid;

  /// Builds an empty 3x9 grid.
  static List<List<PieceRank?>> _emptyGrid() {
    final List<List<PieceRank?>> grid = <List<PieceRank?>>[];
    for (int row = 0; row < rows; row += 1) {
      grid.add(List<PieceRank?>.filled(columns, null));
    }
    return grid;
  }

  /// Creates a draft from stored placements (presets, starter formations).
  factory FormationDraft.fromPlacements(
    Iterable<FormationPlacement> placements,
  ) {
    final FormationDraft draft = FormationDraft();
    draft.loadPlacements(placements);
    return draft;
  }

  /// Rank standing on a normalized square, or null when the square is empty.
  PieceRank? rankAt(int row, int col) {
    if (row < 0 || row >= rows || col < 0 || col >= columns) {
      return null;
    }
    return _grid[row][col];
  }

  /// True when the square already holds a piece.
  bool isOccupied(int row, int col) => rankAt(row, col) != null;

  /// How many pieces are currently placed.
  int get placedCount {
    int count = 0;
    for (final List<PieceRank?> row in _grid) {
      for (final PieceRank? rank in row) {
        if (rank != null) {
          count += 1;
        }
      }
    }
    return count;
  }

  /// Counts of every rank that still has to be placed.
  Map<PieceRank, int> get remainingCounts {
    // 1. Start from the roster totals, then subtract what is on the grid.
    final Map<PieceRank, int> remaining = PieceRank.rosterCounts;
    for (final List<PieceRank?> row in _grid) {
      for (final PieceRank? rank in row) {
        if (rank == null) {
          continue;
        }
        final int current = remaining[rank] ?? 0;
        remaining[rank] = current > 0 ? current - 1 : 0;
      }
    }
    return remaining;
  }

  /// Ranks with at least one piece left, in roster order (tray order).
  List<PieceRank> get trayRanks {
    final Map<PieceRank, int> remaining = remainingCounts;
    final List<PieceRank> tray = <PieceRank>[];
    for (final PieceRank rank in PieceRank.values) {
      if ((remaining[rank] ?? 0) > 0) {
        tray.add(rank);
      }
    }
    return tray;
  }

  /// Number of pieces of one rank that can still be placed.
  int remainingFor(PieceRank rank) => remainingCounts[rank] ?? 0;

  /// Places a rank on a square, replacing whatever was there.
  bool place(PieceRank rank, int row, int col) {
    // 1. Squares outside the three home rows are rejected.
    if (row < 0 || row >= rows || col < 0 || col >= columns) {
      return false;
    }

    // 2. That square now holds this rank.
    _grid[row][col] = rank;
    return true;
  }

  /// Removes the piece on a square and returns it (null when empty).
  PieceRank? removeAt(int row, int col) {
    if (row < 0 || row >= rows || col < 0 || col >= columns) {
      return null;
    }
    final PieceRank? removed = _grid[row][col];
    _grid[row][col] = null;
    return removed;
  }

  /// Swaps the pieces on two squares (tap-to-swap in the editor).
  void swap(int firstRow, int firstCol, int secondRow, int secondCol) {
    // 1. Ignore out-of-range taps so the UI never throws.
    if (firstRow < 0 || firstRow >= rows) {
      return;
    }
    if (secondRow < 0 || secondRow >= rows) {
      return;
    }
    if (firstCol < 0 || firstCol >= columns) {
      return;
    }
    if (secondCol < 0 || secondCol >= columns) {
      return;
    }

    // 2. Exchange the two values.
    final PieceRank? first = _grid[firstRow][firstCol];
    _grid[firstRow][firstCol] = _grid[secondRow][secondCol];
    _grid[secondRow][secondCol] = first;
  }

  /// Empties the whole formation.
  void clear() {
    for (int row = 0; row < rows; row += 1) {
      for (int col = 0; col < columns; col += 1) {
        _grid[row][col] = null;
      }
    }
  }

  /// Deals the canonical roster onto 21 random squares of the 27 home squares.
  void randomize(Random random) {
    // 1. Enumerate every home square: rows 0..2 by columns 0..8 (27 squares).
    final List<BoardCoordinate> squares = <BoardCoordinate>[];
    for (int row = 0; row < rows; row += 1) {
      for (int col = 0; col < columns; col += 1) {
        squares.add(BoardCoordinate(row: row, col: col));
      }
    }

    // 2. Shuffle the squares first, so the six empty holes also move.
    squares.shuffle(random);

    // 3. Shuffle a copy of the roster so the rank counts can never drift.
    final List<PieceRank> ranks = List<PieceRank>.of(PieceRank.roster);
    ranks.shuffle(random);

    // 4. Deal the 21 ranks onto the first 21 shuffled squares.
    clear();
    for (int index = 0; index < ranks.length; index += 1) {
      final BoardCoordinate square = squares[index];
      place(ranks[index], square.row, square.col);
    }
  }

  /// Replaces the grid with stored placements, ignoring out-of-range rows.
  void loadPlacements(Iterable<FormationPlacement> placements) {
    // 1. Start from a clean grid so a load always produces a known state.
    clear();

    // 2. Copy every placement that fits in the three home rows.
    for (final FormationPlacement placement in placements) {
      place(placement.rank, placement.row, placement.col);
    }
  }

  /// Raw normalized placements in row-major order (presets, validation).
  List<FormationPlacement> toPlacements() {
    final List<FormationPlacement> placements = <FormationPlacement>[];
    for (int row = 0; row < rows; row += 1) {
      for (int col = 0; col < columns; col += 1) {
        final PieceRank? rank = _grid[row][col];
        if (rank == null) {
          continue;
        }
        placements.add(FormationPlacement(rank: rank, row: row, col: col));
      }
    }
    return placements;
  }

  /// Placements prepared for the submit-setup request body.
  /// The Edge Function adds +5 to Player B rows, so Player B sends mirrored
  /// rows (2 - row) to keep local row 0 (the back rank) on absolute row 7.
  List<FormationPlacement> toSetupPayload(MatchSide side) {
    // 1. Player A rows already match the server mapping (row + 0).
    final List<FormationPlacement> raw = toPlacements();
    if (side == MatchSide.sideA) {
      return raw;
    }

    // 2. Player B mirrors its rows before the server adds the +5 offset.
    final List<FormationPlacement> mirrored = <FormationPlacement>[];
    for (final FormationPlacement placement in raw) {
      mirrored.add(placement.copyWithRow(rows - 1 - placement.row));
    }
    return mirrored;
  }

  /// JSON body for submit-setup (list of rank/row/col maps).
  List<Map<String, dynamic>> toSetupPayloadJson(MatchSide side) {
    final List<Map<String, dynamic>> payload = <Map<String, dynamic>>[];
    for (final FormationPlacement placement in toSetupPayload(side)) {
      payload.add(placement.toJson());
    }
    return payload;
  }

  /// An independent copy, used by the setup pages and the unit tests.
  FormationDraft copy() => FormationDraft.fromPlacements(toPlacements());
}
