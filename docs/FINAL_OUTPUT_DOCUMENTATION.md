# CC 105 Final Output Documentation

### 1. COVER

- **App Name:** Salpakan!
- **Group Name:** [FILL IN]
- **Section:** [FILL IN: A or B]

| # | Member Name | Role | GitHub Username |
|---|---|---|---|
| 1 | [FILL IN] | [FILL IN] | [FILL IN] |
| 2 | [FILL IN] | [FILL IN] | [FILL IN] |
| 3 | [FILL IN] | [FILL IN] | [FILL IN] |
| 4 | [FILL IN] | [FILL IN] | [FILL IN] |

### 2. PROBLEM STATEMENT

Friends who like Game of the Generals often live far apart. They cannot play if no one owns a board or can act as an arbiter. They also cannot play if their free time does not match. Salpakan! lets two friends set up and finish a match from their phones at different times, while the server enforces the rules and hides enemy ranks.

### 3. TEST LOG

| # | Feature Tested | Steps | Expected | Actual | Fix/Status | Written By (Student/AI) |
|---|---|---|---|---|---|---|
| 1 | Arbiter challenge rules | Run `deno test` on `arbiter_test.ts` | Higher officer wins. Spy beats generals. Flag beats spy. | All challenge cases matched the rules. | Pass. `deno check` clean. | AI |
| 2 | Fog of War masking | Call `sanitizeBoard` for each viewer | Enemy ranks show `UNKNOWN`. Own ranks stay visible. | Masking matched the match status rules. | Pass | AI |
| 3 | Formation validation | Submit 20 pieces and out-of-row pieces | Bad setups rejected with clear issue codes. | Every bad setup was rejected. | Pass | AI |
| 4 | Formation randomizer | Randomize with a seeded `Random` in a unit test | 21 pieces placed. 6 holes move. Roster counts stay the same. | Counts stayed correct. Holes moved. | Pass | AI |
| 5 | Lobby grouping and cap | Feed mixed match statuses to `LobbyController` | Order: Your Turn, Action Needed, Waiting. Cap at 5. | Order and cap were correct. | Pass | AI |
| 6 | Push routing | Emit setup and match tap events | `SetupPage` or `MatchPage` opens for the right match. | Each event opened the right page. | Pass | AI |
| 7 | Randomize formation | Tap Randomize 3 times in Setup | Empty squares change on every tap. | The same 6 squares stayed empty. | Fixed: shuffle 27 squares, then deal 21. Test added. | Student |
| 8 | Create Room | Sign in. Tap Play Now. Create Room. | Match row is created. Lobby opens. | Error: `permission denied for table profiles`. | Fixed: added service_role grants in `002`. Rechecked in SQL Editor. | Student |
| 9 | RPS Round 2 tie | Both players tie Round 1. Both tie Round 2. | Pick grid resets for Round 2. | Both players were locked. Match deadlocked. | Fixed: round-scoped picks and reveal check. Tests added. | Student |
| 10 | Win/Loss stats | Finish a match. Return Home. | Wins and losses update right away. | Old stats stayed until app restart. | Fixed: refresh own profile on finish and resume. Test added. | Student |
| 11 | Android push token | Install APK. Sign in. Check `profiles.fcm_token`. | Token is saved after the permission prompt. | Token stayed NULL. `register()` threw "API disabled". | Fixed: added `firebase_messaging_installation_id_enabled`. Rebuilt APK. | Student |

### 4. AI USAGE LOG

| Task | Prompt (summary) | What the AI Gave | Problem Found (or "none") | How You Verified / Fixed It |
|---|---|---|---|---|
| Database schema and RLS | "Design 6 tables. Clients never write match rows. Keep all ranks in `matches_private`." | `001_initial_schema.sql`: tables, triggers, column grants, RLS, and Realtime publication. | `create-match` failed with `permission denied for table profiles`. The service role only had `REFERENCES`. | Added `002_service_role_grants.sql`. Ran the grants in the SQL Editor. Retested room creation live. |
| Arbiter game engine | "Write a pure TypeScript arbiter for an 8x9 board, 21 pieces, spy and flag rules, 30-move and perpetual draws, and fog masking." | `arbiter.ts` plus Deno tests for setup, moves, challenges, RPS, and masking. | none | `deno test` and `deno check` passed. Re-ran them after each function change. |
| Formation randomizer | "Add Randomize that keeps 21 pieces and 6 empty squares." | `FormationDraft.randomize(Random)` and the editor hook. | First version left the same 6 squares empty on every tap. It shuffled ranks but not squares. | Wrote a seeded unit test for hole movement and roster counts. Ran `flutter test`. Retested on the setup screen. |
| RPS tie flow | "Support Round 1 setup RPS and later tie rounds. Never deadlock." | `submit-rps`, tie notifications, and round-aware panel logic. | A Round 2 tie locked both players. The old Round 1 reveal also hid the new pick grid. | Added round checks in `MatchModel` and the panel. Added model, widget, and page tests. Played a live Round 2 tie. |
| Lobby stats refresh | "Update wins, losses, and draws as soon as a match finishes." | `LobbyController.refreshOwnProfile()` and finish detection. | Stats stayed stale until the app restarted. | Added a controller test with a newly finished match. Checked the stats strip on Chrome and Android. |
| Android FCM setup | "Use `firebase_messaging` for system pushes only. No local notification package." | `PushService`, the `MainActivity` channel, and the manifest entries. | Push token stayed NULL. `register()` threw "API disabled". | Added `firebase_messaging_installation_id_enabled=true`. Rebuilt the APK and checked `profiles.fcm_token` in the SQL Editor. |
| Atomic UI and widget tests | "Build the 5-layer UI. Keep pages thin. Add widget tests for each layer." | Atoms, molecules, organisms, templates, pages, and widget tests. | none | `flutter analyze` and `flutter test` passed. Checked each widget on Chrome and Android. |

### 5. INTEGRATIONS

| Integration | Why Needed | Reason why you used this feature instead of alternatives |
|---|---|---|
| Supabase Auth | Players need accounts and a safe login. | It comes with Supabase and gives a JWT that RLS can read. A custom login server or Firebase Auth would add another system and another token to connect. |
| Supabase PostgreSQL + RLS | Store profiles and matches. Hide enemy pieces and private rows. | One SQL database with foreign keys, checks, and row rules. Firestore cannot match SQL joins and column grants as cleanly. A custom API would need its own server. `matches_private` has zero client policies. |
| Supabase Realtime | Update the lobby and board without a manual refresh. | It is built into Supabase and watches the same tables. Polling would waste requests and feel slow. A custom WebSocket server would add code and hosting. |
| Supabase Edge Functions (Deno) | Run the Arbiter on the server so ranks never reach the phone. | Rules inside Flutter could be read or changed by a player. A separate Node server needs hosting and admin rights. Deno functions deploy with the Supabase CLI and use the service role safely. |
| Firebase Cloud Messaging (FCM) | Notify a player when the app is closed. | FCM is the standard Android push service and works with `firebase_messaging`. Local notifications only fire while the app runs. Polling cannot wake a closed app. |

