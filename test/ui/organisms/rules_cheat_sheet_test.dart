/// TEST: RulesCheatSheet organism
/// Verifies all fifteen ranks, the roster counts and the rule bullets.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salpakan_cc105_project/core/models/piece_rank.dart';
import 'package:salpakan_cc105_project/core/theme/app_theme.dart';
import 'package:salpakan_cc105_project/ui/organisms/rules_cheat_sheet.dart';

/// Hosts the sheet inside a normal phone-sized scaffold.
Widget _host() {
  return MaterialApp(
    theme: AppTheme.light(),
    home: const Scaffold(body: RulesCheatSheet()),
  );
}

void main() {
  group('RulesCheatSheet', () {
    testWidgets('lists all fifteen ranks with roster counts', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host());

      // 1. Every rank row exists exactly once.
      for (final PieceRank rank in PieceRank.values) {
        expect(find.byKey(RulesCheatSheet.rankRowKey(rank)), findsOneWidget);
      }

      // 2. The two ranks with special counts carry the right badge.
      expect(find.text('×6'), findsOneWidget);
      expect(find.text('×2'), findsOneWidget);

      // 3. Spy, Private and Flag keep their own explanations.
      expect(find.textContaining('loses to a Private'), findsOneWidget);
      expect(find.textContaining('Beats the Spy'), findsOneWidget);
      expect(find.textContaining('enemy back rank to win'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('explains the five rule bullets', (WidgetTester tester) async {
      await tester.pumpWidget(_host());

      // 1. Every bullet from the shared list is printed once.
      expect(find.byKey(RulesCheatSheet.rulesHeaderKey), findsOneWidget);
      for (final String rule in RulesCheatSheet.ruleBullets) {
        expect(find.text(rule), findsOneWidget);
      }

      // 2. The 30-move rule and the 72-hour clock are called out explicitly.
      expect(find.textContaining('Thirty moves'), findsOneWidget);
      expect(find.textContaining('72 hours'), findsOneWidget);
    });
  });
}
