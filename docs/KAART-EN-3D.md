# Kaart en 3D

De live kaart is 2D met reliëfschaduw: dat geeft al een duidelijk berggevoel en is zuinig. Een echte 3D-weergave komt als aparte "3D-terugblik" van je dag.

## Waarom niet live in 3D?

De kaartbibliotheek `maplibre_gl` ondersteunt op Android en iOS nog geen 3D-terrein. Dat werkt alleen in de web-versie (MapLibre GL JS). Aan 3D-terrein voor Android en iOS (MapLibre Native) wordt gewerkt, maar het is nog niet klaar.

Bronnen:
- [MapLibre Flutter feature matrix](https://maplibre.org/flutter-maplibre-gl/compare/feature-matrix/)
- [MapLibre Flutter: globe, terrain and sky](https://maplibre.org/flutter-maplibre-gl/advanced/globe-terrain-sky/)

## Wat je wel krijgt

| Weergave | Waar | Hoe | Batterij |
| --- | --- | --- | --- |
| Reliëfschaduw (hillshade) | Live kaart | Hillshade-laag uit de hoogtedata | Laag |
| Hoogtekleuren | Live kaart, optioneel | Licht blauwgrijs in het dal, wit op de top | Laag |
| Kantelen en draaien | Live kaart | Camera kantelen tot 60° | Laag |
| 3D-terugblik | Dagoverzicht, knop "Bekijk in 3D" | WebView met MapLibre GL JS en terrein, je route als lijn erover | Alleen als je hem opent |

De 3D-terugblik leest hetzelfde lokale reliëfbestand en werkt dus ook offline. Komt 3D-terrein later naar MapLibre Native, dan kan de live kaart ook 3D worden zonder nieuwe data.

## Het kaartpakket

Je mag kaarttegels van openstreetmap.org niet in bulk downloaden voor offline gebruik. Daarom maak je zelf een pakket per gebied.

```
snow-space-salzburg-v1.zip
├── manifest.json        naam, versie, bbox, grootte, datum, bronnen
├── basemap.pmtiles      basiskaart (Protomaps), uitgesneden op de bbox
├── terrain.pmtiles      hoogtedata (Mapterhorn, terrarium-codering), uitgesneden op de bbox
├── pistes.geojson       pistes met naam, ref, moeilijkheid
├── lifts.geojson        liften met naam en type
├── huts.geojson         hutten, restaurants en bars met naam
└── style.json           kaartstijl in de winterse kleuren
```

| Onderdeel | Bron | Hoe |
| --- | --- | --- |
| Basiskaart | Protomaps dagelijkse build | `pmtiles extract <build-url> basemap.pmtiles --bbox=...` |
| Reliëf | Mapterhorn | `pmtiles extract` uit `planet.pmtiles` (tot zoom 12) en, waar beschikbaar, de fijnere archieven ([uitleg](https://protomaps.com/blog/pmtiles-merge-part-1/)) |
| Pistes | OpenStreetMap via Overpass | `piste:type=downhill`, `piste:difficulty`, `piste:name`, `piste:ref` |
| Liften | OpenStreetMap via Overpass | `aerialway=*` (gondola, chair_lift, drag_lift, ...) |
| Hutten | OpenStreetMap via Overpass | `amenity=restaurant/bar/cafe`, `tourism=alpine_hut` binnen de bbox |

Kleur per moeilijkheid (Oostenrijk): `easy` = blauw, `intermediate` = rood, `advanced` = zwart. Skiroutes (`freeride`) gestreept.

### areas.json

```json
{
  "version": 1,
  "areas": [
    {
      "id": "snow-space-salzburg",
      "name": "Snow Space Salzburg",
      "region": "Ski amadé",
      "places": ["Flachau", "Wagrain", "St. Johann"],
      "version": 1,
      "bbox": [13.15, 47.28, 13.50, 47.40],
      "url": "https://github.com/JOUW-NAAM/skitracker/releases/download/areas/snow-space-salzburg-v1.zip",
      "size_mb": 0,
      "updated": "2026-12-01"
    }
  ]
}
```

De bbox hierboven is een voorbeeld. `size_mb` vult het script in.

### Zo werkt `area-builder` (fase 1)

- **bbox**: de gezamenlijke grenzen van de OSM-objecten van het gebied (`landuse=winter_sports`, `osm_objects` in `areas_source.json`) plus 1 km marge. Snow Space Salzburg = relatie 15072985 plus de Shuttleberg Flachauwinkl–Kleinarl (way 341994406), plus Zauchensee-Flachauwinkl (way 461926159). Een deel waarvan het OSM-id nog niet bekend is, zoekt de builder op naam (`osm_named`, binnen `search_km` rond de objecten). Het gevonden id staat in de uitvoer; zet het daarna liever vast in `osm_objects`.
- **Overpass**: drie lichte queries (pistes, liften, hutten) in plaats van één grote. Meerdere gratis servers, met wachten en opnieuw proberen. Antwoorden komen in `cache/`; `--refresh` haalt ze opnieuw op.
- **Hutten**: alleen restaurants, bars en hutten binnen 150 m van een piste of lift. Restaurants in het dorp vallen zo weg.
- **Pistes**: namen en nummers komen ook van de piste-relaties (`route=piste`), want losse stukken hebben vaak geen naam.
- **Reliëf**: Mapterhorn `planet.pmtiles` tot zoom 12 (webp, terrarium). Fijnere archieven pas als dat te grof blijkt.
- **Lettertypen**: Noto Sans-glyphs (Latijns) zitten in het pakket onder `fonts/`, zodat labels offline werken.
- **`style.json`** gebruikt `{{AREA_DIR}}` als plaatshouder. De app vervangt die door de map waarin het pakket is uitgepakt.
- **`url` in `areas.json`** is relatief aan `areas.json` zelf (`snow-space-salzburg-v1.zip`). Zo werkt dezelfde lijst lokaal en straks in GitHub Releases.
- **Bekijken**: `python serve.py` serveert `output/` met ondersteuning voor byte-ranges (PMTiles heeft die nodig) en CORS. Open `http://localhost:8000/preview.html`.
- **TLS**: op Windows weigert de OpenSSL van Python het certificaat van overpass-api.de. Met `truststore` controleert Python via de certificaten van Windows.

### Op de kaart (vanaf pakket v2)

- **Pistenummers** als badge in de pistekleur (witte cijfers, zoals de bordjes op de piste), al vanaf zoom 11,5. Pistenamen pas van dichtbij (zoom 14,5).
- **Hutten** groter en eerder zichtbaar, met de naam zoals hij op de piste bekend is: bij meerdere namen in OSM (`Naam1;Naam2`) de eerste, hutten zonder naam vallen weg. Tik op een hut voor naam en afstand tot de piste.
- **Noodnummers** staan in `areas_source.json` (`emergency`) en komen in het manifest. In de app de rode SOS-knop bovenaan de knoppenkolom; werkt offline. Snow Space Salzburg: 144 (pistenredding via het Rode Kruis, locatie gaat automatisch mee, bron snow-space.com), 140 (Bergrettung), 112. De app zet 112 er altijd bij, ook bij een ouder pakket.

### Reliëf en hoogtelijnen (vanaf pakket v4, hoogtelijnen v6)

- Sterker reliëf (hillshade 0,9, donkerdere schaduw) en pistes met een witte rand, zodat steile stukken, kammen en geulen direct opvallen.
- **Hoogtelijnen** (`contours.geojson`): `area-builder` maakt ze bij het bouwen uit `terrain.pmtiles` (zoom 12, licht gladgestreken, vereenvoudigd). Rustig grijsblauw, zonder hoogtegetallen: dun elke 50 m (vanaf zoom 12), iets dikker elke 250 m (vanaf zoom 10,5). Hoogtes staan in het hoogteprofiel van de dag. Ongeveer 1 MB, in de zip 0,3 MB. De telefoon tekent alleen lijnen, rekent niets. Code: `skibuild/contours.py` (numpy, contourpy).

### Controle na het bouwen

Het script print per gebied: aantal pistes per kleur, aantal liften, aantal hutten en de grootte van elk bestand. Vergelijk het aantal liften met de officiële pistekaart van het gebied. Ontbreekt er veel, dan ligt de bbox verkeerd of is de OSM-data daar onvolledig.

## Gebieden in Ski amadé

| Gebied | Plaatsen |
| --- | --- |
| Snow Space Salzburg | Flachau, Wagrain, St. Johann |
| Schladming-Dachstein | Schladming, Ramsau, Haus |
| Gastein | Bad Gastein, Bad Hofgastein |
| Hochkönig | Maria Alm, Dienten, Mühlbach |
| Großarltal | Großarl, Dorfgastein |

Begin met Snow Space Salzburg. De rest is hetzelfde script met een andere bbox.
