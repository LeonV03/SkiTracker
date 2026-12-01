-- Piste-wedstrijden: elke run bevat de volledige afdalingen van een piste
-- (start- en finishlijn op 5 % van elk eind). De app berekent ze; de server
-- geeft per piste de beste tijd van elk groepslid.
-- Oudere apps sturen geen efforts mee: dan blijft het een lege lijst.

alter table public.runs
  add column if not exists efforts jsonb not null default '[]'::jsonb;

alter table public.runs drop constraint if exists runs_efforts_is_list;
alter table public.runs
  add constraint runs_efforts_is_list
  check (jsonb_typeof(efforts) = 'array' and jsonb_array_length(efforts) <= 50);

create or replace function public.piste_ranking(
  p_group uuid,
  p_from timestamptz,
  p_to timestamptz
)
returns table (
  piste_id     text,
  piste_name   text,
  piste_class  text,
  length_m     real,
  user_id      uuid,
  name         text,
  color        text,
  best_seconds real,
  attempts     bigint,
  best_at      timestamptz
)
language sql stable security definer set search_path = public
as $$
  with e as (
    select
      r.user_id,
      r.started_at,
      x ->> 'piste_id'    as piste_id,
      left(x ->> 'piste_name', 80) as piste_name,
      x ->> 'piste_class' as piste_class,
      (x ->> 'length_m')::real as length_m,
      (x ->> 'seconds')::real  as seconds
    from group_members m
    join runs r on r.user_id = m.user_id
    cross join lateral jsonb_array_elements(r.efforts) x
    where m.group_id = p_group
      and public.is_member(p_group)
      and r.started_at >= p_from and r.started_at < p_to
      -- Only well-formed entries; a bad one must not break the whole list.
      and jsonb_typeof(x) = 'object'
      and x ->> 'piste_id' is not null
      and x ->> 'piste_name' is not null
      and (x ->> 'seconds')  ~ '^[0-9]{1,5}(\.[0-9]+)?$'
      and (x ->> 'length_m') ~ '^[0-9]{1,6}(\.[0-9]+)?$'
  ),
  ranked as (
    select
      e.*,
      count(*) over (partition by e.piste_id, e.user_id) as attempts,
      row_number() over (partition by e.piste_id, e.user_id order by e.seconds, e.started_at) as rn
    from e
    where e.seconds > 0
  )
  select
    k.piste_id, k.piste_name, k.piste_class, k.length_m,
    k.user_id, p.name, p.color,
    k.seconds, k.attempts, k.started_at
  from ranked k
  join profiles p on p.id = k.user_id
  where k.rn = 1
  order by k.piste_id, k.seconds;
$$;

revoke execute on function public.piste_ranking(uuid, timestamptz, timestamptz) from public, anon;
grant  execute on function public.piste_ranking(uuid, timestamptz, timestamptz) to authenticated;
