-- "Gezien": every member confirms a new meetup, so the group can check that
-- everybody saw it. One row per member per meetup; the meetup's creator
-- counts as seen without a row.

create table if not exists public.meetup_seen (
  meetup_id  uuid not null references public.meetups (id) on delete cascade,
  user_id    uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  seen_at    timestamptz not null default now(),
  primary key (meetup_id, user_id)
);

alter table public.meetup_seen enable row level security;

drop policy if exists "gezien lezen: leden" on public.meetup_seen;
create policy "gezien lezen: leden" on public.meetup_seen
  for select to authenticated
  using (exists (
    select 1 from public.meetups m
    where m.id = meetup_id and public.is_member(m.group_id)
  ));

drop policy if exists "gezien melden: zelf, als lid" on public.meetup_seen;
create policy "gezien melden: zelf, als lid" on public.meetup_seen
  for insert to authenticated
  with check (
    user_id = auth.uid() and exists (
      select 1 from public.meetups m
      where m.id = meetup_id and public.is_member(m.group_id)
    )
  );

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'meetup_seen'
  ) then
    alter publication supabase_realtime add table public.meetup_seen;
  end if;
end $$;
