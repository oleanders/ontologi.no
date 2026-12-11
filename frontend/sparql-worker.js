import { QueryEngine } from "@comunica/query-sparql-rdfjs-lite";
import { Parser, Store } from "n3";

import { ledd } from "./rdf-ledd.js";

const maksRader = 200;
const motor = new QueryEngine();

export function lesGraf(turtle, baseIRI) {
  return new Store(new Parser({ format: "Turtle", baseIRI }).parse(turtle));
}

async function lesRader(strøm, visRad) {
  const rader = [];
  for await (const rad of strøm) {
    if (rader.length === maksRader) {
      strøm.destroy();
      return { rader, avkortet: true };
    }
    rader.push(visRad(rad));
  }
  return { rader, avkortet: false };
}

export async function kjorSparql(graf, sporring) {
  const resultat = await motor.query(sporring, {
    sources: [graf],
    readOnly: true,
    dereferenceFromNamed: false,
    fetch: () => { throw new Error("Denne siden spør bare den lokale ontologien."); },
  });

  switch (resultat.resultType) {
    case "bindings": {
      const { variables } = await resultat.metadata();
      return {
        variabler: variables.map(variabel => variabel.value),
        ...await lesRader(await resultat.execute(), rad =>
          variables.map(variabel => rad.has(variabel) ? ledd(rad.get(variabel)) : null)),
      };
    }
    case "quads":
      return lesRader(await resultat.execute(), ({ subject, predicate, object }) => [subject, predicate, object].map(ledd));
    case "boolean":
      return { boolsk: await resultat.execute() };
    default:
      throw new Error("Bare lesespørringer er støttet: SELECT, ASK, CONSTRUCT og DESCRIBE.");
  }
}

async function hentGraf() {
  const url = new URL("/ontologi.ttl", self.location.href);
  const svar = await fetch(url, { mode: "same-origin", redirect: "error", credentials: "omit" });
  if (!svar.ok) throw new Error("Kunne ikke hente ontologi.ttl (HTTP " + svar.status + ").");
  return lesGraf(await svar.text(), url.href);
}

if (typeof WorkerGlobalScope !== "undefined" && self instanceof WorkerGlobalScope) {
  let graf;
  let kilde;
  self.onmessage = async ({ data }) => {
    if (typeof data !== "string") {
      kilde = data;
      return;
    }
    try {
      graf ??= kilde ? lesGraf(kilde.turtle, kilde.baseIRI) : await hentGraf();
      self.postMessage(await kjorSparql(graf, data));
    } catch (feil) {
      self.postMessage({ feil: feil.message });
    }
  };
}
