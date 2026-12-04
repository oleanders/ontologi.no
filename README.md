# Min ontologi

En modell av verden slik jeg ser den. Jeg redigerer begrepene i `ontologi.ttl`.
Elm viser navn og beskrivelse fra Turtle-fila, så teksten ligger bare ett sted.

## Kjør lokalt

Med Bun installert:

```sh
bun install
bun run dev
```

Åpne [Person](http://127.0.0.1:3000/begrep/person) eller [Turtle](http://127.0.0.1:3000/begrep/person.ttl).
elm-watch bygger på nytt når du redigerer Elm-fila. Ved en Turtle-endring holder det å laste siden på nytt.
Turtle-ruta gir hele fila foreløpig, siden Person er det eneste begrepet.

Begrepet har den faste IRI-en `https://ontologi.no/begrep/person`.
Nettstedet er ikke publisert.
