-- SkiTracker: eerste database-opzet
-- Anonieme gebruikers hebben de rol "authenticated"; alle regels werken met auth.uid().

create extension if not exists pgcrypto;

-- ─────────────────────────────────────────────────────────────
-- Tabellen
-- ─────────────────────────────────────────────────────────────

create table public.profiles (
  id          uuid primary key references auth.users (id) on delete cascade,
  name        text not null check (char_length(name) between 1 and 30),
  color       text not null default '#7DD3FC' check (color ~ '^#[0-9A-Fa-f]{6}$'),
  created_at  timestamptz not null default now()
);

create table public.groups (
  id          uuid primary key default gen_random_uuid(),
  code        text not null unique check (code ~ '^[A-Z2-9]{6}$'),
  name        text not null check (char_length(name) between 1 and 40),
  area_id     text not null,
  starts_on   date,
  ends_on     date,
  created_by  uuid not null references public.profiles (id) on delete cascade,
  created_at  timestamptz not null default now()
);

create table public.group_members (
  group_id    uuid not null references public.groups (id) on delete cascade,
  user_id     uuid not null references public.profiles (id) on delete cascade,
  sharing     boolean not null default true,
  joined_at   timestamptz not null default now(),
  primary key (group_id, user_id)
);

create index group_members_user_idx on public.group_members (user_id);

-- Eén rij per persoon, wordt steeds overschreven.
create table public.live_positions (
  user_id      uuid primary key references public.profiles (id) on delete cascade,
  group_id     uuid not null references public.groups (id) on delete cascade,
  lat          double precision not null check (lat between -90 and 90),
  lon          double precision not null check (lon between -180 and 180),
  status       text not null check (status in ('piste', 'lift', 'hut', 'pauze')),
  speed_kmh    real,
  recorded_at  timestamptz not null,
  updated_at   timestamptz not null default now()
);

create index live_positions_group_idx on public.live_positions (group_id);

-- Samenvatting per run. client_id komt van de telefoon en voorkomt dubbele uploads.
create table public.runs (
  id             uuid primary key default gen_random_uuid(),
  user_id        uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  client_id      text not null,
  started_at     timestamptz not null,
  ended_at       timestamptz not null,
  piste_ref      text,
  piste_name     text,
  difficulty     text check (difficulty in ('novice', 'easy', 'intermediate', 'advanced', 'expert', 'freeride', 'extreme')),
  distance_m     real not null check (distance_m >= 0),
  vertical_m     real not null check (vertical_m >= 0),
  top_speed_kmh  real not null check (top_speed_kmh between 0 and 200),
  unique (user_id, client_id),
  check (ended_at >= started_at)
);

create index runs_user_started_idx on public.runs (user_id, started_at);

create table public.schnaps (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  client_id   text not null,
  at          timestamptz not null,
  hut_osm_id  text,
  hut_name    text,
  unique (user_id, client_id)
);

create index schnaps_user_at_idx on public.schnaps (user_id, at);

-- ─────────────────────────────────────────────────────────────
-- Hulpfuncties voor de regels (security definer voorkomt RLS-lussen)
-- ─────────────────────────────────────────────────────────────

create or replace function public.is_member(gid uuid)
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (
    select 1 from group_members
    where group_id = gid and user_id = auth.uid()
  );
$$;

create or replace function public.shares_group_with(other uuid)
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (
    select 1
    from group_members a
    join group_members b on a.group_id = b.group_id
    where a.user_id = auth.uid() and b.user_id = other
  );
$$;

-- ─────────────────────────────────────────────────────────────
-- Row Level Security
-- ─────────────────────────────────────────────────────────────

alter table public.profiles       enable row level security;
alter table public.groups         enable row level security;
alter table public.group_members  enable row level security;
alter table public.live_positions enable row level security;
alter table public.runs           enable row level security;
alter table public.schnaps        enable row level security;

-- profiles
create policy "profiel lezen: jezelf en groepsgenoten" on public.profiles
  for select to authenticated
  using (id = auth.uid() or public.shares_group_with(id));
create policy "profiel maken: alleen jezelf" on public.profiles
  for insert to authenticated
  with check (id = auth.uid());
create policy "profiel wijzigen: alleen jezelf" on public.profiles
  for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

-- groups (maken en joinen gaat via de functies hieronder)
create policy "groep lezen: leden" on public.groups
  for select to authenticated
  using (public.is_member(id));

-- group_members
create policy "leden lezen: leden van die groep" on public.group_members
  for select to authenticated
  using (public.is_member(group_id));
create policy "eigen delen aan/uit" on public.group_members
  for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "groep verlaten" on public.group_members
  for delete to authenticated
  using (user_id = auth.uid());

-- live_positions
create policy "posities lezen: groepsleden die delen" on public.live_positions
  for select to authenticated
  using (
    user_id = auth.uid()
    or exists (
      select 1 from public.group_members m
      where m.group_id = live_positions.group_id
        and m.user_id = live_positions.user_id
        and m.sharing
        and public.is_member(live_positions.group_id)
    )
  );
create policy "eigen positie plaatsen" on public.live_positions
  for insert to authenticated
  with check (user_id = auth.uid() and public.is_member(group_id));
create policy "eigen positie bijwerken" on public.live_positions
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid() and public.is_member(group_id));
create policy "eigen positie wissen" on public.live_positions
  for delete to authenticated
  using (user_id = auth.uid());

-- runs
create policy "runs lezen: jezelf en groepsgenoten" on public.runs
  for select to authenticated
  using (user_id = auth.uid() or public.shares_group_with(user_id));
create policy "eigen runs plaatsen" on public.runs
  for insert to authenticated
  with check (user_id = auth.uid());
create policy "eigen runs wissen" on public.runs
  for delete to authenticated
  using (user_id = auth.uid());

-- schnaps
create policy "schnaps lezen: jezelf en groepsgenoten" on public.schnaps
  for select to authenticated
  using (user_id = auth.uid() or public.shares_group_with(user_id));
create policy "eigen schnaps plaatsen" on public.schnaps
  for insert to authenticated
  with check (user_id = auth.uid());
create policy "eigen schnaps wissen" on public.schnaps
  for delete to authenticated
  using (user_id = auth.uid());

-- ─────────────────────────────────────────────────────────────
-- Functies voor de app
-- ─────────────────────────────────────────────────────────────

create or replace function public.create_group(
  p_name text,
  p_area_id text,
  p_starts_on date default null,
  p_ends_on date default null
)
returns public.groups
language plpgsql security definer set search_path = public
as $$
declare
  alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  new_code text;
  g public.groups;
begin
  if auth.uid() is null then
    raise exception 'niet ingelogd';
  end if;
  if not exists (select 1 from profiles where id = auth.uid()) then
    raise exception 'maak eerst een profiel aan';
  end if;

  loop
    new_code := '';
    for i in 1..6 loop
      new_code := new_code || substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1);
    end loop;
    exit when not exists (select 1 from groups where code = new_code);
  end loop;

  insert into groups (code, name, area_id, starts_on, ends_on, created_by)
  values (new_code, p_name, p_area_id, p_starts_on, p_ends_on, auth.uid())
  returning * into g;

  insert into group_members (group_id, user_id) values (g.id, auth.uid());
  return g;
end;
$$;

create or replace function public.join_group(p_code text)
returns public.groups
language plpgsql security definer set search_path = public
as $$
declare
  g public.groups;
begin
  if auth.uid() is null then
    raise exception 'niet ingelogd';
  end if;
  if not exists (select 1 from profiles where id = auth.uid()) then
    raise exception 'maak eerst een profiel aan';
  end if;

  select * into g from groups
  where code = upper(regexp_replace(p_code, '[^A-Za-z0-9]', '', 'g'));

  if not found then
    raise exception 'groep niet gevonden';
  end if;

  insert into group_members (group_id, user_id)
  values (g.id, auth.uid())
  on conflict do nothing;

  return g;
end;
$$;

create or replace function public.leaderboard(
  p_group uuid,
  p_from timestamptz,
  p_to timestamptz
)
returns table (
  user_id       uuid,
  name          text,
  color         text,
  top_speed_kmh real,
  distance_km   real,
  vertical_m    real,
  runs          bigint,
  schnaps       bigint
)
language sql stable security definer set search_path = public
as $$
  select
    p.id,
    p.name,
    p.color,
    coalesce(max(r.top_speed_kmh), 0)::real,
    coalesce(sum(r.distance_m) / 1000.0, 0)::real,
    coalesce(sum(r.vertical_m), 0)::real,
    count(r.id),
    (select count(*) from schnaps s
      where s.user_id = p.id and s.at >= p_from and s.at < p_to)
  from group_members m
  join profiles p on p.id = m.user_id
  left join runs r
    on r.user_id = p.id and r.started_at >= p_from and r.started_at < p_to
  where m.group_id = p_group
    and public.is_member(p_group)
  group by p.id, p.name, p.color;
$$;

-- Alleen ingelogde (ook anonieme) gebruikers mogen de functies aanroepen.
revoke execute on function public.create_group(text, text, date, date) from public, anon;
revoke execute on function public.join_group(text)                     from public, anon;
revoke execute on function public.leaderboard(uuid, timestamptz, timestamptz) from public, anon;
revoke execute on function public.is_member(uuid)                      from public, anon;
revoke execute on function public.shares_group_with(uuid)              from public, anon;
grant  execute on function public.create_group(text, text, date, date) to authenticated;
grant  execute on function public.join_group(text)                     to authenticated;
grant  execute on function public.leaderboard(uuid, timestamptz, timestamptz) to authenticated;
grant  execute on function public.is_member(uuid)                      to authenticated;
grant  execute on function public.shares_group_with(uuid)              to authenticated;

-- ─────────────────────────────────────────────────────────────
-- Realtime: live posities doorgeven aan groepsleden
-- ─────────────────────────────────────────────────────────────

alter publication supabase_realtime add table public.live_positions;
