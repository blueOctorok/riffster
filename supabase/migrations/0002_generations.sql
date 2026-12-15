-- A generation is one request to the AI that came back with an answer.
-- Each account gets a fixed number a month. The count lives here, in
-- the database, because the app is on the player's own machine and a
-- changed app must not be able to reach it.
--
-- Nothing reads or writes this table directly. The three functions at
-- the bottom are the only way in, and each one acts for whoever is
-- signed in.

-- How many generations an account gets in a calendar month. This is
-- the one place that number is written.
create function generation_limit() returns integer
language sql immutable
set search_path = ''
as $$ select 10 $$;

create table generations (
  -- Also the ticket for giving it back. Whoever knows this id can
  -- return the generation, and only the site ever learns it. The app
  -- never does, so a changed app cannot refund itself.
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade,
  -- Handed to the app with the reply. The app checks every reply, and
  -- one that cannot be played is asked for again. This key lets that
  -- one second try ride on the same generation, once.
  retry_key uuid not null default gen_random_uuid(),
  retried boolean not null default false,
  created_at timestamptz not null default now()
);

create index generations_by_user_and_time on generations (user_id, created_at);

-- Row security on with no rule at all means no login can see or
-- change a row. The functions below can, because they run as the
-- table's owner ("security definer").
alter table generations enable row level security;
revoke all on table generations from anon, authenticated;

-- How many the signed-in player has left this month.
create function generations_left() returns integer
language sql stable security definer
set search_path = ''
as $$
  select greatest(0, public.generation_limit() - count(*)::integer)
  from public.generations
  where user_id = (select auth.uid())
    and created_at >= date_trunc('month', now());
$$;

-- Takes one generation for the signed-in player.
--
-- Comes back as { claim, retry, left }. `claim` is null when there
-- are none left this month. `retry` is the key for the one second
-- try. Passing a key that is still good uses that second try and
-- takes nothing new.
create function claim_generation(retry uuid default null) returns jsonb
language plpgsql security definer
set search_path = ''
as $$
declare
  player uuid := auth.uid();
  claimed public.generations;
begin
  if player is null then
    raise exception 'Not signed in' using errcode = '28000';
  end if;

  -- One claim at a time for each player. Without this, two requests
  -- sent in the same instant would both count nine and both take the
  -- tenth. The lock is let go when the function ends.
  perform pg_advisory_xact_lock(hashtextextended(player::text, 0));

  if retry is not null then
    update public.generations
    set retried = true
    where retry_key = retry
      and user_id = player
      and not retried
      and created_at > now() - interval '15 minutes'
    returning * into claimed;
    if found then
      return jsonb_build_object(
        'claim', claimed.id,
        'retry', null,
        'left', public.generations_left()
      );
    end if;
    -- A key that is used, old, or made up. The request is counted
    -- like any other.
  end if;

  if public.generations_left() = 0 then
    return jsonb_build_object('claim', null, 'retry', null, 'left', 0);
  end if;

  insert into public.generations (user_id) values (player)
  returning * into claimed;
  return jsonb_build_object(
    'claim', claimed.id,
    'retry', claimed.retry_key,
    'left', public.generations_left()
  );
end;
$$;

-- Gives a generation back, when the AI failed, declined, or ran out
-- of room. Comes back as how many are left.
create function return_generation(claim uuid) returns integer
language plpgsql security definer
set search_path = ''
as $$
begin
  delete from public.generations
  where id = claim and user_id = (select auth.uid());
  return public.generations_left();
end;
$$;

-- Supabase lets every role run a new function unless told otherwise.
-- These three are for a signed-in player only, and the limit is read
-- by nobody but the functions above.
revoke execute on function generation_limit() from public, anon, authenticated;
revoke execute on function generations_left() from public, anon;
revoke execute on function claim_generation(uuid) from public, anon;
revoke execute on function return_generation(uuid) from public, anon;
grant execute on function generations_left() to authenticated;
grant execute on function claim_generation(uuid) to authenticated;
grant execute on function return_generation(uuid) to authenticated;
