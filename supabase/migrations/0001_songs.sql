-- The account's copy of a player's songs: a Build they named, a tab
-- they opened, a generation they kept. The app keeps its own copy on
-- the machine and plays from that. This one is what comes back after a
-- reinstall.
--
-- The body is the same JSON the app writes to its library folder.
-- song_id is the app's own id for a song: its title and instrument,
-- such as "low-road-bass". A guitar song and a bass song with one
-- title are two rows.
create table songs (
  user_id uuid not null references auth.users on delete cascade,
  song_id text not null,
  body jsonb not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, song_id)
);

-- With row security on and one rule, a login can only ever read or
-- write rows that carry its own id. The key that ships in the app is
-- public, so this rule is the only thing between one player's songs
-- and another's.
alter table songs enable row level security;

-- `(select auth.uid())` and not plain `auth.uid()`: wrapped in a
-- select, Postgres works the id out once for the query and not once
-- for every row.
create policy "own songs" on songs for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
