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
│   └── analysis/      segmenten, runs, piste-matching, statistieken
├── features/
│   ├── welcome/       naam en kleur
│   ├── areas/         gebieden kiezen en downloaden
│   ├── map/           live kaart en paneel
│   ├── day/           dagoverzicht
│   ├── group/         groep, leaderboard, schnaps
│   └── settings/      batterijmodus, delen, gegevens
└── widgets/           gedeelde onderdelen
```

## Lokale tabellen (drift)

| Tabel | Velden | Naar server |
| --- | --- | --- |
| track_points | tijd, lat, lon, gps_alt, baro_alt, snelheid, nauwkeurigheid, profiel | Nee |
| segments | start, eind, type (lift / afdaling / pauze / hut), lift_ref, piste_ref | Nee |
| runs | client_id, start, eind, piste, moeilijkheid, afstand, hoogtemeters, topsnelheid | Ja |
| schnaps | client_id, tijd, hut_osm_id, hut_naam | Ja |
| friends_cache | user_id, naam, kleur, laatste positie, status, tijd | Komt van server |
| outbox | id, soort, payload (JSON), pogingen, volgende_poging | Wordt geleegd |
| areas | id, naam, versie, pad, grootte, gedownload_op | Nee |

GPS-punten gaan nooit naar de server. Dat scheelt data, batterij en privacy.

## Analyse in het kort

- **Lift**: je gaat gelijkmatig omhoog en ligt binnen 30 m van een liftlijn uit het kaartpakket.
- **Afdaling**: je gaat omlaag met meer dan 8 km/u. Een run loopt van het einde van een lift tot het begin van de volgende lift.
- **Pauze/hut**: langer dan 2 minuten stil. Binnen 40 m van een hut: hutbezoek.
- **Piste per run**: het pistestuk waar de meeste punten van de run het dichtst bij liggen.
- **Topsnelheid**: alleen als je die minstens 3 seconden vasthoudt en de GPS-nauwkeurigheid beter is dan 10 m.
- **Hoogtemeters**: barometer voor het verloop, gekalibreerd op de hoogte van het liftstation uit OSM of het reliëf.

Deze waarden zijn een startpunt. Stel ze bij met echte testdata.
