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
Emnemenyen bygges fra `skos:hasTopConcept`, `skos:broader` og `dcterms:subject` i Turtle.
[Landbruk](http://127.0.0.1:5005/tema/landbruk) og [Sauehold](http://127.0.0.1:5005/tema/sauehold)
er SKOS-emner, ikke OWL-klasser. Besetning og Sau beholder sine egne IRI-er.
Besetningen har sauer. Navn, opprinnelsesmerke, kjønn, fødselsdato og rase beskriver det enkelte dyret.
elm-watch bygger på nytt ved Elm-endringer. Etter endringer i Turtle kjører du
`bun run bygg:sider` i en annen terminal og laster siden på nytt.

## Eiendeler

`Traktor`, `Gressklipper`, `Bil` og `Bat` er underklasser av `Eiendel`.
De deler blant annet merke, modellnavn, årsmodell og serienummer; Elm viser også arvede egenskaper.
`brukesPaGardsbruk` og `eiesAvPerson` beskriver henholdsvis bruk og eierskap.
Emnene Landbruk og Private eiendeler organiserer menyen, ikke regnskap eller juridisk eierskap.
Modellen inneholder ingen oppføringer for konkrete eiendeler.

## Firebase Hosting

```sh
bun run build
```

Firebase Hosting serverer bare `dist/`. Det trengs ingen serverprosess.
OWL-klassens IRI kan åpnes i nettleseren: `https://ontologi.no/begrep/Besetning` leder til HTML-ruta `/begrep/besetning`.
RDF-utdraget bruker fortsatt IRI-en med stor forbokstav.
Legg til `.ttl` for RDF-utdraget for et begrep eller emne. Hele modellen ligger på `/ontologi.ttl`.

Når du har valgt et Firebase-prosjekt og vil publisere, kan du kjøre
`bunx firebase-tools deploy --only hosting --project PROSJEKT_ID`.
Nettstedet er ikke publisert, og det er ikke valgt et produksjonsprosjekt i repoet.

## Sjekk ontologien

Kjør `bun run lint`. Sjekken leser Turtle, og kontrollerer lokale klasser og
egenskaper under `https://ontologi.no/begrep/`:

- `owl:Class` bruker PascalCase, som `Besetning` eller `TestTest`.
- `owl:DatatypeProperty` og `owl:ObjectProperty` bruker lowerCamelCase, som `fulltNavn` og `harSau`.
- Andre typer som lint sjekker, beholder små bokstaver og kan bruke bindestrek.
- ID-er bruker ASCII-bokstaver og kan inneholde tall.
- `rdfs:label` og `rdfs:comment` må ha ikke-tom tekst på bokmål (`@nb`).

Legg nye regler i `lint.js`. GitHub Actions kjører både lint og bygg. Sjekken
gjør ikke OWL-inferens og validerer ikke instansdata med SHACL.

## Eksempler

Hver OWL-klasse må ha minst ett fiktivt eksempel. Legg det i `eksempler/*.ttl`,
med navngitte instanser og `rdf:type` (eller `a`) som peker på klassene i
`ontologi.ttl`. Ett eksempel kan vises på flere klassesider, som Besetning og Sau.
Eksempeldata inngår ikke i den nedlastbare ontologien.

Bygget lager Uten markering, Microdata, RDFa, JSON-LD, Turtle og Forenklet YAML
fra den samme fila. Elm viser kodeeksemplene, ikke aktiv HTML. RDFa og JSON-LD
bevarer RDF-datatypene; Microdata viser feltene som HTML, og YAML er bare
en forenklet visning. Kjør `bun run bygg:sider` på nytt etter endringer i
eksempeldata mens den lokale utviklingsserveren kjører.
