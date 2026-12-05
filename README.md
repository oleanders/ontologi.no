# Min ontologi

En modell av verden slik jeg ser den. Jeg redigerer begrepene i `ontologi.ttl`.
Bygget leser navn og beskrivelse fra Turtle-fila og lager statiske filer i `dist/`.
HTML-siden kan også leses uten JavaScript.

## Kjør lokalt

Med Bun og en Node.js-versjon som støttes av Firebase CLI:

```sh
bun install
bun run dev
```

Åpne [Person](http://127.0.0.1:5005/begrep/person) eller [Turtle](http://127.0.0.1:5005/begrep/person.ttl).
elm-watch bygger på nytt ved Elm-endringer. Etter endringer i Turtle kjører du
`bun run bygg:sider` i en annen terminal og laster siden på nytt.

## Firebase Hosting

```sh
bun run build
```

Firebase Hosting serverer bare `dist/`. Det trengs ingen serverprosess.
Turtle-ruta gir hele fila foreløpig, siden Person er det eneste begrepet.
Begrepet har den faste IRI-en `https://ontologi.no/begrep/person`.

Når du har valgt et Firebase-prosjekt og vil publisere, kan du kjøre
`bunx firebase-tools deploy --only hosting --project PROSJEKT_ID`.
Nettstedet er ikke publisert, og det er ikke valgt et produksjonsprosjekt i repoet.
