/// TEST: PlayerStatsStrip molecule
/// Verifies the three counters, the win rate and the Active/History toggle.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salpakan_cc105_project/core/theme/app_theme.dart';
import 'package:salpakan_cc105_project/ui/molecules/player_stats_strip.dart';

/// Hosts one stats strip at a realistic phone width.
Widget _host({bool showHistory = false, ValueChanged<bool>? onTabChanged}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: 340,
          child: PlayerStatsStrip(
            wins: 7,
            losses: 2,
            draws: 1,
            showHistory: showHistory,
            onTabChanged: onTabChanged ?? (_) {},
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('PlayerStatsStrip', () {
    testWidgets('renders the three counters and the win rate', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host());

      // 1. Seven wins, two losses, one draw and a 70% win rate.
      expect(find.text('Wins'), findsOneWidget);
      expect(find.text('Losses'), findsOneWidget);
      expect(find.text('Draws'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('Win rate'), findsOneWidget);
      expect(find.text('70%'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the Active/History toggle reports both tabs', (
      WidgetTester tester,
    ) async {
      final List<bool> changes = <bool>[];
      await tester.pumpWidget(_host(onTabChanged: changes.add));

      // 1. History reports true, Active reports false.
      await tester.tap(find.byKey(PlayerStatsStrip.historyTabKey));
      await tester.tap(find.byKey(PlayerStatsStrip.activeTabKey));
      expect(changes, <bool>[true, false]);
    });

    testWidgets('the selected segment is highlighted', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(showHistory: true));

      // 1. Only the History label uses the bold selected style.
      final Text history = tester.widget<Text>(find.text('History'));
      final Text active = tester.widget<Text>(find.text('Active'));
      expect(history.style?.fontWeight, FontWeight.w700);
      expect(active.style?.fontWeight, FontWeight.w500);
    });
  });
}
