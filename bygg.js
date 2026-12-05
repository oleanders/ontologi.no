import { Parser } from "n3";

const iri = "https://ontologi.no/begrep/person";
const rdfs = "http://www.w3.org/2000/01/rdf-schema#";
const turtle = await Bun.file("ontologi.ttl").text();
const utsagn = new Parser({ format: "Turtle" }).parse(turtle);

function les(egenskap) {
  const verdi = utsagn.find(({ subject, predicate, object }) =>
    subject.value === iri &&
    predicate.value === rdfs + egenskap &&
    object.language === "nb"
  )?.object.value;

  if (!verdi) throw new Error(`Person mangler ${egenskap} på norsk i ontologi.ttl.`);
  return verdi;
}

const navn = les("label");
const beskrivelse = les("comment");
const data = JSON.stringify({ navn, beskrivelse, iri }).replaceAll("<", "\\u003c");
const html = (tekst) => tekst.replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;");

await Bun.write("dist/begrep/person.html", `<!doctype html>
<html lang="nb">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${html(navn)} | Min ontologi</title>
</head>
<body>
<div id="app">
<main>
<h1>${html(navn)}</h1>
<p>${html(beskrivelse)}</p>
<p>IRI: ${iri}</p>
<p><a href="/begrep/person.ttl">Last ned Turtle</a></p>
</main>
</div>
<script src="/elm.js"></script>
<script>if (window.Elm) Elm.Main.init({node: document.getElementById("app"), flags: ${data}});</script>
</body>
</html>
`);

// Snarvei: publiser hele ontologien så lenge Person er eneste begrep.
await Bun.write("dist/begrep/person.ttl", turtle);
