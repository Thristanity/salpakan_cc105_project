-- ============================================================================
-- MIGRATION: 001_initial_schema
-- Squashed baseline for Salpakan! (6 tables, 0 storage buckets, 0 social/chat).
-- Clients never write match rows: every mutation runs through an Edge Function
-- using the service role, and true piece ranks live only in matches_private.
-- ============================================================================

begin;

-- ----------------------------------------------------------------------------
-- 1. PROFILES (public read of identity + stats; fcm_token stays server-only)
-- ----------------------------------------------------------------------------
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  username text not null unique check (username ~ '^[A-Za-z0-9_]{3,20}$'),
  fcm_token text,
  wins integer not null default 0 check (wins >= 0),
  losses integer not null default 0 check (losses >= 0),
  draws integer not null default 0 check (draws >= 0),
  created_at timestamptz not null default now()
);

-- ----------------------------------------------------------------------------
-- 2. SIGNUP TRIGGER: create a profile from raw_user_meta_data.username
-- Adds a short suffix when the requested username is already taken.
-- ----------------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  base_username text;
  candidate text;
  suffix text;
  attempt integer;
begin
  -- 1. Read the requested username and keep only safe characters.
  base_username := coalesce(nullif(trim(new.raw_user_meta_data ->> 'username'), ''), 'player');
  base_username := regexp_replace(base_username, '[^A-Za-z0-9_]', '', 'g');

  -- 2. Fall back to a legal default when the request is too short.
  if length(base_username) < 3 then
    base_username := 'player';
  end if;
  base_username := left(base_username, 20);

  -- 3. Try the requested name, then up to five deterministic suffixed variants.
  candidate := base_username;
  for attempt in 1..5 loop
    exit when not exists (select 1 from public.profiles where username = candidate);
    suffix := substr(md5(new.id::text || attempt::text), 1, 4);
    candidate := left(base_username, 15) || '_' || suffix;
  end loop;

  -- 4. Insert once; a duplicate id (retried signup) is ignored.
  insert into public.profiles (id, username)
  values (new.id, candidate)
  on conflict (id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row
  execute function public.handle_new_user();

-- ----------------------------------------------------------------------------
-- 3. SAVED FORMATIONS (owner-scoped presets, placements normalized to rows 0-2)
-- ----------------------------------------------------------------------------
create table public.saved_formations (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 30),
  placements jsonb not null check (
    jsonb_typeof(placements) = 'array' and jsonb_array_length(placements) = 21
  ),
  created_at timestamptz not null default now()
);

-- ----------------------------------------------------------------------------
-- 4. MATCHES (public matchmaking state; never stores piece ranks)
-- ----------------------------------------------------------------------------
create table public.matches (
  id uuid primary key default gen_random_uuid(),
  room_code text unique check (room_code is null or room_code ~ '^[A-Z0-9]{6}$'),
  room_name text check (room_name is null or char_length(room_name) <= 80),
  match_type text not null check (match_type in ('ROOM', 'PUBLIC')),
  player_a uuid not null references public.profiles (id) on delete cascade,
  player_b uuid references public.profiles (id) on delete cascade,
  status text not null default 'WAITING_FOR_OPPONENT' check (
    status in (
      'WAITING_FOR_OPPONENT', 'SETUP', 'RPS', 'CHOOSE_FIRST',
      'ACTIVE', 'FINISHED', 'CANCELLED'
    )
  ),
  player_a_ready boolean not null default false,
  player_b_ready boolean not null default false,
  rps_round integer not null default 1 check (rps_round >= 1),
  rps_a_ready_round integer not null default 0 check (rps_a_ready_round >= 0),
  rps_b_ready_round integer not null default 0 check (rps_b_ready_round >= 0),
  -- Nullable player links use ON DELETE SET NULL so removing an account never
  -- blocks the cascade that removes the match itself.
  rps_winner uuid references public.profiles (id) on delete set null,
  last_rps_reveal jsonb,
  current_turn_id uuid references public.profiles (id) on delete set null,
  turn_deadline timestamptz,
  draw_offered_by uuid references public.profiles (id) on delete set null,
  winner_id uuid references public.profiles (id) on delete set null,
  win_reason text,
  move_count integer not null default 0 check (move_count >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint matches_distinct_players check (player_b is null or player_b <> player_a)
);

-- ----------------------------------------------------------------------------
-- 5. MATCHES_PRIVATE (LOCKED VAULT: board, hidden RPS picks, trackers)
-- RLS is enabled with ZERO policies and ZERO client grants on purpose.
-- ----------------------------------------------------------------------------
create table public.matches_private (
  match_id uuid primary key references public.matches (id) on delete cascade,
  board_state jsonb,
  rps_a_pick text check (rps_a_pick is null or rps_a_pick in ('ROCK', 'PAPER', 'SCISSORS')),
  rps_b_pick text check (rps_b_pick is null or rps_b_pick in ('ROCK', 'PAPER', 'SCISSORS')),
  pending_flag_win_player uuid,
  complete_moves_no_challenge integer not null default 0 check (complete_moves_no_challenge >= 0),
  perpetual_tracker jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

-- ----------------------------------------------------------------------------
-- 6. PLAYER VIEWS (per-player fog-of-war snapshot, Realtime enabled)
-- ----------------------------------------------------------------------------
create table public.player_views (
  match_id uuid not null references public.matches (id) on delete cascade,
  player_id uuid not null references public.profiles (id) on delete cascade,
  board_view jsonb not null default '[]'::jsonb,
  last_move_summary jsonb,
  captured_own jsonb not null default '[]'::jsonb,
  captured_enemy_count integer not null default 0 check (captured_enemy_count >= 0),
  updated_at timestamptz not null default now(),
  primary key (match_id, player_id)
);

-- ----------------------------------------------------------------------------
-- 7. MOVES (fog-of-war safe text log: coordinates + generic outcome only)
-- ----------------------------------------------------------------------------
create table public.moves (
  id bigserial primary key,
  match_id uuid not null references public.matches (id) on delete cascade,
  move_number integer not null check (move_number > 0),
  player_id uuid not null references public.profiles (id) on delete cascade,
  from_pos jsonb not null,
  to_pos jsonb not null,
  outcome text not null check (
    outcome in ('MOVED', 'ATTACKER_WINS', 'DEFENDER_WINS', 'SPLIT')
  ),
  created_at timestamptz not null default now(),
  constraint moves_unique_turn unique (match_id, move_number)
);

-- ----------------------------------------------------------------------------
-- 8. UPDATED_AT TRIGGERS (clock_timestamp keeps optimistic guards distinct)
-- ----------------------------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at := clock_timestamp();
  return new;
end;
$$;

create trigger matches_set_updated_at
  before update on public.matches
  for each row execute function public.set_updated_at();

create trigger matches_private_set_updated_at
  before update on public.matches_private
  for each row execute function public.set_updated_at();

create trigger player_views_set_updated_at
  before update on public.player_views
  for each row execute function public.set_updated_at();

-- ----------------------------------------------------------------------------
-- 9. COLUMN-SCOPED GRANTS
-- fcm_token is never selectable by clients and stats are never client-writable.
-- ----------------------------------------------------------------------------
revoke all on table public.profiles from anon, authenticated;
grant select (id, username, wins, losses, draws) on public.profiles to authenticated;
grant update (username, fcm_token) on public.profiles to authenticated;

revoke all on table public.saved_formations from anon, authenticated;
grant select, insert, update, delete on public.saved_formations to authenticated;

revoke all on table public.matches from anon, authenticated;
grant select on public.matches to authenticated;

revoke all on table public.player_views from anon, authenticated;
grant select on public.player_views to authenticated;

revoke all on table public.moves from anon, authenticated;
grant select on public.moves to authenticated;

-- The vault is service-role only: no grants for anon/authenticated at all.
revoke all on table public.matches_private from anon, authenticated;

-- ----------------------------------------------------------------------------
-- 9b. SERVICE-ROLE GRANTS (the role every Edge Function runs as)
-- Each table the functions touch keeps an explicit grant instead of relying on
-- project defaults: a missing default surfaces at runtime as
-- "permission denied for table <name>" on the first query of a function.
-- ----------------------------------------------------------------------------
grant usage on schema public to service_role;
grant select, insert, update, delete on public.profiles to service_role;
grant select, insert, update, delete on public.saved_formations to service_role;
grant select, insert, update, delete on public.matches to service_role;
grant select, insert, update, delete on public.matches_private to service_role;
grant select, insert, update, delete on public.player_views to service_role;
grant select, insert, update, delete on public.moves to service_role;
grant usage, select on sequence public.moves_id_seq to service_role;

-- ----------------------------------------------------------------------------
-- 10. ROW LEVEL SECURITY
-- ----------------------------------------------------------------------------
alter table public.profiles enable row level security;
alter table public.matches enable row level security;
alter table public.matches_private enable row level security;
alter table public.player_views enable row level security;
alter table public.saved_formations enable row level security;
alter table public.moves enable row level security;

create policy "Signed-in players read profiles"
  on public.profiles for select
  to authenticated
  using (true);

create policy "Players update their own profile"
  on public.profiles for update
  to authenticated
  using (auth.uid() = id)
  with check (auth.uid() = id);

create policy "Owners read their saved formations"
  on public.saved_formations for select
  to authenticated
  using (auth.uid() = user_id);

create policy "Owners insert their saved formations"
  on public.saved_formations for insert
  to authenticated
  with check (auth.uid() = user_id);

create policy "Owners update their saved formations"
  on public.saved_formations for update
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create policy "Owners delete their saved formations"
  on public.saved_formations for delete
  to authenticated
  using (auth.uid() = user_id);

create policy "Players read their matches or open public challenges"
  on public.matches for select
  to authenticated
  using (
    auth.uid() = player_a
    or auth.uid() = player_b
    or (match_type = 'PUBLIC' and status = 'WAITING_FOR_OPPONENT')
  );

create policy "Players read their own board view"
  on public.player_views for select
  to authenticated
  using (auth.uid() = player_id);

create policy "Players read the move log of their matches"
  on public.moves for select
  to authenticated
  using (
    exists (
      select 1
      from public.matches
      where matches.id = moves.match_id
        and (matches.player_a = auth.uid() or matches.player_b = auth.uid())
    )
  );

-- matches_private intentionally has ZERO policies (service role only).

-- ----------------------------------------------------------------------------
-- 11. INDEXES (lobby list, room lookup, move log replay)
-- ----------------------------------------------------------------------------
create index matches_player_a_status_idx on public.matches (player_a, status);
create index matches_player_b_status_idx on public.matches (player_b, status);
create index matches_open_public_idx
  on public.matches (created_at desc)
  where match_type = 'PUBLIC' and status = 'WAITING_FOR_OPPONENT';
create index saved_formations_user_idx on public.saved_formations (user_id);
create index moves_match_number_idx on public.moves (match_id, move_number);

-- ----------------------------------------------------------------------------
-- 12. ATOMIC STATS UPDATE (called only by Edge Functions with the service role)
-- p_winner NULL means a draw, so both profiles receive a draw.
-- ----------------------------------------------------------------------------
create or replace function public.record_match_stats(
  p_player_a uuid,
  p_player_b uuid,
  p_winner uuid
)
returns void
language sql
security definer
set search_path = public
as $$
  update public.profiles
  set wins = wins + case when id = p_winner then 1 else 0 end,
      losses = losses + case when p_winner is not null and id <> p_winner then 1 else 0 end,
      draws = draws + case when p_winner is null then 1 else 0 end
  where id in (p_player_a, p_player_b);
$$;

-- Internal helpers must not be callable through the Data API.
revoke all on function public.handle_new_user() from public, anon, authenticated;
revoke all on function public.set_updated_at() from public, anon, authenticated;
revoke all on function public.record_match_stats(uuid, uuid, uuid) from public, anon, authenticated;
grant execute on function public.record_match_stats(uuid, uuid, uuid) to service_role;

-- ----------------------------------------------------------------------------
-- 13. REALTIME PUBLICATION (idempotent so repeated pushes stay safe)
-- ----------------------------------------------------------------------------
alter table public.matches replica identity full;
alter table public.player_views replica identity full;

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'matches'
  ) then
    alter publication supabase_realtime add table public.matches;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'player_views'
  ) then
    alter publication supabase_realtime add table public.player_views;
  end if;
end;
$$;

commit;
