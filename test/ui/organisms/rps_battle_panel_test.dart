/// TEST: RpsBattlePanel organism
/// Verifies that a tied Round 1 leaves Round 2 unlocked, that a stored pick
/// still locks the grid, and that a new round clears the old highlight.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:salpakan_cc105_project/core/models/rps_pick.dart';
import 'package:salpakan_cc105_project/core/theme/app_theme.dart';
import 'package:salpakan_cc105_project/ui/molecules/rps_pick_grid.dart';
import 'package:salpakan_cc105_project/ui/organisms/rps_battle_panel.dart';

/// Hosts one panel at a realistic phone width.
Widget _host({
  required int round,
  RpsPick? myLockedPick,
  RpsPick? opponentLockedPick,
  bool isLocked = false,
  bool isTie = false,
  int? tieRound,
  RpsPick? tiePick,
  ValueChanged<RpsPick>? onLockIn,
}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: RpsBattlePanel(
          round: round,
          opponentName: 'Kalaban',
          myLockedPick: myLockedPick,
          opponentLockedPick: opponentLockedPick,
          isLocked: isLocked,
          isTie: isTie,
          tieRound: tieRound,
          tiePick: tiePick,
          onLockIn: onLockIn ?? (RpsPick pick) {},
        ),
      ),
    ),
  );
}

void main() {
  group('RpsBattlePanel', () {
    testWidgets('a tied Round 1 leaves Round 2 unlocked', (
      WidgetTester tester,
    ) async {
      RpsPick? submitted;
      await tester.pumpWidget(
        _host(
          round: 2,
          isTie: true,
          tieRound: 1,
          tiePick: RpsPick.paper,
          onLockIn: (RpsPick pick) => submitted = pick,
        ),
      );

      // 1. The tie is explained while the pick buttons stay free to use.
      expect(find.byKey(RpsBattlePanel.tieKey), findsOneWidget);
      expect(find.text('Round 1: Paper vs Paper \u2014 Tie!'), findsOneWidget);
      expect(find.text('Pick again for Round 2.'), findsOneWidget);
      expect(find.text('Your pick'), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline), findsNothing);

      // 2. No hand is chosen yet, so the lock-in button is disabled.
      expect(
        tester
            .widget<FilledButton>(find.byKey(RpsBattlePanel.lockInKey))
            .onPressed,
        isNull,
      );

      // 3. A new hand can be chosen and reported for Round 2.
      await tester.tap(find.byKey(RpsPickGrid.keyForPick(RpsPick.rock)));
      await tester.pump();
      expect(find.byIcon(Icons.check_circle), findsOneWidget);

      await tester.tap(find.byKey(RpsBattlePanel.lockInKey));
      expect(submitted, RpsPick.rock);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a stored pick locks the grid even while it is hidden', (
      WidgetTester tester,
    ) async {
      int taps = 0;
      await tester.pumpWidget(
        _host(
          round: 3,
          isLocked: true,
          onLockIn: (RpsPick pick) => taps += 1,
        ),
      );

      // 1. The lock is reported without guessing which hand was stored.
      expect(find.text('Locked in'), findsOneWidget);
      expect(find.text('Waiting for Kalaban to lock a pick.'), findsOneWidget);
      expect(find.byKey(RpsBattlePanel.lockInKey), findsNothing);
      expect(find.byIcon(Icons.lock_outline), findsOneWidget);

      // 2. Every grid tap is ignored while the round is already answered.
      await tester.tap(find.byKey(RpsPickGrid.keyForPick(RpsPick.rock)));
      await tester.tap(find.byKey(RpsPickGrid.keyForPick(RpsPick.paper)));
      expect(taps, 0);
      expect(find.byIcon(Icons.check_circle), findsNothing);
    });

    testWidgets('a new round clears the old highlight', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(round: 1));

      // 1. Round 1 highlights the tapped hand and enables the button.
      await tester.tap(find.byKey(RpsPickGrid.keyForPick(RpsPick.scissors)));
      await tester.pump();
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(RpsBattlePanel.lockInKey))
            .onPressed,
        isNotNull,
      );

      // 2. The tie moves the panel to Round 2, so nothing stays selected.
      await tester.pumpWidget(
        _host(round: 2, isTie: true, tieRound: 1, tiePick: RpsPick.paper),
      );
      await tester.pump();

      expect(find.text('Round 2'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsNothing);
      expect(
        tester
            .widget<FilledButton>(find.byKey(RpsBattlePanel.lockInKey))
            .onPressed,
        isNull,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
