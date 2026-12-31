-- TN Dice Companion: accounts, friends, communities, shared games and tables.
-- Paste the whole file in the SQL Editor of Supabase and press Run. It can be run again safely.
--
-- Nobody reads or writes anything without an account. The app only reads tables, every change
-- goes through one of the functions below, which check who is asking.

begin;

create schema if not exists private;

-- ------------------------------------------------------------------ tables

create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  username text not null check (username ~ '^[a-z0-9_.]{3,20}$'),
  created_at timestamptz not null default now()
);
create unique index if not exists profiles_username on public.profiles (username);
-- What a user wants to be called. Friends are still found by the username.
alter table public.profiles add column if not exists display_name text
  check (char_length(display_name) between 2 and 40);

create table if not exists public.friendships (
  requester_id uuid not null references public.profiles (id) on delete cascade,
  addressee_id uuid not null references public.profiles (id) on delete cascade,
  is_accepted boolean not null default false,
  created_at timestamptz not null default now(),
  primary key (requester_id, addressee_id),
  check (requester_id <> addressee_id)
);
create unique index if not exists friendships_pair on public.friendships
  (least(requester_id, addressee_id), greatest(requester_id, addressee_id));

create table if not exists public.communities (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 2 and 40),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now()
);

-- Kept apart, only the owner reads it.
create table if not exists public.community_codes (
  community_id uuid primary key references public.communities (id) on delete cascade,
  code text not null unique
);

-- The access of the app to BGG, which the owner may share with the members.
create table if not exists public.community_tokens (
  community_id uuid primary key references public.communities (id) on delete cascade,
  token text not null check (token ~ '^[[:graph:]]+$' and char_length(token) between 8 and 500),
  updated_at timestamptz not null default now()
);

create table if not exists public.community_members (
  community_id uuid not null references public.communities (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  shares_games boolean not null default true,
  joined_at timestamptz not null default now(),
  primary key (community_id, user_id)
);
create index if not exists community_members_user on public.community_members (user_id);

create table if not exists public.community_invites (
  community_id uuid not null references public.communities (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  invited_by uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (community_id, user_id)
);

create table if not exists public.shared_games (
  user_id uuid not null references public.profiles (id) on delete cascade,
  game_id text not null check (char_length(game_id) <= 64),
  name text not null check (char_length(name) <= 200),
  min_players int,
  max_players int,
  minutes int,
  is_expansion boolean not null default false,
  primary key (user_id, game_id)
);

-- Added later
alter table public.shared_games add column if not exists image_url text;
-- The game that an expansion belongs to, when its owner has picked one by hand
alter table public.shared_games add column if not exists base_game_id text;

-- Plays that members took part in, as recorded on the phone of one of them.
alter table public.community_members
  add column if not exists shares_plays boolean not null default true;
create table if not exists public.shared_plays (
  recorder_id uuid not null references public.profiles (id) on delete cascade,
  play_id text not null check (char_length(play_id) <= 64),
  game_id text not null check (char_length(game_id) <= 64),
  game_name text not null check (char_length(game_name) <= 200),
  image_url text,
  is_coop boolean not null,
  is_lowest boolean not null,
  played_at timestamptz not null,
  seconds int not null,
  players jsonb not null check (
    jsonb_typeof(players) = 'array' and octet_length(players::text) <= 10000
  ),
  primary key (recorder_id, play_id)
);
-- Added later
alter table public.shared_plays add column if not exists notes jsonb not null default '[]';
alter table public.shared_plays add column if not exists expansions jsonb not null default '[]';

-- The pictures themselves are files in the storage, named after the community and the photo.
create table if not exists public.photos (
  id uuid primary key default gen_random_uuid(),
  community_id uuid not null references public.communities (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  game_id text check (char_length(game_id) <= 64),
  game_name text not null default '' check (char_length(game_name) <= 200),
  caption text not null default '' check (char_length(caption) <= 500),
  taken_at timestamptz not null,
  player_ids uuid[] not null default '{}' check (cardinality(player_ids) <= 50),
  size int not null check (size between 1 and 2097152),
  created_at timestamptz not null default now()
);
create index if not exists photos_community on public.photos (community_id);

-- Whether the user also shows the plays without any other member. Null until they were asked.
alter table public.community_members add column if not exists shares_all_plays boolean;

-- The photo of a user or the logo of a community, small enough to live in the database. A new
-- picture gets a new id, so the phones know when to load it again.
create table if not exists public.pictures (
  id uuid primary key default gen_random_uuid(),
  user_id uuid unique references public.profiles (id) on delete cascade,
  community_id uuid unique references public.communities (id) on delete cascade,
  image text not null check (char_length(image) between 100 and 150000),
  check ((user_id is null) <> (community_id is null))
);

-- The photos that the recorder of plays has of the players on their phone. Members without a photo
-- of their own are shown with it, and so is everybody without an account.
create table if not exists public.player_photos (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  player_key text not null check (char_length(player_key) <= 64),
  name text not null check (char_length(name) <= 60),
  user_id uuid references public.profiles (id) on delete set null,
  image text not null check (char_length(image) between 100 and 150000),
  unique (owner_id, player_key)
);
alter table public.profiles add column if not exists picture_id uuid;
alter table public.communities add column if not exists picture_id uuid;

-- Links to videos about a game.
create table if not exists public.guides (
  id uuid primary key default gen_random_uuid(),
  community_id uuid not null references public.communities (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  game_id text check (char_length(game_id) <= 64),
  game_name text not null check (char_length(game_name) between 1 and 200),
  url text not null check (url ~ '^https://[^[:space:]]+$' and char_length(url) <= 500),
  title text not null check (char_length(title) between 1 and 200),
  language text not null default '' check (char_length(language) <= 8),
  created_at timestamptz not null default now()
);
create index if not exists guides_community on public.guides (community_id);

create table if not exists public.game_tables (
  id uuid primary key default gen_random_uuid(),
  community_id uuid not null references public.communities (id) on delete cascade,
  host_id uuid not null references public.profiles (id) on delete cascade,
  game_id text check (char_length(game_id) <= 64),
  game_name text not null check (char_length(game_name) between 1 and 200),
  starts_at timestamptz not null,
  location text not null default '' check (char_length(location) <= 200),
  notes text not null default '' check (char_length(notes) <= 1000),
  seats int not null check (seats between 2 and 30),
  visibility text not null check (visibility in ('open', 'closed', 'hidden')),
  is_cancelled boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists game_tables_community on public.game_tables (community_id, starts_at);

create table if not exists public.table_players (
  table_id uuid not null references public.game_tables (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  status text not null check (status in ('invited', 'joined', 'waiting', 'declined')),
  updated_at timestamptz not null default clock_timestamp(),
  primary key (table_id, user_id)
);

-- What the players of a table can vote for: other dates or other games.
create table if not exists public.table_options (
  id uuid primary key default gen_random_uuid(),
  table_id uuid not null references public.game_tables (id) on delete cascade,
  kind text not null check (kind in ('date', 'game')),
  starts_at timestamptz,
  game_id text check (char_length(game_id) <= 64),
  game_name text check (char_length(game_name) between 1 and 200),
  created_at timestamptz not null default now(),
  check ((kind = 'date') = (starts_at is not null)),
  check ((kind = 'game') = (game_name is not null))
);
create index if not exists table_options_table on public.table_options (table_id);
-- Added later: the player who has proposed it, null for the choices of the host
alter table public.table_options
  add column if not exists proposed_by uuid references public.profiles (id) on delete set null;

create table if not exists public.table_votes (
  option_id uuid not null references public.table_options (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default clock_timestamp(),
  primary key (option_id, user_id)
);

-- ------------------------------------------------------------------ who may see what

create or replace function private.is_member(p_community uuid, p_user uuid default auth.uid())
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.community_members
    where community_id = p_community and user_id = p_user
  );
$$;

create or replace function private.can_see_community(p_community uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select private.is_member(p_community) or exists (
    select 1 from public.community_invites
    where community_id = p_community and user_id = auth.uid()
  );
$$;

create or replace function private.can_see_table(p_table uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.game_tables t
    where t.id = p_table
      and private.is_member(t.community_id)
      and (
        t.visibility <> 'hidden'
        or t.host_id = auth.uid()
        or exists (
          select 1 from public.table_players p
          where p.table_id = t.id and p.user_id = auth.uid()
        )
      )
  );
$$;

create or replace function private.can_see_option(p_option uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.table_options o
    where o.id = p_option and private.can_see_table(o.table_id)
  );
$$;

create or replace function private.can_see_plays_of(p_user uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.community_members mine
    join public.community_members theirs using (community_id)
    where mine.user_id = auth.uid() and theirs.user_id = p_user and theirs.shares_plays
  );
$$;

create or replace function private.can_see_profile(p_user uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select p_user = auth.uid()
    or exists (
      select 1 from public.friendships
      where (requester_id = p_user and addressee_id = auth.uid())
         or (addressee_id = p_user and requester_id = auth.uid())
    )
    or exists (
      select 1 from public.community_members mine
      join public.community_members theirs using (community_id)
      where mine.user_id = auth.uid() and theirs.user_id = p_user
    )
    or exists (
      select 1 from public.community_invites
      where user_id = auth.uid() and invited_by = p_user
    )
    or exists (
      select 1 from public.community_invites i
      where i.user_id = p_user and private.is_member(i.community_id)
    );
$$;

do $$
declare
  v_table text;
begin
  foreach v_table in array array[
    'profiles', 'friendships', 'communities', 'community_codes', 'community_members',
    'community_invites', 'shared_games', 'shared_plays', 'photos', 'guides', 'game_tables',
    'table_players', 'table_options', 'table_votes', 'community_tokens', 'pictures', 'player_photos'
  ] loop
    execute format('alter table public.%I enable row level security', v_table);
    execute format('drop policy if exists "read" on public.%I', v_table);
    execute format('revoke all on public.%I from anon, authenticated, public', v_table);
    execute format('grant select on public.%I to authenticated', v_table);
  end loop;
end;
$$;

create policy "read" on public.profiles for select to authenticated
  using (private.can_see_profile(id));
create policy "read" on public.friendships for select to authenticated
  using (auth.uid() in (requester_id, addressee_id));
create policy "read" on public.communities for select to authenticated
  using (private.can_see_community(id));
create policy "read" on public.pictures for select to authenticated
  using (private.can_see_profile(user_id) or private.can_see_community(community_id));
create policy "read" on public.player_photos for select to authenticated
  using (owner_id = auth.uid() or private.can_see_plays_of(owner_id));
create policy "read" on public.community_codes for select to authenticated
  using (exists (
    select 1 from public.communities c where c.id = community_id and c.owner_id = auth.uid()
  ));
create policy "read" on public.community_tokens for select to authenticated
  using (private.is_member(community_id));
create policy "read" on public.community_members for select to authenticated
  using (private.is_member(community_id));
create policy "read" on public.community_invites for select to authenticated
  using (user_id = auth.uid() or private.is_member(community_id));
-- The games of others come from the community_games function
create policy "read" on public.shared_games for select to authenticated
  using (user_id = auth.uid());
create policy "read" on public.shared_plays for select to authenticated
  using (recorder_id = auth.uid());
create policy "read" on public.photos for select to authenticated
  using (private.is_member(community_id) or user_id = auth.uid());
create policy "read" on public.guides for select to authenticated
  using (private.is_member(community_id));
create policy "read" on public.game_tables for select to authenticated
  using (private.can_see_table(id));
create policy "read" on public.table_players for select to authenticated
  using (private.can_see_table(table_id));
create policy "read" on public.table_options for select to authenticated
  using (private.can_see_table(table_id));
create policy "read" on public.table_votes for select to authenticated
  using (private.can_see_option(option_id));

-- ------------------------------------------------------------------ helpers

create or replace function private.me()
returns uuid language plpgsql stable security definer set search_path = '' as $$
begin
  if not exists (select 1 from public.profiles where id = auth.uid()) then
    raise exception 'no_profile';
  end if;
  return auth.uid();
end;
$$;

create or replace function private.require_member(p_community uuid)
returns void language plpgsql stable security definer set search_path = '' as $$
begin
  if not private.is_member(p_community) then
    raise exception 'not_member';
  end if;
end;
$$;

create or replace function private.require_owner(p_community uuid)
returns void language plpgsql stable security definer set search_path = '' as $$
begin
  if not exists (
    select 1 from public.communities where id = p_community and owner_id = auth.uid()
  ) then
    raise exception 'not_owner';
  end if;
end;
$$;

create or replace function private.new_code()
returns text language sql volatile set search_path = '' as $$
  select upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 10));
$$;

create or replace function private.find_user(p_username text)
returns uuid language plpgsql stable security definer set search_path = '' as $$
declare
  v_user uuid;
begin
  select id into v_user from public.profiles where username = lower(trim(p_username));
  if v_user is null then
    raise exception 'user_not_found';
  end if;
  return v_user;
end;
$$;

-- Gives the free seats to the ones who have been waiting the longest.
create or replace function private.fill_seats(p_table uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_free int;
begin
  select t.seats - (
    select count(*) from public.table_players p where p.table_id = t.id and p.status = 'joined'
  ) into v_free from public.game_tables t where t.id = p_table for update;
  if v_free > 0 then
    update public.table_players set status = 'joined'
    where table_id = p_table and user_id in (
      select user_id from public.table_players
      where table_id = p_table and status = 'waiting'
      order by updated_at limit v_free
    );
  end if;
end;
$$;

-- Whoever isn't coming has no say in the date or the game.
create or replace function private.forget_votes(p_table uuid, p_user uuid)
returns void language sql security definer set search_path = '' as $$
  delete from public.table_votes v using public.table_options o
  where o.id = v.option_id and o.table_id = p_table and v.user_id = p_user;
$$;

-- What a player leaves behind when leaving a community.
create or replace function private.remove_from_community(p_community uuid, p_user uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_table uuid;
begin
  update public.game_tables set is_cancelled = true
  where community_id = p_community and host_id = p_user and starts_at > now();
  for v_table in
    select t.id from public.game_tables t
    join public.table_players p on p.table_id = t.id
    where t.community_id = p_community and p.user_id = p_user and t.starts_at > now()
  loop
    delete from public.table_players where table_id = v_table and user_id = p_user;
    perform private.fill_seats(v_table);
  end loop;
  -- Votes don't need a seat
  delete from public.table_votes v
  using public.table_options o, public.game_tables t
  where o.id = v.option_id and t.id = o.table_id and t.community_id = p_community
    and v.user_id = p_user;
  delete from public.community_members where community_id = p_community and user_id = p_user;
end;
$$;

-- ------------------------------------------------------------------ account

create or replace function public.create_profile(p_username text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then
    raise exception 'no_profile';
  end if;
  if lower(trim(p_username)) !~ '^[a-z0-9_.]{3,20}$' then
    raise exception 'invalid_username';
  end if;
  insert into public.profiles (id, username) values (auth.uid(), lower(trim(p_username)));
exception when unique_violation then
  raise exception 'username_taken';
end;
$$;

create or replace function public.set_display_name(p_name text)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_name text := trim(regexp_replace(p_name, '\s+', ' ', 'g'));
begin
  if v_name is null or char_length(v_name) not between 2 and 40 or v_name ~ '[[:cntrl:]]' then
    raise exception 'invalid_name';
  end if;
  update public.profiles set display_name = v_name where id = auth.uid();
  if not found then
    raise exception 'no_profile';
  end if;
end;
$$;

-- A new photo gets a new id, so that nobody has to look for changes.
create or replace function public.share_player_photo(
  p_key text, p_name text, p_user uuid, p_image text
)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
begin
  if p_image is null or p_image !~ '^/9j/[A-Za-z0-9+/]+={0,2}$'
    or char_length(p_image) not between 100 and 150000 then
    raise exception 'invalid_picture';
  end if;
  delete from public.player_photos where owner_id = v_me and player_key = p_key;
  if (select count(*) from public.player_photos where owner_id = v_me) >= 300 then
    raise exception 'too_many';
  end if;
  insert into public.player_photos (owner_id, player_key, name, user_id, image)
  values (
    v_me, p_key, left(trim(p_name), 60),
    (select id from public.profiles where id = p_user), p_image
  );
end;
$$;

-- Removes the photos of all other players.
create or replace function public.keep_player_photos(p_keys text[])
returns void language sql security definer set search_path = '' as $$
  delete from public.player_photos
  where owner_id = auth.uid() and not (player_key = any (coalesce(p_keys, '{}')));
$$;

-- The photo of the user, or the logo of a community of theirs. No image takes it away.
create or replace function public.set_picture(p_community uuid, p_image text)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
  v_id uuid;
begin
  if p_community is not null then
    perform private.require_owner(p_community);
    v_me := null;
  end if;
  -- Only JPEG
  if p_image is not null and (
    p_image !~ '^/9j/[A-Za-z0-9+/]+={0,2}$' or char_length(p_image) not between 100 and 150000
  ) then
    raise exception 'invalid_picture';
  end if;
  delete from public.pictures where user_id = v_me or community_id = p_community;
  if p_image is not null then
    insert into public.pictures (user_id, community_id, image)
    values (v_me, p_community, p_image) returning id into v_id;
  end if;
  update public.profiles set picture_id = v_id where id = v_me;
  update public.communities set picture_id = v_id where id = p_community;
end;
$$;

create or replace function public.delete_account()
returns void language plpgsql security definer set search_path = '' as $$
begin
  if exists (
    select 1 from public.communities c
    join public.community_members m on m.community_id = c.id and m.user_id <> c.owner_id
    where c.owner_id = auth.uid()
  ) then
    raise exception 'still_owner';
  end if;
  perform private.remove_from_community(community_id, user_id)
  from public.community_members where user_id = auth.uid();
  delete from auth.users where id = auth.uid();
end;
$$;

-- ------------------------------------------------------------------ friends

create or replace function public.send_friend_request(p_username text)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
  v_user uuid := private.find_user(p_username);
begin
  if v_user = v_me then
    raise exception 'that_is_you';
  end if;
  -- Both asked, so both agree
  update public.friendships set is_accepted = true
  where requester_id = v_user and addressee_id = v_me;
  if not found then
    insert into public.friendships (requester_id, addressee_id) values (v_me, v_user)
    on conflict do nothing;
  end if;
end;
$$;

create or replace function public.accept_friend(p_user uuid)
returns void language sql security definer set search_path = '' as $$
  update public.friendships set is_accepted = true
  where requester_id = p_user and addressee_id = auth.uid();
$$;

-- Also declines or withdraws a request.
create or replace function public.remove_friend(p_user uuid)
returns void language sql security definer set search_path = '' as $$
  delete from public.friendships
  where (requester_id = p_user and addressee_id = auth.uid())
     or (addressee_id = p_user and requester_id = auth.uid());
$$;

-- ------------------------------------------------------------------ communities

create or replace function public.create_community(p_name text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
  v_id uuid;
begin
  if char_length(trim(p_name)) not between 2 and 40 then
    raise exception 'invalid_name';
  end if;
  if (select count(*) from public.communities where owner_id = v_me) >= 20 then
    raise exception 'too_many';
  end if;
  insert into public.communities (name, owner_id) values (trim(p_name), v_me) returning id into v_id;
  insert into public.community_codes values (v_id, private.new_code());
  insert into public.community_members (community_id, user_id) values (v_id, v_me);
  return v_id;
end;
$$;

create or replace function public.rename_community(p_community uuid, p_name text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_owner(p_community);
  if char_length(trim(p_name)) not between 2 and 40 then
    raise exception 'invalid_name';
  end if;
  update public.communities set name = trim(p_name) where id = p_community;
end;
$$;

create or replace function public.delete_community(p_community uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_owner(p_community);
  delete from public.communities where id = p_community;
end;
$$;

create or replace function public.give_community(p_community uuid, p_user uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_owner(p_community);
  if not private.is_member(p_community, p_user) then
    raise exception 'not_member';
  end if;
  update public.communities set owner_id = p_user where id = p_community;
  -- The previous owner shouldn't be able to let anybody in
  update public.community_codes set code = private.new_code() where community_id = p_community;
  -- Nor should their token be in the hands of the next one
  delete from public.community_tokens where community_id = p_community;
end;
$$;

-- Without a token nothing is shared anymore.
create or replace function public.share_token(p_community uuid, p_token text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_owner(p_community);
  if p_token is null then
    delete from public.community_tokens where community_id = p_community;
  elsif p_token !~ '^[[:graph:]]+$' or char_length(p_token) not between 8 and 500 then
    raise exception 'invalid_token';
  else
    insert into public.community_tokens (community_id, token) values (p_community, p_token)
    on conflict (community_id) do update set token = excluded.token, updated_at = now();
  end if;
end;
$$;

create or replace function public.renew_code(p_community uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_owner(p_community);
  update public.community_codes set code = private.new_code() where community_id = p_community;
end;
$$;

create or replace function public.join_with_code(p_code text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
  v_id uuid;
begin
  select community_id into v_id from public.community_codes where code = upper(trim(p_code));
  if v_id is null then
    raise exception 'wrong_code';
  end if;
  insert into public.community_members (community_id, user_id) values (v_id, v_me)
  on conflict do nothing;
  delete from public.community_invites where community_id = v_id and user_id = v_me;
  return v_id;
end;
$$;

create or replace function public.invite_to_community(p_community uuid, p_username text)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
  v_user uuid;
begin
  perform private.require_member(p_community);
  v_user := private.find_user(p_username);
  if private.is_member(p_community, v_user) then
    raise exception 'already_member';
  end if;
  insert into public.community_invites (community_id, user_id, invited_by)
  values (p_community, v_user, v_me) on conflict do nothing;
end;
$$;

create or replace function public.answer_invite(p_community uuid, p_accept boolean)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
begin
  delete from public.community_invites where community_id = p_community and user_id = v_me;
  if not found then
    raise exception 'no_invite';
  end if;
  if p_accept then
    insert into public.community_members (community_id, user_id) values (p_community, v_me)
    on conflict do nothing;
  end if;
end;
$$;

-- For leaving, and for the owner to remove somebody.
create or replace function public.remove_member(p_community uuid, p_user uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if p_user <> private.me() then
    perform private.require_owner(p_community);
  elsif exists (select 1 from public.communities where id = p_community and owner_id = p_user) then
    raise exception 'still_owner';
  end if;
  perform private.remove_from_community(p_community, p_user);
  if p_user <> auth.uid() then
    -- Otherwise the old code would let them straight back in
    update public.community_codes set code = private.new_code() where community_id = p_community;
  end if;
end;
$$;

-- ------------------------------------------------------------------ games

create or replace function public.set_shares_games(p_community uuid, p_shares boolean)
returns void language sql security definer set search_path = '' as $$
  update public.community_members set shares_games = p_shares
  where community_id = p_community and user_id = auth.uid();
$$;

-- Replaces everything that was shared before.
create or replace function public.share_games(p_games jsonb)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
begin
  if jsonb_typeof(p_games) <> 'array' or jsonb_array_length(p_games) > 3000 then
    raise exception 'too_many';
  end if;
  delete from public.shared_games where user_id = v_me;
  insert into public.shared_games
    (user_id, game_id, name, min_players, max_players, minutes, is_expansion, image_url,
      base_game_id)
  select v_me, g.game_id, left(g.name, 200), g.min_players, g.max_players, g.minutes,
    coalesce(g.is_expansion, false),
    -- Only photos of BGG, so that nobody can make the others load something else
    case
      when g.image_url like 'https://cf.geekdo-images.com/%' and char_length(g.image_url) <= 500
      then g.image_url
    end,
    left(g.base_game_id, 64)
  from jsonb_to_recordset(p_games) as g(
    game_id text, name text, min_players int, max_players int, minutes int, is_expansion boolean,
    image_url text, base_game_id text
  )
  on conflict do nothing;
end;
$$;

-- One JSON value, because the API cuts long lists.
create or replace function public.community_games(p_community uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.require_member(p_community);
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'user_id', g.user_id, 'game_id', g.game_id, 'name', g.name, 'min_players', g.min_players,
      'max_players', g.max_players, 'minutes', g.minutes, 'is_expansion', g.is_expansion,
      'image_url', g.image_url, 'base_game_id', g.base_game_id
    ))
    from public.shared_games g
    join public.community_members m on m.user_id = g.user_id
    where m.community_id = p_community and m.shares_games
  ), '[]'::jsonb);
end;
$$;

-- ------------------------------------------------------------------ plays

create or replace function public.set_shares_plays(p_community uuid, p_shares boolean)
returns void language sql security definer set search_path = '' as $$
  update public.community_members set shares_plays = p_shares
  where community_id = p_community and user_id = auth.uid();
$$;

create or replace function public.set_shares_all_plays(p_community uuid, p_shares boolean)
returns void language sql security definer set search_path = '' as $$
  update public.community_members set shares_all_plays = p_shares
  where community_id = p_community and user_id = auth.uid();
$$;

-- Whatever isn't a list of a reasonable size is left out.
create or replace function private.short_list(p_list jsonb)
returns jsonb language sql immutable set search_path = '' as $$
  select case
    when jsonb_typeof(p_list) = 'array' and octet_length(p_list::text) <= 20000 then p_list
    else '[]'::jsonb
  end;
$$;

-- Replaces everything that was shared before.
create or replace function public.share_plays(p_plays jsonb)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
begin
  if jsonb_typeof(p_plays) <> 'array' or jsonb_array_length(p_plays) > 20000 then
    raise exception 'too_many';
  end if;
  delete from public.shared_plays where recorder_id = v_me and play_id not in (
    select e ->> 'play_id' from jsonb_array_elements(p_plays) e where e ->> 'play_id' is not null
  );
  insert into public.shared_plays as s (
    recorder_id, play_id, game_id, game_name, image_url, is_coop, is_lowest, played_at, seconds,
    players, notes, expansions
  )
  select distinct on (g.play_id) v_me, g.play_id, g.game_id, left(g.game_name, 200),
    case
      when g.image_url like 'https://cf.geekdo-images.com/%' and char_length(g.image_url) <= 500
      then g.image_url
    end,
    coalesce(g.is_coop, false), coalesce(g.is_lowest, false), g.played_at,
    greatest(coalesce(g.seconds, 0), 0), g.players,
    private.short_list(g.notes), private.short_list(g.expansions)
  from jsonb_to_recordset(p_plays) as g(
    play_id text, game_id text, game_name text, image_url text, is_coop boolean,
    is_lowest boolean, played_at timestamptz, seconds int, players jsonb, notes jsonb,
    expansions jsonb
  )
  on conflict (recorder_id, play_id) do update set
    game_id = excluded.game_id, game_name = excluded.game_name, image_url = excluded.image_url,
    is_coop = excluded.is_coop, is_lowest = excluded.is_lowest, played_at = excluded.played_at,
    seconds = excluded.seconds, players = excluded.players, notes = excluded.notes,
    expansions = excluded.expansions
  where s is distinct from excluded;
end;
$$;

-- The plays recorded by members who share theirs. Members who don't share have no name in them,
-- except for themselves. Whoever isn't a member is called like on the phone of the recorder. Plays without another user of the app are only there when
-- their recorder wants to show all of them.
create or replace function public.community_plays(p_community uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  v_me uuid := auth.uid();
begin
  perform private.require_member(p_community);
  return jsonb_build_object(
    'is_shared', (
      select shares_plays from public.community_members
      where community_id = p_community and user_id = v_me
    ),
    -- Older versions of this function don't know about notes, expansions and names
    'has_details', true,
    'plays', coalesce((
      select jsonb_agg(jsonb_build_object(
        'recorder_id', p.recorder_id, 'play_id', p.play_id, 'game_id', p.game_id,
        'game_name', p.game_name, 'image_url', p.image_url, 'is_coop', p.is_coop,
        'is_lowest', p.is_lowest, 'played_at', p.played_at, 'seconds', p.seconds,
        'players', q.players, 'notes', p.notes, 'expansions', p.expansions
      ))
      from public.shared_plays p
      join public.community_members r on r.community_id = p_community
        and r.user_id = p.recorder_id and r.shares_plays
      cross join lateral (
        select count(m.user_id) as members, jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
          'user_id', m.user_id, 'username', u.username, 'display_name', u.display_name,
          'name', case when m.user_id is null and not exists (
            select 1 from public.community_members h
            where h.community_id = p_community and h.user_id::text = x.e ->> 'user_id'
          ) then left(x.e ->> 'name', 60) end,
          'points', x.e -> 'points',
          'place', x.e -> 'place', 'tie', x.e -> 'tie', 'win', x.e -> 'win',
          'first', x.e -> 'first'
        )) order by x.n) as players
        from jsonb_array_elements(p.players) with ordinality x(e, n)
        left join public.community_members m on m.community_id = p_community
          and m.user_id::text = x.e ->> 'user_id' and (m.shares_plays or m.user_id = v_me)
        left join public.profiles u on u.id = m.user_id
      ) q
      where q.members > 0 and (
        coalesce(r.shares_all_plays, false) or exists (
          select 1 from jsonb_array_elements(p.players) e
          where e ->> 'user_id' <> p.recorder_id::text
        )
      )
    ), '[]'::jsonb)
  );
end;
$$;

-- ------------------------------------------------------------------ photos and guides

-- Comes before the upload of the file, which is only accepted for a photo that is known here.
create or replace function public.add_photo(
  p_community uuid, p_game_id text, p_game_name text, p_caption text, p_taken_at timestamptz,
  p_players uuid[], p_size int
)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
  v_id uuid;
begin
  perform private.require_member(p_community);
  -- The free project has 1 GB for everyone
  if public.photos_size() + p_size > 950000000 then
    raise exception 'photos_full';
  end if;
  insert into public.photos
    (community_id, user_id, game_id, game_name, caption, taken_at, player_ids, size)
  values (
    p_community, v_me, p_game_id, coalesce(trim(p_game_name), ''), coalesce(trim(p_caption), ''),
    p_taken_at,
    array(
      select user_id from public.community_members
      where community_id = p_community and user_id = any (p_players)
    ),
    p_size
  )
  returning id into v_id;
  return v_id;
end;
$$;

-- Comes after the deletion of the file.
create or replace function public.delete_photo(p_photo uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  delete from public.photos p where p.id = p_photo and (
    p.user_id = auth.uid()
    or exists (
      select 1 from public.communities c where c.id = p.community_id and c.owner_id = auth.uid()
    )
  );
  if not found then
    raise exception 'photo_not_found';
  end if;
end;
$$;

-- How much of the storage is used, by all communities together.
create or replace function public.photos_size()
returns bigint language sql stable security definer set search_path = '' as $$
  select coalesce(sum(size), 0)::bigint from public.photos;
$$;

create or replace function public.add_guide(
  p_community uuid, p_game_id text, p_game_name text, p_url text, p_title text, p_language text
)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
  v_id uuid;
begin
  perform private.require_member(p_community);
  if (select count(*) from public.guides where user_id = v_me) >= 2000 then
    raise exception 'too_many';
  end if;
  insert into public.guides (community_id, user_id, game_id, game_name, url, title, language)
  values (
    p_community, v_me, p_game_id, trim(p_game_name), trim(p_url), left(trim(p_title), 200),
    coalesce(p_language, '')
  )
  returning id into v_id;
  return v_id;
end;
$$;

create or replace function public.delete_guide(p_guide uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  delete from public.guides g where g.id = p_guide and (
    g.user_id = auth.uid()
    or exists (
      select 1 from public.communities c where c.id = g.community_id and c.owner_id = auth.uid()
    )
  );
  if not found then
    raise exception 'guide_not_found';
  end if;
end;
$$;

create or replace function private.can_see_photo(p_name text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.photos p
    where p.community_id || '/' || p.id = p_name and private.is_member(p.community_id)
  );
$$;

create or replace function private.can_add_photo(p_name text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.photos p
    where p.community_id || '/' || p.id = p_name and p.user_id = auth.uid()
      and private.is_member(p.community_id)
  );
$$;

create or replace function private.can_delete_photo(p_name text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.photos p
    join public.communities c on c.id = p.community_id
    where p.community_id || '/' || p.id = p_name and auth.uid() in (p.user_id, c.owner_id)
  );
$$;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('photos', 'photos', false, 2097152, array['image/jpeg', 'image/png'])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "see photos" on storage.objects;
create policy "see photos" on storage.objects for select to authenticated
  using (
    bucket_id = 'photos' and (private.can_see_photo(name) or private.can_delete_photo(name))
  );
drop policy if exists "add photos" on storage.objects;
create policy "add photos" on storage.objects for insert to authenticated
  with check (bucket_id = 'photos' and private.can_add_photo(name));
drop policy if exists "delete photos" on storage.objects;
create policy "delete photos" on storage.objects for delete to authenticated
  using (bucket_id = 'photos' and private.can_delete_photo(name));

-- ------------------------------------------------------------------ tables

create or replace function private.require_host(p_table uuid)
returns void language plpgsql stable security definer set search_path = '' as $$
begin
  if not exists (
    select 1 from public.game_tables
    where id = p_table and host_id = auth.uid() and private.is_member(community_id)
  ) then
    raise exception 'not_host';
  end if;
end;
$$;

-- Creates a table, or changes it when there is a p_table.
create or replace function public.save_table(
  p_table uuid, p_community uuid, p_game_id text, p_game_name text, p_starts_at timestamptz,
  p_location text, p_notes text, p_seats int, p_visibility text
)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
  v_id uuid := p_table;
begin
  if p_table is null then
    perform private.require_member(p_community);
    insert into public.game_tables
      (community_id, host_id, game_id, game_name, starts_at, location, notes, seats, visibility)
    values (p_community, v_me, p_game_id, trim(p_game_name), p_starts_at, trim(p_location),
      trim(p_notes), p_seats, p_visibility)
    returning id into v_id;
    insert into public.table_players (table_id, user_id, status) values (v_id, v_me, 'joined');
    return v_id;
  end if;

  perform private.require_host(p_table);
  perform 1 from public.game_tables where id = p_table for update;
  if p_seats < (
    select count(*) from public.table_players where table_id = p_table and status = 'joined'
  ) then
    raise exception 'too_few_seats';
  end if;
  update public.game_tables set game_id = p_game_id, game_name = trim(p_game_name),
    starts_at = p_starts_at, location = trim(p_location), notes = trim(p_notes), seats = p_seats,
    visibility = p_visibility
  where id = p_table;
  perform private.fill_seats(p_table);
  return v_id;
end;
$$;

create or replace function public.cancel_table(p_table uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_host(p_table);
  update public.game_tables set is_cancelled = true where id = p_table;
end;
$$;

create or replace function public.invite_to_table(p_table uuid, p_users uuid[])
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_host(p_table);
  insert into public.table_players (table_id, user_id, status)
  select t.id, m.user_id, 'invited'
  from public.game_tables t
  join public.community_members m on m.community_id = t.community_id
  where t.id = p_table and m.user_id = any (p_users)
  -- Asking again gives another chance to the ones who declined
  on conflict (table_id, user_id) do update set status = 'invited'
    where public.table_players.status = 'declined';
end;
$$;

create or replace function public.remove_from_table(p_table uuid, p_user uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_host(p_table);
  if p_user = auth.uid() then
    raise exception 'host_stays';
  end if;
  perform 1 from public.game_tables where id = p_table for update;
  delete from public.table_players where table_id = p_table and user_id = p_user;
  perform private.forget_votes(p_table, p_user);
  perform private.fill_seats(p_table);
end;
$$;

-- Takes a seat, or a place on the waiting list when the table is full. Returns the status.
create or replace function public.join_table(p_table uuid)
returns text language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
  v_table public.game_tables;
  v_status text;
begin
  -- The lock makes sure that two players never get the same last seat
  select * into v_table from public.game_tables where id = p_table for update;
  if v_table.id is null or not private.can_see_table(p_table) then
    raise exception 'table_not_found';
  end if;
  if v_table.is_cancelled or v_table.starts_at < now() - interval '12 hours' then
    raise exception 'table_over';
  end if;
  select status into v_status from public.table_players
  where table_id = p_table and user_id = v_me;
  if v_status in ('joined', 'waiting') then
    return v_status;
  end if;
  if v_status is null and v_table.visibility <> 'open' then
    raise exception 'invite_only';
  end if;
  v_status := case when (
    select count(*) from public.table_players where table_id = p_table and status = 'joined'
  ) < v_table.seats then 'joined' else 'waiting' end;
  insert into public.table_players (table_id, user_id, status) values (p_table, v_me, v_status)
  on conflict (table_id, user_id)
    do update set status = excluded.status, updated_at = clock_timestamp();
  return v_status;
end;
$$;

-- Also declines an invitation.
create or replace function public.leave_table(p_table uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
begin
  if exists (select 1 from public.game_tables where id = p_table and host_id = v_me) then
    raise exception 'host_stays';
  end if;
  perform 1 from public.game_tables where id = p_table for update;
  update public.table_players set status = 'declined', updated_at = clock_timestamp()
  where table_id = p_table and user_id = v_me;
  perform private.forget_votes(p_table, v_me);
  perform private.fill_seats(p_table);
end;
$$;

-- ------------------------------------------------------------------ votes

create or replace function private.require_upcoming(p_table uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if not exists (
    select 1 from public.game_tables
    where id = p_table and not is_cancelled and starts_at > now() - interval '12 hours'
    for update
  ) then
    raise exception 'table_over';
  end if;
end;
$$;

-- Starts a vote, changes what one can vote for, or ends the vote when there are no options.
-- The votes for the options that stay are kept.
create or replace function public.set_table_options(p_table uuid, p_kind text, p_options jsonb)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_host(p_table);
  perform private.require_upcoming(p_table);
  if p_kind not in ('date', 'game') or jsonb_typeof(p_options) <> 'array' then
    raise exception 'invalid_options';
  end if;
  if jsonb_array_length(p_options) > 20 then
    raise exception 'too_many';
  end if;

  delete from public.table_options o
  where o.table_id = p_table and o.kind = p_kind and not exists (
    select 1 from jsonb_array_elements(p_options) n
    where (p_kind = 'date' and (n ->> 'starts_at')::timestamptz = o.starts_at)
      or (p_kind = 'game' and lower(trim(n ->> 'game_name')) = lower(o.game_name))
  );
  if p_kind = 'date' then
    insert into public.table_options (table_id, kind, starts_at)
    select distinct p_table, p_kind, (n ->> 'starts_at')::timestamptz
    from jsonb_array_elements(p_options) n
    where not exists (
      select 1 from public.table_options o
      where o.table_id = p_table and o.starts_at = (n ->> 'starts_at')::timestamptz
    );
  else
    insert into public.table_options (table_id, kind, game_id, game_name)
    select distinct on (lower(trim(n ->> 'game_name')))
      p_table, p_kind, n ->> 'game_id', trim(n ->> 'game_name')
    from jsonb_array_elements(p_options) n
    where not exists (
      select 1 from public.table_options o
      where o.table_id = p_table and lower(o.game_name) = lower(trim(n ->> 'game_name'))
    );
  end if;
end;
$$;

-- Players add a date or a game to a vote that the host has started, and vote for it right away.
create or replace function public.propose_option(
  p_table uuid, p_kind text, p_starts_at timestamptz default null, p_game_id text default null,
  p_game_name text default null
)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
  v_name text := left(trim(p_game_name), 200);
  v_option uuid;
begin
  if not exists (
    select 1 from public.table_players
    where table_id = p_table and user_id = v_me and status <> 'declined'
  ) then
    raise exception 'not_at_table';
  end if;
  perform private.require_upcoming(p_table);
  -- One after the other, so that nothing is proposed twice
  perform 1 from public.game_tables where id = p_table for update;
  if not exists (
    select 1 from public.table_options where table_id = p_table and kind = p_kind
  ) then
    raise exception 'option_gone';
  end if;
  if (p_kind = 'date' and p_starts_at is null) or (p_kind = 'game' and coalesce(v_name, '') = '') then
    raise exception 'invalid_options';
  end if;
  if p_kind = 'date' and p_starts_at < now() then
    raise exception 'option_past';
  end if;

  select id into v_option from public.table_options
  where table_id = p_table and kind = p_kind
    and ((p_kind = 'date' and starts_at = p_starts_at)
      or (p_kind = 'game' and lower(game_name) = lower(v_name)));
  if v_option is null then
    if (select count(*) from public.table_options
        where table_id = p_table and kind = p_kind) >= 20
      or (select count(*) from public.table_options
        where table_id = p_table and kind = p_kind and proposed_by = v_me) >= 3 then
      raise exception 'too_many_proposals';
    end if;
    insert into public.table_options (table_id, kind, starts_at, game_id, game_name, proposed_by)
    values (
      p_table, p_kind, case when p_kind = 'date' then p_starts_at end,
      case when p_kind = 'game' then p_game_id end, case when p_kind = 'game' then v_name end, v_me
    )
    returning id into v_option;
  end if;
  insert into public.table_votes (option_id, user_id) values (v_option, v_me)
  on conflict do nothing;
end;
$$;

-- Takes a proposal back, as long as nobody else has voted for it.
create or replace function public.withdraw_option(p_option uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
begin
  if exists (select 1 from public.table_votes where option_id = p_option and user_id <> v_me) then
    raise exception 'option_has_votes';
  end if;
  delete from public.table_options where id = p_option and proposed_by = v_me;
  if not found then
    raise exception 'option_gone';
  end if;
end;
$$;

-- Votes for an option, or takes the vote back. Everybody may vote for several ones.
create or replace function public.vote_for(p_option uuid, p_is_for boolean)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
  v_table public.game_tables;
  v_status text;
begin
  select t.* into v_table from public.game_tables t
  join public.table_options o on o.table_id = t.id where o.id = p_option;
  if v_table.id is null or not private.can_see_table(v_table.id) then
    raise exception 'option_gone';
  end if;
  perform private.require_upcoming(v_table.id);
  select status into v_status from public.table_players
  where table_id = v_table.id and user_id = v_me;
  if v_status = 'declined' or (v_status is null and v_table.visibility <> 'open') then
    raise exception 'not_at_table';
  end if;
  if not p_is_for then
    delete from public.table_votes where option_id = p_option and user_id = v_me;
  elsif exists (select 1 from public.table_options where id = p_option) then
    insert into public.table_votes (option_id, user_id) values (p_option, v_me)
    on conflict do nothing;
  else
    raise exception 'option_gone';
  end if;
end;
$$;

-- Ends the vote with the choice of the host. The game may be for fewer players than there are
-- seats, but nobody who has a seat loses it.
create or replace function public.choose_option(p_option uuid, p_max_seats int default null)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_option public.table_options;
begin
  select * into v_option from public.table_options where id = p_option;
  if v_option.id is null then
    raise exception 'option_gone';
  end if;
  perform private.require_host(v_option.table_id);
  perform private.require_upcoming(v_option.table_id);
  if v_option.kind = 'date' then
    if v_option.starts_at < now() then
      raise exception 'option_past';
    end if;
    update public.game_tables set starts_at = v_option.starts_at where id = v_option.table_id;
  else
    update public.game_tables t
    set game_id = v_option.game_id, game_name = v_option.game_name,
      seats = greatest(2, least(t.seats, coalesce(p_max_seats, t.seats)), (
        select count(*) from public.table_players p
        where p.table_id = t.id and p.status = 'joined'
      )::int)
    where t.id = v_option.table_id;
  end if;
  delete from public.table_options
  where table_id = v_option.table_id and kind = v_option.kind;
end;
$$;

-- Keeps the free project awake. Tells nothing about anyone.
create or replace function public.ping()
returns boolean language sql stable security definer set search_path = '' as $$
  select count(*) >= 0 from public.communities;
$$;

-- ------------------------------------------------------------------ who may call what

revoke all on all functions in schema private from public, anon, authenticated;
grant usage on schema private to authenticated;
grant execute on function
  private.is_member(uuid, uuid), private.can_see_community(uuid), private.can_see_table(uuid),
  private.can_see_option(uuid), private.can_see_plays_of(uuid),
  private.can_see_profile(uuid), private.can_see_photo(text), private.can_add_photo(text),
  private.can_delete_photo(text)
to authenticated;

do $$
declare
  v_function regprocedure;
begin
  for v_function in
    select p.oid::regprocedure from pg_proc p
    where p.pronamespace = 'public'::regnamespace and p.proname in (
      'create_profile', 'set_display_name', 'set_picture', 'share_player_photo', 'keep_player_photos', 'set_shares_all_plays', 'delete_account', 'send_friend_request', 'accept_friend', 'remove_friend',
      'create_community', 'rename_community', 'delete_community', 'give_community', 'renew_code', 'share_token',
      'join_with_code', 'invite_to_community', 'answer_invite', 'remove_member',
      'set_shares_games', 'share_games', 'community_games', 'set_shares_plays', 'share_plays',
      'community_plays', 'add_photo', 'delete_photo', 'photos_size', 'add_guide', 'delete_guide',
      'save_table', 'cancel_table',
      'invite_to_table', 'remove_from_table', 'join_table', 'leave_table',
      'set_table_options', 'propose_option', 'withdraw_option', 'vote_for', 'choose_option', 'ping'
    )
  loop
    execute format('revoke all on function %s from public, anon, authenticated', v_function);
    execute format('grant execute on function %s to authenticated', v_function);
  end loop;
end;
$$;
grant usage on schema public to anon, authenticated;
grant execute on function public.ping() to anon;

commit;

notify pgrst, 'reload schema';
