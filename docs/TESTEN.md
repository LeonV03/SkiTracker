# Testen op je PC

Je kunt bijna alles thuis op je PC testen. Alleen batterij, barometer en opnemen met het scherm uit test je op je telefoon.

## Drie niveaus

| Niveau | Waarvoor | Hoe snel |
| --- | --- | --- |
| 1. Chrome op je PC | Schermen, kaart, groep, leaderboard. GPS via replay van een GPX-bestand | Seconden |
| 2. Android-emulator | De echte Android-app, foreground service, GPS-route uit een GPX-bestand | Minuut |
| 3. Je eigen telefoon via USB | Batterij, barometer, scherm uit, een echte wandeling | Paar minuten |

## Eenmalig installeren (Windows)

1. **Git** en **GitHub Desktop** (of alleen Git).
2. **Flutter SDK** (stable) in `C:srclutter` (niet in OneDrive) en `flutter doctor` draaien tot alles groen is.
3. **Android Studio** met Android SDK en een emulator (bijvoorbeeld Pixel, API 35).
4. **Python 3** voor `area-builder`.
5. **Docker Desktop** en de **Supabase CLI** voor een lokale database. De CLI hoeft niet apart geïnstalleerd: `npx supabase <commando>` werkt met Node. Liever geen Docker? Gebruik dan een gratis Supabase-project `skitracker-test` in de cloud.
6. **pmtiles CLI** (één bestand, van de Protomaps GitHub-releases) voor het kaartpakket.
7. Op je telefoon: Ontwikkelaarsopties en USB-foutopsporing aan.

## De testomgeving starten

```bash
# 1. Database lokaal
supabase start
supabase status            # kopieer API URL en publishable key naar env/test.json

# 2. Kaartpakketten lokaal serveren (in een tweede venster)
cd area-builder
.venv/Scripts/python serve.py   # areas.json en de zip op http://localhost:8000
                                # kaart bekijken: http://localhost:8000/preview.html

# 3. App in Chrome
cd app
flutter run -d chrome --dart-define-from-file=../env/test.json
```

Maak `env/test.json` door `env/test.example.json` te kopiëren en in te vullen. Dit bestand gaat niet naar GitHub.

Op de emulator is je PC niet `localhost` maar `10.0.2.2`. Maak daarvoor een `env/emulator.json` met die adressen. Debug-builds mogen gewoon HTTP naar `10.0.2.2` en `localhost` (`android/app/src/debug/res/xml/network_security_config.xml`); release-builds alleen HTTPS.

In Chrome werkt de kaart alleen online: de browser heeft geen bestandssysteem, dus de app gebruikt het uitgepakte pakket van `serve.py`. Offline testen doe je op de emulator of je telefoon.

### Offline-test (eis van fase 2)

```bash
adb shell cmd connectivity airplane-mode enable    # vliegtuigmodus aan
adb shell am force-stop nl.skitracker.skitracker   # app helemaal sluiten
adb shell am start -n nl.skitracker.skitracker/.MainActivity
# kaart moet laden met reliëf, pistes, liften en hutten
adb shell cmd connectivity airplane-mode disable
```

Let op: `flutter install` verwijdert eerst de app, en daarmee ook de gedownloade gebieden.

## Testrit: thuis testen met echte GPS

De knop is verborgen, zodat vrienden niet per ongeluk testritten in de groep zetten. Tik in Gebieden 7 keer snel op het versienummer onderaan ("SkiTracker 1.2.5"). Dan staat onder "Start opname" de knop "Testrit (alle afstand telt)". Nog eens 7 keer tikken zet hem weer uit. De keuze blijft bewaard na herstarten. Dat is een gewone opname met echte GPS, maar elk stuk bewegen van minstens 200 m telt als run, ook vlak of bergop, tot ongeveer 250 km/u. Zo test je lopend, fietsend of met de auto de achtergrond-opname, het opslaan, de geschiedenis en de groep. Een gewone opname telt alleen afdalingen (zie ARCHITECTUUR.md), dus een autorit geeft daar "Geen runs".

De dag heet "Testrit" in de geschiedenis (`recordings.source = 'test'`). De runs gaan ook naar je groep. Verwijder de dag daarna in Geschiedenis, dan verdwijnen ze ook weer uit het leaderboard.

## Nep-GPS: replay-modus

Met `ENABLE_GPS_REPLAY=true` vraagt de app bij "Start opname" of je echte GPS wilt of de testdag wilt afspelen, op 1x, 5x of 20x. De testdag komt van `serve.py` (`/testdata/flachau-testdag.gpx`, naast `areas.json`), dus hij zit niet in de app zelf. De app doet dan alsof je echt skiet: kaart, live paneel en dagoverzicht werken. Op 20x duurt de testdag ongeveer 12 minuten.

De replay volgt het GPS-profiel zoals een echte GPS: in de lift één punt per 5 s, bij stilstand bijna niets. Zo test je ook de zuinige GPS.

Herstel na een crash: sluit de app tijdens een opname (`adb shell am force-stop nl.skitracker.skitracker`) en start opnieuw. De opname komt terug als "Gepauzeerd", met alles wat al was opgenomen.

Na `flutter run` kan de app op het Flutter-logo blijven hangen als de verbinding met de tool wegvalt ("Lost connection to device"): de debug-build wacht dan op de debugger. Start `flutter run` opnieuw.

OneDrive: de map `app/build` is een directory junction naar `C:\dev\skitracker-build\app-build`, omdat OneDrive build-bestanden vergrendelt. Opnieuw aanmaken na een verse clone:

```powershell
New-Item -ItemType Junction -Path app\build -Target C:\dev\skitracker-build\app-build
```

Testbestanden in `testdata/`:

| Bestand | Inhoud |
| --- | --- |
| `flachau-testdag.gpx` | Nep-skidag gemaakt door `area-builder` langs echte liften en pistes, met hutpauze |
| `flachau-testdag.expected.json` | De juiste antwoorden voor die dag: elke lift, run, rij, pauze en hut met tijden, pistes, afstand, hoogtemeters en topsnelheid |
| `wandeling-thuis.gpx` | Je eigen opname van een wandeling (zelf toevoegen) |
| `gps-uitschieters.gpx` | Dezelfde testdag met foute punten: sprong van 300 m, piek van 140 km/u, 20 s slechte nauwkeurigheid |
| `gps-uitschieters.expected.json` | Waar die foute punten zitten |

De testdag opnieuw maken (na een nieuw kaartpakket):

```bash
cd area-builder
.venv/Scripts/python make_test_gpx.py            # vaste seed: elke keer dezelfde dag
```

De dag bekijken op de kaart: start `serve.py` en open `http://localhost:8000/preview.html?gpx=flachau-testdag.gpx`.

Waarden in `expected.json` zijn zonder GPS-ruis berekend. Topsnelheid is de hoogste snelheid die 3 seconden is volgehouden. Een hutbezoek splitst een afdaling in twee runs.

## Android-emulator met een route

1. Start de app op de emulator: `flutter run --dart-define-from-file=../env/emulator.json`.
2. Open in de emulator Extended controls › Location › Routes.
3. Kies Load GPX/KML en selecteer `testdata/flachau-testdag.gpx`. Kies een snelheid en speel af.
4. Zet het scherm van de emulator uit en kijk of de opname doorgaat.

## Twee gebruikers tegelijk

Groep en live volgen test je met twee apparaten op dezelfde testdatabase:

- Chrome-venster + emulator, of
- emulator + je telefoon.

Elk apparaat krijgt een eigen anoniem account. Maak op de ene een groep en join op de andere met de code.

## Automatische tests

```bash
cd app
flutter test                   # analyse: runs, lift, pauze, topsnelheid op testdata/
cd ../area-builder
python -m pytest               # Overpass-parser, manifest, bbox
supabase db reset              # migratie opnieuw toepassen en controleren
```

Groepen tegen de echte lokale database (na `supabase start`). Drie anonieme "telefoons" maken een groep, joinen met een slordig getypte code, en controleren dat iemand buiten de groep niets ziet (RLS):

```powershell
cd app
$env:SUPABASE_TEST_URL = "http://127.0.0.1:54321"
$env:SUPABASE_TEST_KEY = "<publishable key uit supabase status>"
flutter test test/integration
```

Zonder die variabelen wordt deze test overgeslagen.

## Op je telefoon

```bash
cd app
flutter run --release --dart-define-from-file=../env/test.json
```

Neem een wandeling of fietstocht van een uur op. Controleer afstand, hoogteverschil en batterijverbruik (zie [BATTERIJ.md](BATTERIJ.md)).
