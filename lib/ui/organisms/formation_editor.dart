/// ORGANISM: FormationEditor
/// Tap-to-place and tap-to-swap editor for the three home rows plus the tray.
/// Used by PresetsPage and SetupPage through EditorTemplate.
library;

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/logic/board_orientation.dart';
import '../../core/logic/formation_draft.dart';
import '../../core/logic/formation_validator.dart';
import '../../core/logic/starter_formations.dart';
import '../../core/models/board_coordinate.dart';
import '../../core/models/formation_validation_result.dart';
import '../../core/models/piece_rank.dart';
import '../../core/models/saved_formation.dart';
import '../../core/models/starter_formation.dart';
import '../../core/theme/app_theme.dart';
import '../atoms/board_square.dart';
import '../atoms/piece_tile.dart';
import 'board_grid.dart';

/// The formation editor; the mutable draft is owned by the page.
class FormationEditor extends StatefulWidget {
  /// Creates the editor around a page-owned draft.
  const FormationEditor({
    super.key,
    required this.draft,
    required this.onDraftChanged,
    required this.onLoadStarter,
    required this.onLoadSaved,
    required this.onSave,
    this.savedFormations = const <SavedFormation>[],
    this.random,
  });

  /// Key for one square using display coordinates, used by the widget tests.
  static Key cellKey({required int displayRow, required int displayCol}) =>
      Key('editor-cell-$displayRow-$displayCol');

  /// Key for one rank tile in the tray.
  static Key trayKey(PieceRank rank) => Key('editor-tray-${rank.code}');

  /// Key for the placed-piece counter.
  static const Key progressKey = Key('editor-progress');

  /// Key for the validation hint line.
  static const Key hintKey = Key('editor-hint');

  /// Key for the Randomize action.
  static const Key randomizeKey = Key('editor-randomize');

  /// Key for the Clear action.
  static const Key clearKey = Key('editor-clear');

  /// Key for the Load action.
  static const Key loadKey = Key('editor-load');

  /// Key for the Save action.
  static const Key saveKey = Key('editor-save');

  /// First display row that belongs to the viewer own three home rows (5).
  static const int firstEditableRow =
      BoardOrientation.boardRows - FormationDraft.rows;

  /// Draft mutated in place; the page owns it and rebuilds on change.
  final FormationDraft draft;

  /// Called after every draft mutation so the page can call setState.
  final VoidCallback onDraftChanged;

  /// Called with the chosen built-in preset.
  final ValueChanged<StarterFormation> onLoadStarter;

  /// Called with the chosen saved preset.
  final ValueChanged<SavedFormation> onLoadSaved;

  /// Called when the Save button is tapped.
  final VoidCallback onSave;

  /// Saved presets offered by the Load sheet.
  final List<SavedFormation> savedFormations;

  /// Injected random source so the Randomize test stays deterministic.
  final Random? random;

  @override
  State<FormationEditor> createState() => _FormationEditorState();
}

/// Transient tray and swap selection for the editor.
class _FormationEditorState extends State<FormationEditor> {
  /// Rank taken from the tray, waiting for an empty square.
  PieceRank? _selectedRank;

  /// Editable square selected for a tap-to-swap.
  BoardCoordinate? _selectedCell;

  @override
  Widget build(BuildContext context) {
    // 1. Validate once per build so the hint and the tray agree.
    final FormationValidationResult validation = FormationValidator.validate(
      widget.draft,
    );

    // 2. Board, progress, tray and actions stack in one scroll-safe column.
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        BoardGrid(cellBuilder: _buildSquare),
        const SizedBox(height: 10),
        _buildProgress(validation),
        const SizedBox(height: 8),
        _buildTray(),
        const SizedBox(height: 12),
        _buildActions(),
      ],
    );
  }

  /// One square: the three home rows are editable, the other five are dimmed.
  Widget _buildSquare(int displayRow, int displayCol) {
    // 1. Display rows 5, 6 and 7 hold the viewer own three home rows.
    final bool isEditable = displayRow >= FormationEditor.firstEditableRow;
    final int localRow = BoardOrientation.editorLocalRow(displayRow);
    final PieceRank? rank = widget.draft.rankAt(localRow, displayCol);
    final BoardCoordinate? selected = _selectedCell;
    final bool isSelected =
        selected != null &&
        selected.row == localRow &&
        selected.col == displayCol;

    // 2. Only the editable rows can be tapped, so the enemy half is read-only.
    final Widget? piece = rank == null
        ? null
        : Padding(
            padding: const EdgeInsets.all(2),
            child: PieceTile.faceUp(rank: rank, showRankLabel: true),
          );

    return BoardSquare(
      key: FormationEditor.cellKey(
        displayRow: displayRow,
        displayCol: displayCol,
      ),
      isLightSquare: (displayRow + displayCol).isEven,
      isSelected: isSelected,
      isDimmed: !isEditable,
      onTap: isEditable ? () => _handleCellTap(localRow, displayCol) : null,
      child: piece,
    );
  }

  /// Handles one tap on an editable square: place, swap or select.
  void _handleCellTap(int localRow, int col) {
    final BoardCoordinate tapped = BoardCoordinate(row: localRow, col: col);
    final BoardCoordinate? selectedCell = _selectedCell;
    final PieceRank? selectedRank = _selectedRank;

    // 1. A tray rank plus an empty square places that rank.
    if (selectedRank != null && !widget.draft.isOccupied(localRow, col)) {
      widget.draft.place(selectedRank, localRow, col);
      setState(() => _selectedRank = null);
      widget.onDraftChanged();
      return;
    }

    // 2. A selected square plus a different square swaps (or moves) a piece.
    if (selectedCell != null && selectedCell != tapped) {
      widget.draft.swap(selectedCell.row, selectedCell.col, localRow, col);
      setState(() => _selectedCell = null);
      widget.onDraftChanged();
      return;
    }

    // 3. Otherwise an occupied square becomes the swap source, or we clear.
    final bool hasPiece = widget.draft.isOccupied(localRow, col);
    setState(() {
      _selectedRank = null;
      _selectedCell = hasPiece ? tapped : null;
    });
  }

  /// Placed count plus the first validation problem or the ready message.
  Widget _buildProgress(FormationValidationResult validation) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 1. Green hint while the draft is legal, enemy tone while it is not.
    final Color hintColor = validation.isValid
        ? AppTheme.moveHighlight
        : AppTheme.enemyPieceSurface;

    // 2. Two short lines wrap instead of clipping on narrow phones.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Pieces ${widget.draft.placedCount} / ${FormationDraft.pieceCount}',
          key: FormationEditor.progressKey,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          validation.summary,
          key: FormationEditor.hintKey,
          softWrap: true,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: hintColor,
          ),
        ),
      ],
    );
  }

  /// The fifteen-rank tray; every rank keeps a fixed slot and a count badge.
  Widget _buildTray() {
    final List<Widget> tiles = <Widget>[];

    // 1. One tile per rank, in the canonical roster order.
    for (final PieceRank rank in PieceRank.values) {
      final int remaining = widget.draft.remainingFor(rank);
      final bool isSelected = _selectedRank == rank;
      tiles.add(
        SizedBox(
          width: 52,
          height: 52,
          child: Opacity(
            // 2. A spent rank stays visible but is dimmed and not tappable.
            opacity: remaining == 0 ? 0.35 : 1,
            child: GestureDetector(
              key: FormationEditor.trayKey(rank),
              behavior: HitTestBehavior.opaque,
              onTap: remaining == 0
                  ? null
                  : () {
                      setState(() {
                        _selectedRank = isSelected ? null : rank;
                        _selectedCell = null;
                      });
                    },
              child: PieceTile.faceUp(
                rank: rank,
                isSelected: isSelected,
                showRankLabel: true,
                countBadge: remaining,
              ),
            ),
          ),
        ),
      );
    }

    // 3. A wrap keeps all fifteen ranks reachable on a portrait phone.
    return Wrap(spacing: 6, runSpacing: 6, children: tiles);
  }

  /// Randomize, Clear, Load and Save, sized for one thumb-friendly row.
  Widget _buildActions() {
    final ButtonStyle secondaryStyle = OutlinedButton.styleFrom(
      minimumSize: const Size(0, 42),
      padding: const EdgeInsets.symmetric(horizontal: 12),
    );

    // 1. The four actions wrap onto a second line on narrow screens.
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        OutlinedButton.icon(
          key: FormationEditor.randomizeKey,
          onPressed: _randomize,
          style: secondaryStyle,
          icon: const Icon(Icons.shuffle, size: 18),
          label: const Text('Randomize'),
        ),
        OutlinedButton.icon(
          key: FormationEditor.clearKey,
          onPressed: _clear,
          style: secondaryStyle,
          icon: const Icon(Icons.delete_outline, size: 18),
          label: const Text('Clear'),
        ),
        OutlinedButton.icon(
          key: FormationEditor.loadKey,
          onPressed: _showLoadSheet,
          style: secondaryStyle,
          icon: const Icon(Icons.folder_open, size: 18),
          label: const Text('Load'),
        ),
        FilledButton.icon(
          key: FormationEditor.saveKey,
          onPressed: widget.onSave,
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 42),
            padding: const EdgeInsets.symmetric(horizontal: 14),
          ),
          icon: const Icon(Icons.bookmark_add_outlined, size: 18),
          label: const Text('Save'),
        ),
      ],
    );
  }

  /// Deals the canonical roster into a random legal layout.
  void _randomize() {
    // 1. Shuffle a copy so the roster counts can never drift.
    final List<PieceRank> ranks = List<PieceRank>.of(PieceRank.roster);
    ranks.shuffle(widget.random ?? Random());

    // 2. Deal row-major from the back rank, which keeps rows 0-1 full.
    widget.draft.clear();
    for (int index = 0; index < ranks.length; index += 1) {
      final int localRow = index ~/ FormationDraft.columns;
      final int col = index % FormationDraft.columns;
      widget.draft.place(ranks[index], localRow, col);
    }
    setState(() {
      _selectedRank = null;
      _selectedCell = null;
    });
    widget.onDraftChanged();
  }

  /// Empties the draft and both selections.
  void _clear() {
    widget.draft.clear();
    setState(() {
      _selectedRank = null;
      _selectedCell = null;
    });
    widget.onDraftChanged();
  }

  /// Lists the three starters plus the saved presets in a modal sheet.
  void _showLoadSheet() {
    // 1. Each row closes the sheet first, then reports the chosen preset.
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: <Widget>[
              for (final StarterFormation preset in StarterFormations.all)
                ListTile(
                  leading: const Icon(Icons.auto_awesome),
                  title: Text(preset.name),
                  subtitle: Text(preset.description),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    widget.onLoadStarter(preset);
                  },
                ),
              for (final SavedFormation preset in widget.savedFormations)
                ListTile(
                  leading: const Icon(Icons.bookmark_outline),
                  title: Text(preset.name),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    widget.onLoadSaved(preset);
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}
