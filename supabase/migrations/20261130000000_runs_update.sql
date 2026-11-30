-- Runs worden opnieuw verstuurd als de analyse ze bijwerkt (een run in uitvoering
-- groeit nog). De app doet een upsert op (user_id, client_id); daarvoor is een
-- update-regel nodig.

create policy "eigen runs wijzigen" on public.runs
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());
