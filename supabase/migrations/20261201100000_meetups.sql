-- Afspreekpunten: een plek en tijd om elkaar te treffen, zichtbaar voor de groep.
-- Het id komt van de telefoon (offline maken, later versturen via de wachtrij),
-- zodat twee keer versturen hetzelfde punt blijft.

create table if not exists public.meetups (
  id          uuid primary key,
  group_id    uuid not null references public.groups (id) on delete cascade,
  created_by  uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  lat         double precision not null check (lat between -90 and 90),
  lon         double precision not null check (lon between -180 and 180),
  place       text not null check (char_length(place) between 1 and 60),
  meet_at     timestamptz not null,
  note        text check (note is null or char_length(note) <= 120),
  created_at  timestamptz not null default now()
);

create index if not exists meetups_group_idx on public.meetups (group_id, meet_at);

alter table public.meetups enable row level security;

drop policy if exists "afspreekpunten lezen: leden" on public.meetups;
create policy "afspreekpunten lezen: leden" on public.meetups
  for select to authenticated
  using (public.is_member(group_id));

drop policy if exists "afspreekpunt maken: leden" on public.meetups;
create policy "afspreekpunt maken: leden" on public.meetups
  for insert to authenticated
  with check (created_by = auth.uid() and public.is_member(group_id));

drop policy if exists "eigen afspreekpunt wijzigen" on public.meetups;
create policy "eigen afspreekpunt wijzigen" on public.meetups
  for update to authenticated
  using (created_by = auth.uid())
  with check (created_by = auth.uid() and public.is_member(group_id));

-- Iedereen in de groep mag een afspraak weghalen (vrienden onder elkaar).
drop policy if exists "afspreekpunt wissen: leden" on public.meetups;
create policy "afspreekpunt wissen: leden" on public.meetups
  for delete to authenticated
  using (public.is_member(group_id));

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'meetups'
  ) then
    alter publication supabase_realtime add table public.meetups;
  end if;
end $$;
