# Salpakan! (`salpakan_cc105_project`) — Atomic Rebuild Plan

Start a **fresh Cline task** for each milestone. Begin in **Plan Mode**, review the file list, then switch to **Act Mode**.

## Milestone 1: Squashed Database Schema + Clean Edge Functions
- **Goal:** Create `supabase/migrations/001_initial_schema.sql` matching `@docs/SUPABASE_SCHEMA.md`, and implement the 7 Edge Functions + `_shared/` modules (`http.ts`, `supabase.ts`, `match_state.ts`, `match_repo.ts`, `notifications.ts` with 5 push events) reusing the seeded `arbiter.ts` and `fcm.ts`. Verify with `deno test` & `deno check`.
- **Deploy from VS Code Terminal:** `npx supabase db push` and `npx supabase functions deploy --use-api`.

## Milestone 2: App Identity, Core Models, Pure Logic, Theme & Services (No Riverpod)
- **Goal:** Configure `pubspec.yaml` (`supabase_flutter`, `shared_preferences`, `firebase_core`, `firebase_messaging`), set Android `applicationId`/`namespace` to `com.thristanity.Salpakan`, display name `Salpakan!`, and portrait lock. Build `lib/core/config/`, `lib/core/models/` (1 class/enum per file), `lib/core/logic/` (board flip, 1-square moves, formation draft/validator, 3 starter presets, lobby grouping, 5-slot colors), `lib/core/theme/` (light/dark), and `lib/core/services/` (`AuthService`, `MatchService`, `PresetService`, `PushService`). Full unit tests.

## Milestone 3: Atoms & Molecules (`lib/ui/atoms/`, `lib/ui/molecules/`)
- **Goal:** Build every pure Atom (`PieceInsignia`, `PieceTile`, `BoardSquare`, `MoveArrowPainter`, `StatusPill`, `UserAvatar`, `StatCounterBox`) and Molecule (`PlayerStatsStrip`, `LobbyMatchCard` with non-truncating multiline titles/taunts, `PublicChallengeTile`, `RpsPickGrid`, `LastMoveBanner`, `MatchInfoPills`, `CapturedCountRow`) with full code-review comments and widget tests.

## Milestone 4: Organisms & Templates (`lib/ui/organisms/`, `lib/ui/templates/`)
- **Goal:** Build every pure Organism (`SalpakanBoard` with directional arrow overlay, `FormationEditor`, `PlaySheet`, `AccountSheet`, `WaitingRoomDialog`, `LockInRpsDialog`, `RulesCheatSheet`, `MoveLogSheet`, `RpsBattlePanel`, `ChooseFirstPanel`, `ActiveMatchPanel`, `FinishedMatchPanel`) and all 4 Templates (`AuthTemplate`, `HomeTemplate`, `BoardTemplate`, `EditorTemplate`).

## Milestone 5: Plain Flutter Controllers & Thin Pages (`lib/controllers/`, `lib/ui/pages/`)
- **Goal:** Build the 3 plain `ChangeNotifier` controllers (`AuthController`, `ThemeController`, `LobbyController` with single `matches` stream + Web notification fallback) and all 6 thin Pages (`SplashPage`, `AuthPage`, `HomePage`, `PresetsPage`, `SetupPage`, `MatchPage`), wired in `app.dart` and `main.dart`.

## Milestone 6: Native Android FCM Wiring & End-to-End Verification
- **Goal:** Wire conditional `google-services` Gradle plugin, `POST_NOTIFICATIONS`, and native `salpakan_matches` channel in `MainActivity.kt` (package `com.thristanity.Salpakan`), connect `PushService` to `GlobalKey<ScaffoldMessengerState>` floating `SnackBar`s and tap-to-open routing, and verify `flutter analyze`, `flutter test`, and a 2-account live playtest.