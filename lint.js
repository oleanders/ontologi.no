import { Parser, Store } from "n3";

const fil = "ontologi.ttl";
const graf = new Store(new Parser({ format: "Turtle" }).parse(await Bun.file(fil).text()));
const lokaleBegreper = "https://ontologi.no/begrep/";
const rdf = "http://www.w3.org/1999/02/22-rdf-syntax-ns#";
const rdfs = "http://www.w3.org/2000/01/rdf-schema#";
const owl = "http://www.w3.org/2002/07/owl#";
const typer = [
  rdfs + "Class", owl + "Class", rdf + "Property",
  owl + "DatatypeProperty", owl + "ObjectProperty", owl + "AnnotationProperty"
];
const begreper = new Set(typer.flatMap((type) =>
  graf.getSubjects(rdf + "type", type, null)
    .filter((emne) => emne.termType === "NamedNode" && emne.value.startsWith(lokaleBegreper))
    .map((emne) => emne.value)
));

const feil = [];
if (!begreper.size) feil.push("Ingen lokale klasser eller egenskaper funnet.");

for (const iri of begreper) {
  const navn = iri.slice(lokaleBegreper.length);
  const erKlasse = graf.countQuads(iri, rdf + "type", owl + "Class", null) > 0;
  const egenskapstype = ["DatatypeProperty", "ObjectProperty"].find((type) =>
    graf.countQuads(iri, rdf + "type", owl + type, null) > 0
  );
  if (erKlasse && !/^[A-Z][A-Za-z0-9]*$/.test(navn)) {
    feil.push(`${iri}: owl:Class skal bruke PascalCase, f.eks. TestTest.`);
  }
  if (egenskapstype && !/^[a-z][A-Za-z0-9]*$/.test(navn)) {
    feil.push(`${iri}: owl:${egenskapstype} skal bruke lowerCamelCase, f.eks. testTest.`);
  }
  if (!erKlasse && !egenskapstype && !/^[a-z][a-z0-9]*(?:-[a-z0-9]+)*$/.test(navn)) {
    feil.push(`${iri}: Bruk små ASCII-bokstaver, eventuelt tall og bindestrek i ID-en.`);
  }
  for (const egenskap of ["label", "comment"]) {
    const harNorskTekst = graf.getObjects(iri, rdfs + egenskap, null).some((verdi) =>
      verdi.termType === "Literal" && verdi.language === "nb" && verdi.value.trim()
    );
    if (!harNorskTekst) feil.push(`${iri}: Mangler ikke-tom rdfs:${egenskap} på bokmål (@nb).`);
  }
}

if (feil.length) {
  console.error(`${fil}:\n${feil.join("\n")}`);
  process.exitCode = 1;
} else {
  console.log(`${fil}: OK (${begreper.size} lokale begreper).`);
}
