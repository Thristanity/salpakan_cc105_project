-- ============================================================================
-- MIGRATION: 002_service_role_grants
-- Repairs the service-role privileges the seven Edge Functions need on an
-- already-pushed database. Every statement is idempotent, so re-running it is
-- safe; the same grants also live in 001 for brand new projects.
-- ============================================================================

begin;

-- ----------------------------------------------------------------------------
-- 1. SCHEMA AND TABLE GRANTS
-- create-match failed with "permission denied for table profiles" because
-- service_role only held REFERENCES. The functions need the four DML
-- privileges on every table they read or write.
-- ----------------------------------------------------------------------------
grant usage on schema public to service_role;
grant select, insert, update, delete on public.profiles to service_role;
grant select, insert, update, delete on public.saved_formations to service_role;
grant select, insert, update, delete on public.matches to service_role;
grant select, insert, update, delete on public.matches_private to service_role;
grant select, insert, update, delete on public.player_views to service_role;
grant select, insert, update, delete on public.moves to service_role;

-- ----------------------------------------------------------------------------
-- 2. SEQUENCE GRANT
-- moves.id is a bigserial, so appending one move row also needs the sequence.
-- ----------------------------------------------------------------------------
grant usage, select on sequence public.moves_id_seq to service_role;

commit;
