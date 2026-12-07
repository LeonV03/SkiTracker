-- Vakantie afsluiten en het vakantierapport.
-- Wie de groep maakte kan hem afsluiten: daarna stopt live delen, kunnen er
-- geen afspreekpunten of nieuwe leden meer bij, en staat hij in de
-- geschiedenis met een rapport.

alter table public.groups add column if not exists closed_at timestamptz;

-- The period of a group: its dates, else from the day it was made until it
-- was closed (or now).
create or replace function public.group_period(g public.groups)
returns tstzrange
language sql stable
as $$
  select tstzrange(
    coalesce(g.starts_on::timestamptz, date_trunc('day', g.created_at)),
    coalesce((g.ends_on + 1)::timestamptz, g.closed_at, now()),
    '[)'
  );
$$;

create or replace function public.close_group(p_group uuid)
returns public.groups
language plpgsql security definer set search_path = public
as $$
declare
  g public.groups;
begin
  update groups set closed_at = now()
  where id = p_group and created_by = auth.uid() and closed_at is null
  returning * into g;

  if not found then
    if exists (select 1 from groups where id = p_group and closed_at is not null) then
      select * into g from groups where id = p_group;
      return g; -- already closed: fine
    end if;
    raise exception 'alleen de maker kan de groep afsluiten';
  end if;

  -- Nobody is followed live any more.
  update group_members set sharing = false where group_id = p_group;
  delete from live_positions where group_id = p_group;
  return g;
end;
$$;

-- A closed group cannot be joined any more.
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
  if g.closed_at is not null then
    raise exception 'groep is afgesloten';
  end if;

  insert into group_members (group_id, user_id)
  values (g.id, auth.uid())
  on conflict do nothing;

  return g;
end;
$$;

-- No new meetups in a closed group.
drop policy if exists "afspreekpunt maken: leden" on public.meetups;
create policy "afspreekpunt maken: leden" on public.meetups
  for insert to authenticated
  with check (
    created_by = auth.uid() and public.is_member(group_id)
    and not exists (select 1 from groups g where g.id = group_id and g.closed_at is not null)
  );

-- Everything the report needs per member, over the group's period.
-- Days and start times in Austrian time (all areas are in Ski amadé).
create or replace function public.group_report(p_group uuid)
returns table (
  user_id         uuid,
  name            text,
  color           text,
  distance_km     real,
  vertical_m      real,
  runs            bigint,
  top_speed_kmh   real,
  days            bigint,
  first_start_min integer,
  longest_run_m   real
)
language sql stable security definer set search_path = public
as $$
  with g as (
    select public.group_period(x) as period from groups x where x.id = p_group
  )
  select
    p.id,
    p.name,
    p.color,
    coalesce(sum(r.distance_m) / 1000.0, 0)::real,
    coalesce(sum(r.vertical_m), 0)::real,
    count(r.id),
    coalesce(max(r.top_speed_kmh), 0)::real,
    count(distinct (r.started_at at time zone 'Europe/Vienna')::date),
    min(extract(hour from r.started_at at time zone 'Europe/Vienna') * 60
        + extract(minute from r.started_at at time zone 'Europe/Vienna'))::integer,
    coalesce(max(r.distance_m), 0)::real
  from group_members m
  join profiles p on p.id = m.user_id
  cross join g
  left join runs r on r.user_id = p.id and r.started_at <@ g.period
  where m.group_id = p_group
    and public.is_member(p_group)
  group by p.id, p.name, p.color;
$$;

revoke execute on function public.close_group(uuid)  from public, anon;
revoke execute on function public.join_group(text)   from public, anon;
revoke execute on function public.group_report(uuid) from public, anon;
grant  execute on function public.close_group(uuid)  to authenticated;
grant  execute on function public.join_group(text)   to authenticated;
grant  execute on function public.group_report(uuid) to authenticated;
