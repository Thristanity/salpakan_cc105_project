# Salpakan! - Codebase Diagrams for the CC105 Code Review

> **Blueprint:** `docs/CODEBASE_WALKTHROUGH.md`. Every class, widget, method, table and Edge
> Function named below was taken from that walkthrough and spot-checked against the real source.
> No Dart, Kotlin, SQL, XML or TypeScript file was modified to produce this document. Only this
> file was created.

## Reading and importing these diagrams

| Rule | Why it matters |
|---|---|
| One diagram per fence | draw.io imports one Mermaid block at a time |
| Plain ASCII only | no em dashes, curly quotes or emojis; `->` and `--` are used instead |
| Quoted flowchart labels | any label with `(`, `)`, `/` or `:` stays inside `"..."` |
| 4-6 lifelines per sequence | keeps the auto-layout readable on a projector |
| No `box`, `create`, `destroy`, `par` | the draw.io Mermaid importer does not support them |
| Flat `alt` / `else` / `end` only | no nested blocks, so draw.io never mis-pairs an `end` |

**draw.io path:** Arrange > Insert > Advanced > Mermaid, paste one block, press Insert, then
Layout > Reorganise. VS Code renders the same blocks in Markdown preview with a Mermaid
extension installed.

## Diagram map

| # | Diagram | Type | Walkthrough anchor |
|---|---|---|---|
| 1 | Architecture and screen navigation | `flowchart LR` | 1.1, 1.2 |
| 2 | Match lifecycle - all 7 states | `stateDiagram-v2` | 2, Flows 2, 4, 5, 6 |
| 3 | Flow 1 - sign up, sign in, JWT and RLS | `sequenceDiagram` | Flow 1 |
| 4 | Flow 2 - create, join and the 5-match cap | `sequenceDiagram` | Flow 2 |
| 5 | Flow 3 - presets, save/load and randomize | `sequenceDiagram` | Flow 3 |
| 6 | Flow 4 - lock in, RPS ties and choose first | `sequenceDiagram` | Flow 4 |
| 7 | Flow 5 - submit move, fog of war and stats | `sequenceDiagram` | Flow 5 |
| 8 | Flow 6 - resign, draws, timeout and cancel | `sequenceDiagram` | Flow 6 |
| 9 | Flow 7 - Realtime sync and FCM routing | `sequenceDiagram` | Flow 7 |
| 10 | Flow 8 - sign out and token cleanup | `sequenceDiagram` | Flow 8 |

---

## 1. Architecture and Screen Navigation

Dependency direction is `pages -> templates -> organisms -> molecules -> atoms`. Pages,
controllers and services are the only layers that reach the backend.

```mermaid
flowchart LR
  APP["lib/app.dart - SalpakanApp session gate and navigation"]

  subgraph L5["Layer 5 - PAGES - lib/ui/pages"]
    P_SPLASH["SplashPage"]
    P_AUTH["AuthPage"]
    P_HOME["HomePage"]
    P_PRESETS["PresetsPage"]
    P_SETUP["SetupPage"]
    P_MATCH["MatchPage"]
  end

  subgraph L4["Layer 4 - TEMPLATES - lib/ui/templates"]
    T_AUTH["AuthTemplate"]
    T_HOME["HomeTemplate"]
    T_EDITOR["EditorTemplate"]
    T_BOARD["BoardTemplate"]
  end

  subgraph L3["Layer 3 - ORGANISMS - lib/ui/organisms"]
    O_ACCOUNT["AccountSheet"]
    O_ACTIVE["ActiveMatchPanel"]
    O_GRID["BoardGrid"]
    O_CHOOSE["ChooseFirstPanel"]
    O_FINISHED["FinishedMatchPanel"]
    O_EDITOR["FormationEditor"]
    O_LOCKIN["LockInRpsDialog"]
    O_LOG["MoveLogSheet"]
    O_PLAY["PlaySheet"]
    O_RPS["RpsBattlePanel"]
    O_RULES["RulesCheatSheet"]
    O_BOARD["SalpakanBoard"]
    O_WAITING["WaitingRoomDialog"]
  end

  subgraph L2["Layer 2 - MOLECULES - lib/ui/molecules"]
    M_CAPTURED["CapturedCountRow"]
    M_LASTMOVE["LastMoveBanner"]
    M_LOBBYCARD["LobbyMatchCard"]
    M_PILLS["MatchInfoPills"]
    M_STATS["PlayerStatsStrip"]
    M_CHALLENGE["PublicChallengeTile"]
    M_RPSGRID["RpsPickGrid"]
  end

  subgraph L1["Layer 1 - ATOMS - lib/ui/atoms"]
    A_SQUARE["BoardSquare"]
    A_ARROW["MoveArrowPainter"]
    A_INSIGNIA["PieceInsignia"]
    A_PIECE["PieceTile"]
    A_PILL["StatusPill"]
    A_COUNTER["StatCounterBox"]
    A_AVATAR["UserAvatar"]
  end

  subgraph CTRL["CONTROLLERS - lib/controllers - plain ChangeNotifier"]
    C_AUTH["AuthController"]
    C_THEME["ThemeController"]
    C_LOBBY["LobbyController"]
    C_ALERT["LobbyAlert"]
  end

  subgraph SVC["SERVICES - lib/core/services - the only Supabase and Firebase callers"]
    S_AUTH["AuthService"]
    S_MATCH["MatchService"]
    S_PRESET["PresetService"]
    S_PUSH["PushService"]
  end

  subgraph CORE["CORE - pure Dart - zero I/O"]
    CORE_LOGIC["core/logic - MoveTargets, FormationDraft, FormationValidator, BoardOrientation, TurnClock, LobbyGrouping, SlotColors, OutcomeLabels, StarterFormations"]
    CORE_MODELS["core/models - MatchModel, PlayerView, BoardCell, BoardCoordinate, PieceRank, MatchStatus, MatchSide, MatchAction, RpsPick, Profile, SavedFormation, MoveLogEntry, PushEvent, AppException"]
  end

  subgraph BE["BACKEND BOUNDARY - reachable only through a service"]
    EF["Supabase Edge Functions (service_role)"]
    EF_LIST["create-match, join-match, submit-setup, submit-rps, submit-move, match-action, choose-first-player"]
    SHARED["_shared - arbiter.ts, match_state.ts, match_repo.ts, notifications.ts, fcm.ts, supabase.ts"]
    AUTH["Supabase Auth - issues the JWT"]
    DB["Postgres + RLS"]
    TABLES["matches, matches_private, player_views, moves, profiles, saved_formations"]
    SEC["matches_private - RLS enabled, zero client policies, service_role only"]
    RT["Realtime - supabase_realtime publication"]
    FCM["Firebase Cloud Messaging - HTTP v1"]
  end

  APP --> P_SPLASH
  APP --> P_AUTH
  APP --> P_HOME
  APP -->|"push tap or Open action"| P_SETUP
  APP -->|"push tap or Open action"| P_MATCH
  P_HOME -->|"room joined or opponent arrived"| P_SETUP
  P_SETUP -->|"status RPS, CHOOSE_FIRST, ACTIVE, FINISHED"| P_MATCH
  P_HOME -->|"_openPresets()"| P_PRESETS
  P_MATCH -->|"_backToHome()"| P_HOME

  P_AUTH --> T_AUTH
  P_HOME --> T_HOME
  P_MATCH --> T_BOARD
  P_PRESETS --> T_EDITOR
  P_SETUP --> T_EDITOR

  P_HOME --> O_PLAY
  P_HOME --> O_ACCOUNT
  P_HOME --> O_WAITING
  P_PRESETS --> O_EDITOR
  P_SETUP --> O_EDITOR
  P_SETUP --> O_LOCKIN
  P_MATCH --> O_ACTIVE
  P_MATCH --> O_RPS
  P_MATCH --> O_CHOOSE
  P_MATCH --> O_FINISHED
  P_MATCH --> O_LOG
  P_MATCH --> O_RULES

  O_ACTIVE --> O_BOARD
  O_BOARD --> O_GRID

  O_ACTIVE --> M_CAPTURED
  O_ACTIVE --> M_LASTMOVE
  O_ACTIVE --> M_PILLS
  O_PLAY --> M_CHALLENGE
  O_LOCKIN --> M_RPSGRID
  O_RPS --> M_RPSGRID
  P_HOME --> M_LOBBYCARD
  P_HOME --> M_STATS

  M_LOBBYCARD --> A_PILL
  M_LOBBYCARD --> A_AVATAR
  M_PILLS --> A_PILL
  M_STATS --> A_COUNTER
  M_CHALLENGE --> A_AVATAR

  O_ACCOUNT --> A_AVATAR
  O_ACTIVE --> A_PILL
  O_EDITOR --> A_SQUARE
  O_EDITOR --> A_PIECE
  O_LOG --> A_PILL
  O_PLAY --> A_PILL
  O_RPS --> A_PILL
  O_RULES --> A_PIECE
  O_BOARD --> A_SQUARE
  O_BOARD --> A_PIECE
  O_BOARD --> A_ARROW
  A_PIECE --> A_INSIGNIA

  P_AUTH --> C_AUTH
  P_HOME --> C_AUTH
  P_HOME --> C_LOBBY
  P_HOME --> C_THEME
  APP --> C_AUTH
  APP --> C_LOBBY
  APP --> C_THEME

  C_AUTH --> S_AUTH
  C_AUTH --> S_PUSH
  C_LOBBY --> S_MATCH
  C_LOBBY -.->|"alerts stream"| C_ALERT

  P_HOME --> S_MATCH
  P_HOME --> S_PUSH
  P_MATCH --> S_MATCH
  P_SETUP --> S_MATCH
  P_PRESETS --> S_PRESET

  C_LOBBY --> CORE_LOGIC
  S_MATCH --> CORE_MODELS
  S_PRESET --> CORE_MODELS
  O_EDITOR --> CORE_LOGIC

  S_AUTH -->|"auth.signUp, auth.signIn, auth.signOut"| AUTH
  S_MATCH -->|"functions.invoke"| EF
  S_MATCH -->|"PostgREST select and stream"| TABLES
  S_PRESET -->|"PostgREST CRUD"| TABLES
  S_PUSH -->|"profiles.fcm_token update"| TABLES
  FCM -->|"message delivered to the device"| S_PUSH

  AUTH -->|"JWT carries auth.uid()"| DB
  EF --> EF_LIST
  EF --> SHARED
  SHARED -->|"service_role writes bypass RLS"| DB
  SHARED -->|"notifications.ts then fcm.ts"| FCM
  DB --> TABLES
  TABLES -.->|"vault"| SEC
  DB -->|"logical replication"| RT
  RT -->|"row change streams"| S_MATCH
```

**Read it as:** a tap enters `HomePage`, travels through a template slot and an organism, and
leaves the widget tree as a callback. Only a page, a controller or `lib/app.dart` may call a
service, and only the four services reach Supabase or Firebase. `matches_private` is drawn as
a vault because it has no client RLS policy at all.

---

## 2. Match Lifecycle - All 7 States

Every transition names the Edge Function that performs it. The RPS state carries the Round 2+
tie loop; `SETUP` keeps its self-loop while only one player is ready.

```mermaid
stateDiagram-v2
    [*] --> WAITING_FOR_OPPONENT : create-match - ROOM or PUBLIC
    WAITING_FOR_OPPONENT --> SETUP : join-match
    WAITING_FOR_OPPONENT --> CANCELLED : match-action CANCEL - player_a only
    SETUP --> SETUP : submit-setup - one player ready
    SETUP --> CHOOSE_FIRST : submit-setup - RPS winner
    SETUP --> RPS : submit-setup - RPS tie, round becomes 2
    SETUP --> FINISHED : match-action RESIGN
    RPS --> RPS : submit-rps - tie, round + 1
    RPS --> CHOOSE_FIRST : submit-rps - RPS winner
    RPS --> FINISHED : match-action RESIGN
    CHOOSE_FIRST --> ACTIVE : choose-first-player
    CHOOSE_FIRST --> FINISHED : match-action RESIGN
    ACTIVE --> ACTIVE : submit-move - match continues
    ACTIVE --> FINISHED : submit-move win, or match-action RESIGN, ACCEPT_DRAW, CLAIM_TIMEOUT
    FINISHED --> [*]
    CANCELLED --> [*]
```

**Notes for the review**

- `MatchStatus.isOpen` counts `WAITING_FOR_OPPONENT`, `SETUP`, `RPS`, `CHOOSE_FIRST` and
  `ACTIVE`; those same five values are `OPEN_MATCH_STATUSES` in `_shared/match_state.ts` and
  are what the 5-match cap counts.
- `CANCELLED` is reachable only from `WAITING_FOR_OPPONENT`, by `player_a`, through
  `match-action CANCEL`.
- `SETUP`, `RPS`, `CHOOSE_FIRST` and `ACTIVE` can all end in `FINISHED` through `RESIGN`.
- `submit-setup` writes `CHOOSE_FIRST` or `RPS` only when both ready flags are set; otherwise
  the match stays in `SETUP`.

---

## 3. Flow 1 - Sign Up / Sign In, JWT Identity and RLS

Source: `auth_page.dart` -> `auth_controller.dart` -> `auth_service.dart` ->
`001_initial_schema.sql` (`handle_new_user`, `on_auth_user_created`, RLS policies) -> `app.dart`.

```mermaid
sequenceDiagram
    participant Page as AuthPage
    participant Ctrl as AuthController
    participant Svc as AuthService
    participant Auth as Supabase Auth
    participant DB as Postgres
    participant App as SalpakanApp

    Page->>Page: _validate()
    alt Create account mode
        Page->>Ctrl: signUp(email, password, username)
    else Sign in mode
        Page->>Ctrl: signIn(email, password)
    end
    Ctrl->>Ctrl: _isBusy guard
    Ctrl->>Svc: signUp() or signIn()
    Svc->>Auth: auth.signUp or signInWithPassword
    Auth->>DB: insert into auth.users
    DB->>DB: handle_new_user() from on_auth_user_created
    DB-->>Auth: profiles row committed
    Auth-->>Svc: session with JWT
    Svc-->>Ctrl: AuthResponse
    Ctrl->>Ctrl: _applyUser(response.user)
    Ctrl-->>App: notifyListeners()
    App->>App: _buildSessionGate()
    alt currentUser is null
        App-->>Page: AuthPage stays on screen
    else currentUser is set
        App->>App: HomePage and _handleAuthChanged()
        App->>App: _lobby.start() and push.initialize()
    end
    Note over DB,App: Later queries carry the JWT, so auth.uid() drives every RLS policy and the column grants
```

**What to say:** the username travels as auth metadata (`data: {'username': ...}`), not as a
profile write. `handle_new_user()` creates the `profiles` row, and the client can only read
`id, username, wins, losses, draws` and write `username, fcm_token`.

---

## 4. Flow 2 - Create Room, Join Room and Public Challenge (5-Match Cap)

Source: `home_page.dart` -> `play_sheet.dart` -> `match_service.dart` ->
`create-match/index.ts` + `join-match/index.ts` -> `_shared/match_repo.ts`.

```mermaid
sequenceDiagram
    participant Page as HomePage
    participant Sheet as PlaySheet
    participant Svc as MatchService
    participant Create as EF create-match
    participant Join as EF join-match
    participant DB as Postgres

    Page->>Page: _openPlaySheet()
    Page->>Sheet: show PlaySheet
    Sheet-->>Page: onCreateRoom or onJoinByCode or onJoinChallenge
    alt Create and under the cap
        Page->>Svc: createMatch(matchType, roomName)
        Svc->>Create: functions.invoke('create-match')
        Create->>Create: requireUser() and loadProfile()
        Create->>DB: ensureMatchCapacity() via countOpenMatches()
        Create->>DB: insert matches with WAITING_FOR_OPPONENT
        Create->>DB: insert matches_private vault row with rollback
        Create-->>Svc: 201 matchId, roomCode, status
        Svc-->>Page: CreatedMatch
        Page->>Page: _showWaitingRoom()
    else Create and 5 open matches already
        Page->>Svc: createMatch(matchType, roomName)
        Svc->>Create: functions.invoke('create-match')
        Create->>DB: ensureMatchCapacity() via countOpenMatches()
        Create-->>Svc: 409 MATCH_LIMIT_REACHED
        Svc-->>Page: AppException with a readable sentence
    else Join and the claim wins the race
        Page->>Svc: joinMatch(roomCode or matchId)
        Svc->>Join: functions.invoke('join-match')
        Join->>Join: resolveTargetMatch() and self-join check
        Join->>DB: ensureMatchCapacity()
        Join->>DB: updateMatchExpecting player_b and SETUP, guard still WAITING
        Join-->>Svc: matchId and SETUP
        Svc-->>Page: joined match
        Page->>Page: push SetupPage
    else Join and the claim fails or the cap is hit
        Page->>Svc: joinMatch(roomCode or matchId)
        Svc->>Join: functions.invoke('join-match')
        Join->>DB: ensureMatchCapacity()
        Join->>DB: same update, guard player_b null and WAITING_FOR_OPPONENT
        Join-->>Svc: 409 MATCH_UNAVAILABLE
        Svc-->>Page: AppException with a readable sentence
    end
    Note over Create,Join: Both functions count the same five OPEN_MATCH_STATUSES before any write, so a crafted request cannot create a sixth open match
```

**What to say:** the FAB label `5 / 5 Full` comes from `LobbyController.isAtCap` and is only a
hint. The rule itself is `MAX_OPEN_MATCHES = 5` inside `ensureMatchCapacity()`, called by both
Edge Functions before any insert or claim.

---

## 5. Flow 3 - Formation Presets, Custom Save/Load and Randomize

Source: `presets_page.dart` -> `formation_editor.dart` -> `formation_draft.dart` ->
`preset_service.dart` -> `saved_formations` RLS in `001_initial_schema.sql`.

```mermaid
sequenceDiagram
    participant Page as PresetsPage
    participant Editor as FormationEditor
    participant Draft as FormationDraft
    participant Svc as PresetService
    participant DB as saved_formations

    Page->>Svc: fetchPresets()
    Svc->>DB: select rows where user_id = auth.uid()
    DB-->>Svc: rows allowed by the owner-only RLS policy
    Svc-->>Page: List of SavedFormation
    Page->>Editor: build(draft)
    Editor->>Editor: _handleCellTap() places or swaps a piece

    alt Randomize
        Editor->>Draft: randomize(Random)
        Draft->>Draft: shuffle 27 home squares then 21 roster ranks
    else Load a starter or a saved preset
        Editor->>Draft: loadPlacements(placements)
    else Clear
        Editor->>Draft: clear()
    end

    Page->>Page: _save() and FormationValidator.validate(draft)
    alt Draft is invalid
        Page-->>Page: inline error, no network call
    else Valid and a saved preset is loaded
        Page->>Page: _askForName()
        Page->>Svc: updatePreset(presetId, name, placements)
        Svc->>DB: update where id and user_id
        DB-->>Svc: updated row
        Svc-->>Page: SavedFormation
    else Valid and a new preset
        Page->>Page: _askForName()
        Page->>Svc: createPreset(name, placements)
        Svc->>DB: insert user_id, name, placements
        DB-->>Svc: inserted row
        Svc-->>Page: SavedFormation
    end
    Note over DB: Postgres also enforces jsonb_array_length(placements) = 21 and auth.uid() = user_id on every write
```

**What to say:** `randomize()` enumerates the 27 home squares, shuffles them, shuffles a copy of
the 21-entry roster and deals the ranks onto the first 21 squares, so the six holes and the
per-rank counts can never drift. Delete and update filter on `id` and `user_id`, and the policy
would reject anything else anyway.

---

## 6. Flow 4 - Lock In Setup, RPS Ties and Choose First Player

Source: `setup_page.dart` -> `submit-setup` -> `match_page.dart` -> `submit-rps` ->
`choose-first-player` -> `_shared/arbiter.ts` (`resolveRps`, `validateSetup`).

```mermaid
sequenceDiagram
    participant Page as SetupPage
    participant Setup as EF submit-setup
    participant Rps as EF submit-rps
    participant First as EF choose-first-player
    participant DB as Postgres
    participant Match as MatchPage

    Page->>Page: _handleLockIn() and FormationValidator.validate()
    Page->>Page: _side() and draft.toSetupPayload(side)
    Page->>Setup: submitSetup(matchId, placements, rpsPick)
    Setup->>Setup: requireUser() and loadMatchForUser()
    Setup->>Setup: normalizePlacementsForPlayer() and validateSetup()
    Setup->>DB: saveVault(board_state, hidden RPS pick)
    Setup->>DB: updateMatchExpecting(player ready, status SETUP)
    alt Both ready and the picks differ
        Setup->>DB: status CHOOSE_FIRST and rps_winner
        Setup-->>Page: status CHOOSE_FIRST
    else Both ready and the picks tie
        Setup->>DB: status RPS and rps_round 2
        Setup-->>Page: status RPS
    else Only one player is ready
        Setup-->>Page: status SETUP and setupLockedNotification
        Page->>Page: waitingBannerKey stays visible
    end
    Note over Page,Match: A status of RPS or CHOOSE_FIRST makes _handleMatch() call _openMatchPage() with pushReplacement
    Match->>Match: _buildRps(match, side) and _lockPick(round, pick)
    Match->>Rps: submitRps(matchId, pick)
    Rps->>Rps: status must be RPS and round 2 or higher
    Rps->>DB: saveVault(hidden pick) and mark rps_x_ready_round
    alt The round is a tie
        Rps->>DB: rps_round = round + 1
        Rps-->>Match: still RPS, pick again
    else The round has a winner
        Rps->>DB: status CHOOSE_FIRST and rps_winner
        Rps-->>Match: status CHOOSE_FIRST
    end
    Match->>Match: _buildChooseFirst() and _chooseFirst(firstPlayerId)
    Match->>First: chooseFirstPlayer(matchId, firstPlayerId)
    First->>First: only CHOOSE_FIRST and only rps_winner may call
    First->>DB: upsertViews(buildPlayerView A and B, ACTIVE)
    First->>DB: status ACTIVE, current_turn_id, turn_deadline
    First-->>Match: status ACTIVE and turn deadline
    Note over Match,DB: StreamBuilder sees ACTIVE and routes to _buildActive()
```

**What to say:** `toSetupPayload()` mirrors rows for Player B (`rows - 1 - row`) because the
server stores absolute rows and `normalizePlacementsForPlayer()` adds the seat offset (+5 for
B). Round 1 of RPS rides along with `submit-setup`; only Round 2+ uses `submit-rps`, and a tie
increments `rps_round` instead of returning to `SETUP`.

---

## 7. Flow 5 - Submit Move, Fog of War and Auto-Refreshing Stats

Source: `salpakan_board.dart` -> `match_page.dart` -> `match_service.dart` ->
`submit-move/index.ts` -> `_shared/arbiter.ts` -> `player_views` -> Realtime ->
`lobby_controller.dart`.

```mermaid
sequenceDiagram
    participant Board as SalpakanBoard
    participant Page as MatchPage
    participant Svc as MatchService
    participant Move as EF submit-move
    participant Arb as arbiter.ts
    participant DB as Postgres

    Board->>Board: _handleTap()
    Board->>Board: _select() and MoveTargets.candidateTargets()
    Note over Board: Highlight only. MoveTargets never resolves a challenge.
    Board->>Page: onMove(from, to) in stored coordinates
    Page->>Svc: submitMove(matchId, from, to)
    Svc->>Move: functions.invoke('submit-move')
    Move->>Move: requireUser() and loadMatchForUser()
    alt Match is not ACTIVE
        Move-->>Svc: 409 INVALID_STATUS
    else Not the caller's turn
        Move-->>Svc: 403 NOT_YOUR_TURN
    else Illegal move
        Move->>Arb: applyMove() on the vault state
        Arb-->>Move: invalid with a moveError
        Move-->>Svc: 422 INVALID_MOVE
    else Legal move
        Move->>Arb: applyMove() on the vault state
        Arb->>Arb: isValidMove() then resolveChallenge()
        Arb-->>Move: next state and MoveRecord outcome
        Move->>DB: saveVault(board_state)
        Move->>DB: updateMatchExpecting turn or FINISHED
        Move->>DB: insertMove(from_pos, to_pos, outcome)
        Move->>DB: upsertViews(buildPlayerView A and B)
        Move-->>Svc: moveNumber, outcome, status
    end
    DB-->>Svc: Realtime player_views row, rank UNKNOWN on enemy cells
    Svc-->>Page: watchPlayerView() emits the new PlayerView
    Page->>Page: _buildActive() repaints board, arrow and counters
    Note over Page,DB: A FINISHED move stores revealed views, then LobbyController.applyMatches() calls refreshOwnProfile() and fetchProfile()
```

**What to say:** the green squares are a UX hint from `MoveTargets.candidateTargets()`; the
authority is `applyMove()` in `arbiter.ts`, which re-checks turn ownership and geometry before
`resolveChallenge()`. Each `player_views` row is built through `sanitizeBoard()`, so enemy
ranks stay `"UNKNOWN"` until the status is `FINISHED`.

---

## 8. Flow 6 - In-Match Actions (Resign, Draws, 72h Timeout, Cancel)

Source: `active_match_panel.dart` -> `match_page.dart` -> `match_service.dart` ->
`match-action/index.ts` -> `_shared/arbiter.ts` (`checkTimeout`) and `_shared/match_repo.ts`.

```mermaid
sequenceDiagram
    participant Panel as ActiveMatchPanel
    participant Page as MatchPage
    participant Svc as MatchService
    participant Act as EF match-action
    participant DB as Postgres

    Panel-->>Page: onOfferDraw or onAcceptDraw or onDeclineDraw or onResign or onClaimTimeout
    Note over Page: resign, claim timeout and cancel ask _confirm() first, because MatchAction.needsConfirmation is true
    Page->>Page: _action(action)
    Page->>Svc: matchAction(matchId, action)
    Svc->>Act: functions.invoke('match-action')
    Act->>Act: requireUser() and loadMatchForUser()
    alt RESIGN
        Act->>DB: FINISHED, winner is the opponent, win_reason RESIGN
    else OFFER_DRAW
        Act->>DB: draw_offered_by = caller when it is still null
        Act-->>Svc: 409 DRAW_ALREADY_OFFERED when an offer exists
    else ACCEPT_DRAW
        Act->>DB: FINISHED, winner_id null, win_reason AGREEMENT
    else DECLINE_DRAW
        Act->>DB: draw_offered_by = null and play continues
    else CLAIM_TIMEOUT and the deadline has passed
        Act->>DB: FINISHED, winner is the opponent, win_reason TIMEOUT
    else CLAIM_TIMEOUT and the clock is still running
        Act-->>Svc: 409 CLOCK_NOT_EXPIRED
    else CANCEL
        Act->>DB: CANCELLED, player_a only, WAITING_FOR_OPPONENT only
    end
    alt Match reached FINISHED
        Act->>DB: record_match_stats and revealed player_views
        Act-->>Svc: matchFinishedNotification for both players
    else Play continues
        Act-->>Svc: status ACTIVE
    end
    Note over Act,DB: completeMatch() runs applyMatchStats(), buildRevealedView() and matchFinishedNotification()
```

**What to say:** the client never sends a winner. `match-action` authorizes the caller, picks
one branch, and writes `winner_id` / `win_reason` itself. `checkTimeout()` compares the server
clock with `matches.turn_deadline`, and `CANCEL` reuses the same command from the waiting room.

---

## 9. Flow 7 - Live Realtime Sync and Android FCM Push Routing

Source: `match_service.dart` (`watchMyMatches`, `watchPlayerView`) -> `lobby_controller.dart` ->
`app.dart` -> `_shared/match_repo.ts` (`notifyUsers`, `loadFcmToken`) -> `_shared/fcm.ts` ->
`push_service.dart` -> `MainActivity.kt`.

```mermaid
sequenceDiagram
    participant Page as MatchPage and HomePage
    participant Svc as MatchService
    participant Lobby as LobbyController
    participant RT as Supabase Realtime
    participant Repo as match_repo.notifyUsers
    participant Push as PushService

    RT-->>Svc: matches row change
    Svc->>Svc: watchMyMatches() filters own matches
    Svc-->>Page: StreamBuilder rebuilds the lobby
    Svc-->>Lobby: applyMatches(rows)
    Lobby->>Lobby: _emitAlerts() and _ensureProfiles()
    Lobby-->>Page: LobbyAlert becomes a SnackBar with Open

    RT-->>Svc: player_views row change for this player
    Svc-->>Page: watchPlayerView() repaints the board and move log

    Repo->>Repo: notifyUsers() then loadFcmToken()
    alt fcm_token is missing or the push fails
        Repo->>Repo: log and swallow, the match write is already committed
    else fcm_token is present
        Repo-->>Push: fcm.ts sendFcmNotification() over HTTP v1
    end

    alt App is in the foreground
        Push-->>Page: foregroundEvents becomes a SnackBar
    else App is backgrounded or killed and the user taps
        Push-->>Page: tapEvents or getInitialMessage()
        Page->>Page: pushOpensSetup() chooses SetupPage or MatchPage
    end
    Note over Push: MainActivity.kt creates the IMPORTANCE_HIGH channel salpakan_matches and AndroidManifest.xml makes it the default
```

**What to say:** Realtime fixes the open screen, FCM fixes the closed one. `loadFcmToken()`
inside `notifyUsers()` is the only reader of `profiles.fcm_token`, `sendFcmNotification()`
returns a `PushResult` instead of throwing, and a dead token is nulled on the profile instead
of failing the move.

---

## 10. Flow 8 - Sign Out and fcm_token Cleanup

Source: `account_sheet.dart` -> `home_page.dart` -> `auth_controller.dart` ->
`push_service.dart` -> `auth_service.dart` -> `app.dart`.

```mermaid
sequenceDiagram
    participant Sheet as AccountSheet
    participant Ctrl as AuthController
    participant Push as PushService
    participant Auth as AuthService
    participant Supa as Supabase Auth
    participant App as SalpakanApp

    Sheet-->>Ctrl: onSignOut
    Note over Sheet,Ctrl: HomePage pops the sheet first, then calls signOut()
    Ctrl->>Ctrl: _isBusy guard
    Ctrl->>Push: clearToken()
    Push->>Push: FirebaseMessaging unregister()
    Push->>Push: _clearRemoteToken() writes profiles.fcm_token = null
    Note over Push: Works only while the JWT is still valid. The race gives up after 2 seconds.
    Ctrl->>Auth: signOut()
    Auth->>Supa: auth.signOut() with a 5 second timeout
    Supa-->>Auth: session cleared, or a TimeoutException returns quietly
    Auth-->>Ctrl: done
    Ctrl->>Ctrl: _applyUser(null) in finally
    Ctrl-->>App: notifyListeners()
    App->>App: _handleAuthChanged() then _lobby.stop()
    App->>App: _buildSessionGate() renders AuthPage
```

**What to say:** the order is the whole point. `profiles.fcm_token = null` is a client write
guarded by `auth.uid() = id`, so it only works while the session is alive. That is why
`clearToken()` runs before `auth.signOut()`; if the network is down, the 2-second and
5-second timeouts still let the controller clear the local session in `finally`.

---

## Cross-checks and scope

| Claim in this document | Where it was confirmed |
|---|---|
| 7 statuses and their names | `lib/core/models/match_status.dart` |
| 6 `match-action` commands and `needsConfirmation` | `lib/core/models/match_action.dart` |
| 5 push types and channel `salpakan_matches` | `supabase/functions/_shared/notifications.ts` |
| 5 open statuses and `TURN_HOURS = 72` | `supabase/functions/_shared/match_state.ts` |
| `create-match` writes `WAITING_FOR_OPPONENT` | `supabase/functions/create-match/index.ts` |
| `join-match` claims with `player_b null` and `WAITING_FOR_OPPONENT` | `supabase/functions/join-match/index.ts` |
| `submit-setup` writes `CHOOSE_FIRST` or `RPS` round 2 | `supabase/functions/submit-setup/index.ts` |
| `submit-rps` requires `RPS` and `rps_round >= 2` | `supabase/functions/submit-rps/index.ts` |
| `choose-first-player` requires `CHOOSE_FIRST` and `rps_winner` | `supabase/functions/choose-first-player/index.ts` |
| `submit-move` writes vault, match, move, then views | `supabase/functions/submit-move/index.ts` |
| `match-action CANCEL` writes `CANCELLED` | `supabase/functions/match-action/index.ts` |
| Session gate and push tap routing | `lib/app.dart` |
| Cross-layer imports used as arrows | `lib/ui/pages`, `lib/ui/organisms`, `lib/ui/molecules` import blocks |

- **Scope:** this task created `docs/DIAGRAMS.md` only. No Dart, Kotlin, SQL, XML or TypeScript
  file was edited, so `flutter analyze`, `flutter test` and `deno check` were not required.
- **ASCII and structure:** every Mermaid block uses plain ASCII, every flowchart node label is
  double quoted, each sequence diagram has 5 or 6 lifelines, and `alt` / `else` / `end` blocks
  are flat (no nested `par`, `box`, `create` or `destroy`).
- **Line-number drift:** the walkthrough notes that line numbers move. These diagrams name
  classes, methods and Edge Functions instead of line numbers, so they stay valid after edits.

