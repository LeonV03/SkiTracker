# Live zetten en delen met vrienden

Doel: vrienden krijgen één WhatsApp-bericht met een downloadlink en de groepscode. Ze downloaden **SkiTracker.apk**, openen het bestand, kiezen een naam en vullen de code in. Geen account, geen app store, niets te betalen.

## Wat waar staat

| Wat | Waar |
| --- | --- |
| De app | GitHub Release `v1.0.0`, … als `SkiTracker.apk`. Vaste link: `https://github.com/LeonV03/SkiTracker/releases/latest/download/SkiTracker.apk` |
| Kaartpakketten | GitHub Release `areas`: `areas.json` en `<gebied>-v<versie>.zip` |
| Database | Gratis Supabase-project in de cloud |
| Ondertekensleutel | Op je pc in `C:\Users\l.vos\dev\keys` (buiten de repo) en als GitHub Secret |

De repo moet **openbaar** zijn: anders kunnen vrienden zonder GitHub-account de APK en kaarten niet downloaden. Er staan geen geheimen in Git.

## Eenmalig instellen

### 1. Supabase-project

1. Gebruik het bestaande gratis project **SkiTracker** op [supabase.com](https://supabase.com). Testen gebeurt lokaal (Docker), dus één cloudproject is genoeg.
2. Authentication › Sign In / Providers › zet **Anonymous sign-ins** aan.
3. Zet de database klaar (vanaf de projectmap):
   ```bash
   npx supabase login
   npx supabase link --project-ref <project-ref>
   npx supabase db push
   ```
   Zonder CLI: plak de bestanden uit `supabase/migrations/` op volgorde in Dashboard › SQL Editor en klik Run. Controleer daarna dat elk bestand helemaal is uitgevoerd. Dat ging bij project `znxjzzmysrhsfajffkus` de eerste keer mis.
4. Project Settings › API Keys: noteer de project-URL en de **publishable key** (`sb_publishable_...`). Nooit de secret key gebruiken.

### 2. Ondertekensleutel

De sleutel is al gemaakt: `C:\Users\l.vos\dev\keys\skitracker-upload.jks`, met het wachtwoord in `LEESMIJ.txt` ernaast. `app/android/key.properties` (niet in Git) wijst ernaar, zodat `flutter build apk --release` op je pc ook ondertekent.

**Maak een back-up van die map** (USB-stick, wachtwoordmanager). Zonder dezelfde sleutel kan niemand de app updaten; dan moet iedereen hem verwijderen en opnieuw installeren.

### 3. GitHub Secrets

GitHub › repo › Settings › Secrets and variables › Actions › New repository secret:

| Naam | Waarde |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | De sleutel als tekst: `[Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\Users\l.vos\dev\keys\skitracker-upload.jks")) \| Set-Clipboard` in PowerShell, dan plakken |
| `ANDROID_KEYSTORE_PASSWORD` | Het wachtwoord uit `LEESMIJ.txt` |
| `SUPABASE_URL` | `https://<project-ref>.supabase.co` |
| `SUPABASE_PUBLISHABLE_KEY` | `sb_publishable_...` |

### 4. Kaartpakketten publiceren

**Zonder PC (ook vanaf de telefoon):** GitHub › Actions › **Kaartpakket bouwen** › Run workflow (gebied `snow-space-salzburg`). De workflow bouwt het pakket en zet `areas.json` en de zip in de release `areas`. Wat Overpass voor `osm_named` (Zauchensee) vond, staat in de log van de stap "Build".

**Op de PC:**

1. `python build_area.py --area snow-space-salzburg` (Overpass plat? Voeg `--osm-from ../testdata/snow-space-salzburg` toe).
2. GitHub › Releases › Draft a new release › tag `areas`, titel "Kaartpakketten".
3. Sleep `area-builder/output/areas.json` en de zip erin. Vink **Set as a pre-release** aan, zodat de link "latest" naar de app blijft wijzen.
4. Nieuwe versie van een gebied: bewerk de release `areas`, vervang `areas.json` en voeg de nieuwe zip toe.

## Een nieuwe versie uitbrengen

**Zonder PC (ook vanaf de telefoon):** GitHub › Actions › **Release APK** › Run workflow, branch `main`, versie bijvoorbeeld `v1.2.5`. De workflow maakt de tag en de release zelf.

**Op de PC:**

1. Zet het versienummer in je hoofd: `v1.0.0`, daarna `v1.0.1`, enzovoort.
2. Maak de tag en push hem (GitHub Desktop: History › rechtsklik op de commit › Create Tag, daarna Push):
   ```bash
   git tag v1.0.0
   git push origin v1.0.0
   ```
3. De Action **Release APK** (`.github/workflows/release.yml`) draait de tests, bouwt de ondertekende APK en de horloge-APK en zet ze in een Release. Duurt ongeveer 10 minuten; volg het onder het tabblad Actions.
4. Controleer onder Releases dat de nieuwe versie bovenaan staat met **Latest**. Staat hij er niet, dan is er niets gebouwd en downloadt iedereen nog de oude APK. (Tags `V1.0.4` en `V1.1.0` met hoofdletter startten daardoor geen build; sinds v1.2.0 mag beide.)

De Action **Supabase wakker houden** (`keep-awake.yml`) stuurt twee keer per week één klein verzoek, zodat het gratis project niet in slaapstand gaat.

## Vrienden uitnodigen

1. Maak in de app een groep en tik **Deel via WhatsApp**. Het bericht bevat de groepscode en de downloadlink.
2. Je vriend tikt de link aan op zijn Android-telefoon, opent het gedownloade bestand en tikt **Installeren**. De eerste keer vraagt Android om installeren uit deze bron (Chrome of Bestanden) toe te staan.
3. App open, naam invullen, Gebieden › gebied downloaden (op wifi), Groep › Lid worden met de code.

Updaten: dezelfde link opnieuw openen en installeren. De gegevens blijven bewaard.

### Let op: Android-ontwikkelaarsverificatie

Google gaat eisen dat apps op gecertificeerde Android-telefoons komen van geverifieerde ontwikkelaars. Dat start in september 2026 in vier landen en wordt vanaf 2027 wereldwijd uitgerold. Voor hobbyisten komen gratis accounts met beperkte verspreiding. Gebruikers kunnen apps van niet-geverifieerde ontwikkelaars nog installeren via een extra stappenplan. ([Google](https://support.google.com/android-developer-console/answer/16561738), [Android Developers Blog](https://android-developers.googleblog.com/2026/03/android-developer-verification.html))

Voor deze winter in Nederland verandert er nog niets. Maak voor volgend jaar een gratis account voor beperkte verspreiding aan zodra dat kan.

## iPhone

| Route | Kosten | Wat kan | Nadeel |
| --- | --- | --- | --- |
| Web-versie (fase 6) | Gratis | Vrienden met iPhone volgen live en zien het leaderboard | Geen eigen opname op de achtergrond |
| Gratis Apple ID + Xcode | Gratis, maar een Mac nodig | De echte app op je eigen iPhone | Verloopt na 7 dagen, niet te delen met anderen |
| Apple Developer Program | Betaald, per jaar | TestFlight naar vrienden, later App Store | Kost geld, Mac of cloud-build nodig |

Met een gratis Apple ID installeer je alleen op je eigen apparaten, en het profiel verloopt na 7 dagen ([Expo: free vs paid](https://expo.dev/blog/apple-developer-program-explained-free-vs-paid)). TestFlight-builds blijven 90 dagen werken ([Apple Developer Forums](https://developer.apple.com/forums/thread/806741)).

**Wat je nu al goed doet voor iOS later**: Flutter en `maplibre_gl` werken op iOS. Houd platformcode (achtergrondlocatie, meldingen) achter een interface. Op iOS zijn later nodig: de achtergrondmodus "location updates" en de toestemming "Altijd".

## Checklist voor vertrek

- [ ] Supabase-project wakker (dashboard openen, eventueel Restore)
- [ ] Laatste versie van het kaartpakket gepubliceerd
- [ ] Iedereen heeft de app geïnstalleerd en is lid van de groep
- [ ] Iedereen heeft het gebied gedownload op wifi
- [ ] Accu-optimalisatie uit voor SkiTracker
- [ ] Testopname van 10 minuten met de hele groep, thuis of in het dorp
- [ ] Powerbanks mee
