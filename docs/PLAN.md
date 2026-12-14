# Plan

SkiTracker is een gratis Android-app die zonder inlog en zonder bereik werkt. Je kiest vooraf een skigebied, downloadt het kaartpakket thuis, en volgt op de berg je eigen runs en die van je groep. De app mag niet meer batterij gebruiken dan een gewone skitracker.

## Eisen

| Eis | Oplossing | Document |
| --- | --- | --- |
| Geen inlog, telt per telefoon | Supabase anonieme inlog, alleen een naam; de groep geeft een kleur | [SUPABASE.md](SUPABASE.md) |
| Werkt zonder bereik | Lokale SQLite-database, uploads via wachtrij | [ARCHITECTUUR.md](ARCHITECTUUR.md) |
| Vooraf gekozen skigebied | Lijst met gebieden (`areas.json`), per gebied een pakket | [KAART-EN-3D.md](KAART-EN-3D.md) |
| Kaart downloaden | Eén zip per gebied: basiskaart, pistes, liften, hutten, reliëf | [KAART-EN-3D.md](KAART-EN-3D.md) |
| Groepen | Code van 6 tekens en QR, delen via WhatsApp | [SUPABASE.md](SUPABASE.md) |
| Weinig batterij | GPS past zich aan (piste, lift, stilstand), zuinig delen | [BATTERIJ.md](BATTERIJ.md) |
| 3D-gevoel | Reliëfschaduw op de live kaart, aparte 3D-terugblik | [KAART-EN-3D.md](KAART-EN-3D.md) |
| Testen op de PC | Chrome, Android-emulator met GPX-route, lokale Supabase | [TESTEN.md](TESTEN.md) |
| Live zetten en delen | Eén APK-link via GitHub Releases in het WhatsApp-bericht, Supabase-project in de cloud | [LIVE-ZETTEN.md](LIVE-ZETTEN.md) |
| iPhone | Eerst web-versie om mee te kijken, later een echte app | [LIVE-ZETTEN.md](LIVE-ZETTEN.md) |

## Fases

Fase 0 tot en met 5 zijn nodig voor de vakantie. Fase 6 is extra.

| Fase | Wat | Klaar als |
| --- | --- | --- |
| 0. Basis | Repo, tools, Flutter-project, Supabase-testproject | `flutter run -d chrome` toont een leeg scherm met "SkiTracker" |
| 1. Kaartpakket | `area-builder` maakt een zip voor Snow Space Salzburg | Zip bevat basiskaart, reliëf, pistes, liften, hutten en manifest |
| 2. Offline kaart | Gebieden-scherm, downloaden, kaart met reliëf en pistes | Kaart werkt in vliegtuigmodus |
| 3. Opname en analyse | Zuinige GPS-opname, runs/lift/pauze herkennen, dagoverzicht | Testdag uit `testdata/` geeft de juiste runs en snelheden |
| 4. Groep | Anonieme inlog, groep maken en joinen, live posities, leaderboard | Twee telefoons (of emulator + telefoon) zien elkaar |
| 5. Live | Live Supabase-project, ondertekende APK, delen met vrienden | Vrienden installeren via een link en zien de groep |
| 6. Extra's | Legenda, gekleurd spoor en dagkaart, piste-wedstrijden, afspreekpunten (klaar). Nog: 3D-terugblik, web-versie voor iPhone, dagbericht, dagkaart delen als afbeelding, pisteverzamelaar, badges | Naar wens |

Belangrijk controlemoment na fase 3: neem thuis een wandeling of fietstocht op en controleer afstand, hoogte en batterij.

## Opdrachten voor Claude Code

Gebruik ze in deze volgorde. Laat Claude Code bij elke opdracht eerst een plan maken.

**Fase 0**
- [x] "Lees CLAUDE.md en docs/. Maak in app/ een Flutter-project (Android, iOS, web) met mappenstructuur uit docs/ARCHITECTUUR.md, een thema uit docs/ONTWERP.md, en het inlezen van env-bestanden via --dart-define-from-file."
- [x] "Zet de Supabase-migratie in supabase/migrations klaar voor `supabase start` en controleer dat `supabase db reset` zonder fouten draait."

**Fase 1**
- [x] "Bouw area-builder/build_area.py volgens docs/KAART-EN-3D.md. Start met het ophalen van pistes, liften, skiroutes en hutten via Overpass voor Snow Space Salzburg en sla ze op als GeoJSON."
- [x] "Voeg toe: basiskaart en reliëf uitsnijden met pmtiles extract, manifest.json maken, alles zippen, en areas.json bijwerken."
- [x] "Maak een script dat een nep-skidag als GPX maakt langs echte liften en pistes uit het pakket, met lift, afdalingen en een pauze bij een hut. Sla op in testdata/."

**Fase 2**
- [x] "Bouw het gebieden-scherm: areas.json ophalen, zip downloaden met voortgang, uitpakken, status 'Offline klaar'."
- [x] "Bouw het kaartscherm met maplibre_gl: lokale PMTiles-basiskaart, hillshade uit het reliëf, pistes in hun kleur, liften, hutten en bronvermelding."

**Fase 3**
- [x] "Bouw de opname volgens docs/BATTERIJ.md: foreground service, adaptieve GPS per toestand, barometer, opslag in drift. Plus een replay-modus die een GPX-bestand afspeelt als nep-GPS."
- [x] "Bouw de analyse: segmenten lift/afdaling/pauze/hut, piste per run, topsnelheid met 2-secondenregel (was 3), hoogtemeters met barometer. Unit tests op testdata/."
- [x] "Bouw het dagoverzicht en het live paneel onder de kaart volgens het ontwerp."

**Fase 4**
- [x] "Koppel Supabase: anonieme inlog bij eerste start, profiel met naam en kleur, groep maken en joinen via de functies uit de migratie, QR en WhatsApp-deeltekst."
- [x] "Bouw live delen volgens docs/BATTERIJ.md (upsert elke 30 s, Realtime alleen in de voorgrond) en het leaderboard via de leaderboard-functie. Uploads van runs via de wachtrij."

**Fase 5**
- [x] "Volg docs/LIVE-ZETTEN.md: release-signing, GitHub Action die bij een tag de APK bouwt en in een Release zet." (De uitnodigingspagina werd de vaste APK-link in het WhatsApp-bericht.)

**Fase 6**
- [x] Kaart: legenda, eigen kompas in de knoppenkolom. Het spoor (gekleurd op snelheid, liften gestippeld) staat alleen op de dagkaart in het tabblad Vandaag, niet op de live kaart.
- [x] Piste-wedstrijden: snelste volledige afdaling per piste in de groep, als tabje "Pistes" in het leaderboard, met kaartje van de piste.
- [x] Afspreekpunten: plek en tijd op de kaart, ook offline te maken. Iedereen tikt **Gezien**; oranje balk tot je dat doet, ✓-lijst per lid.
- [x] Noodnummers (SOS-knop): 144 pistenredding, 140, 112, en liftpersoneel en kassa. Bellen alleen via de telefoonknop.
- [x] Pistenummers op de kaart en bij de runs ("24b Kammabfahrt"), duidelijke hutnamen.
- [x] Geschiedenis (vijfde tabblad): je eigen dagen (offline, met dagkaart) en je groepen met rapport.
- [x] Vakantie afsluiten (alleen de maker) en vakantierapport: podium, totalen, leuke vergelijkingen, prijzen (Snelheidsduivel, Kilometervreter, Hoogtemeterkoning, Runmachine, Lange adem, Pistekoning, Vroege vogel, Doorzetter), delen als afbeelding.

## Open vragen

- Wanneer is de vakantie? Dat bepaalt hoeveel van fase 6 haalbaar is.
- Hoeveel vrienden doen mee, en hoeveel hebben een iPhone?
- ~~Leaderboard per dag, per vakantie, of allebei?~~ Allebei: keuze "Vandaag" / "Hele vakantie" op het groepsscherm.
