# Live zetten en delen met vrienden

Live betekent hier: een eigen Supabase-project, kaartpakketten op GitHub Releases, en een ondertekende Android-app die vrienden via een link installeren. Alles gratis.

## Stap 1. Supabase live-project

1. Maak in Supabase een tweede gratis project: `skitracker-live` (regio Frankfurt of een andere EU-regio).
2. Zet Anonymous sign-ins aan, en CAPTCHA voor anonieme inlog.
3. Koppel en zet de database klaar:
   ```bash
   supabase link --project-ref <jouw-project-ref>
   supabase db push
   ```
4. Vul `env/prod.json` met de URL en de publishable key. Niet committen.

## Stap 2. Kaartpakketten publiceren

1. `python build_area.py --area snow-space-salzburg` maakt de zip en werkt `areas.json` bij.
2. Maak op GitHub een Release met tag `areas` en upload `areas.json` en de zip.
3. Nieuwe versie van een gebied? Nieuwe zip (`-v2`), `areas.json` bijwerken. De app ziet dat er een update is.

## Stap 3. Android-app bouwen en ondertekenen

1. Maak één keer een upload-sleutel (keystore). **Bewaar hem veilig en maak een back-up.** Zonder dezelfde sleutel kunnen vrienden niet updaten.
2. Zet het wachtwoord in `app/android/key.properties` (staat in `.gitignore`).
3. Bouw:
   ```bash
   cd app
   flutter build apk --release --dart-define-from-file=../env/prod.json
   ```
4. Beter: een GitHub Action die bij een tag (`v1.0.0`) de APK bouwt en in een Release zet. De sleutel staat dan als GitHub Secret, niet in de repo.

## Stap 4. Delen met vrienden (Android)

| Manier | Hoe | Updates |
| --- | --- | --- |
| Link naar de Release | Vriend opent de link, downloadt de APK en installeert | Zelf opnieuw downloaden |
| Obtainium (aanrader) | Vriend installeert Obtainium en voegt jouw GitHub-repo toe | Melding bij elke nieuwe versie |
| Uitnodigingspagina | GitHub Pages-pagina `…/join?code=K7Q4ZM` met downloadknop, Obtainium-knop en de groepscode | Via Obtainium |

Obtainium installeert en updatet apps rechtstreeks vanaf hun releasepagina, zoals GitHub ([Obtainium](https://github.com/ImranR98/Obtainium)).

De WhatsApp-deeltekst uit de app bevat straks de link naar de uitnodigingspagina en de groepscode. Zo is het één bericht voor installeren én joinen.

### Let op: Android-ontwikkelaarsverificatie

Google gaat eisen dat apps op gecertificeerde Android-telefoons komen van geverifieerde ontwikkelaars. Dat start in september 2026 in vier landen en wordt vanaf 2027 wereldwijd uitgerold. Voor hobbyisten komen gratis accounts met beperkte verspreiding, en installeren via ADB blijft werken. Gebruikers kunnen apps van niet-geverifieerde ontwikkelaars nog installeren via een extra stappenplan. ([Google](https://support.google.com/android-developer-console/answer/16561738), [Android Developers Blog](https://android-developers.googleblog.com/2026/03/android-developer-verification.html))

Voor deze winter in Nederland verandert er nog niets. Maak voor volgend jaar een gratis account voor beperkte verspreiding aan zodra dat kan.

## Stap 5. iPhone

| Route | Kosten | Wat kan | Nadeel |
| --- | --- | --- | --- |
| Web-versie (aanrader voor nu) | Gratis | Vrienden met iPhone volgen live, zien het leaderboard, tikken +1 Schnaps, uploaden een GPX | Geen eigen opname op de achtergrond |
| Gratis Apple ID + Xcode | Gratis, maar een Mac nodig | De echte app op je eigen iPhone | Verloopt na 7 dagen, niet te delen met anderen |
| Apple Developer Program | Betaald, per jaar | TestFlight naar vrienden, later App Store | Kost geld, Mac of cloud-build nodig |

Met een gratis Apple ID installeer je alleen op je eigen apparaten, en het profiel verloopt na 7 dagen ([Expo: free vs paid](https://expo.dev/blog/apple-developer-program-explained-free-vs-paid)). TestFlight-builds blijven 90 dagen werken ([Apple Developer Forums](https://developer.apple.com/forums/thread/806741)).

**Web-versie**: dezelfde Flutter-code als web-build, gehost op GitHub Pages. Kaart, groep en leaderboard werken. Opnemen doen iPhone-vrienden met een gratis GPX-app; na de dag uploaden ze het bestand en de web-versie rekent de runs uit met dezelfde analysecode.

**Wat je nu al goed doet voor iOS later**: Flutter en `maplibre_gl` werken op iOS. Houd platformcode (achtergrondlocatie, meldingen) achter een interface. Op iOS zijn later nodig: de achtergrondmodus "location updates" en de toestemming "Altijd".

## Checklist voor vertrek

- [ ] Supabase live-project wakker (dashboard openen, eventueel Restore)
- [ ] Laatste versie van het kaartpakket gepubliceerd
- [ ] Iedereen heeft de app geïnstalleerd en is lid van de groep
- [ ] Iedereen heeft het gebied gedownload op wifi
- [ ] Locatie "Altijd toestaan" en accu-optimalisatie uit voor SkiTracker
- [ ] Testopname van 10 minuten met de hele groep, thuis of in het dorp
- [ ] Powerbanks mee
