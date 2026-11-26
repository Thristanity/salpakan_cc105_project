/// TEST: LastMoveBanner molecule
/// Verifies the move summary text, the log hint and the tap callback.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salpakan_cc105_project/core/logic/outcome_labels.dart';
import 'package:salpakan_cc105_project/core/models/board_coordinate.dart';
import 'package:salpakan_cc105_project/core/models/last_move_summary.dart';
import 'package:salpakan_cc105_project/core/theme/app_theme.dart';
import 'package:salpakan_cc105_project/ui/molecules/last_move_banner.dart';

/// Empty callback used by the empty-state test.
void _noop() {}

/// Hosts one banner at a realistic phone width.
Widget _host(LastMoveBanner banner) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(
      body: Center(child: SizedBox(width: 340, child: banner)),
    ),
  );
}

void main() {
  group('LastMoveBanner', () {
    testWidgets('shows the squares and outcome then fires onTap', (
      WidgetTester tester,
    ) async {
      // 1. A3 to A4 is a forward move that won its challenge.
      const LastMoveSummary summary = LastMoveSummary(
        from: BoardCoordinate(row: 2, col: 0),
        to: BoardCoordinate(row: 3, col: 0),
        outcome: OutcomeLabels.attackerWins,
        movedBy: 'user-a',
      );
      int taps = 0;
      await tester.pumpWidget(
        _host(LastMoveBanner(summary: summary, onTap: () => taps += 1)),
      );

      // 2. Both squares and the shared outcome label are visible.
      expect(find.textContaining('A3 → A4'), findsOneWidget);
      expect(
        find.textContaining(
          OutcomeLabels.shortMoveOutcome(OutcomeLabels.attackerWins),
        ),
        findsOneWidget,
      );

      // 3. The history icon hints that tapping opens the move log.
      expect(find.byIcon(Icons.history), findsOneWidget);
      await tester.tap(find.byType(LastMoveBanner));
      expect(taps, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('empty state still points at the move log', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(const LastMoveBanner(onTap: _noop)));
      expect(find.textContaining('move log'), findsOneWidget);
      expect(find.byIcon(Icons.history), findsOneWidget);
    });
  });
}
