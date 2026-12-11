import { DataFactory, Parser, Store, Writer, termToId } from "n3";
import { utsagnFraTrippel } from "./rdf-ledd.js";
import { skrivTurtle } from "./turtle.js";

const skriver = new Writer({ format: "N-Triples" });

function tilVisning(trippel) {
  const utsagn = utsagnFraTrippel(trippel);
  const objekt = trippel.object;
  if (objekt.termType === "Quad") {
    const innhold = skriver.quadsToString([objekt]).replace(/ \.\n$/, "");
    utsagn.objekt.verdi = `<<( ${innhold} )>>`;
  } else if (objekt.direction) {
    utsagn.objekt.språk = `${objekt.language}--${objekt.direction}`;
  }
  return utsagn;
}

const rdfType = "http://www.w3.org/1999/02/22-rdf-syntax-ns#type";
const rdfs = "http://www.w3.org/2000/01/rdf-schema#";
const owl = "http://www.w3.org/2002/07/owl#";
const skos = "http://www.w3.org/2004/02/skos/core#";

function finnSider(graf) {
  const register = new Map();
  function leggTil(node, erEmne) {
    if (node.termType === "NamedNode" && (!erEmne || !register.has(node.value))) {
      register.set(node.value, erEmne);
    }
  }
  for (const { subject, predicate, object } of graf) {
    switch (predicate.value) {
      case rdfType:
        if (object.termType !== "NamedNode") break;
        if (object.value === owl + "Class" || object.value === rdfs + "Class") leggTil(subject, false);
        else if (object.value === skos + "Concept") leggTil(subject, true);
        break;
      case rdfs + "subClassOf":
        leggTil(subject, false);
        leggTil(object, false);
        break;
      case rdfs + "domain":
        leggTil(object, false);
        break;
      case rdfs + "range":
        if (graf.countQuads(subject, rdfType, owl + "ObjectProperty", null)) leggTil(object, false);
        break;
      case skos + "broader":
      case skos + "narrower":
        leggTil(subject, true);
        leggTil(object, true);
        break;
      case skos + "hasTopConcept":
        leggTil(object, true);
        break;
      case skos + "topConceptOf":
        leggTil(subject, true);
        break;
    }
  }
  return Array.from(register, ([iri, erEmne], i) => ({ iri, sti: "#side-" + (i + 1), erEmne }));
}

function sideutdrag(graf, { iri, erEmne }) {
  const utdrag = new Store();
  const noder = [DataFactory.namedNode(iri), ...graf.getSubjects(rdfs + "domain", iri, null)];
  const besøkt = new Set();
  // Følg også blanknoder, slik at blant annet klassens OWL-restriksjoner følger med.
  for (const node of noder) {
    const id = termToId(node);
    if (besøkt.has(id)) continue;
    besøkt.add(id);
    for (const trippel of graf.getQuads(node, null, null, null)) {
      utdrag.addQuad(trippel);
      if (trippel.object.termType === "BlankNode") noder.push(trippel.object);
    }
  }

  // En klasse eller et tema kan være beskrevet bare fra den andre enden av relasjonen.
  const relasjoner = erEmne
    ? [skos + "broader", skos + "narrower", skos + "hasTopConcept", "http://purl.org/dc/terms/subject"]
    : [rdfs + "subClassOf", rdfs + "range"];
  for (const relasjon of relasjoner) utdrag.addQuads(graf.getQuads(null, relasjon, iri, null));
  return [...utdrag];
}

function prefikserFor(tripler, prefikser) {
  const irier = new Set();
  function samleIri(node) {
    if (node.termType === "NamedNode") irier.add(node.value);
    else if (node.termType === "Literal") irier.add(node.datatype.value);
    else if (node.termType === "Quad") {
      samleIri(node.subject);
      samleIri(node.predicate);
      samleIri(node.object);
    }
  }
  for (const trippel of tripler) samleIri(trippel);
  const navn = [...irier];
  // N3 behandler en absolutt IRI som et prefiksnavn hvis IRI-skjemaet også er et registrert prefiks.
  const iriSkjemaer = new Set(navn.map(iri => iri.split(":", 1)[0]));
  return Object.fromEntries([...prefikser].filter(([prefiks, navnerom]) =>
    !iriSkjemaer.has(prefiks) && navn.some(iri => iri.startsWith(navnerom))
  ));
}

export async function lesModell(fil) {
  const filnavn = fil.name;
  let turtle;
  try {
    turtle = await fil.text();
  } catch {
    return { feil: `Kunne ikke lese «${filnavn}». Velg filen på nytt.` };
  }

  try {
    const baseIRI = "file:///" + encodeURIComponent(filnavn);
    const prefikser = new Map();
    const tripler = new Parser({ format: "Turtle", baseIRI }).parse(turtle, {
      onPrefix: (prefiks, node) => prefikser.set(prefiks, node.value),
    });
    const graf = new Store(tripler);
    const utsagn = Array.from(graf, tilVisning);
    const sider = finnSider(graf);
    const utdrag = {};
    for (const side of sider) {
      const sideTripler = sideutdrag(graf, side);
      utdrag[side.sti] = await skrivTurtle(sideTripler, prefikserFor(sideTripler, prefikser));
    }
    return { filnavn, utsagn, sider, turtle, baseIRI, utdrag };
  } catch (feil) {
    const linje = feil.context?.line;
    const sted = linje ? ` på linje ${linje}` : "";
    return { feil: `Ugyldig Turtle i «${filnavn}»${sted}. Sjekk syntaksen og velg filen på nytt.` };
  }
}

if (typeof WorkerGlobalScope !== "undefined" && self instanceof WorkerGlobalScope) {
  self.onmessage = async ({ data: fil }) => self.postMessage(await lesModell(fil));
}
