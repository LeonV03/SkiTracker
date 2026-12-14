# Batterij

Doel: de app gebruikt op een skidag niet meer batterij dan een gewone skitracker-app. Dat kan, omdat de grootste verbruikers (GPS, mobiel netwerk, scherm) alle drie in te stellen zijn.

## De drie grote verbruikers

| Verbruiker | Wat we doen |
| --- | --- |
| GPS | Alleen elke seconde tijdens een afdaling. In de lift minder vaak, bij stilstand bijna niets. |
| Mobiel netwerk | Kleine, gebundelde berichten. Geen open verbinding op de achtergrond. Niet blijven zoeken bij slecht bereik. |
| Scherm | Donker thema. Met het scherm uit wordt er niets getekend. |

## GPS past zich aan

| Toestand | Herkend aan | GPS-instelling |
| --- | --- | --- |
| Afdaling | Snelheid boven 8 km/u, hoogte daalt | Elke 1 s, hoge nauwkeurigheid |
| Lift | Gelijkmatig stijgen langs een liftlijn, ook bij de laatste fix | Elke 5 s, GPS (hoge nauwkeurigheid) |
| Langzaam / wachten | Onder 5 km/u | Elke 10 s, GPS (hoge nauwkeurigheid) |
| Stilstand of hut | Langer dan 2 min stil (gemeten over 20 s) | GPS 1× per 30 s, geen afstandsfilter. Weer naar Langzaam zodra de GPS of de versnellingsmeter beweging ziet |
| Telefoon in tas thuis / dal | Buiten het skigebied en geen beweging | Opname pauzeert automatisch |

Stilstand gebruikt sinds 2026-12-14 ook GPS (1× per 30 s) in plaats van netwerklocatie. Netwerklocatie zit op de berg honderden meters ernaast, en met het scherm uit slaapt de versnellingsmeter vaak. Na de lunch bleef de app dan de rest van de dag "stil": geen runs en geen kilometers meer.

**Waakhond**: komt er 2 minuten (bij stilstand 3 minuten) geen enkele fix, dan start de opname de GPS opnieuw (`Recorder._checkGps`). Eindigt de locatiestroom van Android vanzelf, dan vraagt `geolocator_source.dart` na 5 s opnieuw.

Lift en Langzaam gebruiken echte GPS, alleen minder vaak (besluit 2026-12-14). Met "gebalanceerd" kreeg je op de berg vaak netwerklocatie: grove of oude posities. Daardoor bleef de app na de lift te lang in de lift-stand en klopte de snelheid niet. De zuinige stand bij stilstand blijft netwerklocatie. Verder: de snelle 1 s-stand blijft na een kort langzaam moment alleen in een afdaling 15 s aan (niet in de lift), een sprong binnen de nauwkeurigheid van de fixes telt niet als snelheid, en een fix met een oudere tijd dan de vorige wordt genegeerd.

Op Android gebruikt `geolocator` standaard de Fused Location Provider. Die combineert GPS, wifi en sensoren en is zuiniger dan alleen GPS. Gebruik een `distanceFilter` van 0 tijdens afdalingen en 10 m in andere toestanden.

Waarom bij stilstand niet helemaal uit: Android houdt de foreground service (en dus de app) alleen in leven zolang er een locatieverzoek loopt. De zuinigste stand kost bijna niets en voorkomt dat Android de opname stopt.

Code: `app/lib/tracking/location/gps_profile.dart` (de tabel), `profile_selector.dart` (welke toestand) en `recorder.dart`.

### Barometer

- De barometer wordt één keer per seconde gelezen (niet de standaard 5×), zodat de telefoon tussendoor kan slapen.
- De barometer geeft het verloop van de hoogte, de GPS de absolute hoogte. De app vergelijkt ze en schuift de barometerhoogte langzaam naar de GPS (`sensors.dart`).
- De barometer telt pas mee als hij zelf minstens 3 m verschil heeft gemeten, en niet als hij vlak blijft terwijl de GPS meer dan 50 m stijgt of daalt (kapotte sensor, of de emulator met vaste 1013 hPa). De analyse controleert dat ook over de hele opname en valt dan terug op GPS-hoogte.
- Android geeft met `useMSLAltitude` de hoogte boven zeeniveau. Zonder die instelling zit de GPS-hoogte hier ~48 m te hoog.

## Zuinig delen met de groep

- **Versturen**: elke 30 s één kleine `upsert` van je positie via HTTP, alleen tijdens een opname. Geen open WebSocket als de app op de achtergrond staat. Bij stilstand of in een hut maar eens per 5 minuten, of meteen als je status verandert.
- **Ontvangen**: Supabase Realtime alleen zolang het kaartscherm open is en de app op de voorgrond staat. Daarna sluit de app de verbinding.
- **Runs**: één samenvatting per run, gebundeld met andere wachtende berichten.
- **Geen bereik**: niet steeds opnieuw proberen. Wachttijd loopt op: 1, 2, 5, 10 minuten.
- **Delen gepauzeerd**: er wordt dan niets verstuurd, alleen lokaal opgenomen.

Tip voor op de berg: in vliegtuigmodus werkt GPS op de meeste telefoons gewoon. De app neemt dan alles op en verstuurt het later. Dat is de zuinigste stand.

## Batterijmodus

Iedereen draait op **Normaal**: afdaling elke 1 s, lift elke 5 s, live delen elke 30 s. Er is bewust geen keuze in de app (besluit 2026-12-10). De code kent nog Zuinig en Precies (`gps_profile.dart`), maar die zijn niet te kiezen.

## Accu in beeld

Tijdens een opname staat onder het live paneel "Accu 64% · tot ~16:40" (`battery_watch.dart`). De app leest het accupercentage eens per 2 minuten, alleen tijdens een opname. De schatting is een rechte lijn vanaf de eerste meting; pas na 20 minuten en 2% verbruik. Opladen tussendoor begint een nieuwe lijn. Oranje als de accu het niet tot 17:00 haalt.

## Ski je nog?

Vanaf 16:30, na 30 minuten zonder run of lift, komt een melding "Ben je nog aan het skiën?" met **Ja, doorgaan** en **Stop opname** (`recording_notification.dart`, `Alerts.kt`). Na "Ja, doorgaan" pas weer na 30 minuten. Er is geen automatische stop.

## Android-instellingen die nodig zijn

- Foreground service met een vaste melding. Zonder melding stopt Android de opname. Het is onze eigen dienst (`RecordingService.kt`, type location), niet die van `geolocator`, zodat de melding live gegevens kan tonen:
  - ingeklapt: snelheid en km geskied in de titel, waar je bent (piste of lift) en een opnameklok die de telefoon zelf laat lopen;
  - uitgeklapt: runs, topsnelheid en hoogtemeters omlaag;
  - een knop **Pauze** / **Hervatten**. Bij gepauzeerd blijft de melding staan (zonder GPS), bij stoppen verdwijnt hij.
  - Zuinig: de melding ververst hooguit eens per 5 s, bij stilstand eens per 30 s, en alleen als er een nieuwe locatie of statuswijziging is (`recording_notification.dart`).
- **App wegvegen stopt de opname niet.** De app gebruikt één Flutter-engine per proces (`MainActivity.kt`, `FlutterEngineCache`). Wegvegen sluit alleen het scherm; de dienst (`stopWithTask=false`) houdt het proces en dus de Dart-code en GPS in leven. Open je de app weer, dan zie je dezelfde lopende opname.
- Bij een replay (testmodus) is er geen melding.
- **Galaxy Watch** (`docs/HORLOGE.md`): dezelfde gegevens gaan op dezelfde momenten als de melding via Bluetooth naar het horloge. Eén klein bericht per update; geen extra GPS of netwerk.
- Locatietoestemming "Tijdens gebruik" is genoeg: de foreground service blijft locaties krijgen met het scherm uit. "Altijd toestaan" is niet nodig.
- Vraag bij de eerste opname om de app uit te zonderen van accu-optimalisatie. Leg in één zin uit waarom.
- **Spaarstand** van de telefoon (Samsung: Energiebesparing) zet op veel toestellen de GPS uit als het scherm uit is. Android kent hiervoor geen uitzondering per app. Daarom waarschuwt de app bij **elke** start of hervatting van een opname als de spaarstand aan staat, met een knop naar die instelling (`DeviceChannel.kt`, `lib/tracking/device/`). De opname start daarna hoe dan ook. Gaat de spaarstand **tijdens** de opname aan (Samsung vraagt dat zelf bij 15%), dan geeft `RecordingService.kt` meteen een melding met dezelfde knop (`Alerts.kt`).
- **Na een crash of herstart** gaat een opname van vandaag vanzelf verder zodra je de app opent (als locatie aan staat). De tijd ertussen ontbreekt. Een opname van een eerdere dag blijft op pauze, anders lopen twee dagen in elkaar.
- Sommige merken (Samsung, Xiaomi, Huawei) stoppen apps extra snel. Toon een link naar uitleg voor dat merk.

## Meten

1. Neem op dezelfde dag, met dezelfde telefoon, op met SkiTracker en met de skitracker-app die je nu gebruikt. Wissel per halve dag.
2. Lees het verbruik af in Android: Instellingen › Batterij › Gebruik per app.
3. Noteer in de app zelf: batterijpercentage aan het begin en eind van de opname (de app logt dit per uur).
4. Zit SkiTracker hoger? Kijk eerst naar hoe vaak de GPS op 1 s stond en hoeveel netwerkberichten er gingen.

Thuis testen kan ook: een wandeling of fietstocht van een uur in de stand Normaal.

## Kou

Kou laat de batterij sneller leeg lijken lopen. Telefoon in een binnenzak, powerbank mee. De app kan dat niet oplossen, wel melden: bij minder dan 20% stelt de app de stand Zuinig voor.
