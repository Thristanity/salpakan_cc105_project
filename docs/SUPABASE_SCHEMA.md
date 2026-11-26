# Supabase Database Schema, RLS & Edge Functions (Squashed Baseline)

## 1. Tables (6 Tables, 0 Storage Buckets)

### `profiles`
- `id` (uuid, PK, references `auth.users` on delete cascade)
- `username` (text, unique, not null)
- `fcm_token` (text, nullable)
- `wins` (int, default 0), `losses` (int, default 0), `draws` (int, default 0)
- `created_at` (timestamptz, default now())
- **Trigger:** `handle_new_user()` creates a profile on signup, appending a short suffix if username collides.
- **Grants & RLS:**
  - `authenticated` can `SELECT (id, username, wins, losses, draws)` on all profiles (`fcm_token` is NOT selectable by clients).
  - `authenticated` can `UPDATE (username, fcm_token)` where `auth.uid() = id`.

### `saved_formations`
- `id` (uuid, PK, default gen_random_uuid())
- `user_id` (uuid, not null, references `profiles.id` on delete cascade)
- `name` (text, not null, length 1..30)
- `placements` (jsonb, not null — 21-element array of `{ rank, row, col }` normalized to rows 0..2)
- `created_at` (timestamptz, default now())
- **RLS:** Owner (`auth.uid() = user_id`) full CRUD.

### `matches` (Realtime Enabled)
- `id` (uuid, PK, default gen_random_uuid())
- `room_code` (text, unique, nullable — 6-char uppercase code for `ROOM`)
- `room_name` (text, nullable, max 80 chars — combined room title / public taunt)
- `match_type` (text, not null — `ROOM` | `PUBLIC`)
- `player_a` (uuid, not null, references `profiles.id`)
- `player_b` (uuid, nullable, references `profiles.id`)
- `status` (text, not null — `WAITING_FOR_OPPONENT`, `SETUP`, `RPS`, `CHOOSE_FIRST`, `ACTIVE`, `FINISHED`, `CANCELLED`)
- `player_a_ready` (bool, default false), `player_b_ready` (bool, default false)
- `rps_round` (int, default 1)
- `rps_a_ready_round` (int, default 0), `rps_b_ready_round` (int, default 0)
- `rps_winner` (uuid, nullable)
- `last_rps_reveal` (jsonb, nullable — `{ a_pick, b_pick, round }`)
- `current_turn_id` (uuid, nullable)
- `turn_deadline` (timestamptz, nullable — 72h from last turn start)
- `draw_offered_by` (uuid, nullable)
- `winner_id` (uuid, nullable)
- `win_reason` (text, nullable)
- `move_count` (int, default 0)
- `created_at` (timestamptz, default now()), `updated_at` (timestamptz, default now())
- **RLS:** `SELECT` allowed when `auth.uid() IN (player_a, player_b)` OR (`match_type = 'PUBLIC'` AND `status = 'WAITING_FOR_OPPONENT'`). Zero client writes.

### `matches_private` (LOCKED VAULT)
- `match_id` (uuid, PK, references `matches.id` on delete cascade)
- `board_state` (jsonb — full 8×9 board with true ranks and IDs)
- `rps_a_pick` (text, nullable), `rps_b_pick` (text, nullable)
- `pending_flag_win_player` (uuid, nullable)
- `complete_moves_no_challenge` (int, default 0)
- `perpetual_tracker` (jsonb)
- `updated_at` (timestamptz, default now())
- **RLS:** Enabled with **ZERO policies** and **ZERO grants** to `anon`/`authenticated`. Service role only.

### `player_views` (Realtime Enabled)
- `match_id` (uuid, references `matches.id` on delete cascade)
- `player_id` (uuid, references `profiles.id`)
- `board_view` (jsonb — own pieces with ranks, enemy pieces `rank: "UNKNOWN"` until `FINISHED`)
- `last_move_summary` (jsonb, nullable — `{ from, to, outcome, moved_by }`)
- `captured_own` (jsonb, default `'[]'::jsonb`)
- `captured_enemy_count` (int, default 0)
- `updated_at` (timestamptz, default now())
- **PK:** `(match_id, player_id)`.
- **RLS:** Only `auth.uid() = player_id` can `SELECT`. Zero client writes.

### `moves` (Fog-of-War Safe Text Move Log)
- `id` (bigserial, PK)
- `match_id` (uuid, references `matches.id` on delete cascade)
- `move_number` (int, not null)
- `player_id` (uuid, not null)
- `from_pos` (jsonb, not null — `{ row, col }`)
- `to_pos` (jsonb, not null — `{ row, col }`)
- `outcome` (text, not null — `MOVED` | `ATTACKER_WINS` | `DEFENDER_WINS` | `SPLIT`)
- `created_at` (timestamptz, default now())
- **Security:** NEVER stores piece ranks.
- **RLS:** Participants (`auth.uid() IN (player_a, player_b)` on parent match) can `SELECT`. Zero client writes.

### Realtime Publication
Add `public.matches` and `public.player_views` to `supabase_realtime`.

## 2. Edge Functions (7 Functions, Bearer JWT Required)
1. `create-match`: `{ matchType: "ROOM"|"PUBLIC", roomName?: string }` (checks 5-match cap, validates `roomName <= 80`, generates 6-char code for `ROOM`).
2. `join-match`: `{ roomCode?: string, matchId?: string }` (checks 5-match cap, claims `player_b`, sets `SETUP`, sends `match_joined` push).
3. `submit-setup`: `{ matchId, placements, rpsPick }` (validates 21 pieces + Round-1 RPS pick, merges into `matches_private`, resolves Round-1 RPS when both submit → `CHOOSE_FIRST` or `RPS` round 2, sends `rps_ready` push).
4. `submit-rps`: `{ matchId, pick }` (writes hidden pick + `rps_*_ready_round`, resolves tie or win → `CHOOSE_FIRST`, sends `rps_ready` push).
5. `choose-first-player`: `{ matchId, firstPlayerId }` (sets `ACTIVE`, 72h `turn_deadline`, initializes `player_views`, sends `your_turn` push).
6. `submit-move`: `{ matchId, from, to }` (runs `arbiter.ts`, updates vault + `matches` + `player_views` + `moves`, updates stats on finish, sends `your_turn` or `match_finished` push).
7. `match-action`: `{ matchId, action: "RESIGN"|"OFFER_DRAW"|"ACCEPT_DRAW"|"DECLINE_DRAW"|"CLAIM_TIMEOUT"|"CANCEL" }` (sends `draw_offered` or `match_finished` push).