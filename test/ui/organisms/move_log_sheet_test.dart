/// TEST: MoveLogSheet organism
/// Verifies formatted rows, the viewer label and the loading/empty states.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salpakan_cc105_project/core/logic/outcome_labels.dart';
import 'package:salpakan_cc105_project/core/models/board_coordinate.dart';
import 'package:salpakan_cc105_project/core/models/move_log_entry.dart';
import 'package:salpakan_cc105_project/core/theme/app_theme.dart';
import 'package:salpakan_cc105_project/ui/organisms/move_log_sheet.dart';

/// Two logged moves: one by the viewer and one by the opponent.
const List<MoveLogEntry> _entries = <MoveLogEntry>[
  MoveLogEntry(
    moveNumber: 1,
    playerId: 'user-a',
    from: BoardCoordinate(row: 2, col: 0),
    to: BoardCoordinate(row: 3, col: 0),
    outcome: OutcomeLabels.moved,
  ),
  MoveLogEntry(
    moveNumber: 2,
    playerId: 'user-b',
    from: BoardCoordinate(row: 5, col: 4),
    to: BoardCoordinate(row: 4, col: 4),
    outcome: OutcomeLabels.attackerWins,
  ),
];

/// Hosts the sheet with the viewer as user-a and one named opponent.
Widget _host({List<MoveLogEntry> entries = _entries, bool isLoading = false}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(
      body: MoveLogSheet(
        entries: entries,
        viewerId: 'user-a',
        playerNames: const <String, String>{'user-b': 'Bantay'},
        isLoading: isLoading,
      ),
    ),
  );
}

void main() {
  group('MoveLogSheet', () {
    testWidgets('formats each move with player, squares and outcome', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host());

      // 1. Both rows exist and show their move number.
      expect(find.byKey(MoveLogSheet.entryKey(1)), findsOneWidget);
      expect(find.byKey(MoveLogSheet.entryKey(2)), findsOneWidget);

      // 2. The viewer reads You, the opponent reads the supplied username.
      expect(find.textContaining('You · A3 → A4'), findsOneWidget);
      expect(find.textContaining('Bantay · E6 → E5'), findsOneWidget);

      // 3. Outcomes reuse the shared two-word labels.
      expect(find.text('Moved'), findsOneWidget);
      expect(find.text('Attacker won'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows a spinner while the moves are loading', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(isLoading: true));

      // 1. Loading wins over the entry list.
      expect(find.byKey(MoveLogSheet.loadingKey), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byKey(MoveLogSheet.entryKey(1)), findsNothing);
    });

    testWidgets('shows the empty state before the first move', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(entries: const <MoveLogEntry>[]));

      // 1. No entries means the friendly empty copy, not a blank sheet.
      expect(find.byKey(MoveLogSheet.emptyKey), findsOneWidget);
      expect(find.byKey(MoveLogSheet.loadingKey), findsNothing);
    });
  });
}
