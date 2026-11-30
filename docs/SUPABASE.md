# Supabase

Supabase is de gratis backend: anonieme inlog, de Postgres-database en Realtime voor live posities. De volledige database staat in [`supabase/migrations`](../supabase/migrations).

## Waarom het past

| Wat | Gratis plan | Onze groep (8 personen) |
| --- | --- | --- |
| Inlog | Anonieme inlog: account zonder e-mail of wachtwoord | 1 account per telefoon |
| Realtime-verbindingen | 200 tegelijk | Maximaal 8, alleen met kaart open |
| Realtime-berichten | 2 miljoen per maand | Ruim genoeg, ook voor een hele week |
| Database | 500 MB | Alleen samenvattingen, geen GPS-punten |
| Projecten | 2 actieve projecten | Eén voor testen, één live |
| Slaapstand | Na 1 week zonder activiteit | Zie hieronder |

Bronnen: [Supabase pricing](https://supabase.com/pricing), [Anonymous sign-ins](https://supabase.com/docs/guides/auth/auth-anonymous), [Realtime limits](https://supabase.com/docs/guides/realtime/limits).

### Slaapstand

Een gratis project gaat in slaapstand als het een week weinig gebruikt wordt. De data blijft bewaard. Oplossingen:

- Vlak voor de vakantie in het Supabase-dashboard op "Restore" klikken.
- Of een gratis GitHub Action die één keer per week een kleine vraag naar de database stuurt.

## Anonieme inlog

- Bij de eerste start roept de app `supabase.auth.signInAnonymously()` aan. De sessie blijft op de telefoon bewaard.
- Anonieme gebruikers krijgen de rol `authenticated`. Alle regels hieronder werken dus gewoon met `auth.uid()`.
- Nadeel: app gewist of andere telefoon is een nieuw account. Oplossing voor later: een herstelcode die je kunt koppelen.
- Zet in het dashboard aan: Authentication › Sign In / Providers › Anonymous sign-ins.
- Zet ook CAPTCHA aan voor anonieme inlog als de app openbaar te downloaden is. Zo voorkom je dat iemand massaal accounts aanmaakt.

## In de app (fase 4)

- Code: `app/lib/data/remote/` (`GroupBackend`-interface, `SupabaseGroupBackend`) en `app/lib/features/group/group_controller.dart`.
- Naam en kleur worden eerst op de telefoon bewaard (`shared_preferences`) en gaan met een `upsert` naar `profiles` zodra er bereik is: bij de start, als de app weer op de voorgrond komt, en vlak voor groep maken of joinen.
- De actieve groep staat ook lokaal, zodat je hem zonder bereik ziet. Bij een sync controleert de app of je nog lid bent.
- Groep maken, joinen en verlaten vragen bereik. Zonder bereik krijg je een Nederlandse melding; er gaat niets half mis.
- Een nieuwe groep hoort bij het gebied dat op de kaart staat. Je moet dus eerst een gebied downloaden.
- De QR-code bevat alleen de groepscode. Delen gaat via `https://wa.me/?text=...`; lukt dat niet, dan staat de uitnodiging op het klembord. `INVITE_URL` in `env/*.json` (downloadpagina, fase 5) komt in de deeltekst.
- Groep verlaten wist ook je rij in `live_positions`.

## Tabellen

| Tabel | Inhoud | Wie mag lezen |
| --- | --- | --- |
| `profiles` | naam, kleur | jezelf en mensen in dezelfde groep |
| `groups` | code, naam, gebied, van-tot | leden |
| `group_members` | wie in welke groep, delen aan/uit | leden van die groep |
| `live_positions` | één rij per persoon: positie, status, tijd | leden, alleen als delen aan staat |
| `runs` | samenvatting per run | jezelf en mensen in dezelfde groep |
| `schnaps` | tijd en hut | jezelf en mensen in dezelfde groep |

## Functies (RPC)

| Functie | Wat |
| --- | --- |
| `create_group(name, area_id, starts_on, ends_on)` | Maakt een groep met een unieke code van 6 tekens en zet jou erin |
| `join_group(code)` | Wordt lid met een code (spaties en kleine letters mogen) |
| `leaderboard(group_id, from, to)` | Topsnelheid, km, hoogtemeters, runs en schnaps per lid |

Codes gebruiken geen tekens die op elkaar lijken (geen 0/O, 1/I/L).

## Live posities

- Tijdens een opname doet de app elke 30 s een `upsert` op `live_positions` (één rij per persoon, wordt overschreven). Code: `app/lib/data/remote/live_sharer.dart`.
- Met het kaartscherm open (en de app op de voorgrond) luistert de app via Realtime naar wijzigingen in `live_positions` voor de actieve groep. Eerst één keer alles ophalen, daarna alleen wijzigingen. Code: `app/lib/features/group/friends_controller.dart`.
- Realtime volgt de RLS-regels voor nieuwe en gewijzigde rijen: je krijgt alleen posities van je eigen groep.
- Let op: DELETE-berichten van Realtime zijn niet te filteren en gaan niet door RLS. Ze bevatten alleen de primaire sleutel (een anonieme `user_id`). De app negeert id's die niet in de groep zitten. Een rij wordt alleen gewist bij delen pauzeren of groep verlaten.
- Delen pauzeren zet `group_members.sharing` uit en wist je rij in `live_positions`.

## Runs, schnaps en leaderboard

- Runs en schnaps gaan via de wachtrij (`app/lib/data/remote/outbox_sync.dart`). Runs met een `upsert` op `(user_id, client_id)`: een run die nog groeit wordt bijgewerkt. Daarvoor is de regel "eigen runs wijzigen" (`20261130000000_runs_update.sql`).
- Schnaps met `ignoreDuplicates`: dubbel versturen telt niet dubbel.
- Leaderboard: `leaderboard(group, from, to)` voor "Vandaag" (lokale kalenderdag) en "Hele vakantie" (`starts_on` t/m `ends_on` van de groep, of alles als die leeg zijn). Het laatste resultaat wordt op de telefoon bewaard.

## Sleutels

- In de app: alleen de **publishable key** (`sb_publishable_...`) en de project-URL. Die mogen in de app, RLS beschermt de data.
- Nooit de `service_role`- of secret key in de app of in Git.

## Lokaal of in de cloud

| Omgeving | Hoe |
| --- | --- |
| Lokaal | `supabase start` (Supabase CLI met Docker Desktop). Anonieme inlog staat aan in `supabase/config.jsonc` (`"enable_anonymous_sign_ins": true`) |
| Test in de cloud | Gratis project `skitracker-test`, `supabase link` en `supabase db push` |
| Live | Gratis project `skitracker-live`, alleen migraties via `supabase db push` |
