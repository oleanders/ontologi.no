import { Parser, Store, Writer } from "n3";
import { utsagnFraTrippel } from "./rdf-ledd.js";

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
    const tripler = new Parser({ format: "Turtle", baseIRI }).parse(turtle);
    const utsagn = Array.from(new Store(tripler), tilVisning);
    return { filnavn, utsagn };
  } catch (feil) {
    const linje = feil.context?.line;
    const sted = linje ? ` på linje ${linje}` : "";
    return { feil: `Ugyldig Turtle i «${filnavn}»${sted}. Sjekk syntaksen og velg filen på nytt.` };
  }
}

if (typeof WorkerGlobalScope !== "undefined" && self instanceof WorkerGlobalScope) {
  self.onmessage = async ({ data: fil }) => self.postMessage(await lesModell(fil));
}
