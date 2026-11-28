/// TEST: SetupPage
/// Verifies the lock-in dialog, the submitted payload and the hand-off to the
/// match page once the server leaves SETUP.
/// Runs as part of flutter test.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:salpakan_cc105_project/core/logic/formation_draft.dart';
import 'package:salpakan_cc105_project/core/logic/starter_formations.dart';
import 'package:salpakan_cc105_project/core/models/formation_placement.dart';
import 'package:salpakan_cc105_project/core/models/match_model.dart';
import 'package:salpakan_cc105_project/core/models/match_status.dart';
import 'package:salpakan_cc105_project/core/models/rps_pick.dart';
import 'package:salpakan_cc105_project/core/theme/app_theme.dart';
import 'package:salpakan_cc105_project/ui/molecules/rps_pick_grid.dart';
import 'package:salpakan_cc105_project/ui/organisms/lock_in_rps_dialog.dart';
import 'package:salpakan_cc105_project/ui/pages/match_page.dart';
import 'package:salpakan_cc105_project/ui/pages/setup_page.dart';

/// Builds the match row for one setup phase.
MatchModel _match({MatchStatus status = MatchStatus.setup}) {
  return MatchModel(
    id: 'm-1',
    matchType: MatchModel.typeRoom,
    playerA: 'user-a',
    playerB: 'user-b',
    status: status,
  );
}

/// Hosts the setup page around the first built-in formation.
Widget _host(
  Stream<MatchModel> stream, {
  required Future<void> Function(List<FormationPlacement>, RpsPick) onSubmit,
}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: SetupPage(
      matchId: 'm-1',
      viewerId: 'user-a',
      draft: FormationDraft.fromPlacements(
        StarterFormations.all.first.placements,
      ),
      matchStream: stream,
      onSubmitSetup: onSubmit,
    ),
  );
}

void main() {
  testWidgets('locking in submits the formation and opens the match page', (
    WidgetTester tester,
  ) async {
    // 1. A tall surface keeps the whole editor usable in the test.
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final StreamController<MatchModel> matches =
        StreamController<MatchModel>.broadcast();
    addTearDown(matches.close);

    List<FormationPlacement>? submitted;
    RpsPick? submittedPick;
    await tester.pumpWidget(
      _host(
        matches.stream,
        onSubmit: (List<FormationPlacement> placements, RpsPick pick) async {
          submitted = placements;
          submittedPick = pick;
        },
      ),
    );
    await tester.pump();

    // 2. The lock-in button opens the dialog instead of sending immediately.
    await tester.tap(find.byKey(SetupPage.lockInKey));
    await tester.pumpAndSettle();
    expect(find.byType(LockInRpsDialog), findsOneWidget);
    expect(submitted, isNull);

    // 3. The Round-1 pick travels with the 21 placements.
    await tester.tap(find.byKey(RpsPickGrid.keyForPick(RpsPick.rock)));
    await tester.pump();
    await tester.tap(find.byKey(LockInRpsDialog.confirmKey));
    await tester.pumpAndSettle();

    expect(submitted, hasLength(FormationDraft.pieceCount));
    expect(submittedPick, RpsPick.rock);

    // 4. The player stays here with a waiting banner, never back at Home.
    expect(find.byKey(SetupPage.waitingBannerKey), findsOneWidget);
    expect(find.byType(SetupPage), findsOneWidget);

    // 5. The opponent locks in, so the server moves the match to RPS.
    matches.add(_match(status: MatchStatus.rps));
    await tester.pumpAndSettle();

    expect(find.byType(SetupPage), findsNothing);
    expect(find.byType(MatchPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
