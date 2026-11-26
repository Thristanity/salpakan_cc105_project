/// TEST: RpsPickGrid molecule
/// Verifies the three distinct icons plus the selection and locked states.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salpakan_cc105_project/core/models/rps_pick.dart';
import 'package:salpakan_cc105_project/core/theme/app_theme.dart';
import 'package:salpakan_cc105_project/ui/molecules/rps_pick_grid.dart';

/// Hosts one pick grid at a realistic phone width.
Widget _host({
  RpsPick? selected,
  RpsPick? lockedPick,
  ValueChanged<RpsPick>? onPick,
}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: 340,
          child: RpsPickGrid(
            selected: selected,
            lockedPick: lockedPick,
            onPick: onPick,
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('RpsPickGrid', () {
    testWidgets('shows three distinct pick icons', (WidgetTester tester) async {
      await tester.pumpWidget(_host(onPick: (_) {}));

      // 1. Exactly three icons, all different from each other.
      final List<Icon> icons = tester
          .widgetList<Icon>(find.byType(Icon))
          .toList();
      expect(icons.length, 3);
      final Set<IconData?> distinct = <IconData?>{};
      for (final Icon icon in icons) {
        distinct.add(icon.icon);
      }
      expect(distinct.length, 3);

      // 2. Rock uses the boxing glove, Paper a document, Scissors blades.
      expect(distinct.contains(Icons.sports_mma_outlined), isTrue);
      expect(distinct.contains(Icons.description_outlined), isTrue);
      expect(distinct.contains(Icons.content_cut_outlined), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tapping a pick reports it once', (WidgetTester tester) async {
      RpsPick? picked;
      await tester.pumpWidget(_host(onPick: (RpsPick pick) => picked = pick));

      await tester.tap(find.byKey(RpsPickGrid.keyForPick(RpsPick.rock)));
      expect(picked, RpsPick.rock);

      await tester.tap(find.byKey(RpsPickGrid.keyForPick(RpsPick.scissors)));
      expect(picked, RpsPick.scissors);
    });

    testWidgets('a selected pick shows the check badge', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(selected: RpsPick.paper, onPick: (_) {}));
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline), findsNothing);
    });

    testWidgets('a locked pick blocks every tap and shows the padlock', (
      WidgetTester tester,
    ) async {
      int taps = 0;
      await tester.pumpWidget(
        _host(lockedPick: RpsPick.paper, onPick: (_) => taps += 1),
      );

      // 1. The locked pick carries the padlock badge.
      expect(find.byIcon(Icons.lock_outline), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsNothing);

      // 2. Every tap is ignored once the round is locked.
      await tester.tap(find.byKey(RpsPickGrid.keyForPick(RpsPick.rock)));
      await tester.tap(find.byKey(RpsPickGrid.keyForPick(RpsPick.paper)));
      await tester.tap(find.byKey(RpsPickGrid.keyForPick(RpsPick.scissors)));
      expect(taps, 0);
    });
  });
}
