/// SERVICE: MatchService
/// Every Supabase read plus the seven Edge Function calls for a match.
/// Used by LobbyController and MatchPage (Milestone 5) only.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

import '../logic/error_mapper.dart';
import '../models/app_exception.dart';
import '../models/board_coordinate.dart';
import '../models/formation_placement.dart';
import '../models/match_action.dart';
import '../models/match_model.dart';
import '../models/match_status.dart';
import '../models/move_log_entry.dart';
import '../models/player_view.dart';
import '../models/profile.dart';
import '../models/rps_pick.dart';

/// Result of `create-match`: the new id plus the room code when there is one.
typedef CreatedMatch = ({String matchId, String? roomCode});

/// Reads and mutates matches through Supabase and its Edge Functions.
class MatchService {
  MatchService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  /// Explicit column list for `matches` (never `select('*')`).
  static const String matchColumns =
      'id, room_code, room_name, match_type, player_a, player_b, status, '
      'player_a_ready, player_b_ready, rps_round, rps_a_ready_round, '
      'rps_b_ready_round, rps_winner, last_rps_reveal, current_turn_id, '
      'turn_deadline, draw_offered_by, winner_id, win_reason, move_count, '
      'created_at, updated_at';

  /// Explicit column list for `profiles` (`fcm_token` is not selectable).
  static const String profileColumns = 'id, username, wins, losses, draws';

  /// Explicit column list for the on-demand move log.
  static const String moveColumns =
      'move_number, player_id, from_pos, to_pos, outcome, created_at';

  /// Explicit column list for a `player_views` row.
  static const String viewColumns =
      'match_id, player_id, board_view, last_move_summary, captured_own, '
      'captured_enemy_count, updated_at';

  final SupabaseClient _client;

  /// Loads the signed-in player matches once, newest activity first.
  Future<List<MatchModel>> fetchMyMatches(String userId) async {
    try {
      final List<Map<String, dynamic>> rows = await _client
          .from('matches')
          .select(matchColumns)
          .or('player_a.eq.$userId,player_b.eq.$userId')
          .order('updated_at', ascending: false);
      return _mapMatches(rows);
    } on PostgrestException catch (error) {
      throw _fromPostgrest(error, 'MATCHES_FAILED');
    }
  }

  /// The single Realtime stream behind the Home screen, filtered in Dart.
  Stream<List<MatchModel>> watchMyMatches(String userId) {
    // 1. Subscribe once to the table; RLS already hides other players rooms.
    return _client
        .from('matches')
        .stream(primaryKey: <String>['id'])
        .order('updated_at')
        .map((List<Map<String, dynamic>> rows) {
          // 2. Keep only the matches this player is part of (public rooms are
          //    visible to everyone, so the filter has to run in Dart).
          final List<MatchModel> mine = <MatchModel>[];
          for (final Map<String, dynamic> row in rows) {
            final MatchModel match = MatchModel.fromJson(row);
            if (match.isParticipant(userId)) {
              mine.add(match);
            }
          }
          return mine;
        });
  }

  /// Live fog-of-war view for one player in one match.
  Stream<PlayerView> watchPlayerView({
    required String matchId,
    required String playerId,
  }) {
    // 1. Filter server side by match and player (RLS already allows only me).
    return _client
        .from('player_views')
        .stream(primaryKey: <String>['match_id', 'player_id'])
        .eq('match_id', matchId)
        .eq('player_id', playerId)
        .where((List<Map<String, dynamic>> rows) => rows.isNotEmpty)
        .map((List<Map<String, dynamic>> rows) =>
            PlayerView.fromJson(rows.first));
  }

  /// One-off read of a player view, used before the stream warms up.
  Future<PlayerView?> fetchPlayerView({
    required String matchId,
    required String playerId,
  }) async {
    try {
      final Map<String, dynamic>? row = await _client
          .from('player_views')
          .select(viewColumns)
          .eq('match_id', matchId)
          .eq('player_id', playerId)
          .maybeSingle();
      if (row == null) {
        return null;
      }
      return PlayerView.fromJson(row);
    } on PostgrestException catch (error) {
      throw _fromPostgrest(error, 'VIEW_FAILED');
    }
  }

  /// Loads one match by id, or null when it no longer exists.
  Future<MatchModel?> fetchMatch(String matchId) async {
    try {
      final Map<String, dynamic>? row = await _client
          .from('matches')
          .select(matchColumns)
          .eq('id', matchId)
          .maybeSingle();
      if (row == null) {
        return null;
      }
      return MatchModel.fromJson(row);
    } on PostgrestException catch (error) {
      throw _fromPostgrest(error, 'MATCH_FAILED');
    }
  }
  /// Loads one profile by id using the explicit column list.
  Future<Profile?> fetchProfile(String userId) async {
    try {
      final Map<String, dynamic>? row = await _client
          .from('profiles')
          .select(profileColumns)
          .eq('id', userId)
          .maybeSingle();
      if (row == null) {
        return null;
      }
      return Profile.fromJson(row);
    } on PostgrestException catch (error) {
      throw _fromPostgrest(error, 'PROFILE_FAILED');
    }
  }

  /// Loads several profiles at once, keyed by profile id.
  Future<Map<String, Profile>> fetchProfiles(Iterable<String> userIds) async {
    // 1. Nothing to load means an empty map and no request at all.
    final List<String> ids = userIds.toSet().toList();
    if (ids.isEmpty) {
      return <String, Profile>{};
    }

    // 2. One round trip for every id in the list.
    try {
      final List<Map<String, dynamic>> rows = await _client
          .from('profiles')
          .select(profileColumns)
          .inFilter('id', ids);
      final Map<String, Profile> profiles = <String, Profile>{};
      for (final Map<String, dynamic> row in rows) {
        final Profile profile = Profile.fromJson(row);
        profiles[profile.id] = profile;
      }
      return profiles;
    } on PostgrestException catch (error) {
      throw _fromPostgrest(error, 'PROFILES_FAILED');
    }
  }

  /// Open public challenges for the Play sheet, newest first.
  Future<List<MatchModel>> fetchOpenPublicMatches({
    String? excludeUserId,
  }) async {
    try {
      final List<Map<String, dynamic>> rows = await _client
          .from('matches')
          .select(matchColumns)
          .eq('match_type', MatchModel.typePublic)
          .eq('status', MatchStatus.waitingForOpponent.wireValue)
          .order('created_at', ascending: false);

      // 1. Drop my own challenge so I can never join myself.
      final List<MatchModel> open = <MatchModel>[];
      for (final Map<String, dynamic> row in rows) {
        final MatchModel match = MatchModel.fromJson(row);
        if (excludeUserId == null || match.playerA != excludeUserId) {
          open.add(match);
        }
      }
      return open;
    } on PostgrestException catch (error) {
      throw _fromPostgrest(error, 'PUBLIC_MATCHES_FAILED');
    }
  }

  /// On-demand fog-of-war safe move log for one match.
  Future<List<MoveLogEntry>> fetchMoveLog(String matchId) async {
    try {
      final List<Map<String, dynamic>> rows = await _client
          .from('moves')
          .select(moveColumns)
          .eq('match_id', matchId)
          .order('move_number');

      // 1. Convert every row into the immutable log entry model.
      final List<MoveLogEntry> entries = <MoveLogEntry>[];
      for (final Map<String, dynamic> row in rows) {
        entries.add(MoveLogEntry.fromJson(row));
      }
      return entries;
    } on PostgrestException catch (error) {
      throw _fromPostgrest(error, 'MOVE_LOG_FAILED');
    }
  }

  /// `create-match`: opens a private room or a public challenge.
  Future<CreatedMatch> createMatch({
    required String matchType,
    String? roomName,
  }) async {
    // 1. The optional room name is omitted when the player left it blank.
    final Map<String, dynamic> body = <String, dynamic>{
      'matchType': matchType,
    };
    if (roomName != null && roomName.trim().isNotEmpty) {
      body['roomName'] = roomName.trim();
    }

    // 2. The function answers with `{ matchId, roomCode, matchType, status }`.
    final Map<String, dynamic> response = await _invoke('create-match', body);
    return (
      matchId: response['matchId']?.toString() ?? '',
      roomCode: response['roomCode']?.toString(),
    );
  }

  /// `join-match`: claims an open room by code or a public challenge by id.
  Future<void> joinMatch({String? roomCode, String? matchId}) async {
    final Map<String, dynamic> body = <String, dynamic>{};
    if (roomCode != null && roomCode.trim().isNotEmpty) {
      body['roomCode'] = roomCode.trim().toUpperCase();
    }
    if (matchId != null && matchId.isNotEmpty) {
      body['matchId'] = matchId;
    }
    await _invoke('join-match', body);
  }

  /// `submit-setup`: the mirrored placements plus the Round-1 RPS pick.
  Future<void> submitSetup({
    required String matchId,
    required List<FormationPlacement> placements,
    required RpsPick rpsPick,
  }) async {
    // 1. Convert the immutable placements into the JSON body shape.
    final List<Map<String, dynamic>> payload = <Map<String, dynamic>>[];
    for (final FormationPlacement placement in placements) {
      payload.add(placement.toJson());
    }

    // 2. The server validates 21 pieces, rows 0..2 and the uppercase pick.
    await _invoke('submit-setup', <String, dynamic>{
      'matchId': matchId,
      'placements': payload,
      'rpsPick': rpsPick.wireValue,
    });
  }

  /// `submit-rps`: one hidden pick for the current round.
  Future<void> submitRps({
    required String matchId,
    required RpsPick pick,
  }) async {
    await _invoke('submit-rps', <String, dynamic>{
      'matchId': matchId,
      'pick': pick.wireValue,
    });
  }

  /// `choose-first-player`: the RPS winner decides who moves first.
  Future<void> chooseFirstPlayer({
    required String matchId,
    required String firstPlayerId,
  }) async {
    await _invoke('choose-first-player', <String, dynamic>{
      'matchId': matchId,
      'firstPlayerId': firstPlayerId,
    });
  }

  /// `submit-move`: asks the server to resolve one 1-square orthogonal move.
  Future<void> submitMove({
    required String matchId,
    required BoardCoordinate from,
    required BoardCoordinate to,
  }) async {
    await _invoke('submit-move', <String, dynamic>{
      'matchId': matchId,
      'from': from.toJson(),
      'to': to.toJson(),
    });
  }

  /// `match-action`: resign, draw offer / accept / decline, timeout or cancel.
  Future<void> matchAction({
    required String matchId,
    required MatchAction action,
  }) async {
    await _invoke('match-action', <String, dynamic>{
      'matchId': matchId,
      'action': action.wireValue,
    });
  }

  /// Invokes one Edge Function and converts failures into AppException.
  Future<Map<String, dynamic>> _invoke(
    String function,
    Map<String, dynamic> body,
  ) async {
    // 1. Supabase attaches the bearer token and the apikey automatically.
    try {
      final FunctionResponse response =
          await _client.functions.invoke(function, body: body);
      final Object? data = response.data;

      // 2. A map body is returned as-is; anything else becomes an empty map.
      if (data is Map<String, dynamic>) {
        return data;
      }
      return <String, dynamic>{};
    } on FunctionException catch (error) {
      // 3. The function answers `{ error: { code, message, details } }` and the
      //    mapper only passes a whitelisted, user-safe sentence through.
      throw ErrorMapper.fromFunctionPayload(
        error.details,
        statusCode: error.status,
      );
    } catch (error) {
      // 4. An offline call and every other failure use the shared mapper too.
      throw ErrorMapper.toAppException(error, scope: 'match-service');
    }
  }

  /// Maps raw rows into match models.
  List<MatchModel> _mapMatches(List<Map<String, dynamic>> rows) {
    final List<MatchModel> matches = <MatchModel>[];
    for (final Map<String, dynamic> row in rows) {
      matches.add(MatchModel.fromJson(row));
    }
    return matches;
  }

  /// Converts a Postgrest failure into a generic, user-safe AppException.
  AppException _fromPostgrest(PostgrestException error, String fallbackCode) =>
      ErrorMapper.toAppException(
        error,
        scope: 'match-service',
        fallbackCode: fallbackCode,
      );
}
