/// TEST: FormationEditor organism
/// Verifies tap-to-place, tap-to-swap, Randomize, Clear and Save.
/// Runs as part of flutter test.
library;

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salpakan_cc105_project/core/logic/formation_draft.dart';
import 'package:salpakan_cc105_project/core/logic/formation_validator.dart';
import 'package:salpakan_cc105_project/core/models/piece_rank.dart';
import 'package:salpakan_cc105_project/core/models/saved_formation.dart';
import 'package:salpakan_cc105_project/core/models/starter_formation.dart';
import 'package:salpakan_cc105_project/core/theme/app_theme.dart';
import 'package:salpakan_cc105_project/ui/atoms/board_square.dart';
import 'package:salpakan_cc105_project/ui/organisms/formation_editor.dart';

/// Hosts the editor and rebuilds it after every draft change, like a page does.
class _EditorHost extends StatefulWidget {
  /// Creates the host around the page-owned draft.
  const _EditorHost({
    required this.draft,
    this.random,
    this.onSaved,
  });

  /// Draft the page owns and the editor mutates.
  final FormationDraft draft;

  /// Injected random source for the Randomize test.
  final Random? random;

  /// Reports that the Save button was tapped.
  final VoidCallback? onSaved;

  @override
  State<_EditorHost> createState() => _EditorHostState();
}

/// Rebuilds the editor whenever the draft mutates.
class _EditorHostState extends State<_EditorHost> {
  @override
  Widget build(BuildContext context) {
    // 1. onDraftChanged triggers setState, exactly like PresetsPage will.
    return MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(8),
          child: FormationEditor(
            draft: widget.draft,
            random: widget.random,
            onDraftChanged: () => setState(() {}),
            onLoadStarter: (StarterFormation preset) {},
            onLoadSaved: (SavedFormation preset) {},
            onSave: () => widget.onSaved?.call(),
          ),
        ),
      ),
    );
  }
}

/// Uses a tall phone surface so the tray and the actions stay on screen.
void _useTallPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(400, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Taps one editable square using display coordinates.
Future<void> _tapCell(
  WidgetTester tester,
  int displayRow,
  int displayCol,
) async {
  await tester.tap(
    find.byKey(
      FormationEditor.cellKey(displayRow: displayRow, displayCol: displayCol),
    ),
  );
  await tester.pump();
}

/// Collects the occupied home squares as `row,col` strings for comparisons.
Set<String> _occupiedSquares(FormationDraft draft) {
  final Set<String> squares = <String>{};
  for (int row = 0; row < FormationDraft.rows; row += 1) {
    for (int col = 0; col < FormationDraft.columns; col += 1) {
      if (draft.isOccupied(row, col)) {
        squares.add('$row,$col');
      }
    }
  }
  return squares;
}

void main() {
  group('FormationEditor', () {
    testWidgets('tap-to-place fills an empty home square', (
      WidgetTester tester,
    ) async {
      _useTallPhone(tester);
      final FormationDraft draft = FormationDraft();
      await tester.pumpWidget(_EditorHost(draft: draft));

      // 1. Pick the Flag from the tray, then tap the bottom-left square.
      await tester.tap(find.byKey(FormationEditor.trayKey(PieceRank.flag)));
      await tester.pump();
      await _tapCell(tester, 7, 0);

      // 2. Local row 0 is the back rank and maps to display row 7.
      expect(draft.placedCount, 1);
      expect(draft.rankAt(0, 0), PieceRank.flag);

      // 3. The enemy half stays dimmed and cannot be tapped.
      final BoardSquare blocked = tester.widget<BoardSquare>(
        find.byKey(FormationEditor.cellKey(displayRow: 0, displayCol: 0)),
      );
      expect(blocked.isDimmed, isTrue);
      expect(blocked.onTap, isNull);
    });

    testWidgets('tap-to-swap exchanges two placed pieces', (
      WidgetTester tester,
    ) async {
      _useTallPhone(tester);
      final FormationDraft draft = FormationDraft();
      draft.place(PieceRank.flag, 0, 0);
      draft.place(PieceRank.private, 0, 1);
      await tester.pumpWidget(_EditorHost(draft: draft));

      // 1. Tap the occupied square, then the square beside it.
      await _tapCell(tester, 7, 0);
      await _tapCell(tester, 7, 1);

      // 2. Both pieces change places and the count stays the same.
      expect(draft.rankAt(0, 0), PieceRank.private);
      expect(draft.rankAt(0, 1), PieceRank.flag);
      expect(draft.placedCount, 2);
    });

    testWidgets('randomize deals a legal 21-piece formation', (
      WidgetTester tester,
    ) async {
      _useTallPhone(tester);
      final FormationDraft draft = FormationDraft();
      await tester.pumpWidget(_EditorHost(draft: draft, random: Random(7)));

      await tester.tap(find.byKey(FormationEditor.randomizeKey));
      await tester.pump();

      // 1. The roster is fully placed and still passes the validator.
      expect(draft.placedCount, FormationDraft.pieceCount);
      expect(FormationValidator.validate(draft).isValid, isTrue);
    });

    testWidgets('randomize moves the six empty squares on every tap', (
      WidgetTester tester,
    ) async {
      _useTallPhone(tester);
      final FormationDraft draft = FormationDraft();
      await tester.pumpWidget(_EditorHost(draft: draft, random: Random(11)));

      // 1. The first tap deals 21 pieces and keeps the draft legal.
      await tester.tap(find.byKey(FormationEditor.randomizeKey));
      await tester.pump();
      final Set<String> firstDraw = _occupiedSquares(draft);
      expect(firstDraw.length, FormationDraft.pieceCount);
      expect(FormationValidator.validate(draft).isValid, isTrue);

      // 2. The second tap must land on a different set of squares.
      await tester.tap(find.byKey(FormationEditor.randomizeKey));
      await tester.pump();
      final Set<String> secondDraw = _occupiedSquares(draft);
      expect(secondDraw.length, FormationDraft.pieceCount);
      expect(FormationValidator.validate(draft).isValid, isTrue);
      expect(secondDraw, isNot(equals(firstDraw)));
    });

    testWidgets('clear empties the draft and save reports to the page', (
      WidgetTester tester,
    ) async {
      _useTallPhone(tester);
      final FormationDraft draft = FormationDraft();
      draft.place(PieceRank.flag, 0, 0);
      bool saved = false;
      await tester.pumpWidget(
        _EditorHost(draft: draft, onSaved: () => saved = true),
      );

      // 1. Save reaches the page so it can open the naming dialog.
      await tester.tap(find.byKey(FormationEditor.saveKey));
      expect(saved, isTrue);

      // 2. Clear removes every piece again.
      await tester.tap(find.byKey(FormationEditor.clearKey));
      await tester.pump();
      expect(draft.placedCount, 0);
      expect(tester.takeException(), isNull);
    });
  });
}
