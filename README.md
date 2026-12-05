# Min ontologi

[![Ontologisjekk](https://github.com/oleanders/ontologi.no/actions/workflows/ontologisjekk.yml/badge.svg?branch=main)](https://github.com/oleanders/ontologi.no/actions/workflows/ontologisjekk.yml)

En modell av verden slik jeg ser den. Jeg redigerer begrepene i `ontologi.ttl`.
Bygget leser Turtle-fila og gir alle RDF-utsagn til Elm som startdata.
Elm velger hva som vises. Uten JavaScript er det fortsatt en lenke til Turtle.

## Kjør lokalt

Med Bun og en Node.js-versjon som støttes av Firebase CLI:

```sh
bun install
bun run dev
```

Åpne [Person](http://127.0.0.1:5005/begrep/person) eller Landbruk / Sauehold:
[Besetning](http://127.0.0.1:5005/begrep/besetning) og [Sau](http://127.0.0.1:5005/begrep/sau).
Besetningen har sauer. Navn, opprinnelsesmerke, kjønn, fødselsdato og rase beskriver det enkelte dyret.
elm-watch bygger på nytt ved Elm-endringer. Etter endringer i Turtle kjører du
`bun run bygg:sider` i en annen terminal og laster siden på nytt.

## Firebase Hosting

```sh
bun run build
```

Firebase Hosting serverer bare `dist/`. Det trengs ingen serverprosess.
HTML-rutene bruker begrepenes faste IRI-er, for eksempel `https://ontologi.no/begrep/besetning`.
Legg til `.ttl` for begrepet og dets direkte egenskaper. Hele modellen ligger på `/ontologi.ttl`.

Når du har valgt et Firebase-prosjekt og vil publisere, kan du kjøre
`bunx firebase-tools deploy --only hosting --project PROSJEKT_ID`.
Nettstedet er ikke publisert, og det er ikke valgt et produksjonsprosjekt i repoet.

## Sjekk ontologien

Kjør `bun run lint`. Sjekken leser Turtle, og kontrollerer lokale klasser og
egenskaper under `https://ontologi.no/begrep/`:

- ID-en starter med en liten ASCII-bokstav og kan inneholde tall og bindestreker.
- `rdfs:label` og `rdfs:comment` må ha ikke-tom tekst på bokmål (`@nb`).

Legg nye regler i `lint.js`. GitHub Actions kjører både lint og bygg. Sjekken
gjør ikke OWL-inferens og validerer ikke instansdata med SHACL.
