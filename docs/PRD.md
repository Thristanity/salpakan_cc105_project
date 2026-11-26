# Salpakan! (`salpakan_cc105_project`) â€” Product Requirements

## 1. Product Goal
An asynchronous, portrait-first Android Game of the Generals app (**Salpakan!**) built with Flutter, Supabase, and Firebase FCM. Designed to be streamlined for casual play and crystal-clear to explain line-by-line during a live CC105 code-review presentation.

## 2. Core Rules & Limits
- **5-Match Cap:** Max 5 simultaneous unfinished matches per player (`WAITING_FOR_OPPONENT`, `SETUP`, `RPS`, `CHOOSE_FIRST`, `ACTIVE`).
- **72-Hour Turn Clock:** Resets on every move; opponent may claim a timeout win strictly after `turn_deadline`.
- **Server-Authoritative Arbiter:** All rules, fog-of-war masking, challenge resolution, Flag back-rank checks, 30-move rule, and 5/16-move perpetual draws run exclusively in `supabase/functions/_shared/arbiter.ts`.

## 3. Feature Set (Final Scope)
### Auth & Session
- Email + password sign-in and account creation with username (`3â€“20` alphanumeric/underscore chars).
- Branded `Salpakan!` splash screen and automatic session gate (`AuthPage` â†” `HomePage`).

### Single-Screen Home (`HomePage`)
- **AppBar:** Initial-letter `UserAvatar` + username, **Edit Presets** icon (`PresetsPage`), **Dark/Light Mode** 1-tap toggle (persisted via `shared_preferences`), and **Account** icon (`AccountSheet`: email, push status, Sign Out).
- **Compact Stats Strip:** `Wins Â· Losses Â· Draws` + win rate, paired with an **Active / History** segmented toggle (completed & cancelled matches live under Historyâ€”no separate History page).
- **Active Matches List:** Header with `Active Matches X / 5` pill. Powered by **one** Supabase Realtime `matches` stream filtered in Dart. Grouped in order: *Your Turn â†’ Action Needed â†’ Waiting*.
- **Automatic 5-Slot Card Colors:** 5 distinct curated soft palettes assigned automatically by open-match slot index (`0..4`)â€”no picker, no storage.
- **Play Now FAB:** Disabled (`5 / 5 Full`) at cap. Opens `PlaySheet` bottom sheet with two tabs:
  - **Private:** Join by 6-char room code, or Create Room (optional 80-char multiline title/taunt, defaults to `"<username>'s Room"`).
  - **Public:** Post Public Challenge (optional 80-char multiline title/taunt, defaults to `"<username>'s Challenge"`), view/cancel own open challenge, and browse/join open public challenges.
- **Non-Truncating Titles/Taunts:** Card titles and taunts MUST wrap cleanly across multiple lines (`softWrap: true`, NO `maxLines: 1` or `TextOverflow.ellipsis` clipping).
- **Waiting Room Dialog:** Tapping a `WAITING_FOR_OPPONENT` match opens a compact dialog with large 6-char room code, 1-tap Copy, and Cancel Match.

### Formation Editor (`PresetsPage` & `SetupPage`)
- Single reusable `FormationEditor` organism: 8Ã—9 board (own 3 home rows interactive, opponent 5 rows dimmed), 15-rank / 21-piece tray, tap-to-place & tap-to-swap (no drag-and-drop), `Randomize`, `Clear`, `Load` (3 built-in starter presets: **Blitzkrieg**, **Strongholds**, **Distributed Defense** + user's `saved_formations`), and `Save Preset`.
- **From Home (`PresetsPage`):** Create, edit, and delete saved presets anytime.
- **In Match (`SetupPage`):** Same editor + pinned **"Lock in & Pick RPS"** button. Submitting opens the lock-in dialog collecting Round-1 Rock/Paper/Scissors together with the 21 placements.

### RPS, Choose First, Active Play & Endgame (`MatchPage`)
- **RPS:** Pick grid, locked waiting state, tie reveal + replay until a winner emerges.
- **Choose First:** RPS winner chooses `"I move first"` or `"<opponent> moves first"`; loser waits.
- **Active Match:**
  - 8Ã—9 `SalpakanBoard` with custom-painted Philippine Army insignias, blank enemy backs, own pieces at bottom, and green 1-square orthogonal highlights.
  - **Directional Move Arrow:** `CustomPainter` overlay drawing an arrow from `last_move_summary.from` to `to`.
  - **Last-Move Banner + Move Log:** Tapping `LastMoveBanner` (or AppBar log icon) opens `MoveLogSheet` showing the scrollable text history queried on-demand from `moves`.
  - **Compact Info:** Turn header + 72h clock, move count, compact captured count (`Captured N Â· Lost M`), Rules & Ranks Cheat Sheet (`?` button).
  - **Actions:** Offer / Accept / Decline Draw, Resign (confirm), Claim Timeout (when expired).
- **Endgame:** Full board reveal (`FINISHED`), Victory/Defeat/Draw banner with win reason, Back to Home.

### Simplified Live Notifications (Inside & Outside App)
- **Single Pipeline (`PushService`):** Uses `firebase_core` + `firebase_messaging` + native Android channel `salpakan_matches` in `MainActivity.kt` (no `flutter_local_notifications`).
- **Outside App:** Android displays system push for 5 events (`match_joined`, `rps_ready`, `your_turn`, `draw_offered`, `match_finished`); tapping opens the match.
- **Inside App:** Foreground pushes display Flutter's built-in floating `SnackBar` with an `"Open"` action (suppressed when already viewing that `matchId`). On Web/Chrome, `LobbyController` triggers the same floating `SnackBar` on turn/finish changes.
- **Sign-Out Safety:** Clears `profiles.fcm_token` with a 2-second timeout before `auth.signOut()`.

## 4. Explicitly Out of Scope
Friends list, user blocking, profile photo avatars, Storage buckets, in-match chat, per-match color picker, direct-by-username challenges, drag-and-drop setup, pre-move board reconstruction, `flutter_riverpod`, `share_plus`.
