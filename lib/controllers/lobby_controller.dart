/// CONTROLLER: LobbyController
/// Owns the single `matches` Realtime stream, the Home grouping and the
/// in-app turn / finish alerts (the Web fallback for FCM).
/// Used by app.dart and HomePage (Milestone 5).
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:material_ui/material_ui.dart' show AppLifecycleListener;

import '../core/logic/error_mapper.dart';
import '../core/logic/lobby_group.dart';
import '../core/logic/lobby_grouping.dart';
import '../core/logic/turn_clock.dart';
import '../core/models/challenge_preview.dart';
import '../core/models/match_model.dart';
import '../core/models/match_status.dart';
import '../core/models/profile.dart';
import '../core/services/match_service.dart';
import 'lobby_alert.dart';

/// Loads the single lobby stream for one player; swapped out in the tests.
typedef MatchesStreamFactory = Stream<List<MatchModel>> Function(String userId);

/// Loads one lobby snapshot; swapped out in the tests.
typedef MatchesLoader = Future<List<MatchModel>> Function(String userId);

/// Resolves opponent profiles in one round trip; swapped out in the tests.
typedef ProfilesLoader = Future<Map<String, Profile>> Function(
  Iterable<String> userIds,
);

/// Loads the open public challenges; swapped out in the tests.
typedef PublicChallengesLoader = Future<List<MatchModel>> Function(
  String? excludeUserId,
);

/// Reads the signed-in player's own profile; swapped out in the tests.
typedef OwnProfileLoader = Future<Profile?> Function(String userId);

/// Holds the grouped lobby, the opponent cache and the alert stream.
class LobbyController extends ChangeNotifier {
  /// Creates the controller; the real service is built on first use only.
  LobbyController({
    MatchService? matchService,
    MatchesStreamFactory? streamFactory,
    MatchesLoader? snapshotLoader,
    ProfilesLoader? profileResolver,
    PublicChallengesLoader? challengeLoader,
    OwnProfileLoader? ownProfileLoader,
    bool watchLifecycle = true,
  }) : _injectedService = matchService,
       _matchesStream = streamFactory,
       _matchesLoader = snapshotLoader,
       _profilesLoader = profileResolver,
       _publicLoader = challengeLoader,
       _ownProfileRowLoader = ownProfileLoader,
       _observeLifecycle = watchLifecycle;

  /// Hard cap from the PRD: five unfinished matches per player.
  static const int maxOpenMatches = LobbyGrouping.maxOpenMatches;

  final MatchService? _injectedService;
  final MatchesStreamFactory? _matchesStream;
  final MatchesLoader? _matchesLoader;
  final ProfilesLoader? _profilesLoader;
  final PublicChallengesLoader? _publicLoader;
  final OwnProfileLoader? _ownProfileRowLoader;
  final bool _observeLifecycle;

  MatchService? _service;
  StreamSubscription<List<MatchModel>>? _matchesSub;
  AppLifecycleListener? _lifecycle;
  final StreamController<LobbyAlert> _alerts =
      StreamController<LobbyAlert>.broadcast();

  String? _viewerId;
  bool _isLoading = false;
  bool _isLoadingProfiles = false;
  bool _isDisposed = false;
  String? _errorMessage;
  List<MatchModel> _matches = const <MatchModel>[];
  List<MatchModel> _publicMatches = const <MatchModel>[];
  Map<LobbyGroup, List<MatchModel>> _grouped = _emptyGroups();
  Map<String, int> _slotIndexes = <String, int>{};
  Map<String, Profile> _profiles = <String, Profile>{};
  Profile? _ownProfile;
  bool _isLoadingOwnProfile = false;
  Map<String, MatchStatus> _previousStatuses = <String, MatchStatus>{};
  Map<String, bool> _previousMyTurn = <String, bool>{};

  /// Supabase match handle, created the first time a read is needed.
  MatchService get _api => _service ??= _injectedService ?? MatchService();

  /// Flutter-side notifications for Web and foreground play.
  Stream<LobbyAlert> get alerts => _alerts.stream;

  /// Profile UUID the lobby is currently grouped for, or null.
  String? get viewerId => _viewerId;

  /// The signed-in player's own profile (wins / losses / draws), or null.
  Profile? get ownProfile => _ownProfile;

  /// True while a full snapshot is still on its way.
  bool get isLoading => _isLoading;

  /// Last friendly lobby failure, or null.
  String? get errorMessage => _errorMessage;

  /// Matches where the player has to move right now.
  List<MatchModel> get yourTurn => _group(LobbyGroup.yourTurn);

  /// Matches that need a decision: setup, RPS, a draw offer or a timeout.
  List<MatchModel> get actionNeeded => _group(LobbyGroup.actionNeeded);

  /// Matches where the other player is on the clock.
  List<MatchModel> get waiting => _group(LobbyGroup.waiting);

  /// Finished and cancelled matches for the History tab.
  List<MatchModel> get history => _group(LobbyGroup.history);

  /// `Active Matches 2 / 5` label for the header pill.
  String get slotLabel => LobbyGrouping.slotLabel(_matches, _viewerId ?? '');

  /// True when all five open slots are used.
  bool get isAtCap => openCount >= maxOpenMatches;

  /// How many of the five open slots are used.
  int get openCount =>
      _viewerId == null ? 0 : LobbyGrouping.openSlotCount(_matches, _viewerId!);

  /// Usernames of every profile the lobby has cached, keyed by id.
  Map<String, String> get playerNames {
    final Map<String, String> names = <String, String>{};
    for (final Profile profile in _profiles.values) {
      names[profile.id] = profile.username;
    }
    return names;
  }

  /// Open public challenges, already turned into sheet-ready previews.
  List<ChallengePreview> get publicChallenges {
    final List<ChallengePreview> previews = <ChallengePreview>[];
    for (int index = 0; index < _publicMatches.length; index += 1) {
      final MatchModel match = _publicMatches[index];
      final String? roomName = match.roomName;
      final String title = roomName != null && roomName.trim().isNotEmpty
          ? roomName.trim()
          : 'Open challenge';
      final Profile? creator = _profiles[match.playerA];
      previews.add(
        ChallengePreview(
          matchId: match.id,
          title: title,
          creatorName: creator == null ? 'A player' : creator.username,
          isOwner: match.playerA == _viewerId,
          slotIndex: index,
        ),
      );
    }
    return previews;
  }

  /// Starts the single Realtime subscription for one signed-in player.
  Future<void> start(String userId) async {
    // 1. Re-starting for the same player is a no-op.
    if (_viewerId == userId && _matchesSub != null) {
      return;
    }
    await stop();

    // 2. A fresh session starts from a clean slate.
    _viewerId = userId;
    _isLoading = true;
    _notify();

    // 3. One Realtime stream feeds the whole Home screen.
    _matchesSub = _openStream(userId)
        .listen(_handleSnapshot, onError: _handleStreamError);

    // 4. Coming back from the background refreshes the snapshot once.
    if (_observeLifecycle) {
      _lifecycle = AppLifecycleListener(onResume: () => unawaited(refresh()));
    }

    // 5. The public tab loads in the background; the lobby is not blocked.
    unawaited(refreshPublicChallenges());
  }

  /// Stops the subscription and clears every cached row.
  Future<void> stop() async {
    await _matchesSub?.cancel();
    _matchesSub = null;
    _lifecycle?.dispose();
    _lifecycle = null;

    _viewerId = null;
    _matches = const <MatchModel>[];
    _publicMatches = const <MatchModel>[];
    _profiles = <String, Profile>{};
    _ownProfile = null;
    _isLoadingOwnProfile = false;
    _grouped = _emptyGroups();
    _slotIndexes = <String, int>{};
    _previousStatuses = <String, MatchStatus>{};
    _previousMyTurn = <String, bool>{};
    _isLoading = false;
    _notify();
  }

  /// Reads the lobby and my own profile once, used on resume and after a match.
  Future<void> refresh() async {
    // 1. Without a signed-in player there is nothing to read.
    final String? viewerId = _viewerId;
    if (viewerId == null) {
      return;
    }

    // 2. The match snapshot comes from the injected seam or the API.
    try {
      final MatchesLoader? loader = _matchesLoader;
      final List<MatchModel> matches = loader != null
          ? await loader(viewerId)
          : await _api.fetchMyMatches(viewerId);
      applyMatches(matches);
      _errorMessage = null;
    } catch (error) {
      // 3. Any failure becomes one clean sentence the banner can show.
      _errorMessage = ErrorMapper.message(error, scope: 'lobby');
    } finally {
      _isLoading = false;
      _notify();
    }

    // 4. Resuming the app or coming back from a match also re-reads my own
    //    counters, because a match may have finished while I was away.
    await refreshOwnProfile();
  }

  /// Loads the open public challenges shown by the Play sheet.
  Future<void> refreshPublicChallenges() async {
    final String? viewerId = _viewerId;
    try {
      final PublicChallengesLoader? loader = _publicLoader;
      final List<MatchModel> matches = loader != null
          ? await loader(viewerId)
          : await _api.fetchOpenPublicMatches(excludeUserId: viewerId);
      _publicMatches = List<MatchModel>.unmodifiable(matches);
      unawaited(_ensureProfiles());
      _notify();
    } catch (error) {
      // 2. A failed public read only costs the sheet its list.
      ErrorMapper.log(error, scope: 'lobby');
    }
  }

  /// Re-reads my own profile so the stats strip is never stale after a finish.
  Future<void> refreshOwnProfile() async {
    // 1. Without a signed-in player there is nothing to read.
    final String? viewerId = _viewerId;
    if (viewerId == null || _isLoadingOwnProfile) {
      return;
    }

    _isLoadingOwnProfile = true;
    try {
      // 2. One row: through the injected seam in the tests, otherwise the API.
      final OwnProfileLoader? loader = _ownProfileRowLoader;
      final Profile? profile = loader != null
          ? await loader(viewerId)
          : await _api.fetchProfile(viewerId);

      // 3. A null row keeps the counters already on screen instead of zeroing.
      if (profile == null || viewerId != _viewerId) {
        return;
      }

      // 4. The new counters reach the stats strip through notifyListeners.
      _ownProfile = profile;
      _notify();
    } catch (error) {
      // 5. The counters on screen simply stay as they were.
      ErrorMapper.log(error, scope: 'lobby');
    } finally {
      _isLoadingOwnProfile = false;
    }
  }

  /// Rebuilds the four sections, the slot indexes and the alerts.
  void applyMatches(List<MatchModel> matches, {DateTime? now}) {
    // 1. Keep the newest snapshot; the stream already orders it.
    _matches = List<MatchModel>.unmodifiable(matches);

    // 2. Group the rows for the signed-in player.
    final String? viewerId = _viewerId;
    if (viewerId == null) {
      _grouped = _emptyGroups();
      _slotIndexes = <String, int>{};
    } else {
      _grouped = LobbyGrouping.group(
        matches: matches,
        userId: viewerId,
        now: now,
      );
      _slotIndexes = LobbyGrouping.slotIndexes(matches, viewerId);
    }

    // 3. A match that just finished already changed my wins / losses / draws on
    //    the backend, so my own profile is re-read right away instead of after
    //    a full page reload.
    if (_hasNewlyFinishedMatch(matches, viewerId)) {
      unawaited(refreshOwnProfile());
    }

    // 4. Turn changes and finishes deserve a floating SnackBar.
    _emitAlerts(matches, viewerId: viewerId);

    // 5. Opponent names are fetched once per new profile id.
    unawaited(_ensureProfiles());
    _isLoading = false;
    _notify();
  }

  /// Slot index (0..4) of one open match, used for the card colours.
  int slotIndexOf(String matchId) => _slotIndexes[matchId] ?? 0;

  /// Title shown on a lobby card: the taunt, or a readable fallback.
  String cardTitle(MatchModel match) {
    // 1. A stored room name always wins, because the player typed it.
    final String? roomName = match.roomName;
    if (roomName != null && roomName.trim().isNotEmpty) {
      return roomName.trim();
    }

    // 2. Open rooms have no opponent yet, so describe the room instead.
    if (match.status == MatchStatus.waitingForOpponent) {
      return match.isRoom ? 'Private room' : 'Public challenge';
    }

    // 3. Otherwise the card talks about the opponent.
    return 'Match vs ${opponentNameFor(match)}';
  }

  /// Username of the other player, or a calm placeholder.
  String opponentNameFor(MatchModel match) {
    // 1. A room with nobody in it yet has no opponent to name.
    final String? viewerId = _viewerId;
    final String? opponentId = viewerId == null
        ? null
        : match.opponentIdFor(viewerId);
    if (opponentId == null) {
      return 'Waiting for opponent';
    }

    // 2. The cache supplies the handle as soon as the profile arrives.
    final Profile? profile = _profiles[opponentId];
    return profile == null || profile.username.isEmpty
        ? 'Opponent'
        : profile.username;
  }

  /// Short status line for a lobby card.
  String statusLabelFor(MatchModel match) {
    final String viewerId = _viewerId ?? '';

    // 1. Finished matches report my own result, never the raw code.
    if (match.status == MatchStatus.finished) {
      if (match.winnerId == null) {
        return 'Draw';
      }
      return match.winnerId == viewerId ? 'Victory' : 'Defeat';
    }

    // 2. Cancelled rooms are simply cancelled.
    if (match.status == MatchStatus.cancelled) {
      return 'Cancelled';
    }

    // 3. Active matches speak about the turn, including a draw offer.
    if (match.status == MatchStatus.active) {
      if (match.hasDrawOfferFor(viewerId)) {
        return 'Draw offered';
      }
      return match.isMyTurn(viewerId) ? 'Your turn' : 'Opponent turn';
    }

    // 4. Every other status uses its own short label.
    return match.status.label;
  }

  /// Clock or length line for a lobby card.
  String clockLabelFor(MatchModel match, {DateTime? now}) {
    // 1. Finished matches report their length instead of a clock.
    if (match.status.isHistory) {
      return match.moveCount == 0
          ? 'No moves played'
          : '${match.moveCount} moves played';
    }

    // 2. Waiting rooms have no turn clock yet.
    if (match.status == MatchStatus.waitingForOpponent) {
      return 'Waiting for a player';
    }

    // 3. Otherwise the 72-hour window is the useful number.
    return TurnClock.formatRemaining(match.turnDeadline, now: now);
  }

  /// Opens the single lobby stream, through the seam when one was injected.
  Stream<List<MatchModel>> _openStream(String userId) {
    final MatchesStreamFactory? factory = _matchesStream;
    if (factory != null) {
      return factory(userId);
    }
    return _api.watchMyMatches(userId);
  }

  /// Applies one Realtime snapshot.
  void _handleSnapshot(List<MatchModel> snapshot) {
    applyMatches(snapshot);
  }

  /// Keeps a stream failure readable instead of crashing the lobby.
  void _handleStreamError(Object error) {
    // 1. The mapper turns a dropped socket into the offline sentence, so the
    //    banner never echoes a host name or a stack trace.
    _errorMessage = ErrorMapper.message(error, scope: 'lobby');
    _notify();
  }

  /// True when one of my matches just turned FINISHED since the last snapshot.
  bool _hasNewlyFinishedMatch(List<MatchModel> matches, String? viewerId) {
    // 1. Without a player id nothing can be attributed to me.
    if (viewerId == null) {
      return false;
    }

    // 2. The very first snapshot is the baseline, never a transition.
    if (_previousStatuses.isEmpty) {
      return false;
    }

    // 3. Only my own matches count, and only when the status actually changed.
    for (final MatchModel match in matches) {
      final bool isMine = match.isParticipant(viewerId);
      final bool isFinished = match.status == MatchStatus.finished;
      final bool wasFinished =
          _previousStatuses[match.id] == MatchStatus.finished;
      if (isMine && isFinished && !wasFinished) {
        return true;
      }
    }
    return false;
  }

  /// Emits the turn and finish alerts for one snapshot.
  void _emitAlerts(List<MatchModel> matches, {required String? viewerId}) {
    // 1. Without a player id nothing can be attributed to me.
    if (viewerId == null) {
      return;
    }

    final Map<String, MatchStatus> nextStatuses = <String, MatchStatus>{};
    final Map<String, bool> nextTurn = <String, bool>{};
    final bool isFirstSnapshot = _previousStatuses.isEmpty;

    for (final MatchModel match in matches) {
      if (!match.isParticipant(viewerId)) {
        continue;
      }

      final MatchStatus? previousStatus = _previousStatuses[match.id];
      final bool wasMyTurn = _previousMyTurn[match.id] ?? false;
      final bool isMyTurn = match.isMyTurn(viewerId);
      nextStatuses[match.id] = match.status;
      nextTurn[match.id] = isMyTurn;

      // 2. The very first snapshot is the starting point, never an alert.
      if (isFirstSnapshot || previousStatus == null) {
        continue;
      }

      // 3. A match that becomes mine to play raises the turn alert.
      if (isMyTurn && !wasMyTurn) {
        _alerts.add(
          LobbyAlert(
            matchId: match.id,
            type: LobbyAlertType.yourTurn,
            message: 'Your turn in ${cardTitle(match)}.',
          ),
        );
        continue;
      }

      // 4. A match that just finished raises the result alert.
      if (match.status == MatchStatus.finished &&
          previousStatus != MatchStatus.finished) {
        _alerts.add(
          LobbyAlert(
            matchId: match.id,
            type: LobbyAlertType.matchFinished,
            message: '${cardTitle(match)} has finished.',
          ),
        );
      }
    }

    _previousStatuses = nextStatuses;
    _previousMyTurn = nextTurn;
  }

  /// Loads the usernames of every opponent and creator we show.
  Future<void> _ensureProfiles() async {
    // 1. Collect every profile id we display but have not cached yet.
    final String? viewerId = _viewerId;
    if (viewerId == null || _isLoadingProfiles) {
      return;
    }

    final Set<String> missing = <String>{};
    final List<MatchModel> rows = <MatchModel>[..._matches, ..._publicMatches];
    for (final MatchModel match in rows) {
      final String? opponentId = match.opponentIdFor(viewerId);
      if (opponentId != null && !_profiles.containsKey(opponentId)) {
        missing.add(opponentId);
      }
      if (!match.isParticipant(viewerId) &&
          !_profiles.containsKey(match.playerA)) {
        missing.add(match.playerA);
      }
    }

    // 2. Nothing new means no request at all.
    if (missing.isEmpty) {
      return;
    }

    _isLoadingProfiles = true;
    try {
      final ProfilesLoader? loader = _profilesLoader;
      final Map<String, Profile> loaded = loader != null
          ? await loader(missing)
          : await _api.fetchProfiles(missing);

      // 3. Merge into the cache so later builds never refetch.
      _profiles = <String, Profile>{..._profiles, ...loaded};
      _notify();
    } catch (error) {
      // 4. A missing name only costs the cache an entry.
      ErrorMapper.log(error, scope: 'lobby');
    } finally {
      _isLoadingProfiles = false;
    }
  }

  /// One of the four sections, never null.
  List<MatchModel> _group(LobbyGroup group) =>
      _grouped[group] ?? const <MatchModel>[];

  /// Builds the four always-present section keys.
  static Map<LobbyGroup, List<MatchModel>> _emptyGroups() =>
      <LobbyGroup, List<MatchModel>>{
        LobbyGroup.yourTurn: <MatchModel>[],
        LobbyGroup.actionNeeded: <MatchModel>[],
        LobbyGroup.waiting: <MatchModel>[],
        LobbyGroup.history: <MatchModel>[],
      };

  /// Notifies listeners unless the controller is already gone.
  void _notify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _matchesSub?.cancel();
    _lifecycle?.dispose();
    _alerts.close();
    super.dispose();
  }
}
