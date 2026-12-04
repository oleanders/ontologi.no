import { Parser } from "n3";

const person = "https://ontologi.no/begrep/person";
const rdfs = "http://www.w3.org/2000/01/rdf-schema#";
const turtle = Bun.file(new URL("./ontologi.ttl", import.meta.url));
const elm = Bun.file(new URL("./elm.js", import.meta.url));

function visPerson(innhold) {
  const utsagn = new Parser({ format: "Turtle" }).parse(innhold);
  const finn = (egenskap) =>
    utsagn.find(({ subject, predicate, object }) =>
      subject.value === person &&
      predicate.value === rdfs + egenskap &&
      object.language === "nb"
    )?.object.value;

  const navn = finn("label");
  const beskrivelse = finn("comment");
  if (!navn || !beskrivelse) {
    throw new Error("Person mangler norsk navn eller beskrivelse i ontologi.ttl.");
  }

  const data = JSON.stringify({ navn, beskrivelse, iri: person }).replaceAll("<", "\\u003c");
  return new Response(`<!doctype html>
<html lang="nb">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Person | Min ontologi</title>
<div id="app"></div>
<script src="/elm.js"></script>
<script>Elm.Main.init({node: document.getElementById("app"), flags: ${data}});</script>
</html>`, { headers: { "Content-Type": "text/html; charset=utf-8" } });
}

const server = Bun.serve({
  hostname: "127.0.0.1",
  port: 3000,
  routes: {
    "/": () => new Response(null, { status: 302, headers: { Location: "/begrep/person" } }),
    "/begrep/person": async () => visPerson(await turtle.text()),
    // Snarvei: dette er hele ontologien så lenge Person er eneste begrep.
    "/begrep/person.ttl": () => new Response(turtle, {
      headers: { "Content-Type": "text/turtle; charset=utf-8" }
    }),
    "/elm.js": async () => (await elm.exists())
      ? new Response(elm, { headers: { "Content-Type": "text/javascript; charset=utf-8" } })
      : new Response("Vent til elm-watch er ferdig, og last siden på nytt.", { status: 503 })
  },
  fetch: () => new Response("Fant ikke siden.", { status: 404 })
});

console.log(`Åpne ${server.url}begrep/person`);
