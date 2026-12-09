import { Parser, Store, Writer } from "n3";
import { lesEksempler } from "./eksempler.js";
import { klasseformater } from "./klasseformater.js";

const turtle = await Bun.file("ontologi.ttl").text();
const ledd = ({ termType, value, language, datatype }) => ({
  slag: termType,
  verdi: value,
  språk: language || null,
  datatype: datatype?.value ?? null,
});
const tripler = new Parser({ format: "Turtle" }).parse(turtle);
const graf = new Store(tripler);
const utsagn = tripler.map(
  ({ subject, predicate, object }) => ({
    subjekt: ledd(subject),
    predikat: ledd(predicate),
    objekt: ledd(object),
  })
);
const rdfs = "http://www.w3.org/2000/01/rdf-schema#";
const begrep = "https://ontologi.no/begrep/";
const htmlTekst = (tekst) => tekst.replaceAll("&", "&amp;").replaceAll("<", "&lt;");

const skos = "http://www.w3.org/2004/02/skos/core#";
const dcterms = "http://purl.org/dc/terms/";
const tema = "https://ontologi.no/tema/";
const rdfType = "http://www.w3.org/1999/02/22-rdf-syntax-ns#type";
const klasser = new Set(tripler.filter(({ subject, predicate, object }) =>
  subject.termType === "NamedNode" && subject.value.startsWith(begrep) &&
  predicate.value === rdfType && object.value === "http://www.w3.org/2002/07/owl#Class"
).map(({ subject }) => subject.value));

const emner = new Set(tripler.filter(({ subject, predicate, object }) =>
  subject.termType === "NamedNode" && subject.value.startsWith(tema) &&
  predicate.value === rdfType && object.value === skos + "Concept"
).map(({ subject }) => subject.value));

const vedlikeholdSti = "/begrep/vedlikehold";

const sider = [
  ...[...klasser].map((iri) => {
    const id = iri.slice(begrep.length);
    if (!/^[A-Z][A-Za-z0-9]*$/.test(id)) throw new Error(`Ugyldig klasse-ID: ${iri}`);
    return { iri, sti: id === "Service" ? vedlikeholdSti : "/begrep/" + id.toLowerCase(), erEmne: false };
  }),
  ...[...emner].map((iri) => {
    const slug = iri.slice(tema.length);
    if (!/^[a-z][a-z0-9]*(?:-[a-z0-9]+)*$/.test(slug)) throw new Error(`Ugyldig emne-ID: ${iri}`);
    return { iri, sti: "/tema/" + slug, erEmne: true };
  }),
];

if (new Set(sider.map(({ sti }) => sti)).size !== sider.length) {
  throw new Error("To begreper gir samme nettadresse.");
}

const etiketter = new Map(tripler.filter(({ predicate, object }) =>
  predicate.value === rdfs + "label" && object.language === "nb"
).map(({ subject, object }) => [subject.value, object.value]));
const egenskapsIrier = new Set(tripler.filter(({ predicate, object }) =>
  predicate.value === rdfType && [
    "http://www.w3.org/2002/07/owl#DatatypeProperty",
    "http://www.w3.org/2002/07/owl#ObjectProperty",
  ].includes(object.value)
).map(({ subject }) => subject.value));
const eksemplerPerKlasse = await lesEksempler(begrep, klasser, etiketter, egenskapsIrier);
await Bun.write("dist/stil.css", Bun.file("stil.css"));
for (const fil of new Bun.Glob("*").scanSync("fonter")) {
  await Bun.write(`dist/fonter/${fil}`, Bun.file(`fonter/${fil}`));
}

const toppfelt = `<header class="toppfelt">
  <div class="toppfelt-innhold">
    <a class="ordmerke" href="/" aria-label="Ontologi.no – forsiden">ONTOLOGI<span class="ordmerke-punktum">.</span><span class="ordmerke-tld">NO</span></a>
    <p>Begreper som henger sammen!</p>
  </div>
</header>`;

async function skrivSide(sti, navn, iri, turtleSti, klasseskjemaer = []) {
  const data = JSON.stringify({ iri, turtleSti, sider, utsagn, klasseskjemaer, eksempler: eksemplerPerKlasse.get(iri) ?? [], sparqlKontekst: null }).replaceAll("<", "\\u003c");

  await Bun.write(`dist${sti}.html`, `<!doctype html>
<html lang="nb">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${htmlTekst(navn)} | Min ontologi</title>
<link rel="stylesheet" href="/stil.css">
</head>
<body>
${toppfelt}
<div id="app">
<main>
<h1>${htmlTekst(navn)}</h1>
<p>Visningen trenger JavaScript. Du kan fortsatt <a href="${turtleSti}">laste ned Turtle</a>.</p>
</main>
</div>
<script src="/elm.js"></script>
<script>
if (window.Elm) {
  const app = Elm.Main.init({node: document.getElementById("app"), flags: ${data}});
  function lagre(nøkkel, format) {
    try { localStorage.setItem(nøkkel, format); } catch {}
  }
  app.ports.lagreFormat.subscribe(format => lagre("ontologi.eksempelformat", format));
  app.ports.lagreKlasseformat.subscribe(format => lagre("ontologi.klasseformat", format));
  function lesFormat() {
    try {
      app.ports.lagretFormat.send({
        eksempel: localStorage.getItem("ontologi.eksempelformat") ?? "",
        klasse: localStorage.getItem("ontologi.klasseformat") ?? "",
      });
    } catch {}
  }
  lesFormat();
  window.addEventListener("pageshow", event => { if (event.persisted) lesFormat(); });
}
</script>
</body>
</html>
`);
}

await skrivSide("/index", "Temaoversikt", "", "/ontologi.ttl");

for (const { iri, sti, erEmne } of sider) {
  const turtleSti = sti + ".ttl";
  const navn = tripler.find(({ subject, predicate, object }) =>
    subject.value === iri && predicate.value === (erEmne ? skos + "prefLabel" : rdfs + "label") &&
    object.termType === "Literal" && object.language === "nb" && object.value.trim()
  )?.object.value;
  if (!navn) throw new Error(`Mangler norsk navn for ${iri}`);

  const egenskaper = new Set(tripler.filter(({ predicate, object }) =>
    predicate.value === rdfs + "domain" && object.value === iri
  ).map(({ subject }) => subject.value));

  // Snarvei: ta med begrepet og dets direkte egenskaper, ikke hele nabografen.
  const utdrag = tripler.filter(({ subject }) => subject.value === iri || egenskaper.has(subject.value));
  const writer = new Writer({ prefixes: {
    begrep,
    tema,
    skos,
    dcterms,
    rdfs,
    owl: "http://www.w3.org/2002/07/owl#",
    xsd: "http://www.w3.org/2001/XMLSchema#",
  } });
  const ttl = await new Promise((resolve, reject) => {
    writer.addQuads(utdrag);
    writer.end((feil, ttl) => feil ? reject(feil) : resolve(ttl));
  });
  await Bun.write(`dist${turtleSti}`, ttl);
  await skrivSide(sti, navn, iri, turtleSti, erEmne ? [] : klasseformater(graf, iri, begrep, ttl));
}

await Bun.write("dist/ontologi.ttl", turtle);

const sparqlFlagg = JSON.stringify({ iri: "", turtleSti: "", sider, utsagn: [], eksempler: [], klasseskjemaer: [] }).replaceAll("<", "\\u003c");
await Bun.write("dist/sparql.html", `<!doctype html>
<html lang="nb">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>SPARQL | Min ontologi</title>
<link rel="stylesheet" href="/stil.css">
</head>
<body>
${toppfelt}
<div id="app"><p>SPARQL-visningen trenger JavaScript.</p></div>
<script src="/elm.js"></script>
<script type="module">
  const sti = window.location.hash.slice(1);
  const modul = await import("/sparql.js").catch(() => null);
  const app = Elm.Main.init({
    node: document.getElementById("app"),
    flags: { ...${sparqlFlagg}, sparqlKontekst: ["/begrep/service", "/begrep/Service"].includes(sti) ? ${JSON.stringify(vedlikeholdSti)} : sti },
  });
  if (modul) {
    modul.kobleTilSparql(app);
  } else {
    app.ports.kjorSparql.subscribe(() => app.ports.mottaSparql.send({
      kolonner: [], rader: [], avkortet: false, feil: "Kunne ikke laste spørremotoren.",
    }));
  }
</script>
</body>
</html>
`);
