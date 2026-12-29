-- HZA Arcade shared player accounts + global XP leaderboard
-- Run this whole file in Supabase Dashboard > SQL Editor.
create extension if not exists pgcrypto;

create table if not exists public.arcade_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text not null unique,
  total_xp integer not null default 0 check (total_xp >= 0),
  games_played integer not null default 0 check (games_played >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint username_format check (username ~ '^[A-Za-z0-9_]{3,16}$')
);

create table if not exists public.arcade_xp_events (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.arcade_profiles(id) on delete cascade,
  xp integer not null check (xp between 1 and 20),
  game_id text not null,
  created_at timestamptz not null default now()
);

create index if not exists arcade_xp_events_created_at_idx on public.arcade_xp_events(created_at desc);
create index if not exists arcade_xp_events_user_id_idx on public.arcade_xp_events(user_id);

alter table public.arcade_profiles enable row level security;
alter table public.arcade_xp_events enable row level security;

drop policy if exists "Public can view arcade profiles" on public.arcade_profiles;
create policy "Public can view arcade profiles" on public.arcade_profiles for select using (true);
drop policy if exists "Players can update their own profile" on public.arcade_profiles;
create policy "Players can update their own profile" on public.arcade_profiles for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);
drop policy if exists "Public can view XP events" on public.arcade_xp_events;
create policy "Public can view XP events" on public.arcade_xp_events for select using (true);

revoke all on public.arcade_profiles from anon, authenticated;
grant select on public.arcade_profiles to anon, authenticated;
grant update (username) on public.arcade_profiles to authenticated;
revoke all on public.arcade_xp_events from anon, authenticated;
grant select on public.arcade_xp_events to anon, authenticated;

create or replace function public.create_arcade_profile()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  desired text;
begin
  desired := coalesce(new.raw_user_meta_data ->> 'username', 'player_' || substr(new.id::text, 1, 8));
  desired := regexp_replace(desired, '[^A-Za-z0-9_]', '', 'g');
  if length(desired) < 3 then desired := 'player_' || substr(new.id::text, 1, 8); end if;
  insert into public.arcade_profiles(id, username)
  values (new.id, left(desired, 16))
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created_arcade on auth.users;
create trigger on_auth_user_created_arcade after insert on auth.users
for each row execute procedure public.create_arcade_profile();

create or replace function public.award_arcade_xp(p_game_id text)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  recent_count integer;
  new_xp integer;
  new_games integer;
begin
  if uid is null then raise exception 'Sign in to save arcade progress.'; end if;
  if p_game_id is null or p_game_id !~ '^[a-z0-9_-]{1,32}$' then raise exception 'Invalid game.'; end if;
  select count(*) into recent_count from public.arcade_xp_events
    where user_id = uid and created_at > now() - interval '1 hour';
  if recent_count >= 30 then raise exception 'You have reached the hourly XP limit. Try again later.'; end if;
  if exists(select 1 from public.arcade_xp_events where user_id = uid and created_at > now() - interval '10 seconds') then
    raise exception 'Please wait a few seconds before launching another game.';
  end if;
  insert into public.arcade_xp_events(user_id, xp, game_id) values(uid, 20, p_game_id);
  update public.arcade_profiles set total_xp = total_xp + 20, games_played = games_played + 1, updated_at = now()
    where id = uid returning total_xp, games_played into new_xp, new_games;
  return jsonb_build_object('total_xp', new_xp, 'games_played', new_games);
end;
$$;
revoke all on function public.award_arcade_xp(text) from public, anon;
grant execute on function public.award_arcade_xp(text) to authenticated;

create or replace view public.arcade_global_leaderboard
with (security_invoker = true) as
select id, username, total_xp, games_played, created_at
from public.arcade_profiles;

grant select on public.arcade_global_leaderboard to anon, authenticated;

-- Note: this is an XP leaderboard with basic server-side rate limits,
-- not a cheat-proof competitive game-score system. Individual game scores
-- need server-validated scoring logic before they should be ranked globally.
