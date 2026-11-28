# Salpakan! — Complete "Click-to-Action" Codebase Walkthrough

> **CC105 live code review study guide** for the Flutter + Supabase project
> `salpakan_cc105_project`. Every path, class, method and line number below was read from this
> repository before this file was written; nothing here is aspirational. Where a feature does not
> exist (for example a manual card-colour picker) the guide says so instead of inventing one.
>
> **How to rehearse:** open the flow you were asked about in section 2, put the step-1 file on
> screen, press `Ctrl+Shift+O` in VS Code for its outline, then read the numbered trace out loud
> while you scroll. Line numbers are approximate and will drift after edits.

## Contents

| # | Section | Use it for |
|---|---|---|
| 1 | 60-second architecture map | the whiteboard opener |
| 2 | Eight end-to-end click-to-action walkthroughs | the main event |
| 3 | Local and UI quality-of-life features | "what else can the user click?" |
| 4 | Quick lookup table | "where is rule X enforced?" |
| 5 | Flows and files | last-minute revision card |

---

# 1. 60-Second Architecture Map (The Cheat Sheet)

## 1.1 Atomic Design layering: who is allowed to call whom

**Say this first, in one breath:**

> "A tap never talks to the database. It walks down one layer at a time until a **page** or a
> **controller** hands the intent to a **service**. The service calls a Supabase **Edge Function**,
> and only that function — running as `service_role` with the secret key — is allowed to change a
> match. Realtime then pushes the new truth back to the phone."

**The five UI folders, with every real file in them:**

| Layer | Folder | Files (complete list) | May import |
|---|---|---|---|
| 1. Atoms | `lib/ui/atoms/` | `board_square.dart`, `move_arrow_painter.dart`, `piece_insignia.dart`, `piece_tile.dart`, `status_pill.dart`, `stat_counter_box.dart`, `user_avatar.dart` | `material_ui`, `core/models`, `core/theme` |
| 2. Molecules | `lib/ui/molecules/` | `captured_count_row.dart`, `last_move_banner.dart`, `lobby_match_card.dart`, `match_info_pills.dart`, `player_stats_strip.dart`, `public_challenge_tile.dart`, `rps_pick_grid.dart` | atoms + models/logic |
| 3. Organisms | `lib/ui/organisms/` | `account_sheet.dart`, `active_match_panel.dart`, `board_grid.dart`, `choose_first_panel.dart`, `finished_match_panel.dart`, `formation_editor.dart`, `lock_in_rps_dialog.dart`, `move_log_sheet.dart`, `play_sheet.dart`, `rps_battle_panel.dart`, `rules_cheat_sheet.dart`, `salpakan_board.dart`, `waiting_room_dialog.dart` | molecules + atoms + models/logic |
| 4. Templates | `lib/ui/templates/` | `auth_template.dart`, `board_template.dart`, `editor_template.dart`, `home_template.dart` | `material_ui` + theme only (named slots) |
| 5. Pages | `lib/ui/pages/` | `auth_page.dart`, `home_page.dart`, `match_page.dart`, `presets_page.dart`, `setup_page.dart`, `splash_page.dart` | **the only UI layer allowed to import `core/services/`** |

**Non-UI layers that pages and controllers are allowed to use:**

| Layer | Folder | Files | Job |
|---|---|---|---|
| Controllers | `lib/controllers/` | `auth_controller.dart`, `theme_controller.dart`, `lobby_controller.dart`, `lobby_alert.dart` | plain `ChangeNotifier` state (no Riverpod, Bloc or go_router) |
| Services | `lib/core/services/` | `auth_service.dart`, `match_service.dart`, `preset_service.dart`, `push_service.dart` | the only files that touch Supabase Auth/PostgREST/Functions or Firebase |
| Logic | `lib/core/logic/` | `formation_draft.dart`, `formation_validator.dart`, `move_targets.dart`, `board_orientation.dart`, `slot_colors.dart`, `slot_palette.dart`, `starter_formations.dart`, `turn_clock.dart`, `lobby_grouping.dart`, `lobby_group.dart`, `outcome_labels.dart` | pure, unit-tested functions |
| Models | `lib/core/models/` | `match_model.dart`, `player_view.dart`, `board_cell.dart`, `board_coordinate.dart`, `piece_rank.dart`, `match_status.dart`, `match_side.dart`, `match_action.dart`, `rps_pick.dart`, `profile.dart`, `saved_formation.dart`, `move_log_entry.dart`, `push_event.dart`, `app_exception.dart` | JSON to Dart, zero I/O |

**Dependency direction (memorise this arrow):**

```text
lib/ui/pages/       only pages (+ lib/app.dart) import lib/core/services/
      |  plain values go DOWN, callbacks go UP
lib/ui/templates/   layout shells: appBar / infoSlot / boardSlot / bottomSlot
      |
lib/ui/organisms/   complete interactive sections (board, sheets, dialogs)
      |
lib/ui/molecules/   2-4 atoms doing one visual job
      |
lib/ui/atoms/       indivisible widgets (PieceTile, StatusPill, insignia painter)
```

**Three pieces of evidence that the lower layers really are dumb:**

1. `lib/ui/organisms/salpakan_board.dart` (imports at lines 7-20) pulls in only `core/logic`,
   `core/models`, `core/theme` and three atoms, plus `board_grid.dart`. No service, no controller.
   The tap leaves the widget through the `onMove` callback declared at line 62 and invoked at line
   184.
2. `lib/ui/organisms/active_match_panel.dart` is a `StatelessWidget` that receives `board`,
   `isMyTurn`, `onMove`, `onOfferDraw`, `onResign` and `onClaimTimeout` (constructor, lines 21-44).
   It decides layout, never legality or permissions.
3. `lib/ui/templates/board_template.dart` (`build()` at line 39) arranges five named slots only:
   no `StreamBuilder`, no `SupabaseClient`, no grouping logic.

**The one deliberate exception:** `lib/app.dart` (field at line 93, `initState` at line 106) builds
one `MatchService` for the whole shell, because a `MatchPage` opened from a push notification has no
`HomePage` to create one. Phrase it as: "the shell owns the plumbing so a notification-opened match
still has a live stream."

## 1.2 Software Arbiter security model (the part that is actually graded)

### The three storage tiers

| Table | Who can read it | What it holds | Why |
|---|---|---|---|
| `matches` | `authenticated`, one RLS policy (own matches + open public challenges) | status, players, RPS ready rounds, `last_rps_reveal`, turn id, deadline, winner, win reason, move count | the public matchmaking row both lobby screens stream |
| `matches_private` | **nobody on the client** (RLS on, **zero** policies, zero grants) | true `board_state` with real ranks, hidden `rps_a_pick` / `rps_b_pick`, `pending_flag_win_player`, `complete_moves_no_challenge`, `perpetual_tracker` | this is the vault; leaking it ends the game |
| `player_views` | `authenticated`, only the row where `player_id = auth.uid()` | the per-player fog-of-war board (`UNKNOWN` enemy ranks), `last_move_summary`, `captured_own`, `captured_enemy_count` | exactly what the phone paints, already sanitised server-side |

### Why Flutter only *highlights* legal squares

`lib/core/logic/move_targets.dart` -> `MoveTargets.candidateTargets()` (line 48) returns the four
orthogonal neighbours that are on-board and not occupied by your own piece. The file header states
it plainly (lines 1-3): it "never resolves a challenge". It is a UX hint. The move is validated and
applied by `supabase/functions/_shared/arbiter.ts` -> `applyMove()` (line 755), which re-checks turn
ownership (`NOT_YOUR_TURN`, lines 766-771), geometry (`isValidMove()`, line 439) and only then calls
`resolveChallenge()` (line 369). Delete the Flutter highlight and the game still works; delete
`arbiter.ts` and nothing works.

### Why `matches_private` has zero client RLS policies

`supabase/migrations/001_initial_schema.sql`:

- the table comment says it out loud (lines 121-125);
- `revoke all on table public.matches_private from anon, authenticated;` (line 213);
- RLS is *enabled* on it (line 235), but the policy list at lines 240-296 stops before it and line
  298 reads: "matches_private intentionally has ZERO policies (service role only)".

A table with RLS enabled and no policy denies every client row, `SELECT` included. Only the
`service_role` key bypasses RLS, and that key exists solely inside the Edge Function runtime.

### Why the Edge Functions run as `service_role`

1. `supabase/functions/_shared/supabase.ts` -> `createServiceClient()` (line 22) reads
   `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` from the Edge Runtime (lines 24-25) and builds a
   client with `persistSession: false` (lines 37-43). The key never reaches the APK or
   `dart_defines.json`.
2. The *caller* is still authenticated: `requireUser()` (line 50) parses
   `Authorization: Bearer <jwt>` (lines 55-57) and calls Supabase Auth `getUser(token)` (line 64),
   so `auth.uid()` is known before a single row is written.
3. Every table the functions touch holds an **explicit** grant: `001_initial_schema.sql` lines
   216-228 (`grant ... to service_role` on `profiles`, `saved_formations`, `matches`,
   `matches_private`, `player_views`, `moves`, plus the `moves_id_seq` sequence), repeated
   idempotently in `supabase/migrations/002_service_role_grants.sql` lines 16-22 and line 28.
   `002` exists because `service_role` initially held only `REFERENCES`, so `create-match` failed at
   runtime with "permission denied for table profiles" (see that file's header).
4. The stats helper is not client-callable at all: `record_match_stats(...)` is `security definer`
   (lines 315-330), and lines 333-336 revoke it from `public, anon, authenticated` while granting
   `execute` to `service_role`.

### How `player_views` keeps enemy ranks as `UNKNOWN` until `FINISHED`

1. `arbiter.ts` -> `sanitizeBoard(board, viewer, status)` (line 1035). Line 1040 computes
   `revealAll = status === "FINISHED"`. A cell you own - or every cell once the match is finished -
   returns `{ owner, rank, pieceId }` (lines 1048-1053); an enemy cell returns
   `{ owner, rank: "UNKNOWN", pieceId: null }` (lines 1056-1060).
2. `match_state.ts` -> `buildPlayerView()` (line 705) is the **only** caller that masks, and it
   writes the result into `player_views.board_view` (line 720).
3. `match_state.ts` -> `buildRevealedView()` (line 732) calls
   `sanitizeBoard(board, viewer, "FINISHED")` (line 748), so the reveal is a rewrite of the same row
   the phone already streams.
4. On the client, `lib/core/models/board_cell.dart` -> `BoardCell.fromJson()` (line 29) turns
   `"UNKNOWN"` into `rank == null`, and `lib/ui/organisms/salpakan_board.dart` (lines 133-139) paints
   `PieceTile.hidden()` when the rank is null. Nothing in Flutter can turn `UNKNOWN` back into a rank.
5. `moves` stores only `from_pos`, `to_pos` and a generic `outcome` in
   `('MOVED','ATTACKER_WINS','DEFENDER_WINS','SPLIT')` (`001`, lines 153-165), so the move log cannot
   leak a rank either.

### The 15-second verbal summary

> "Client is read-only on `matches`, `player_views` and `moves`, and write-only on its own
> `saved_formations` plus its own `profiles.username` / `profiles.fcm_token`. Every game mutation is
> one of seven Edge Functions: they authenticate the caller's JWT, decide with the pure
> `arbiter.ts`, and only then write with `service_role`. The true board never leaves
> `matches_private`, and the phone only ever sees a sanitised `player_views` row."

---

# 2. Complete End-to-End "Click-to-Action" Walkthroughs (All 8 Flows)

Every flow uses the same four blocks, so you can answer in whatever order the professor asks:

1. **Professor Question** - what they will actually say.
2. **2-Line ASCII Call Chain** - the one-glance path.
3. **Step-by-Step Code Trace** - open these files in this order; every step names the class, the
   method and the approximate line.
4. **Likely Professor Follow-Up** - one or two short Q&As about trust, identity or edge cases.

> Demo rule: never say "it is checked in the UI". Everything that matters is checked again inside an
> Edge Function (`arbiter.ts`) or by an RLS policy.

## Flow 1 - Sign Up / Sign In, JWT Identity & RLS Enforcement

**Professor Question:** "I tap Create account. Walk me from that button to a row in Postgres, then
prove to me this app cannot read another player's data."

**2-Line ASCII Call Chain**

```text
AuthPage._submit -> AuthController.signUp -> AuthService.signUp(data:{username}) -> Supabase Auth
   JWT in the session -> auth.uid() inside every RLS policy -> SalpakanApp swaps AuthPage/HomePage
```

**Step-by-Step Code Trace**

1. `lib/ui/pages/auth_page.dart` -> `AuthPage` (line 12), `_AuthPageState._submit()` (line 204).
   `_validate()` (line 229) trims the email, requires an `@`, at least 6 password characters and the
   `^[A-Za-z0-9_]{3,20}$` username regex (line 44). Nothing leaves the device until it returns true
   (line 206). Create-account mode calls `controller.signUp(...)` (lines 214-219); sign-in mode calls
   `signIn(...)` (lines 220-224).
2. `lib/controllers/auth_controller.dart` -> `AuthController.signUp()` (line 155). The `_isBusy`
   guard (line 161) makes a double tap a no-op, `_auth.signUp(...)` (line 181) goes through the
   service only, and `_applyUser(response.user)` (line 186) stores `id`, `email` and
   `userMetadata['username']` (lines 248-256). `signIn()` is the mirror image at line 115.
3. `lib/core/services/auth_service.dart` -> `AuthService.signUp()` (line 54):
   `_client.auth.signUp(email:, password:, data: {'username': cleanUsername})` (lines 65-69). The
   username travels as **auth metadata**, not as a profile write. `AuthException` becomes
   `AppException.auth(...)` (lines 70-72) so the UI shows a sentence, not a stack trace.
4. Postgres: `supabase/migrations/001_initial_schema.sql` -> `public.handle_new_user()` (line 27),
   fired by trigger `on_auth_user_created` (lines 66-70). It reads
   `new.raw_user_meta_data ->> 'username'` (line 40), strips illegal characters (line 41), falls back
   to `player` and truncates to 20 (lines 44-47), adds a deterministic 4-char `md5` suffix on a
   collision (lines 50-55), and ends with `insert ... on conflict (id) do nothing` (lines 58-60) so a
   retried signup is harmless. It is `security definer` with `search_path = public` (lines 30-31).
5. Column-level grants - `001` lines 196-198: `revoke all`, then
   `grant select (id, username, wins, losses, draws)` plus `grant update (username, fcm_token)`.
   `fcm_token` is writable but **never selectable**; that is why
   `lib/core/services/match_service.dart:36` (`profileColumns`) lists exactly those five columns.
6. RLS with `auth.uid()` - `001` lines 240-249 (profiles: read all, update only your row),
   272-279 (matches: own matches or `match_type='PUBLIC' AND status='WAITING_FOR_OPPONENT'`),
   281-284 (`player_views`: only `player_id = auth.uid()`), 286-296 (`moves`: `exists` on your
   match), and `matches_private` with no policy at all (line 298).
7. Back on the phone: `lib/app.dart` -> `_SalpakanAppState._buildSessionGate()` (line 167) rebuilds on
   every `AuthController` notify. `_auth.currentUser == null` shows `AuthPage` (line 176), otherwise
   `HomePage` (lines 178-185). `_handleAuthChanged()` (line 191) then starts the lobby stream and the
   device token (lines 202-206).

**Likely Professor Follow-Up**

- **Q: Where is the JWT?** A: Supabase stores and refreshes it; `AuthService.authStateChanges`
  (line 32) feeds `AuthController.restoreSession()` (line 92, subscribed at line 100), and the SDK
  attaches `Authorization: Bearer <jwt>` to every PostgREST and `functions.invoke` call - which is
  exactly what `requireUser()` reads (`supabase.ts:55-70`).
- **Q: So a client could just `update profiles set wins = 99`?** A: No. Only `(username, fcm_token)`
  are granted (`001:198`), so Postgres rejects any other column, and the policy additionally
  requires `auth.uid() = id` (`001:245-249`).

---

## Flow 2 - Creating a Room, Joining a Room, or Posting a Public Challenge (5-Match Cap)

**Professor Question:** "Tap Play Now and create a room. Where is the five-match cap enforced - in
the UI or on the server?"

**2-Line ASCII Call Chain**

```text
HomePage FAB -> PlaySheet -> MatchService.createMatch/joinMatch -> functions.invoke('create-match')
   JWT -> ensureMatchCapacity -> matches insert -> matches_private insert -> WaitingRoomDialog
```

**Step-by-Step Code Trace**

1. `lib/ui/pages/home_page.dart` -> `_buildPlayButton()` (line 421). The FAB is disabled and renamed
   `5 / 5 Full` when `widget.lobbyController.isAtCap` (lines 422-433) - a hint, not the rule.
2. `_openPlaySheet()` (line 560) refreshes the public list first (line 567) so the Public tab is
   never stale, then opens the sheet (line 578).
3. `lib/ui/organisms/play_sheet.dart` -> `PlaySheet` (line 14) with two tabs (lines 147-152).
   `_buildPrivateTab()` (line 243) = join-by-code field + Create room; `_buildPublicTab()` (line 290)
   = Post challenge + the open list. `_joinByCode()` (line 383) rejects anything that is not six
   characters before calling back.
4. `home_page.dart`: `_createRoom()` (line 623) calls
   `_api.createMatch(matchType: MatchModel.typeRoom, roomName: title)` (lines 626-629); `_joinByCode()`
   (line 661), `_joinChallenge()` (line 673) and `_cancelMatch()` (line 679) all run through
   `_runMatchRequest()` (line 685), which owns the busy flag and the `AppException` text.
5. `lib/core/services/match_service.dart` -> `createMatch()` (line 226) and `joinMatch()` (line 247)
   both end in `_invoke()` (line 325), which calls `_client.functions.invoke(function, body: body)`
   (line 332) and converts `FunctionException.details` into `AppException` (lines 340-346).
6. `supabase/functions/create-match/index.ts` -> `Deno.serve` (line 87): preflight (89-92),
   `readJsonBody` + matchType check (96-103), `createServiceClient()` + `requireUser()` (111-112),
   `loadProfile()` (113), **`ensureMatchCapacity(client, user.id)` (line 116)**, then
   `insertRoomMatch()` (line 126; six-character code from `crypto.getRandomValues`, five retries,
   lines 38-84) or `insertMatch()` for PUBLIC (127-133), `insertVault()` with rollback (136-145) and a
   201 body (148-153).
7. `supabase/functions/_shared/match_repo.ts` -> `ensureMatchCapacity()` (line 99) ->
   `countOpenMatches()` (line 81) counts rows where I am `player_a` or `player_b` and the status is in
   `OPEN_MATCH_STATUSES` (`match_state.ts:33`, five statuses). At `>= MAX_OPEN_MATCHES` (line 23,
   value 5) it throws `conflict('MATCH_LIMIT_REACHED')`.
8. `supabase/functions/join-match/index.ts` -> `Deno.serve` (line 62): `resolveTargetMatch()` (line 36)
   turns a room code into `findOpenMatchByRoomCode()` or an id into `findOpenPublicMatch()`; self-join
   is blocked (82-84); `ensureMatchCapacity` (87); then the race-safe claim
   `updateMatchExpecting(..., {player_b, status:'SETUP'}, {player_b:null, status:'WAITING_FOR_OPPONENT'})`
   (90-95) which answers `409 MATCH_UNAVAILABLE` when someone else won; finally
   `match_joined` goes to the creator (102-109).
9. Back on screen: `lib/ui/organisms/waiting_room_dialog.dart:build()` (line 43) shows the code, Copy
   (`home_page.dart:501-507` = `Clipboard.setData` + SnackBar) and Cancel, which pops `true`
   (line 490) and runs `_cancelMatch` (line 496).

**Likely Professor Follow-Up**

- **Q: Two players join the same challenge at the same instant?** A: `updateMatchExpecting`
  (`match_repo.ts:289`) adds `player_b is null` and `status = 'WAITING_FOR_OPPONENT'` to the
  `update ... where`; the loser matches zero rows and gets `409 MATCH_UNAVAILABLE`.
- **Q: Can a crafted request create a sixth match?** A: No - `ensureMatchCapacity` runs inside
  `create-match` (line 116) and `join-match` (line 87), counting the same five open statuses.

---

## Flow 3 - Formation Presets, Custom Save/Load & Randomize

**Professor Question:** "Hit Randomize and then save it. What exactly is shuffled, and who can read
that saved row?"

**2-Line ASCII Call Chain**

```text
HomePage presets icon -> PresetsPage -> FormationEditor -> FormationDraft.randomize()/loadPlacements()
   PresetService.create/update/deletePreset -> saved_formations (RLS auth.uid() = user_id)
```

**Step-by-Step Code Trace**

1. `lib/ui/pages/home_page.dart` -> `_openPresets()` (line 510) pushes `PresetsPage`.
2. `lib/ui/pages/presets_page.dart` -> `_PresetsPageState.initState()` (line 52) uses injected presets
   or `_loadPresets()` (line 127) -> `_service.fetchPresets()`.
3. `lib/ui/organisms/formation_editor.dart` -> `FormationEditor` (line 25). `_handleCellTap()`
   (line 157): a tray rank plus an empty square places the piece (163-167); a selected square plus a
   different square calls `widget.draft.swap(...)` (171-175). `_buildTray()` (line 224) renders one
   tile per rank with a remaining-count badge.
4. `_randomize()` (line 313) calls `widget.draft.randomize(widget.random ?? Random())` (line 315); the
   injectable `Random` (field line 86) is how the widget test stays deterministic.
5. `lib/core/logic/formation_draft.dart` -> `FormationDraft.randomize(Random)` (line 155): enumerate
   all **27** home squares (rows 0-2 x columns 0-8, lines 157-162), `squares.shuffle(random)` (165),
   shuffle a copy of `PieceRank.roster` (21 entries, lines 168-169), `clear()`, then deal the 21 ranks
   onto the first 21 shuffled squares (172-176). The six empty holes move too, and the per-rank counts
   can never drift.
6. Built-in starters: `lib/core/logic/starter_formations.dart` -> `StarterFormations.all` (line 15) =
   `_blitzkrieg()` (line 63), `_strongholds()` (line 105), `_distributedDefense()` (line 147). They are
   listed by `FormationEditor._showLoadSheet()` (line 336) and applied by the page callback
   (`presets_page.dart:140 _loadStarter` -> `draft.loadPlacements(...)`, line 143).
7. Save: `presets_page.dart:158 _save()` -> `FormationValidator.validate(_draft)` (line 160) ->
   `_askForName()` dialog (line 216) -> `_service.createPreset(...)` when nothing was loaded (line
   179) or `_service.updatePreset(presetId: loaded.id, ...)` (line 184).
8. `lib/core/services/preset_service.dart` -> `createPreset()` (line 49): the name is validated locally
   (54-57), then `from('saved_formations').insert({user_id, name, placements}).select(presetColumns).single()`
   (61-70). `updatePreset()` (line 77) patches only the supplied columns and filters on `id` **and**
   `user_id` (105-111); `deletePreset()` (line 119) filters on both too.
9. RLS: `001_initial_schema.sql:251-270` gives owner-only select/insert/update/delete through
   `auth.uid() = user_id`, and the table check at 79-81 forces
   `jsonb_array_length(placements) = 21`.
10. SetupPage reuses the same editor and draft: `setup_page.dart:140-147`, with `_loadStarter` (155)
    and `_loadSaved` (162).

**Likely Professor Follow-Up**

- **Q: Why validate locally if the server validates anyway?** A: fast feedback.
  `FormationValidator.validatePlacements()` (line 20) checks the 21-piece count, rows 0-2, columns
  0-8, duplicate squares and per-rank roster counts (lines 30-64) with no round trip; `submit-setup`
  re-checks with `arbiter.validateSetup()` (line 212).
- **Q: Is a preset scoped by the query or by the policy?** A: both. The service always adds
  `.eq('user_id', userId)` (`preset_service.dart:34, 109, 125`) and the policy would reject any row
  that is not yours.

---

## Flow 4 - Locking In Setup, Player-B Mirroring, RPS Ties & Choosing First Player

**Professor Question:** "After I lock in, my back rank is at the bottom but my opponent's is at the
top. Show me how the rows are mirrored - and what happens on an RPS tie."

**2-Line ASCII Call Chain**

```text
SetupPage._handleLockIn -> FormationValidator -> LockInRpsDialog -> FormationDraft.toSetupPayload(side)
   submit-setup (vault + ready flags) -> Realtime tick -> MatchPage RPS -> CHOOSE_FIRST -> ACTIVE
```

**Step-by-Step Code Trace**

1. `lib/ui/pages/setup_page.dart` -> `_handleLockIn()` (line 274) calls
   `FormationValidator.validate(_draft)` (line 276); an invalid draft becomes an inline error (line 280)
   and never reaches the network. The dialog opens at line 288.
2. `lib/ui/organisms/lock_in_rps_dialog.dart` -> `build()` (line 52) shows `placed / 21`, the first
   validation issue (71-82), a `RpsPickGrid` (line 84) and a Confirm button that stays disabled until
   a pick exists (line 98).
3. `setup_page.dart:_submit(pick)` (line 301): `_draft.toSetupPayload(_side())` (line 309) -
   `_side()` (line 354) returns `sideA` when `match.playerA == viewerId`, else `sideB` - then
   `_api.submitSetup(matchId:, placements:, rpsPick:)` (lines 319-323).
4. `lib/core/logic/formation_draft.dart` -> `toSetupPayload(MatchSide)` (line 208). Player A returns
   the raw rows (211-213); Player B mirrors every row with `rows - 1 - placement.row` (216-220). The
   comment at 205-207 explains why: the server adds **+5**, so B's local row 0 (its back rank) still
   lands on absolute row 7.
5. `lib/core/services/match_service.dart` -> `submitSetup()` (line 259) ->
   `_invoke('submit-setup', {matchId, placements, rpsPick})` (lines 271-275), i.e. one POST to the
   Edge Function with the caller's JWT.
6. `supabase/functions/submit-setup/index.ts` -> `Deno.serve` (line 62), in this order:
   - `parsePlacements()` (`match_state.ts:216`) normalises rows 0..2 and rejects dupes/non-integers;
   - `loadMatchForUser()` (93), status must be `SETUP` (100), not already ready (106-114);
   - `normalizePlacementsForPlayer()` (`match_state.ts:287`; offset 0 for A, +5 for B) then
     `validateSetup()` (`arbiter.ts:212`, which uses `HOME_ROWS` at line 102);
   - `clearPlayerPieces()` + `mergeSetupIntoBoard()` (`match_state.ts:440`, `:405`) writes only my 21
     pieces into the vault board, so a retried submit is idempotent;
   - `saveVault({board_state, rps_x_pick}, vault.updated_at)` (`match_repo.ts:335`, optimistic guard);
   - `updateMatchExpecting({player_x_ready:true, rps_x_ready_round:1}, {status:'SETUP', player_x_ready:false})`
     (167-179) - a double tap becomes `409 ALREADY_SUBMITTED`;
   - both ready -> `resolveRps()` (`arbiter.ts:963`): a winner yields `CHOOSE_FIRST` + `rps_winner` +
     `last_rps_reveal` (230-248); a tie yields `status:'RPS', rps_round:2` plus the reveal (251-279);
   - one ready -> `setupLockedNotification` to the opponent (283-289).
7. Realtime hand-off: `setup_page.dart:101` subscribes `_watchMatch()` (line 115) ->
   `service.watchMyMatches(viewerId).expand(...).where(match.id == matchId)`. `_handleMatch()`
   (line 230) pushes `MatchPage` as soon as the status is RPS/CHOOSE_FIRST/ACTIVE/FINISHED (239-245)
   through `_openMatchPage()` (line 254, `pushReplacement`). Until then the waiting banner
   (`SetupPage.waitingBannerKey`, lines 171-191) explains why nothing changes.
8. Tie re-pick: `lib/ui/pages/match_page.dart:309 _buildRps(match, side)`.
   `hasLocked = hasSubmitted || hasPending` (line 327) where
   `hasSubmitted = !match.owesRpsPick(side)` (`match_model.dart:237`), and
   `isTie = match.isRpsTieReveal` (`match_model.dart:244`: reveal round > 0 and both picks equal). A pick
   is treated as public only when `match.hasCurrentRpsReveal` (`match_model.dart:241`) - that is why the
   old reveal can never lock the new round. `onLockIn` -> `_lockPick(round, pick)` (line 458) ->
   `service.submitRps` (line 469) -> `submit-rps/index.ts:77`: status must be `RPS` with
   `rps_round >= 2` (106-111), the hidden pick is written to the vault (129-138), the ready round is
   marked (141-153), then a tie advances `rps_round` by one (211-221) or a win flips the match to
   `CHOOSE_FIRST` (190-208). A failed request clears the local `_pendingPick`
   (`match_page.dart:471-476`).
9. Choose first: `match_page.dart:351 _buildChooseFirst` -> `lib/ui/organisms/choose_first_panel.dart`
   (`build()` line 47; `I move first` / `<opponent> moves first` at 92-104; the loser only sees the
   waiting card at 51-73) -> `_chooseFirst()` (line 480) -> `service.chooseFirstPlayer`
   (`match_service.dart:290`) -> `choose-first-player/index.ts:36`: only the RPS winner (61-66), only
   one of the two players (69-81), then `activeStateFromBoard()` + `upsertViews()` for both seats
   (85-94), `status:'ACTIVE'`, `current_turn_id`, `turn_deadline: turnDeadlineFrom(new Date())`
   (98-107), and a `yourTurnNotification` (124-131).
10. Back in the app the same Realtime tick that flipped the status also re-renders `MatchPage`: the
    `StreamBuilder<MatchModel>` at `match_page.dart:134` now routes to `_buildActive()` (line 300).

**Likely Professor Follow-Up**

- **Q: Why mirror on the client instead of the server?** A: the vault stores absolute rows 0..7. The
  client always sends "my formation bottom-up", the function applies the seat offset
  (`normalizePlacementsForPlayer`, `match_state.ts:287`), and `validateSetup` (`arbiter.ts:226`)
  proves nobody placed outside their own three rows.
- **Q: What if both players lock in at the same moment?** A: `saveVault` guards on
  `matches_private.updated_at` (`match_repo.ts:335-358` -> `409 CONCURRENT_UPDATE`) and the ready flag
  uses `updateMatchExpecting`; only the request that flips both flags re-reads the vault and resolves
  RPS once (submit-setup, lines 185-220).

---

## Flow 5 - Tapping a Piece, Submitting a Move, Fog of War & Auto-Refreshing Stats

**Professor Question:** "I tap my Sergeant, then a green square. Prove the move is legal - and prove
my opponent cannot see what I just moved."

**2-Line ASCII Call Chain**

```text
SalpakanBoard._handleTap -> MoveTargets.candidateTargets (highlight only) -> onMove -> MatchPage._move
   submit-move -> arbiter.applyMove/resolveChallenge -> moves + player_views -> Realtime repaint
```

**Step-by-Step Code Trace**

1. `lib/ui/organisms/salpakan_board.dart` -> `build()` (line 88) flips the stored rows with
   `BoardOrientation.rowsForSide` (90-94) and hands cells to `BoardGrid` (97-102). `_buildSquare()`
   (line 116) paints `PieceTile.faceUp(rank:)` for my pieces and `PieceTile.hidden()` when
   `rank == null` (133-139), i.e. every enemy piece.
2. `_handleTap()` (line 176): a highlighted neighbour reports `widget.onMove(from, to)` in **stored**
   coordinates (180-186); one of my own pieces calls `_select()` (190-193); any other tap clears the
   highlight (196-198).
3. `_select()` (202) -> `_targetsFrom()` (212) -> `MoveTargets.candidateTargets(from:, board:, viewer:)`
   (`lib/core/logic/move_targets.dart:48`) -> `orthogonalNeighbours()` (line 23) using the four deltas
   (15-20) and dropping own-piece squares (59-61). Targets are converted back to display space
   (221-225). This list is a UI hint only.
4. `lib/ui/organisms/active_match_panel.dart` -> `build()` (line 125) passes `onMove` into
   `SalpakanBoard` (151-157) and disables tapping while a request is in flight
   (`isMyTurn: isMyTurn && !isBusy`, line 154).
5. `lib/ui/pages/match_page.dart:450 _move(from, to)` -> `_run()` (line 530) ->
   `service.submitMove(matchId:, from:, to:)`.
6. `lib/core/services/match_service.dart:301 submitMove` ->
   `_invoke('submit-move', {'from': from.toJson(), 'to': to.toJson()})` (306-310).
7. `supabase/functions/submit-move/index.ts` -> `Deno.serve` (line 92): `readPosition()` (46) rejects
   non-integer coordinates (55-60); `loadMatchForUser()` (110) then `403 NOT_YOUR_TURN` when
   `current_turn_id != user.id` (120-122); `matchStateFromRows()` (`match_state.ts:594`) rebuilds the
   true board from `matches_private.board_state`; `applyMove(state, from, to, {actingPlayerId: player})`
   (`arbiter.ts:755`) runs `isValidMove()` (439) and, for an occupied square, `resolveChallenge()`
   (369). An illegal move becomes `422 INVALID_MOVE` with `{ moveError }` (129-133).
8. `arbiter.ts:applyMove` decides the whole game: flag capture and back-rank flag first (823-842),
   then the perpetual and 30-move counters (844-877), producing `MoveRecord.outcome` in
   `MOVED / ATTACKER_WINS / DEFENDER_WINS / SPLIT` (801-810).
9. Persistence order inside the handler: `saveVault(vaultUpdateFor(state, match), vault.updated_at)`
   (138-143) -> `updateMatchExpecting(matchUpdateForMove(...), {status:'ACTIVE', current_turn_id:user.id})`
   (146-159) -> `insertMove()` (162-169) -> `upsertViews([buildPlayerView(A), buildPlayerView(B)])`
   (172-175). The board is written **before** the public row, so a visible turn change always implies a
   stored board.
10. Finish branch: `applyMatchStats()` (192) calls `record_match_stats` (`001:315-330`), which
    increments wins/losses/draws atomically, then both players receive `matchFinishedNotification`
    (193-203). Otherwise the next player receives `yourTurnNotification` (204-214).
11. Fog of war: each `player_views.board_view` comes from `sanitizeBoard(board, viewer, status)`
    (`arbiter.ts:1035`), so the row you stream holds `rank:"UNKNOWN"` and `pieceId:null` for every
    enemy piece until the status is `FINISHED`.
12. Live repaint: `match_page.dart:117` subscribes `service.watchPlayerView(...)`
    (`match_service.dart:85`, filtered by `match_id` and `player_id`) into the
    `StreamBuilder<PlayerView>` at 141-148 -> `_buildActive()` (365) -> `ActiveMatchPanel`.
13. Stats refresh: `lib/controllers/lobby_controller.dart:applyMatches` (291) calls
    `_hasNewlyFinishedMatch` (432) and, on a fresh `FINISHED`, `refreshOwnProfile()` (312-314) ->
    `fetchProfile` (`match_service.dart:138`, explicit
    `id, username, wins, losses, draws`) -> `_ownProfile` (281) -> `notifyListeners`. `HomePage._liveProfile`
    (`home_page.dart:122`) then feeds `PlayerStatsStrip` (`player_stats_strip.dart:56`), so the
    counters move without a reload.

**Likely Professor Follow-Up**

- **Q: Could I just POST an illegal move?** A: the highlight is irrelevant; `applyMove` re-validates
  turn ownership and geometry, and `matchStateFromRows` reads the board from the vault, never from the
  request body.
- **Q: How does the phone learn a challenge happened?** A: only the generic `moves.outcome` and the
  sanitised `player_views` row change. `MoveLogSheet` (`move_log_sheet.dart:87`) prints
  `#3 - Bantay - A3 -> A4` plus an outcome chip from `OutcomeLabels.shortMoveOutcome`
  (`outcome_labels.dart:67`).

---

## Flow 6 - In-Match Actions (Draw Offers, Resign, 72h Timeout & Cancel)

**Professor Question:** "Show me resign, a draw offer and the timeout claim. Who is allowed to call
`match-action`, and what does each command write?"

**2-Line ASCII Call Chain**

```text
ActiveMatchPanel button -> MatchPage._action (confirm) -> MatchService.matchAction -> match-action
   authorized branch -> matches update + stats + revealed views + pushes -> Realtime
```

**Step-by-Step Code Trace**

1. `lib/ui/organisms/active_match_panel.dart` -> `_buildActions()` (line 169): an opponent offer swaps
   the draw button for Decline/Accept (173-189); otherwise Offer draw (191-199); Resign (203-210);
   Claim timeout only when `canClaimTimeout` (211-220).
2. `match_page.dart:_buildActive()` (line 365) computes the flags: `hasOffer = match.hasDrawOfferFor(viewerId)`
   (line 372; `match_model.dart:223`), `drawOfferedByMe = match.drawOfferedBy == viewerId` (386) and
   `canClaimTimeout = !isMyTurn && match.hasExpired(DateTime.now()) && !hasOffer` (387-388).
3. `_action()` (line 493) checks `action.needsConfirmation` (`lib/core/models/match_action.dart:24`:
   true for resign, claim timeout and cancel), shows `_confirm()` (line 505) and then calls
   `service.matchAction(matchId:, action:)` (498-501).
4. `match_service.dart:314 matchAction` -> `_invoke('match-action', {'matchId', 'action': action.wireValue})`.
5. `supabase/functions/match-action/index.ts` -> `Deno.serve` (line 149): action whitelist (160-166),
   `requireUser()` + `loadMatchForUser()` (170-176), then exactly one branch:
   - `RESIGN` (178): allowed in SETUP/RPS/CHOOSE_FIRST/ACTIVE (`RESIGNABLE_STATUSES`, 70-75), winner is
     the opponent (186), `status FINISHED / winner_id / win_reason 'RESIGN'` (191-203), then
     `completeMatch()` (212);
   - `OFFER_DRAW` (216): ACTIVE only, `draw_offered_by = user.id` guarded by `draw_offered_by is null`
     (225-237, else `409 DRAW_ALREADY_OFFERED`), then a `draw_offered` push (239-248);
   - `ACCEPT_DRAW` (253): only the other player may accept (258-264) -> `FINISHED`, `winner_id null`,
     `win_reason 'AGREEMENT'` (266-278) -> `completeMatch(..., null, 'AGREEMENT')`;
   - `DECLINE_DRAW` (291): clears `draw_offered_by` (304-309), play continues;
   - `CLAIM_TIMEOUT` (321): ACTIVE, clock running, and never on your own turn (323-337), then
     `checkTimeout()` (`arbiter.ts:918`, strictly after the deadline) or `409 CLOCK_NOT_EXPIRED`
     (348-358), then `FINISHED / win_reason 'TIMEOUT'` (367-379) -> `completeMatch`;
   - `CANCEL` (392): only `WAITING_FOR_OPPONENT` (394-399) and only `player_a` (400-405) -> `CANCELLED`
     (407-412).
6. `completeMatch()` (line 87): `applyMatchStats()` (96) -> `record_match_stats`, then
   `tryBoardFromVault()` + `buildRevealedView()` for both seats (100-112) -> `upsertViews()`, and
   finally `matchFinishedNotification` to both players (114-134). A pre-game resign with an empty vault
   is safe because `buildRevealedView` keeps the existing view (`match_state.ts:732-757`).
7. The waiting-room cancel path is the same command: `home_page.dart:_showWaitingRoom()` (482) ->
   `_cancelMatch()` (679) -> `MatchService.matchAction(MatchAction.cancel)`.

**Likely Professor Follow-Up**

- **Q: Can the opponent's client claim my timeout early?** A: no - `checkTimeout` compares the server
  clock with `matches.turn_deadline` inside the function (`arbiter.ts:918-939`); the button is only a
  hint.
- **Q: Who writes `winner_id`?** A: `updateMatchExpecting` inside `match-action`; the client never sends
  a winner.

---

## Flow 7 - Live Realtime Updates & Android FCM Push Notifications

**Professor Question:** "I am sitting on the lobby and my opponent moves. What updates the screen -
and what happens if the app is in the background or killed?"

**2-Line ASCII Call Chain**

```text
open screen : matches.stream + player_views.stream -> StreamBuilders -> board + move log repaint
background  : Edge Function -> notifications.ts -> fcm.ts (HTTP v1) -> FCM -> channel -> PushService
```

**Step-by-Step Code Trace**

1. Open-screen data: `lib/core/services/match_service.dart:watchMyMatches` (line 64) subscribes to
   `matches` with `stream(primaryKey: ['id'])` and filters participants in Dart (71-80), because public
   rooms are visible to everyone through RLS. `watchPlayerView` (line 85) streams `player_views`
   filtered by `match_id` and `player_id` (90-97).
2. `lib/controllers/lobby_controller.dart:start` (line 166) holds **one** subscription for the whole
   Home screen (179-180). `applyMatches` (291) regroups the rows, detects a newly finished match (312),
   emits alerts (317 -> `_emitAlerts`, 457: `yourTurn` / `matchFinished`) and loads opponent usernames
   (`_ensureProfiles`, 513).
3. `lib/app.dart:_listenToAlerts` (line 210) turns `LobbyAlert`s and `PushEvent`s into a single
   floating SnackBar with an `Open` action (`_showAlert`, 231), muted for the match already on screen
   via `_activeMatchId` (line 233).
4. Board and arrow updates: `match_page.dart:103-121` builds both streams; `_buildActive()` (365) ->
   `ActiveMatchPanel` (374) -> `SalpakanBoard` with `lastMove: view.lastMoveSummary` (381).
   `_buildArrowOverlay()` (`salpakan_board.dart:251`) converts the summary into pixel centres
   (266-279) and paints `MoveArrowPainter` (`lib/ui/atoms/move_arrow_painter.dart:33`).
5. Server push: every mutation ends in `notifyUsers` (`match_repo.ts:455`), which loops `notifyUser`
   (426) -> `loadFcmToken` (404, the only reader of `profiles.fcm_token`) ->
   `sendFcmNotification` (`fcm.ts:347`).
6. Payloads: `notifications.ts` builds `{title, body, channelId: 'salpakan_matches', data: {type, matchId}}`
   (lines 25-37) for `match_joined` (67), `rps_ready` (82, 95, 108, 121), `your_turn` (131),
   `draw_offered` (144) and `match_finished` (157). A dead token (`unregistered`) is nulled on the
   profile (`match_repo.ts:442-444`).
7. Transport: `fcm.ts:parseServiceAccount` (79) reads `FIREBASE_SERVICE_ACCOUNT` (env name at line 49),
   `getAccessToken` (218) signs an RS256 JWT with Web Crypto and caches it, `buildFcmMessage` (288) sets
   `android.priority: high` and `channel_id: salpakan_matches`, and `sendFcmNotification` (347) POSTs
   `/v1/projects/<id>/messages:send` and never throws.
8. Android plumbing: `android/app/src/main/AndroidManifest.xml` line 5 `POST_NOTIFICATIONS`; lines 39-41
   set `com.google.firebase.messaging.default_notification_channel_id = salpakan_matches`; lines 45-47
   set `firebase_messaging_installation_id_enabled = true` (required by firebase_messaging 17.1.0 for
   `register()` / `unregister()`). `android/app/src/main/kotlin/com/thristanity/Salpakan/MainActivity.kt`
   -> `createMatchChannel()` (line 30) creates the `IMPORTANCE_HIGH` channel `salpakan_matches`
   (37-52) from `onCreate()` (23-27), before the first Flutter frame.
9. Device side: `lib/core/services/push_service.dart:initialize` (line 68) requests permission (81-89),
   listens to `onRegistered` **before** calling `FirebaseMessaging.instance.register()` (101-107) so the
   first token is not lost, then `_handleTokenRefresh` (149) -> `_saveToken` (130, writes
   `profiles.fcm_token` with no select). Foreground -> `_handleForeground` (155) -> `foregroundEvents`;
   tap -> `_handleTap` (167) -> `tapEvents`; cold start via `getInitialMessage()` (116-120).
10. Tap routing: `app.dart:pushOpensSetup` (line 50) sends `matchJoined` / `rpsReady` to `SetupPage`
    (still needs a formation) and every other type to `MatchPage` (`_openMatch`, 256-294).

**Likely Professor Follow-Up**

- **Q: Why is the channel id in three places?** A: it is one constant per runtime that cannot share
  code - Kotlin (`MainActivity.kt:56`), TypeScript (`fcm.ts:48` -> `notifications.ts:22`) and Dart
  (`push_service.dart:22`); the manifest meta-data at lines 39-41 tells Android which channel to use.
- **Q: Does a failed push fail the move?** A: no. `sendFcmNotification` returns a `PushResult` instead
  of throwing (`fcm.ts:347-404`) and `notifyUser` logs and swallows failures
  (`match_repo.ts:445-451`).

---

## Flow 8 - Sign Out & Token Cleanup

**Professor Question:** "Tap Sign Out. Why must the FCM token be cleared *before* the session dies?"

**2-Line ASCII Call Chain**

```text
AccountSheet Sign Out -> AuthController.signOut -> PushService.clearToken (JWT still valid)
   AuthService.signOut -> auth.uid() gone -> LobbyController.stop -> SalpakanApp shows AuthPage
```

**Step-by-Step Code Trace**

1. `lib/ui/organisms/account_sheet.dart` -> `build()` (line 62) -> the Sign Out button (120-130) calls
   `onSignOut`.
2. `lib/ui/pages/home_page.dart:_openAccountSheet()` (line 519): `onSignOut` pops the sheet first and
   then calls `unawaited(widget.authController.signOut())` (537-540).
3. `lib/controllers/auth_controller.dart:signOut()` (line 202): `_isBusy` guard (204), then
   `_push.clearToken()` in its own try/catch (218-222), then `await _auth.signOut()` (223), and
   `_applyUser(null)` in the `finally` block (232).
4. `lib/core/services/push_service.dart:clearToken()` (line 179): early return without a user id
   (181-184), `FirebaseMessaging.instance.unregister()` (188), then it races `_clearRemoteToken(userId)`
   against a 2-second delay (195-198). `_clearRemoteToken` (207) writes `profiles.fcm_token = null` -
   allowed by `grant update (username, fcm_token)` (`001:198`) and by the policy `auth.uid() = id`
   (`001:245-249`), which only works **while the JWT is still valid**. That is exactly why the order
   matters. The local flags reset afterwards (200-203).
5. `lib/core/services/auth_service.dart:signOut()` (line 76):
   `_client.auth.signOut().timeout(signOutTimeout)` (79; 5 s budget declared at line 18), and a
   `TimeoutException` returns quietly (80-82) so the UI can never hang.
6. `lib/app.dart:_handleAuthChanged()` (line 191) fires on the controller notify: with no user it clears
   `_activeMatchId` and calls `_lobby.stop()` (195-198). `LobbyController.stop()` (192-210) cancels the
   Realtime subscription, disposes the lifecycle listener and empties matches, public rows, profiles and
   the four groups.
7. `_buildSessionGate()` (line 167) rebuilds; `_auth.currentUser == null` renders `AuthPage` (line 176).

**Likely Professor Follow-Up**

- **Q: What if the network is down?** A: `clearToken` gives up after 2 s (`push_service.dart:25`,
  195-198), `signOut` after 5 s (`auth_service.dart:18`), and the controller still clears the local
  session in `finally` (`auth_controller.dart:230-235`), so nobody is trapped inside the app.
- **Q: Is the token visible to other users?** A: no - `fcm_token` is absent from the client `SELECT`
  grant (`001:197`); only the Edge Functions read it (`match_repo.ts:404-413`).

---

# 3. Local & UI Quality-of-Life Features

Everything below runs on the device or is a pure UI callback - no game state is decided here.

| Feature | Trigger | File & function | How it works |
|---|---|---|---|
| Light / Dark / System theme | App-bar sun/moon button; the three options in the account sheet | `lib/ui/pages/home_page.dart:193-202` -> `ThemeController.setThemeMode` (`lib/controllers/theme_controller.dart:64`); `lib/ui/organisms/account_sheet.dart:173 _buildThemeOption()` | the mode lives in `ThemeController._mode` (default `ThemeMode.system`) and is persisted to `shared_preferences` under `theme_mode` (`theme_controller.dart:18, 76`); `restore()` (37) re-applies it at boot; `lib/app.dart:151-158` rebuilds `MaterialApp` through a `ListenableBuilder`, so both themes stay in sync |
| Five-slot match card colours (**automatic - there is no colour picker**) | Any lobby card or public challenge tile | `lib/core/logic/slot_colors.dart:53 forSlot()`; indices from `lib/core/logic/lobby_grouping.dart:154 slotIndexes()` -> `LobbyController.slotIndexOf()` (`lib/controllers/lobby_controller.dart:326`) | open matches are numbered 0..4 in stream order; `LobbyMatchCard` (`lobby_match_card.dart:58`) and `PublicChallengeTile` (`public_challenge_tile.dart:64`) resolve the matching `SlotPalette` for the current brightness, so colours are assigned by slot rather than chosen by the player |
| Last-move banner -> move log | Tap the banner under the board, or the log icon in the app bar | `active_match_panel.dart:149` -> `match_page.dart:555 _openMoveLog()` -> `match_service.dart:206 fetchMoveLog()` -> `move_log_sheet.dart:45 build()` | a `FutureBuilder` shows a spinner, then `#n - player - A3 -> A4` with an outcome chip; only the `moveColumns` list (`match_service.dart:39`) is queried |
| Last-move arrow on the board | Any board that has a `lastMove` | `salpakan_board.dart:251 _buildArrowOverlay()` -> `lib/ui/atoms/move_arrow_painter.dart:33 paint()` | `LayoutBuilder` derives the cell size from the grid, converts both squares through `BoardOrientation`, then draws a soft origin dot, a trimmed shaft and an arrowhead inside `IgnorePointer` so no tap is stolen |
| Rules & ranks cheat sheet (`?`) | App-bar `?` on the match screen | `match_page.dart:603 _openRules()` -> `lib/ui/organisms/rules_cheat_sheet.dart:13` | fully static: 15 rank rows built from `PieceTile.faceUp` (`:84`) plus the six bullets in `ruleBullets` (line 24) |
| Play sheet tabs and optional titles | Play Now FAB -> sheet | `play_sheet.dart:137-165 build()`, `_buildTitleField()` (362) | `DefaultTabController` with Private/Public; titles are 80 characters max (line 375) over 3 lines (line 374); the sheet is padded by `viewInsets.bottom` (140-142) so the keyboard never covers a field |
| Join by room code | Private tab | `play_sheet.dart:383 _joinByCode()` -> `home_page.dart:661 _joinByCode()` | the sheet rejects anything that is not six characters, uppercases the code, and `join-match` re-validates it against `ROOM_CODE_PATTERN` (`join-match/index.ts:33`) |
| Create room / Post challenge | Private / Public tab | `play_sheet.dart:278-284` and `:305-313` -> `home_page.dart:623 _createRoom()` and `:667 _postChallenge()` | optional title; the server falls back to `<username>'s Room` or `<username>'s Challenge` (`create-match/index.ts:119-122`) |
| Join / Cancel a public challenge | Public tab tiles | `public_challenge_tile.dart:136 _buildAction()` -> `home_page.dart:673 _joinChallenge()` / `:679 _cancelMatch()` | one button, driven by `ChallengePreview.isOwner` (`lobby_controller.dart:157`): owners see Cancel, visitors see Join |
| Copy the room code | Waiting room dialog | `waiting_room_dialog.dart:90-95` -> `home_page.dart:501 _copyCode()` | `Clipboard.setData` plus a confirmation SnackBar (505-506) |
| Cancel a waiting room | Waiting room dialog | `waiting_room_dialog.dart:96-101` -> `home_page.dart:482 _showWaitingRoom()` -> `:679 _cancelMatch()` | the dialog pops `true` (line 490) and the page sends `match-action CANCEL` (creator only, `match-action/index.ts:392-421`) |
| Randomize / Clear / Load / Save | Formation editor action row | `formation_editor.dart:313 _randomize()`, `:326 _clear()`, `:336 _showLoadSheet()`, Save at `:298-307` | randomize/clear touch only the draft; Load lists `StarterFormations.all` then the saved presets; Save is the page's job (`presets_page.dart:158` or `setup_page.dart:274`) |
| Preset name dialog / delete a preset | Presets page -> Save / Delete | `presets_page.dart:216 _askForName()`, `:247 _confirmDelete()` | the name is validated again by `SavedFormation.validateName` inside `PresetService` (`preset_service.dart:54, 85`) |
| Discard a half-built formation | Back gesture during setup | `setup_page.dart:131 PopScope` -> `:363 _handlePop()` | `canPop: !_hasUnsavedWork` (`:90-91`); leaving is only possible through the explicit Discard dialog (369-387) |
| Active / History toggle | Stats strip | `player_stats_strip.dart:129 _buildTab()` -> `home_page.dart:225-226` | pure local `_showHistory` state; `_buildList()` (`:244`) swaps the active sections for the finished rows |
| Confirmation dialog for resign / timeout / cancel | Match screen and waiting room | `match_page.dart:505 _confirm()` | driven by `MatchAction.needsConfirmation` (`lib/core/models/match_action.dart:24`) so only destructive commands ask |
| Back to Home after a result | Finished panel | `finished_match_panel.dart:93-98` -> `match_page.dart:627 _backToHome()` | uses the shell callback when present, otherwise `Navigator.maybePop()` |
| Show / hide password and switch Sign In <-> Create account | Auth page | `auth_page.dart:112-121` (suffix icon) and `:180-189` (mode switch) | local widget state; `_clearErrors()` (`:266`) stops a stale message following the new mode |
| Board is not tappable while it is not your turn | Any board | `salpakan_board.dart:151` (`onTap: isDimmed ? null : ...`) and `active_match_panel.dart:154` (`isMyTurn: isMyTurn && !isBusy`) | tapping is ignored and no highlight is computed, so a stray tap can never emit a move |

---

# 4. Quick Lookup Table

"If the professor asks about X -> open this file and this function."

| Professor asks about | Open this file | Function (lines) | What to say |
|---|---|---|---|
| Challenge matrix (Spy / Private / Flag / Split) | `supabase/functions/_shared/arbiter.ts` | `resolveChallenge()` 369-410 | fixed order: Flag-vs-Flag -> attacker wins; equal rank -> `SPLIT`; Flag defender -> attacker wins; Flag attacker -> defender's owner wins and the match ends; SPY vs PVT -> defender wins; PVT vs SPY -> attacker wins; SPY vs officer -> attacker wins; officer vs SPY -> defender wins; otherwise the higher `RANK_VALUES` wins |
| Back-rank Flag win | `arbiter.ts` | `applyMove()` 814-842, `OPPONENT_BACK_RANK` 108-112, `hasOrthogonallyAdjacentEnemy()` 718-737 | a Flag arriving on row 7 (Player A) or row 0 (Player B) wins at once; if an enemy stands beside it the win stays `pendingFlagWinPlayer` and resolves on the opponent's next move |
| 30-move rule | `arbiter.ts` | `applyMove()` 844-877, `countPiecesAcrossMidpoint()` 689-707 | only challenge-free moves count (`completeMovesWithoutChallenge`); at 30 the side with more pieces past the midpoint wins, equal counts are a draw |
| Perpetual draw (5 shuttles / 16-move chase) | `arbiter.ts` | `detectPerpetualDraw()` 606-616, `hasRepeatingCycle()` 575-604, `updateMotionTracker()` 538-569 | `shuttleCount >= 5` -> `PERPETUAL_5`; 16 own moves forming a repeating cycle -> `PERPETUAL_16`; both live in `matches_private.perpetual_tracker` |
| Move geometry (one orthogonal step) | `arbiter.ts` | `isValidMove()` 439-474, `inBounds()` 175-184 | rejects out-of-bounds, same square, no piece, someone else's piece, diagonals (`rowDelta + colDelta !== 1`) and friendly-occupied targets |
| Fog-of-war sanitisation | `arbiter.ts` -> `_shared/match_state.ts` | `sanitizeBoard()` 1035-1063, `buildPlayerView()` 705-725, `buildRevealedView()` 732-757 | enemy cells become `{owner, rank:"UNKNOWN", pieceId:null}`; only `status === "FINISHED"` reveals real ranks |
| Client side of `UNKNOWN` | `lib/core/models/board_cell.dart` | `fromJson()` 29-48, `hasHiddenRank` 57, `toJson()` 63-75 | `UNKNOWN` parses to `rank == null`; `toJson` writes `UNKNOWN` back, so the literal is preserved in both directions |
| Board coordinate flipping | `lib/core/logic/board_orientation.dart` | `displayRowFor()` 25-36, `boardRowFor()` 39-45, `rowsForSide()` 68-83, `editorDisplayRow()` 55, `ownHomeDisplayRows()` 61-65 | rows flip for Player A only, columns never flip, and editor local row 0 (back rank) is painted on display row 7; used by `SalpakanBoard` and `FormationEditor` |
| 15 Philippine Army insignia | `lib/ui/atoms/piece_insignia.dart` | `paint()` 53-103, `_paintStars` 106, `_paintSuns` 175, `_paintTriangles` 203, `_paintChevrons` 223, `_paintSpyEyes` 249, `_paintPhilippineFlag` 286 | 5-to-1 stars for generals, 3-to-1 Magdalo suns for colonel/lt-col/major, 3-to-1 triangles for captain/lieutenants, 3 chevrons (SGT) and 1 (PVT), two eyes (SPY), Philippine flag (FLG); one ink colour, `PieceTile` supplies it |
| 5-match cap | `supabase/functions/_shared/match_repo.ts` | `MAX_OPEN_MATCHES` 23, `ensureMatchCapacity()` 99-110, `countOpenMatches()` 81-96 | server-side, counting the five `OPEN_MATCH_STATUSES` (`match_state.ts:33`); the Flutter copy is only a hint (`LobbyGrouping.maxOpenMatches`, `lobby_grouping.dart:17`) |
| 72-hour turn clock | `supabase/functions/_shared/match_state.ts` + `lib/core/logic/turn_clock.dart` | `TURN_HOURS` 42, `turnDeadlineFrom()` 198-204, `matchUpdateForMove()` 778-797; `turnWindow` 11, `formatRemaining()` 39-66, `isExpired()` 30-36 | the deadline is written by `choose-first-player` (98-107) and after every accepted move; expiry unlocks `CLAIM_TIMEOUT` (`arbiter.ts:918-939`) and is labelled `Expired` in the lobby (`lobby_controller.clockLabelFor`, 393-408) |
| RPS resolution and tie replay | `arbiter.ts` | `resolveRps()` 963-1000 | a tie returns `nextRound = round + 1` with `picksCleared: true`; a win keeps the round and names the winner |
| RPS state on the phone | `lib/core/models/match_model.dart` | `owesRpsPick()` 237-238, `hasCurrentRpsReveal` 241, `isRpsTieReveal` 244-247, `hasDrawOfferFor()` 223-226, `hasExpired()` 214-220 | these getters are what `MatchPage` and `LobbyGrouping` branch on, so the UI never re-implements a rule |
| Where the true board lives | `supabase/migrations/001_initial_schema.sql` | table 125-134, `revoke all` 213, "ZERO policies" note 298, RLS enable 235 | `matches_private` is service-role only; the client can never `SELECT` it |
| Profile column-level grants | `supabase/migrations/001_initial_schema.sql` | 196-198 | clients may read five columns and write only `username` and `fcm_token`; `wins/losses/draws` are written by `record_match_stats` (315-330) |
| Atomic stats update | `supabase/migrations/001_initial_schema.sql` | `record_match_stats()` 315-330, revokes 333-336 | `security definer`, executable only by `service_role`; `p_winner` null means both players get a draw |
| Why migration 002 exists | `supabase/migrations/002_service_role_grants.sql` | 11-22, 24-28 | `service_role` originally held only `REFERENCES`, so `create-match` failed with "permission denied for table profiles"; 002 re-grants DML plus the `moves_id_seq` sequence |
| Realtime publication | `supabase/migrations/001_initial_schema.sql` | 341-364 | `matches` and `player_views` use `replica identity full` and are added to `supabase_realtime` idempotently |

---

# 5. Flows and Files

The revision card: for each flow, the three or four files that actually carry the logic. Open them
in this order and you never have to search.

| # | Flow | Files to open (3-4) |
|---|---|---|
| 1 | Sign up / sign in, JWT identity and RLS | `lib/ui/pages/auth_page.dart` -> `lib/controllers/auth_controller.dart` -> `lib/core/services/auth_service.dart` -> `supabase/migrations/001_initial_schema.sql` |
| 2 | Create room / join room / public challenge, 5-match cap | `lib/ui/pages/home_page.dart` -> `lib/core/services/match_service.dart` -> `supabase/functions/create-match/index.ts` (+ `supabase/functions/join-match/index.ts`) |
| 3 | Formation presets, custom save/load, randomize | `lib/ui/pages/presets_page.dart` -> `lib/ui/organisms/formation_editor.dart` -> `lib/core/logic/formation_draft.dart` -> `lib/core/services/preset_service.dart` |
| 4 | Lock-in, Player-B mirroring, RPS ties, choosing first player | `lib/ui/pages/setup_page.dart` -> `supabase/functions/submit-setup/index.ts` -> `supabase/functions/submit-rps/index.ts` -> `supabase/functions/choose-first-player/index.ts` |
| 5 | Tapping a piece, submitting a move, fog of war, stats | `lib/ui/organisms/salpakan_board.dart` -> `lib/ui/pages/match_page.dart` -> `supabase/functions/submit-move/index.ts` -> `supabase/functions/_shared/arbiter.ts` |
| 6 | Draw offers, resign, 72-hour timeout, cancel | `lib/ui/organisms/active_match_panel.dart` -> `lib/ui/pages/match_page.dart` -> `supabase/functions/match-action/index.ts` |
| 7 | Live Realtime updates and Android FCM push | `lib/core/services/match_service.dart` -> `supabase/functions/_shared/fcm.ts` -> `android/app/src/main/AndroidManifest.xml` -> `android/app/src/main/kotlin/com/thristanity/Salpakan/MainActivity.kt` |
| 8 | Sign out and token cleanup | `lib/ui/organisms/account_sheet.dart` -> `lib/controllers/auth_controller.dart` -> `lib/core/services/push_service.dart` -> `lib/app.dart` |

**Where to start every answer:** `lib/app.dart` (`SalpakanApp`, line 31) is the router of the whole
story - it decides `AuthPage`, `HomePage`, `SetupPage` or `MatchPage`, owns the single `MatchService`
(line 93) and both global keys (83-85).

---

## The one-sentence answer to "how does a click translate to an action?"

> A widget turns the tap into a callback, the page or controller turns the callback into a
> `*Service` method, the service invokes one of seven Supabase Edge Functions with the player's JWT,
> the function proves the caller's identity with `requireUser`, decides the outcome with the pure
> `arbiter.ts`, writes `matches` / `matches_private` / `moves` / `player_views` as `service_role`, and
> Realtime pushes the sanitised `player_views` row back so the board repaints - the phone never had
> the authority to change anything on its own.

---

## Notes on this document

- Every Dart, TypeScript, SQL, Kotlin and XML path quoted above exists in this repository; no source
  file was modified to produce this guide.
- Line numbers were taken from the files at the time of writing. If a file grows, trust the class and
  method names (`Ctrl+Shift+O`) and treat the numbers as a starting point.
- Deliberate accuracy note: the five card colours are **assigned automatically** per open slot
  (`SlotColors`), there is no user-facing colour picker; and nothing in the Flutter layer decides
  legality, ownership of a turn or an invasion outcome.