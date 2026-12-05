import { Parser, Writer } from "n3";

const turtle = await Bun.file("ontologi.ttl").text();
const ledd = ({ termType, value, language, datatype }) => ({
  slag: termType,
  verdi: value,
  språk: language || null,
  datatype: datatype?.value ?? null,
});
const tripler = new Parser({ format: "Turtle" }).parse(turtle);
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

for (const klasse of ["Person", "Besetning", "Sau"]) {
  const iri = begrep + klasse;
  const slug = klasse.toLowerCase();
  const turtleSti = `/begrep/${slug}.ttl`;
  const navn = tripler.find(({ subject, predicate, object }) =>
    subject.value === iri && predicate.value === rdfs + "label" && object.language === "nb"
  )?.object.value;
  if (!navn) throw new Error(`Mangler norsk navn for ${iri}`);
  const data = JSON.stringify({ iri, turtleSti, utsagn }).replaceAll("<", "\\u003c");

  await Bun.write(`dist/begrep/${slug}.html`, `<!doctype html>
<html lang="nb">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${htmlTekst(navn)} | Min ontologi</title>
</head>
<body>
<div id="app">
<main>
<h1>${htmlTekst(navn)}</h1>
<p>Visningen trenger JavaScript. Du kan fortsatt <a href="${turtleSti}">laste ned Turtle</a>.</p>
</main>
</div>
<script src="/elm.js"></script>
<script>if (window.Elm) Elm.Main.init({node: document.getElementById("app"), flags: ${data}});</script>
</body>
</html>
`);

  const egenskaper = new Set(tripler.filter(({ predicate, object }) =>
    predicate.value === rdfs + "domain" && object.value === iri
  ).map(({ subject }) => subject.value));

  // Snarvei: ta med begrepet og dets direkte egenskaper, ikke hele nabografen.
  const utdrag = tripler.filter(({ subject }) => subject.value === iri || egenskaper.has(subject.value));
  const writer = new Writer({ prefixes: {
    begrep,
    rdfs,
    owl: "http://www.w3.org/2002/07/owl#",
    xsd: "http://www.w3.org/2001/XMLSchema#",
  } });
  await Bun.write(`dist/begrep/${slug}.ttl`, await new Promise((resolve, reject) => {
    writer.addQuads(utdrag);
    writer.end((feil, ttl) => feil ? reject(feil) : resolve(ttl));
  }));
}

await Bun.write("dist/ontologi.ttl", turtle);
