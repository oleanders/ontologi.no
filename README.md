<a href="https://ontologi.no/"><img src="./docs/readme-header.png" alt="Ontologi.no. I neste rute … et nytt begrep!" width="840"></a>

[![Ontologisjekk](https://github.com/oleanders/ontologi.no/actions/workflows/ontologisjekk.yml/badge.svg?branch=main)](https://github.com/oleanders/ontologi.no/actions/workflows/ontologisjekk.yml)

En modell av verden slik jeg ser den. Jeg redigerer begrepene i `ontologi.ttl`.
Bygget leser Turtle-fila og gir alle RDF-utsagn til Elm som startdata.
Elm velger hva som vises. Uten JavaScript er det fortsatt en lenke til Turtle.

Webappen ligger i `frontend/`, med Elm-kode i `frontend/src/`, stilark, fonter,
byggeskript og tester. Kjør Bun-kommandoene fra repoets rot.

## Kjør lokalt

Med Bun og en Node.js-versjon som støttes av Firebase CLI:

```sh
bun install
bun run dev
```

Åpne [forsiden](http://127.0.0.1:5005/) for å se alle begrepene gruppert etter tema.
Du kan også gå direkte til [Person](http://127.0.0.1:5005/begrep/person) eller Landbruk / Sauehold:
[Besetning](http://127.0.0.1:5005/begrep/besetning) og [Sau](http://127.0.0.1:5005/begrep/sau).
Emnemenyen bygges fra `skos:hasTopConcept`, `skos:broader` og `dcterms:subject` i Turtle.
[Landbruk](http://127.0.0.1:5005/tema/landbruk) og [Sauehold](http://127.0.0.1:5005/tema/sauehold)
er SKOS-emner, ikke OWL-klasser. Besetning og Sau beholder sine egne IRI-er.
Besetningen har sauer. Navn, opprinnelsesmerke, kjønn, fødselsdato og rase beskriver det enkelte dyret.
elm-watch bygger på nytt ved Elm-endringer. Etter endringer i Turtle kjører du
`bun run bygg:sider` i en annen terminal og laster siden på nytt.

## Åpne en egen modell

Velg «Åpne egen modell» på forsiden og velg en lokal Turtle-fil (`.ttl`).
Prøv med [ontologi.ttl](ontologi.ttl) for å se de samme temaene, diagrammene
og klassedefinisjonene som på forsiden. SPARQL og Turtle-lenkene bruker
den valgte filen. Eksemplene i `eksempler/` tilhører standardmodellen.

Modeller med OWL- eller RDFS-klasser uten temaer får en begrepsliste og et
diagram. Filer med bare instanser, som [besetning.ttl](eksempler/besetning.ttl),
kan utforskes ressurs for ressurs.

Nettleseren behandler filen lokalt og bruker fanens øktlagring til å gjenåpne den
ved oppdatering hvis det er plass. Velg «Bytt fil» for å åpne en ny modell eller
«Bruk standardmodellen» for å fjerne den lagrede kopien og gå tilbake til forsiden.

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

GitHub Actions publiserer til Hosting-siden `ontologi-no` i Firebase-prosjektet `eidjord`.
PR-er fra grener i repoet får en forhåndsvisning i kanalen `pr-<nummer>`.
Hver publisering fornyer forhåndsvisningen i sju dager. Lenken ligger i en
kommentar på PR-en og i sammendraget for Actions-kjøringen. Nye bygg oppdaterer samme kommentar.
Fork- og Dependabot-PR-er kjører bygg og tester uten publisering.
Etter godkjente sjekker på en push til `main`, også etter merge, publiseres
siden på [ontologi-no.web.app](https://ontologi-no.web.app).
Publiseringen bruker repository-secretet `GCP_SA_KEY_EIDJORD`.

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

Hver klasseside har en egen seksjon «Klassedefinisjon» med OpenAPI, LinkML, JSON Schema og Turtle fra `ontologi.ttl`.
OpenAPI, LinkML og JSON Schema tar med overklasser og refererte klasser. Egenskaper uten en grense på én verdi
vises som lister. Formatvalget for klassen og formatvalget for eksemplene huskes hver for seg.

Hver OWL-klasse må ha minst ett fiktivt eksempel. Legg det i `eksempler/*.ttl`,
med navngitte instanser og `rdf:type` (eller `a`) som peker på klassene i
`ontologi.ttl`. Ett eksempel kan vises på flere klassesider, som Besetning og Sau.
Eksempeldata inngår ikke i den nedlastbare ontologien.

Bygget leser og validerer eksempelfilene. Elm bruker dataene til å lage
kodeeksemplet i den valgte fanen. Turtle-fanen viser originalteksten. RDFa og JSON-LD
bevarer RDF-datatypene; Microdata viser feltene som HTML, og YAML er bare
en forenklet visning. OpenAPI og cURL beskriver et fiktivt GET-kall per eksempel.
cURL-fanen viser kommandoen og JSON-svaret. JSON-fanen viser samme svar med korte feltnavn og verdier som tekst.
Eksempler med flere instanser returnerer en liste. Kjør `bun run bygg:sider` på nytt etter endringer i
eksempeldata mens den lokale utviklingsserveren kjører.

## Diagram og SPARQL

Temasider som `/tema/landbruk` viser et klikkbart SVG-diagram i Elm.
Det tar med begreper fra underemner og de nærmeste naboklassene.
Pilene viser underklasser og navngitte OWL-objektegenskaper mellom klassene.
Diagrammet viser modellens relasjoner, ikke faktiske personer, dyr eller ting.

«SPARQL» åpner et hefte over forsiden. På begreps- og temasidene åpner
«SPARQL for denne siden» heftet med en spørring for det valgte begrepet eller temaet.
Spørringen starter mens heftet åpnes. Du kan redigere den og velge «Kjør spørring»
for å se det nye resultatet. Escape eller «Lukk» lukker heftet.
Comunica kjører i en nettleserarbeider mot den aktive modellen.
Prøv SELECT (tabell), ASK (sant eller usant), CONSTRUCT eller DESCRIBE
(tripler). Spørringene endrer ikke data. Standardmodellen bruker `/ontologi.ttl`.
En kjøring viser inntil 200 rader og avbrytes etter 15 sekunder.

`Main.elm` setter sammen delene. `Rdf.elm` leser grafen, `Begrepsside.elm`
viser begrep og tema, `Diagram.elm` tegner SVG, `Eksempler.elm` viser
formatfaner, og `Sparql.elm` håndterer spørresiden. Modulene i `Eksempel/`
formaterer eksempeldata. Modulene i `Klasse/` lager OpenAPI, LinkML og JSON Schema
fra grafen. Comunica returnerer RDF-verdier via `SparqlPort.elm`, og
`SparqlResultat.elm` formaterer dem til resultattabellen.
