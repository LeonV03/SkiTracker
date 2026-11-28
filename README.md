# SkiTracker

Een gratis ski- en snowboardtracker voor Android (later iPhone), gemaakt voor vakanties in Oostenrijk.

- **Geen inlog**: de telefoon is je account. Je kiest alleen een naam en een kleur.
- **Werkt zonder bereik**: kaart, opname en statistieken werken volledig offline.
- **Kaartpakket per skigebied**: thuis op wifi downloaden, daarna offline. Pistes, liften, hutten en reliëf.
- **Groepen**: groep maken met een code of QR, vrienden live volgen, leaderboard en schnaps-teller.
- **Zuinig**: niet meer batterij dan een gewone skitracker-app.

Eerste doel: klaar voor de vakantie in Flachau (Ski amadé, Snow Space Salzburg).

## Mappen

```
skitracker/
├── app/              Flutter-app (Android, iOS, web voor testen)
├── area-builder/     Python-script dat kaartpakketten per skigebied maakt
├── supabase/         Database: migraties, functies en beveiliging (RLS)
├── env/              Instellingen per omgeving (test / live); echte bestanden niet committen
├── testdata/         GPX-bestanden om zonder berg te testen
└── docs/             Plan, architectuur en handleidingen
```

## Documenten

| Document | Waarover |
| --- | --- |
| [docs/PLAN.md](docs/PLAN.md) | Doel, fases en de opdrachten voor Claude Code |
| [docs/ARCHITECTUUR.md](docs/ARCHITECTUUR.md) | Hoe de onderdelen samenwerken, offline-first, datamodel |
| [docs/BATTERIJ.md](docs/BATTERIJ.md) | Hoe de app zuinig blijft en hoe je dat meet |
| [docs/KAART-EN-3D.md](docs/KAART-EN-3D.md) | Kaartpakketten, reliëf en de 3D-weergave |
| [docs/SUPABASE.md](docs/SUPABASE.md) | Backend: anonieme inlog, groepen, live posities |
| [docs/TESTEN.md](docs/TESTEN.md) | Testomgeving op je PC |
| [docs/LIVE-ZETTEN.md](docs/LIVE-ZETTEN.md) | Live zetten, delen met vrienden, iPhone |
| [docs/ONTWERP.md](docs/ONTWERP.md) | Kleuren, schermen en link naar het ontwerp |

## Snel starten

1. Lees [docs/TESTEN.md](docs/TESTEN.md) en installeer de tools.
2. Open de map in Claude Code en begin bij fase 0 in [docs/PLAN.md](docs/PLAN.md).

## Kosten

Alles gratis: Flutter, OpenStreetMap-data, Protomaps- en Mapterhorn-kaartdata, Supabase gratis plan, GitHub.
Alleen een iPhone-app voor vrienden kost geld (Apple Developer Program). Zie [docs/LIVE-ZETTEN.md](docs/LIVE-ZETTEN.md).

## Bronvermelding kaartdata

Kaartdata © OpenStreetMap-bijdragers (ODbL). Hoogtedata © Mapterhorn en de bronnen daarachter. Basiskaart © Protomaps.
De app toont deze vermelding op de kaart.
