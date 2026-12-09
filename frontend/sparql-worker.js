import { QueryEngine } from "@comunica/query-sparql-rdfjs-lite";
import { Parser, Store } from "n3";

const maksRader = 200;
const motor = new QueryEngine();

export function lesGraf(turtle, baseIRI) {
  return new Store(new Parser({ format: "Turtle", baseIRI }).parse(turtle));
}

function visLedd(ledd) {
  if (!ledd) return "—";
  if (ledd.termType === "BlankNode") return "_:" + ledd.value;
  if (ledd.termType !== "Literal") return ledd.value;

  const datatype = ledd.datatype.value;
  if (ledd.language) return JSON.stringify(ledd.value) + "@" + ledd.language;
  if (datatype === "http://www.w3.org/2001/XMLSchema#string") return JSON.stringify(ledd.value);
  return JSON.stringify(ledd.value) + "^^<" + datatype + ">";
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
      const kolonner = variables.map((variabel) => variabel.value);
      return {
        kolonner,
        ...await lesRader(await resultat.execute(), (rad) => variables.map((variabel) => visLedd(rad.get(variabel)))),
        feil: "",
      };
    }
    case "quads":
      return {
        kolonner: ["Subjekt", "Predikat", "Objekt"],
        ...await lesRader(await resultat.execute(), ({ subject, predicate, object }) => [subject, predicate, object].map(visLedd)),
        feil: "",
      };
    case "boolean":
      return { kolonner: ["Svar"], rader: [[await resultat.execute() ? "Sant" : "Usant"]], avkortet: false, feil: "" };
    default:
      throw new Error("Bare lesespørringer er støttet: SELECT, ASK, CONSTRUCT og DESCRIBE.");
  }
}

let graf;
async function hentGraf() {
  const url = new URL("/ontologi.ttl", self.location.href);
  const svar = await fetch(url, { mode: "same-origin", redirect: "error", credentials: "omit" });
  if (!svar.ok) throw new Error("Kunne ikke hente ontologi.ttl (HTTP " + svar.status + ").");
  return lesGraf(await svar.text(), url.href);
}

if (typeof WorkerGlobalScope !== "undefined" && self instanceof WorkerGlobalScope) {
  self.onmessage = async ({ data }) => {
    try {
      graf ??= await hentGraf();
      self.postMessage(await kjorSparql(graf, data));
    } catch (feil) {
      self.postMessage({ kolonner: [], rader: [], avkortet: false, feil: feil.message });
    }
  };
}
