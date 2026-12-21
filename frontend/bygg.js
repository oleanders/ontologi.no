import { Parser, Writer } from "n3";
import { lesEksempler } from "./eksempler.js";
import { ledd } from "./rdf-ledd.js";

const turtle = await Bun.file("ontologi.ttl").text();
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

const egenskapsIrier = new Set(tripler.filter(({ predicate, object }) =>
  predicate.value === rdfType && [
    "http://www.w3.org/2002/07/owl#DatatypeProperty",
    "http://www.w3.org/2002/07/owl#ObjectProperty",
  ].includes(object.value)
).map(({ subject }) => subject.value));
const eksemplerPerKlasse = await lesEksempler(klasser, egenskapsIrier);
await Bun.write("dist/stil.css", Bun.file("frontend/stil.css"));
await Bun.write("dist/sparql-omslag.jpg", Bun.file("frontend/sparql-omslag.jpg"));
for (const mønster of ["fonter/*", "temabilder/*.webp"]) {
  for (const fil of new Bun.Glob(mønster).scanSync("frontend")) {
    await Bun.write(`dist/${fil}`, Bun.file(`frontend/${fil}`));
  }
}

const sidemeta = `<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="theme-color" content="#ffcf24">`;

function appSkall(navn, turtleSti) {
  const lenker = `<a href="/">Ontologi.no</a> · <a href="${turtleSti}">Last ned Turtle</a>`;
  return `<div class="sideark">
<div id="app"></div>
<noscript><main><h1>${htmlTekst(navn)}</h1><p>Visningen trenger JavaScript.</p>${lenker}</main></noscript>
<p id="lastefeil" hidden>Kunne ikke laste visningen. ${lenker}</p>
</div>
<script src="/elm.js" onerror="document.getElementById('lastefeil').hidden = false"></script>`;
}

const kobleSparql = `let motor;
  app.ports.kjorSparql.subscribe(async tekst => {
    try {
      motor ??= import("/sparql.js").then(modul =>
        modul.opprettSpørremotor(resultat => app.ports.mottaSparql.send(resultat)));
      (await motor)(tekst);
    } catch {
      motor = undefined;
      app.ports.mottaSparql.send({ feil: "Kunne ikke laste spørremotoren." });
    }
  });`;

async function skrivSide(sti, navn, iri, turtleSti, klasseTurtle = null, modellkart = false) {
  const data = JSON.stringify({ iri, turtleSti, sider, utsagn, klasseTurtle, eksempler: eksemplerPerKlasse.get(iri) ?? [], sparqlKontekst: null, modellkart, forrigeReplikk: null }).replaceAll("<", "\\u003c");

  await Bun.write(`dist${sti}.html`, `<!doctype html>
<html lang="nb">
<head>
${sidemeta}
<title>${htmlTekst(navn)} | Min ontologi</title>
<link rel="stylesheet" href="/stil.css">
<link rel="preload" as="image" href="/sparql-omslag.jpg" media="(prefers-reduced-motion: no-preference)" fetchpriority="low">
</head>
<body>
${appSkall(navn, turtleSti)}
<script>
if (window.Elm) {
  const flags = ${data};
  try { flags.forrigeReplikk = sessionStorage.getItem("ontologi.sisteReplikk"); } catch {}
  const app = Elm.Main.init({node: document.getElementById("app"), flags});
  app.ports.lagreReplikk.subscribe(tekst => {
    try { sessionStorage.setItem("ontologi.sisteReplikk", tekst); } catch {}
  });
  app.ports.apneHefte.subscribe(async () => {
    const dialog = document.getElementById("sparql-hefte");
    const bok = dialog.querySelector(".heftebok");
    delete dialog.dataset.lukker;
    dialog.showModal();
    bok.scrollTop = 0;

    async function lukk(hendelse) {
      hendelse.preventDefault();
      if (dialog.hasAttribute("data-lukker")) return;
      bok.style.setProperty("--hefterull", bok.scrollTop + "px");
      dialog.dataset.lukker = "";
      bok.inert = true;
      const vendinger = bok.getAnimations({ subtree: true }).filter(vending => vending.currentTime > 0);
      await Promise.allSettled(vendinger.map(vending => {
        vending.playbackRate = -2;
        vending.play();
        return vending.finished;
      }));
      dialog.close();
    }

    dialog.oncancel = lukk;
    dialog.querySelector(".heftelukk").onsubmit = lukk;
    const vending = bok.querySelector(".hefteblad").getAnimations()[0];
    bok.inert = Boolean(vending);
    if (vending) {
      // Endret bevegelsesinnstilling kan avbryte vendingen.
      await vending.finished.catch(() => {});
      if (!dialog.hasAttribute("data-lukker")) bok.inert = false;
    }
  });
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
  if (flags.modellkart) {
    import("/modellkart-3d.js").catch(() => {
      const kart = document.querySelector("modellkart-3d");
      if (kart) kart.textContent = "Kartet kunne ikke lastes. Se «Koblinger som tekst» nedenfor.";
    });
  }
  lesFormat();
  window.addEventListener("pageshow", event => { if (event.persisted) lesFormat(); });
  ${kobleSparql}
}
</script>
</body>
</html>
`);
}

await skrivSide("/index", "Temaoversikt", "", "/ontologi.ttl");
await skrivSide("/modellkart", "Modellkart", "", "/ontologi.ttl", null, true);

const sideregister = [];
for (const { iri, sti, erEmne } of sider) {
  const turtleSti = sti + ".ttl";
  const navn = tripler.find(({ subject, predicate, object }) =>
    subject.value === iri && predicate.value === (erEmne ? skos + "prefLabel" : rdfs + "label") &&
    object.termType === "Literal" && object.language === "nb" && object.value.trim()
  )?.object.value;
  if (!navn) throw new Error(`Mangler norsk navn for ${iri}`);
  sideregister.push({ sti, navn, erEmne });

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
  await skrivSide(sti, navn, iri, turtleSti, erEmne ? null : ttl.trimEnd());
}

await Bun.write("dist/ontologi.ttl", turtle);

const sparqlFlagg = JSON.stringify({ iri: "", turtleSti: "", sider, utsagn: [], eksempler: [], klasseTurtle: null, modellkart: false, forrigeReplikk: null }).replaceAll("<", "\\u003c");
await Bun.write("dist/sparql.html", `<!doctype html>
<html lang="nb">
<head>
${sidemeta}
<title>SPARQL | Min ontologi</title>
<link rel="stylesheet" href="/stil.css">
</head>
<body>
${appSkall("SPARQL", "/ontologi.ttl")}
<script type="module">
  const sti = window.location.hash.slice(1);
  const app = Elm.Main.init({
    node: document.getElementById("app"),
    flags: { ...${sparqlFlagg}, sparqlKontekst: sti },
  });
  ${kobleSparql}
</script>
</body>
</html>
`);

const liste = (erEmne) => sideregister
  .filter((side) => side.erEmne === erEmne)
  .sort((a, b) => a.navn.localeCompare(b.navn, "nb"))
  .map(({ sti, navn }) => `<li><a href="${sti}">${htmlTekst(navn)}</a></li>`)
  .join("\n");

await Bun.write("dist/404.html", `<!doctype html>
<html lang="nb">
<head>
${sidemeta}
<meta name="robots" content="noindex">
<title>404: Feil rute! | Ontologi.no</title>
<link rel="stylesheet" href="/stil.css">
</head>
<body>
<div class="sideark">
  <header class="toppfelt toppfelt--kompakt">
    <div class="toppfelt-innhold">
      <a class="ordmerke" href="/">ONTOLOGI<span class="ordmerke-punktum">.</span><span class="ordmerke-tld">NO</span></a>
    </div>
  </header>
  <main class="feilside">
    <div class="feilside-intro">
      <div class="feilside-bilde" aria-hidden="true"><span>404!</span><b>KRÆSJ!</b></div>
      <div class="feilside-boble">
        <p class="seriemerke">Feil rute!</p>
        <h1>Denne siden falt ut av bladet.</h1>
        <p>Vi fant ikke siden du lette etter. Hopp til en annen rute nedenfor, eller <a href="/">gå til forsiden</a>.</p>
      </div>
    </div>
    <nav aria-label="Finn riktig side">
      <div class="feilside-register">
        <section class="feilside-rute" aria-labelledby="feilside-tema">
          <h2 id="feilside-tema">Alle temaer</h2>
          <ul>${liste(true)}</ul>
        </section>
        <section class="feilside-rute" aria-labelledby="feilside-begrep">
          <h2 id="feilside-begrep">Alle begreper</h2>
          <ul>${liste(false)}</ul>
        </section>
      </div>
      <p><a href="/sparql">SPARQL</a> · <a href="/ontologi.ttl">Hele ontologien i Turtle</a></p>
    </nav>
  </main>
</div>
</body>
</html>
`);
