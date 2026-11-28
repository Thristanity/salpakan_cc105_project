/// TEST: MatchPage
/// Verifies the phase switching from RPS to active play and the move log
/// sheet, all driven by the two injected streams.
/// Runs as part of flutter test.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:salpakan_cc105_project/core/models/board_cell.dart';
import 'package:salpakan_cc105_project/core/models/board_coordinate.dart';
import 'package:salpakan_cc105_project/core/models/last_move_summary.dart';
import 'package:salpakan_cc105_project/core/models/match_model.dart';
import 'package:salpakan_cc105_project/core/models/match_side.dart';
import 'package:salpakan_cc105_project/core/models/match_status.dart';
import 'package:salpakan_cc105_project/core/models/move_log_entry.dart';
import 'package:salpakan_cc105_project/core/models/piece_rank.dart';
import 'package:salpakan_cc105_project/core/models/player_view.dart';
import 'package:salpakan_cc105_project/core/models/rps_pick.dart';
import 'package:salpakan_cc105_project/core/services/match_service.dart';
import 'package:salpakan_cc105_project/core/theme/app_theme.dart';
import 'package:salpakan_cc105_project/ui/molecules/rps_pick_grid.dart';
import 'package:salpakan_cc105_project/ui/organisms/active_match_panel.dart';
import 'package:salpakan_cc105_project/ui/organisms/finished_match_panel.dart';
import 'package:salpakan_cc105_project/ui/organisms/move_log_sheet.dart';
import 'package:salpakan_cc105_project/ui/organisms/rps_battle_panel.dart';
import 'package:salpakan_cc105_project/ui/pages/match_page.dart';

/// Builds the match row for one phase.
MatchModel _match({
  MatchStatus status = MatchStatus.rps,
  String? currentTurnId,
  String? winnerId,
  String? winReason,
  int moveCount = 0,
  int rpsRound = 1,
  int rpsAReadyRound = 0,
  int rpsBReadyRound = 0,
  int lastRpsRevealRound = 0,
  RpsPick? lastRpsAPick,
  RpsPick? lastRpsBPick,
}) {
  return MatchModel(
    id: 'm-1',
    matchType: MatchModel.typeRoom,
    playerA: 'user-a',
    playerB: 'user-b',
    status: status,
    currentTurnId: currentTurnId,
    winnerId: winnerId,
    winReason: winReason,
    moveCount: moveCount,
    rpsRound: rpsRound,
    rpsAReadyRound: rpsAReadyRound,
    rpsBReadyRound: rpsBReadyRound,
    lastRpsRevealRound: lastRpsRevealRound,
    lastRpsAPick: lastRpsAPick,
    lastRpsBPick: lastRpsBPick,
  );
}

/// Client that never sends a request, so this test stays offline. Auth token
/// auto-refresh is disabled, otherwise its periodic timer outlives a test.
SupabaseClient _offlineClient() => SupabaseClient(
      'https://example.supabase.co',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );

/// Match service that records `submit-rps` calls instead of using the network.
class _RecordingMatchService extends MatchService {
  _RecordingMatchService() : super(client: _offlineClient());

  /// Every pick handed to `submit-rps`, in call order.
  final List<RpsPick> submittedPicks = <RpsPick>[];

  @override
  Future<void> submitRps({
    required String matchId,
    required RpsPick pick,
  }) async {
    submittedPicks.add(pick);
  }

  @override
  Stream<PlayerView> watchPlayerView({
    required String matchId,
    required String playerId,
  }) => const Stream<PlayerView>.empty();
}

/// Builds a full fog-of-war board with one own piece and one last move.
PlayerView _view() {
  final List<List<BoardCell>> board = <List<BoardCell>>[];
  for (int row = 0; row < BoardCoordinate.boardRows; row += 1) {
    board.add(
      List<BoardCell>.filled(
        BoardCoordinate.boardCols,
        const BoardCell.empty(),
      ),
    );
  }
  board[0][1] = const BoardCell(
    owner: MatchSide.sideA,
    rank: PieceRank.fiveStarGeneral,
    pieceId: 'A-5SG-1',
  );

  return PlayerView(
    matchId: 'm-1',
    playerId: 'user-a',
    boardView: board,
    lastMoveSummary: const LastMoveSummary(
      from: BoardCoordinate(row: 0, col: 0),
      to: BoardCoordinate(row: 0, col: 1),
      outcome: 'MOVED',
      movedBy: 'user-a',
    ),
    capturedEnemyCount: 1,
  );
}

void main() {
  testWidgets('switches phases and opens the move log', (
    WidgetTester tester,
  ) async {
    // 1. A tall surface keeps the board and the panels fully laid out.
    tester.view.physicalSize = const Size(420, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final StreamController<MatchModel> matches =
        StreamController<MatchModel>.broadcast();
    final StreamController<PlayerView> views =
        StreamController<PlayerView>.broadcast();
    addTearDown(matches.close);
    addTearDown(views.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MatchPage(
          matchId: 'm-1',
          viewerId: 'user-a',
          opponentName: 'Kalaban',
          matchStream: matches.stream,
          playerViewStream: views.stream,
          moveLogLoader: () async => const <MoveLogEntry>[
            MoveLogEntry(
              moveNumber: 1,
              playerId: 'user-a',
              from: BoardCoordinate(row: 0, col: 0),
              to: BoardCoordinate(row: 0, col: 1),
              outcome: 'MOVED',
            ),
          ],
        ),
      ),
    );
    await tester.pump();

    // 2. No snapshot yet, so the first-load spinner is on screen.
    expect(find.byKey(MatchPage.loadingKey), findsOneWidget);

    // 3. The server asks for the RPS pick, so that panel takes over.
    matches.add(_match(status: MatchStatus.rps));
    await tester.pump();
    expect(find.byType(RpsBattlePanel), findsOneWidget);
    expect(find.text('Round 1'), findsOneWidget);

    // 4. Play opens: the match row arrives first, then the fog-of-war view.
    matches.add(
      _match(status: MatchStatus.active, currentTurnId: 'user-a', moveCount: 1),
    );
    await tester.pump();
    views.add(_view());
    await tester.pump();

    expect(find.byType(ActiveMatchPanel), findsOneWidget);
    expect(find.byType(RpsBattlePanel), findsNothing);

    // 5. The app bar log button opens the sheet with the fetched moves.
    await tester.tap(find.byKey(MatchPage.logKey));
    await tester.pumpAndSettle();
    expect(find.byType(MoveLogSheet), findsOneWidget);
    expect(find.byKey(MoveLogSheet.entryKey(1)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the finished phase shows the result banner', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(420, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final StreamController<MatchModel> matches =
        StreamController<MatchModel>.broadcast();
    final StreamController<PlayerView> views =
        StreamController<PlayerView>.broadcast();
    addTearDown(matches.close);
    addTearDown(views.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MatchPage(
          matchId: 'm-1',
          viewerId: 'user-a',
          matchStream: matches.stream,
          playerViewStream: views.stream,
        ),
      ),
    );
    await tester.pump();

    // 1. The match row arrives first, then the revealed board.
    matches.add(
      _match(
        status: MatchStatus.finished,
        winnerId: 'user-a',
        winReason: 'FLAG_CAPTURED',
      ),
    );
    await tester.pump();
    views.add(_view());
    await tester.pump();

    // 2. Victory is printed together with the arbiter reason.
    expect(find.byType(FinishedMatchPanel), findsOneWidget);
    expect(find.byKey(FinishedMatchPanel.bannerKey), findsOneWidget);
    expect(find.text('Victory'), findsOneWidget);
    expect(find.text('Flag captured'), findsOneWidget);
  });

  testWidgets('a Round 1 tie keeps Round 2 unlocked and pickable', (
    WidgetTester tester,
  ) async {
    // 1. A tall surface keeps the RPS panel fully laid out.
    tester.view.physicalSize = const Size(420, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final StreamController<MatchModel> matches =
        StreamController<MatchModel>.broadcast();
    final StreamController<PlayerView> views =
        StreamController<PlayerView>.broadcast();
    addTearDown(matches.close);
    addTearDown(views.close);

    final _RecordingMatchService service = _RecordingMatchService();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MatchPage(
          matchId: 'm-1',
          viewerId: 'user-a',
          opponentName: 'Kalaban',
          matchService: service,
          matchStream: matches.stream,
          playerViewStream: views.stream,
        ),
      ),
    );
    await tester.pump();

    // 2. Round 1 tied on Paper, so the server already sits on Round 2 with
    //    both ready rounds still at 1 and the tie kept in the reveal.
    matches.add(
      _match(
        status: MatchStatus.rps,
        rpsRound: 2,
        rpsAReadyRound: 1,
        rpsBReadyRound: 1,
        lastRpsRevealRound: 1,
        lastRpsAPick: RpsPick.paper,
        lastRpsBPick: RpsPick.paper,
      ),
    );
    await tester.pump();

    // 3. Round 2 is unlocked: no padlock and no waiting line for the player.
    expect(find.text('Round 2'), findsOneWidget);
    expect(find.text('Your pick'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsNothing);
    expect(find.textContaining('Waiting for'), findsNothing);

    // 4. The previous reveal is kept as the tie banner while picks stay open.
    expect(find.byKey(RpsBattlePanel.tieKey), findsOneWidget);
    expect(find.text('Round 1: Paper vs Paper \u2014 Tie!'), findsOneWidget);
    expect(find.text('Pick again for Round 2.'), findsOneWidget);

    // 5. A fresh pick can be chosen and submitted for Round 2.
    await tester.tap(find.byKey(RpsPickGrid.keyForPick(RpsPick.rock)));
    await tester.pump();
    await tester.tap(find.byKey(RpsBattlePanel.lockInKey));
    await tester.pump();

    expect(service.submittedPicks, <RpsPick>[RpsPick.rock]);
    expect(find.text('Locked in'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
