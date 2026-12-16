-- Security and performance hardening (Supabase advisor findings).
-- Behaviour for the app stays the same.

begin;

-- 1. The archive/cleanup job runs via pg_cron (as supabase_admin). It is
--    SECURITY DEFINER and was callable by anyone through the API via the
--    default PUBLIC execute grant.
revoke execute on function public.wave_checkins_archive_and_cleanup() from public, anon, authenticated;

-- 2. RLS: evaluate auth.uid() once per statement instead of once per row
--    ((select auth.uid()) is cached as an initPlan), and scope the policies
--    to signed-in users. The app always signs in (anonymously), so it uses the
--    authenticated role; for anon, auth.uid() was null and nothing matched anyway.

-- user_profiles
drop policy if exists "user_profiles_select_own" on public.user_profiles;
create policy "user_profiles_select_own" on public.user_profiles
  for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "user_profiles_upsert_own" on public.user_profiles;
create policy "user_profiles_upsert_own" on public.user_profiles
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "user_profiles_update_own" on public.user_profiles;
create policy "user_profiles_update_own" on public.user_profiles
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- verified_sessions
drop policy if exists "verified_sessions_select_own" on public.verified_sessions;
create policy "verified_sessions_select_own" on public.verified_sessions
  for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "verified_sessions_insert_own" on public.verified_sessions;
create policy "verified_sessions_insert_own" on public.verified_sessions
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

-- wave_checkins (wave_checkins_select_public stays as is: public read)
drop policy if exists "wave_checkins_insert_own" on public.wave_checkins;
create policy "wave_checkins_insert_own" on public.wave_checkins
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "wave_checkins_update_own" on public.wave_checkins;
create policy "wave_checkins_update_own" on public.wave_checkins
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "wave_checkins_delete_own" on public.wave_checkins;
create policy "wave_checkins_delete_own" on public.wave_checkins
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- wave_history
drop policy if exists "wave_history_select_own" on public.wave_history;
create policy "wave_history_select_own" on public.wave_history
  for select to authenticated
  using ((select auth.uid()) = user_id);

-- 3. Indexes
-- Duplicates: covered by the leading column of an existing unique index.
drop index if exists public.wave_history_user_idx;       -- covered by wave_history_pkey (user_id, wave_id)
drop index if exists public.wave_checkins_wave_id_idx;   -- covered by wave_checkins_wave_id_user_id_key (wave_id, user_id)

-- Foreign key wave_checkins.user_id -> auth.users(id) had no index
-- (used by the own-row policies and by ON DELETE CASCADE).
create index if not exists wave_checkins_user_id_idx on public.wave_checkins (user_id);

commit;
