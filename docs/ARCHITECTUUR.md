# Architectuur

De telefoon is de baas over de data. De server (Supabase) is alleen een brievenbus voor de groep.

## Overzicht

```
 Thuis (wifi)                         Op de berg (vaak geen bereik)
 ─────────────                        ─────────────────────────────
 area-builder (Python, jouw PC)       Flutter-app
   │ Overpass API (OSM)                 ├─ GPS + barometer ──> drift (SQLite)
   │ Protomaps basiskaart               ├─ analyse: runs, lift, pauze, hut
   │ Mapterhorn reliëf                  ├─ kaart: lokaal kaartpakket (PMTiles + GeoJSON)
   ▼                                    └─ wachtrij ──(als er bereik is)──> Supabase
 GitHub Releases                                                            ├─ anonieme inlog
   areas.json + <gebied>.zip ──download──> app                              ├─ groepen, leden
                                                                            ├─ live posities
                                                                            ├─ runs (samenvatting)
                                                                            └─ leaderboard
```

## Offline-first in vier regels

1. Alles wat je meet, gaat eerst naar de lokale database.
2. Wat de groep moet zien, gaat in een wachtrij (`outbox`-tabel) met een eigen `client_id`.
3. Een synchronisatie-taak leegt de wachtrij zodra er bereik is. Dubbel versturen is veilig: de server weigert een `client_id` die hij al heeft.
4. Gegevens van vrienden worden lokaal bewaard. Zonder bereik zie je hun laatste positie met de tijd ("14 min geleden").

## Mappen in `app/lib`

```
lib/
├── main.dart
├── config/            env, thema, kleuren
├── data/
│   ├── local/         drift-database en tabellen
│   ├── remote/        Supabase-client, outbox-sync
│   └── areas/         areas.json, download en uitpakken van kaartpakketten
├── tracking/
│   ├── location/      GPS-service, adaptieve profielen, GPX-replay
│   ├── sensors/       barometer, bewegingsdetectie
│   ├── notification/  vaste opnamemelding (interface; Android via RecordingService.kt)
│   └── analysis/      segmenten, runs, piste-matching, statistieken
├── features/
│   ├── welcome/       naam (kleur geeft de groep)
│   ├── areas/         gebieden kiezen en downloaden
│   ├── map/           live kaart en paneel
│   ├── day/           dagoverzicht
│   ├── group/         groep, leaderboard
│   └── settings/      batterijmodus, delen, gegevens
└── widgets/           gedeelde onderdelen
```

## Lokale tabellen (drift)

| Tabel | Velden | Naar server |
| --- | --- | --- |
| track_points | tijd, lat, lon, gps_alt, baro_alt, snelheid, nauwkeurigheid, profiel | Nee |
| segments | start, eind, type (lift / afdaling / pauze / hut), lift_ref, piste_ref | Nee |
| runs | client_id, start, eind, piste, moeilijkheid, afstand, hoogtemeters, topsnelheid | Ja |
| friends_cache | user_id, groep, naam, kleur, laatste positie, status, tijd | Komt van server |
| outbox | id, soort (`run_upsert`, `run_delete`, `sharing`), sleutel, payload (JSON), pogingen. Eén rij per soort + sleutel: een nieuwere versie vervangt de wachtende | Wordt geleegd |
| synced_runs | client_id, opname, payload zoals de server hem heeft | Nee: onthoudt wat al verstuurd is, zodat alleen gewijzigde runs opnieuw gaan |
| profiel, actieve groep | Geen tabel: `shared_preferences` (`data/local/settings_store.dart`) | Profiel ja, groep komt van server |
| areas | Geen tabel: de map `areas/<id>-v<versie>/` met `manifest.json` is de bron (zie hieronder) | Nee |

GPS-punten gaan nooit naar de server. Dat scheelt data, batterij en privacy.

### Eén skidag is één opname

- Start je op een dag waarop je in hetzelfde gebied al hebt opgenomen (en gestopt), dan gaat de app verder met die opname (`Recorder.start`). Een testrit en een replay blijven apart.
- Oude dagen die nog in stukken staan, toont de geschiedenis als één dag (`recordingSummaries`, sleutel: datum + gebied + soort). De laatste dag wordt bij het openen van de app ook in de database samengevoegd; de runs van de samengevoegde opnames gaan via de outbox uit de groep en komen terug met de nieuwe analyse.
- De analyse laat geen run over een gat in de opname lopen (langer dan 5 min geen punten en meer dan 200 m verder).
- Een klim van meer dan 40 m binnen een stuk zonder bekende lift (een lift die niet op de kaart staat, of omhoog lopen) telt nooit als run.
- Topsnelheid: eerst alleen fixes tot 10 m nauwkeurig; heeft de telefoon die niet (op de berg vaak 10–20 m), dan alle bewaarde fixes (tot 25 m). Fixes mogen tot 2,5 s uit elkaar liggen. Vroeger gaf dat 0 km/u bij veel telefoons.
- De live snelheid gebruikt het moment waarop de fix binnenkwam, niet de tijd in de fix. Geeft een telefoon een veel te lage eigen snelheid (1 km/u terwijl je 60 gaat), dan telt de verplaatsing.
- **Nieuwe rekenregels gelden ook voor oude dagen.** Bij de eerste start na een wijziging van `Recorder.analysisVersion` rekent de app alle afgeronde dagen opnieuw door (`reanalyseStored`). Veranderde runs gaan via de outbox naar de groep (zelfde client-id bij dezelfde starttijd, verdwenen runs worden verwijderd). Dagen van een gebied dat niet op de telefoon staat, blijven zoals ze waren. Verhoog `analysisVersion` bij elke wijziging in de analyse.
- De groep telt al per datum (`started_at` in Europe/Vienna), dus daar is één dag ook één dag.

### Opname op de achtergrond (Android)

- `MainActivity.kt` maakt één Flutter-engine per proces en bewaart die in `FlutterEngineCache`. Sluit het scherm (wegvegen, terugknop), dan blijft de engine draaien; een nieuw scherm hangt aan dezelfde engine. `main()` draait dus maar één keer per proces.
- `RecordingService.kt` is een foreground service (type location, `stopWithTask=false`). Hij loopt zolang er een opname is (ook gepauzeerd) en houdt zo het proces in leven.
- Dart ↔ Android via het kanaal `nl.skitracker/recording`: Dart stuurt `show` (inhoud van de melding) en `hide`; Android stuurt `pause` en `resume` bij een tik op de knop in de melding.
- `features/map/recording_notification.dart` volgt de `Recorder` en bepaalt wat en wanneer er in de melding staat. Getest in `test/features/recording_notification_test.dart`.
- Stopt Android het proces toch (sommige merken), dan komt de opname bij het openen gepauzeerd terug (`Recorder.restoreOpen`).

### Kaartpakketten op de telefoon (fase 2)

- Een gedownload gebied staat in `<app support>/areas/<id>-v<versie>/`. De map met een geldige `manifest.json` is de bron van waarheid; er is geen aparte tabel nodig.
- Downloaden gaat naar een `.part`-bestand. Daarna: sha256 van de zip controleren, uitpakken in een tijdelijke map, elk bestand tegen `manifest.json` controleren en pas dan de map in één keer op zijn plek zetten. Een afgebroken download laat niets half achter. Een nieuwe versie vervangt de oude.
- De laatst opgehaalde `areas.json` wordt bewaard, zodat de lijst ook zonder bereik zichtbaar is.
- De app vervangt `{{AREA_DIR}}` in `style.json` door de lokale map en zet de GeoJSON van pistes, liften en hutten direct in de stijl.
- Web (alleen om te testen op de PC) heeft geen bestandssysteem: daar laadt de app het uitgepakte pakket van `serve.py`. Dat zit achter dezelfde `AreaStore`-interface.

## Analyse in het kort

Code: `app/lib/tracking/analysis/day_analysis.dart`. Tests: `app/test/analysis/` op `testdata/`.

- **Opschonen**: punten met een nauwkeurigheid slechter dan 25 m vallen weg, net als punten die een snelheid boven 120 km/u zouden betekenen (GPS-sprong).
- **Lift**: je ligt binnen 30 m van een liftlijn en je positie langs die lijn schuift van dal naar berg, over minstens 60 % en 100 m van de lift, en minstens 45 s. Je daalt daarbij niet meer dan 10 m. Zo telt ook een vlakke verbindingslift (G-Link), en telt een afdaling onder een lift door niet. Overstappen bij een middenstation (Spacejet 1 → 2) geeft twee ritten.
- **Rij**: stilstaan vlak voor een liftrit, binnen 100 m van het dalstation.
- **Pauze**: langer dan 2 minuten stil (gemeten over 20 s). Een gat zonder GPS-punten op dezelfde plek telt ook als stil: de GPS staat dan uit om stroom te sparen.
- **Hutbezoek**: een pauze van minstens 10 minuten binnen 40 m van een hut. Korter is een pauze, ook naast een hut (bijvoorbeeld bij een bergstation).
- **Afdaling (run)**: alles tussen die stukken dat minstens 30 m daalt en 200 m lang is. Een run loopt dus van het einde van een lift tot de rij of pauze daarna. Een hutbezoek splitst een afdaling in twee runs. Afstand telt alleen als je beweegt, zodat GPS-ruis bij stilstand niet meetelt.
- **Piste per run**: de pistes waar de punten van de run het dichtst bij liggen (binnen 35 m), in volgorde.
- **Topsnelheid**: de hoogste snelheid die je 2 seconden vasthoudt (twee metingen achter elkaar; tot 2026-12-14 was dat 3 seconden), bij voorkeur met punten die nauwkeuriger zijn dan 10 m.
- **Hoogtemeters**: hoogte afgevlakt over ±10 s; barometer als die er is, anders GPS. Per run tellen alle stukken omlaag, ook na een kort klimmetje (`DayAnalyzer.descentM`); een omkeer telt pas na 3 m de andere kant op, zodat ruis niets toevoegt. Of iets een run is, blijft afhangen van begin min eind (minstens 30 m). Omhoog telt alleen de lift.

Deze waarden zijn een startpunt. Stel ze bij met echte testdata.
