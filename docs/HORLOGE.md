# Galaxy Watch

Een kleine app voor Wear OS-horloges (Galaxy Watch 4 en nieuwer). De telefoon blijft de opname doen; het horloge laat alleen zien wat de telefoon stuurt.

## Wat je ziet

- **Tegel** (veeg vanaf de wijzerplaat): groot de huidige snelheid, daaronder in amber de **topsnelheid** van de dag. Een blauwe ring langs de rand laat zien hoe dicht je bij je top zit (ring vol = je top; onder 30 km/u top rekent de ring met 30). Verder waar je bent, km geskied, opnametijd, runs en een knop **Pauze** / **Hervatten**. Tik op de rest van de tegel om het scherm te openen.
- Topsnelheid en km tellen alleen afdalingen (minstens 30 m omlaag en 200 m lang), net als in de app. Een vlakke autorit geeft dus wel snelheid, maar geen top of km. Snelheden boven 120 km/u ziet de analyse als GPS-fout.
- **Scherm** (app SkiTracker op het horloge): hetzelfde, groter, met een klok die per seconde loopt.
- Geen opname: "Geen opname. Start op je telefoon."
- Langer dan 2 minuten niets van de telefoon gehoord: "Telefoon niet bereikbaar".

## Hoe het werkt

| Stuk | Code |
| --- | --- |
| Telefoon stuurt | `app/android/app/.../WatchLink.kt`: bij elke update van de melding een `DataItem` op `/skitracker/recording` (Wear OS Data Layer, via Bluetooth). Dus net zo vaak als de melding: hooguit elke 5 s, bij stilstand elke 30 s. |
| Knop op het horloge | Bericht `/skitracker/pause` of `/skitracker/resume` → `WatchMessageService` op de telefoon → dezelfde weg als de knop in de melding. |
| Horloge-app | `app/android/wear/`: `PhoneDataService` (ontvangt en bewaart), `RecordingTileService` (tegel), `WatchActivity` (scherm). Gewone Android-views en ProtoLayout, geen Flutter. |

- Beide apps hebben hetzelfde `applicationId` en dezelfde sleutel. Anders praten ze niet met elkaar.
- Wear OS bepaalt hoe vaak een tegel mag verversen; de tegel kan dus iets achterlopen. Het scherm is live zolang het open is.
- Gratis: de Data Layer zit in Google Play services. Niet via de Play Store (die kost geld), maar één keer installeren vanaf de pc.

## Bouwen

De release-workflow bouwt hem mee: bij elke versie staat **SkiTracker-horloge.apk** naast SkiTracker.apk in de GitHub-release. Zelf bouwen kan ook:

```powershell
cd app/android
.\gradlew.bat :wear:assembleRelease
# -> app/build/wear/outputs/apk/release/wear-release.apk
```

Gebruikt dezelfde `key.properties` als de telefoon-app.

## Installeren (één keer, en bij een nieuwe versie)

1. **Horloge en pc op hetzelfde wifi.** Horloge: Instellingen › Verbindingen › Wifi.
2. **Ontwikkelaarsopties aan.** Instellingen › Over horloge › Software › tik 5× op *Softwareversie*.
3. Instellingen › Ontwikkelaarsopties: zet **ADB-foutopsporing** en **Foutopsporing via wifi** aan.
4. Tik op **Foutopsporing via wifi** › **Nieuw apparaat koppelen**. Je ziet een IP-adres met poort en een code van 6 cijfers.
5. Op de pc (`adb` staat in `%LOCALAPPDATA%\Android\Sdk\platform-tools`):
   ```powershell
   adb pair <ip>:<koppelpoort> <code>
   adb connect <ip>:<poort>          # de poort op het scherm Foutopsporing via wifi, niet de koppelpoort
   adb install -r SkiTracker-horloge.apk   # uit de release, of app/build/wear/outputs/apk/release/wear-release.apk
   ```
6. **Tegel toevoegen**: veeg op de wijzerplaat naar links tot het eind › **+** › SkiTracker.
7. Zet daarna **ADB-foutopsporing** weer uit (scheelt batterij).

Telefoon en horloge moeten uit dezelfde release komen (zelfde sleutel). De telefoon moet minstens de versie met horloge-ondersteuning hebben (v1.2.0).
