-- Vakantieperiode robuuster:
-- * Afsluiten telt de hele afsluitdag mee (tot middernacht, Oostenrijkse tijd),
--   zodat een laatste run op de middag of een late upload nog meetelt.
-- * Begin en eind van een dag in Oostenrijkse tijd.
-- * Een groep met een startdatum in de toekomst gaf een fout (ondergrens na
--   bovengrens); dan is de periode gewoon leeg.

create or replace function public.group_period(g public.groups)
returns tstzrange
language sql stable
as $$
  with b as (
    select
      coalesce(g.starts_on, (g.created_at at time zone 'Europe/Vienna')::date)::timestamp
        at time zone 'Europe/Vienna' as lo,
      coalesce(
        (g.ends_on + 1)::timestamp at time zone 'Europe/Vienna',
        ((g.closed_at at time zone 'Europe/Vienna')::date + 1)::timestamp at time zone 'Europe/Vienna',
        now()
      ) as hi
  )
  select tstzrange(lo, greatest(lo, hi), '[)') from b;
$$;
