/// TEST: PublicChallengeTile molecule
/// Verifies multiline titles, slot accent bars and the Join/Cancel action.
/// Runs as part of flutter test.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:salpakan_cc105_project/core/logic/slot_colors.dart';
import 'package:salpakan_cc105_project/core/theme/app_theme.dart';
import 'package:salpakan_cc105_project/ui/molecules/public_challenge_tile.dart';

/// An 80+ character taunt that must wrap instead of being clipped.
const String _longTaunt =
    'Open challenge to anyone online tonight, I will play white pieces '
    'and promise a long stubborn defence of my flag until the very end';

/// Hosts one challenge tile at a realistic phone card width.
Widget _host({
  required String title,
  required bool isOwner,
  required VoidCallback onJoin,
  required VoidCallback onCancel,
}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: 340,
          child: PublicChallengeTile(
            title: title,
            creatorName: 'Lawin',
            slotIndex: 2,
            isOwner: isOwner,
            onJoin: onJoin,
            onCancel: onCancel,
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('PublicChallengeTile', () {
    testWidgets('long challenge taunt wraps instead of truncating', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          title: _longTaunt,
          isOwner: false,
          onJoin: () {},
          onCancel: () {},
        ),
      );

      // 1. No overflow and no ellipsis clipping on the taunt.
      expect(tester.takeException(), isNull);
      final Text title = tester.widget<Text>(find.text(_longTaunt));
      expect(title.softWrap, isTrue);
      expect(title.maxLines, isNull);
      expect(title.overflow, isNull);
      expect(find.text('by Lawin'), findsOneWidget);
    });

    testWidgets('uses the automatic slot accent bar', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          title: 'Slot two',
          isOwner: false,
          onJoin: () {},
          onCancel: () {},
        ),
      );
      final Container bar = tester.widget<Container>(
        find.byKey(PublicChallengeTile.accentBarKey),
      );
      expect(bar.color, SlotColors.forSlot(2).accentFor(Brightness.light));
      expect(bar.constraints?.maxWidth, 4);
    });

    testWidgets('visitors see Join and owners see Cancel', (
      WidgetTester tester,
    ) async {
      int joins = 0;
      int cancels = 0;

      // 1. A visitor joins the challenge.
      await tester.pumpWidget(
        _host(
          title: 'Join me',
          isOwner: false,
          onJoin: () => joins += 1,
          onCancel: () => cancels += 1,
        ),
      );
      expect(find.text('Join'), findsOneWidget);
      await tester.tap(find.byKey(PublicChallengeTile.actionButtonKey));
      expect(joins, 1);

      // 2. The owner cancels their own challenge instead.
      await tester.pumpWidget(
        _host(
          title: 'My challenge',
          isOwner: true,
          onJoin: () => joins += 1,
          onCancel: () => cancels += 1,
        ),
      );
      expect(find.text('Cancel'), findsOneWidget);
      await tester.tap(find.byKey(PublicChallengeTile.actionButtonKey));
      expect(cancels, 1);
      expect(joins, 1);
    });
  });
}
