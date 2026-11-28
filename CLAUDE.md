# Instructies voor Claude Code

Lees eerst `docs/PLAN.md` en het document van de fase waar je aan werkt.

## Vaste regels

- **Alles gratis.** Geen betaalde diensten, packages of API's. Twijfel je, vraag het eerst.
- **Offline-first.** De telefoon is de bron van waarheid. Elke functie moet zonder bereik werken, behalve het live volgen van vrienden. Uploads gaan via een wachtrij.
- **Zuinig.** Volg `docs/BATTERIJ.md`. Geen GPS van 1 seconde in de lift of bij stilstand. Geen open Realtime-verbinding als de app op de achtergrond staat.
- **Geen inlog.** Supabase anonieme inlog. Nooit e-mail, telefoonnummer of wachtwoord vragen.
- **Android eerst**, maar schrijf niets wat iOS onmogelijk maakt. Platformcode achter een interface.
- **Teksten in de app in het Nederlands.** Code, namen en commentaar in het Engels.
- **Geheimen nooit committen.** Alleen `env/*.example.json` staat in Git. Nooit de Supabase `service_role`-sleutel in de app.
- **Bronvermelding** van OpenStreetMap, Protomaps en Mapterhorn altijd zichtbaar op de kaart.

## Werkwijze

1. Maak bij elke fase eerst een kort plan en wacht op akkoord.
2. Kleine stappen. Na elke werkende stap: tests draaien en committen.
3. Analysecode (runs, lift, pauze, snelheid) altijd met unit tests op GPX-bestanden uit `testdata/`.
4. Pas `docs/` aan als een keuze verandert.

## Techniek

| Onderdeel | Keuze |
| --- | --- |
| App | Flutter (stable), Dart 3 |
| Kaart | `maplibre_gl` met lokale PMTiles, hillshade-laag |
| Lokale database | `drift` (SQLite) |
| Locatie | `geolocator` met Android foreground service |
| Sensoren | `sensors_plus` (barometer, versnellingsmeter) |
| Backend | `supabase_flutter`, anonieme inlog, Postgres + RLS, Realtime alleen in voorgrond |
| Kaartpakketten | Python 3 in `area-builder/`, Overpass API, `pmtiles` CLI |

## Handige commando's

```bash
# app
cd app
flutter pub get
flutter test
flutter run -d chrome --dart-define-from-file=../env/test.json
flutter run --dart-define-from-file=../env/test.json            # emulator of telefoon

# backend
supabase start                 # lokale Supabase (Docker)
supabase db reset              # migraties opnieuw toepassen
supabase db push               # migraties naar het gekoppelde project

# kaartpakket
cd area-builder
python -m venv .venv && .venv/Scripts/activate   # Windows
pip install -r requirements.txt
python build_area.py --area snow-space-salzburg
```
