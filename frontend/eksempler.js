import { Parser } from "n3";
import { ledd } from "./rdf-ledd.js";

const rdfType = "http://www.w3.org/1999/02/22-rdf-syntax-ns#type";
const lenke = (term) => term.termType === "NamedNode" && /^https?:\/\//.test(term.value);

export async function lesEksempler(klasser, egenskaper) {
  const perKlasse = new Map();
  for (const fil of [...new Bun.Glob("*.ttl").scanSync("eksempler")].sort()) {
    const turtle = (await Bun.file("eksempler/" + fil).text()).trim();
    const graf = new Parser({ format: "Turtle" }).parse(turtle);
    const noder = Object.entries(Object.groupBy(graf, ({ subject }) => subject.value))
      .map(([id, utsagn]) => {
        const typer = utsagn.filter(({ predicate }) => predicate.value === rdfType).map(({ object }) =>
          object.termType === "NamedNode" ? object.value : ""
        );
        const felter = utsagn.filter(({ predicate }) => predicate.value !== rdfType);
        // Snarvei: dokumentasjonseksempler bruker navngitte instanser og lokale begreper, ikke blanknoder.
        if (!lenke(utsagn[0].subject) || !typer.length || typer.some((type) => !klasser.has(type)) ||
            felter.some(({ predicate, object }) => !egenskaper.has(predicate.value) ||
              !(object.termType === "Literal" || lenke(object)))) {
          throw new Error(`Ugyldig eksempelnode ${id} i ${fil}`);
        }
        return { id, typer, felter: felter.map(({ predicate, object }) => ({ iri: predicate.value, objekt: ledd(object) })) };
      });
    if (!noder.length) throw new Error(`Tomt eksempel: ${fil}`);

    const eksempel = { id: fil.slice(0, -4), turtle, noder };
    for (const type of new Set(noder.flatMap(({ typer }) => typer))) {
      if (!perKlasse.has(type)) perKlasse.set(type, []);
      perKlasse.get(type).push(eksempel);
    }
  }
  for (const type of klasser) {
    if (!perKlasse.has(type)) throw new Error(`Mangler eksempel for ${type}`);
  }
  return perKlasse;
}
