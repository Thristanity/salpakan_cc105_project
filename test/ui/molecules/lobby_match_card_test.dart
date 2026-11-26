/// TEST: LobbyMatchCard molecule
/// Verifies automatic slot colours and non-truncating multiline titles.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salpakan_cc105_project/core/logic/slot_colors.dart';
import 'package:salpakan_cc105_project/core/theme/app_theme.dart';
import 'package:salpakan_cc105_project/ui/molecules/lobby_match_card.dart';

/// An 80+ character taunt that must wrap instead of being clipped.
const String _longTaunt =
    'Friday night generals match with the whole squad, no mercy and '
    'absolutely no early resignations allowed this time around';

/// Hosts one card at a realistic phone card width.
Widget _host({
  required String title,
  required int slotIndex,
  VoidCallback? onTap,
}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: 320,
          child: LobbyMatchCard(
            title: title,
            opponentName: 'Bantay',
            statusLabel: 'Your turn',
            clockLabel: '2d 5h left',
            slotIndex: slotIndex,
            onTap: onTap ?? () {},
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('LobbyMatchCard', () {
    testWidgets('long taunt wraps instead of truncating', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(title: _longTaunt, slotIndex: 0));

      // 1. Nothing overflows and the title text is never clipped.
      expect(tester.takeException(), isNull);
      final Text title = tester.widget<Text>(find.text(_longTaunt));
      expect(title.softWrap, isTrue);
      expect(title.maxLines, isNull);
      expect(title.overflow, isNull);

      // 2. The plain facts are still visible on the card.
      expect(find.text('Bantay'), findsOneWidget);
      expect(find.text('Your turn'), findsOneWidget);
      expect(find.text('2d 5h left'), findsOneWidget);
    });

    testWidgets('assigns the five slot accents automatically', (
      WidgetTester tester,
    ) async {
      final Set<Color> accents = <Color>{};

      // 1. Walk all five slots and read the accent bar each time.
      for (
        int slotIndex = 0;
        slotIndex < SlotColors.slotCount;
        slotIndex += 1
      ) {
        await tester.pumpWidget(
          _host(title: 'Slot $slotIndex', slotIndex: slotIndex),
        );
        final Container bar = tester.widget<Container>(
          find.byKey(LobbyMatchCard.accentBarKey),
        );
        final Color expected = SlotColors.forSlot(slotIndex)
            .accentFor(Brightness.light);
        expect(bar.color, expected);
        expect(bar.constraints?.maxWidth, 4);
        accents.add(bar.color!);
      }

      // 2. Every slot must look different from the other four.
      expect(accents.length, SlotColors.slotCount);
    });

    testWidgets('tapping the card calls onTap', (WidgetTester tester) async {
      int taps = 0;
      await tester.pumpWidget(
        _host(title: 'Tap me', slotIndex: 1, onTap: () => taps += 1),
      );
      await tester.tap(find.byType(LobbyMatchCard));
      expect(taps, 1);
    });
  });
}
