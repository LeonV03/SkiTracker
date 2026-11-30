-- Schnaps-teller is uit de app gehaald: tabel weg, leaderboard zonder schnaps.

drop function if exists public.leaderboard(uuid, timestamptz, timestamptz);

create function public.leaderboard(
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
  runs          bigint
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
    count(r.id)
  from group_members m
  join profiles p on p.id = m.user_id
  left join runs r
    on r.user_id = p.id and r.started_at >= p_from and r.started_at < p_to
  where m.group_id = p_group
    and public.is_member(p_group)
  group by p.id, p.name, p.color;
$$;

revoke execute on function public.leaderboard(uuid, timestamptz, timestamptz) from public, anon;
grant  execute on function public.leaderboard(uuid, timestamptz, timestamptz) to authenticated;

drop table if exists public.schnaps;
