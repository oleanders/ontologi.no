const rdfs = "http://www.w3.org/2000/01/rdf-schema#";
const xsd = "http://www.w3.org/2001/XMLSchema#";
const rdfType = "http://www.w3.org/1999/02/22-rdf-syntax-ns#type";
const owl = "http://www.w3.org/2002/07/owl#";
const apiRef = "#/components/schemas/";
const datatyper = {
  string: ["string", { type: "string" }],
  date: ["date", { type: "string", format: "date" }],
  dateTime: ["datetime", { type: "string", format: "date-time" }],
  decimal: ["decimal", { type: "number" }],
  integer: ["integer", { type: "integer" }],
  boolean: ["boolean", { type: "boolean" }],
};

export function klasseformater(graf, iri, begrep, turtle) {
  const navn = uri => uri.slice(begrep.length);
  const objekter = (id, predikat) => graf.getObjects(id, predikat, null).map(term => term.value);
  const beskrivelse = id => graf.getObjects(id, rdfs + "comment", null).find(term => term.language === "nb")?.value;
  const klasser = {};
  const skjemaer = {};
  const typer = {};

  function definisjon(id) {
    const klasse = navn(id);
    if (Object.hasOwn(klasser, klasse)) return;
    const foreldre = objekter(id, rdfs + "subClassOf").filter(uri => uri.startsWith(begrep));
    const attributes = {};
    const properties = {};
    klasser[klasse] = {
      class_uri: "begrep:" + klasse, description: beskrivelse(id),
      is_a: foreldre.length ? navn(foreldre[0]) : undefined,
      mixins: foreldre.length > 1 ? foreldre.slice(1).map(navn) : undefined,
      attributes,
    };
    const ref = uri => ({ $ref: apiRef + navn(uri) });
    skjemaer[klasse] = {
      type: "object", description: beskrivelse(id),
      allOf: foreldre.length ? foreldre.map(ref) : undefined,
      properties,
    };
    foreldre.forEach(definisjon);

    for (const { value: felt } of graf.getSubjects(rdfs + "domain", id, null)) {
      const ranges = objekter(felt, rdfs + "range");
      const linkRanges = [];
      const apiRanges = [];
      for (const range of ranges) {
        if (range.startsWith(begrep) && objekter(range, rdfType).includes(owl + "Class")) {
          definisjon(range);
          linkRanges.push(navn(range));
          apiRanges.push(ref(range));
        } else {
          const kort = range.split(/[/#]/).pop();
          const kjent = range.startsWith(xsd) && Object.hasOwn(datatyper, kort) ? datatyper[kort] : null;
          if (!kjent) typer[kort] = { typeof: "string", uri: range };
          linkRanges.push(kjent ? kjent[0] : kort);
          apiRanges.push({ ...(kjent ? kjent[1] : { type: "string" }), "x-rdf-datatype": range });
        }
      }
      const flere = !objekter(felt, rdfType).includes(owl + "FunctionalProperty");
      const description = beskrivelse(felt);
      attributes[navn(felt)] = {
        slot_uri: "begrep:" + navn(felt), description, multivalued: flere,
        range: linkRanges[0],
        all_of: linkRanges.length > 1 ? linkRanges.map(range => ({ range })) : undefined,
      };
      const verdi = apiRanges.length > 1 ? { allOf: apiRanges } : apiRanges[0] ?? {};
      properties[navn(felt)] = { description, ...(flere ? { type: "array", items: verdi } : verdi) };
    }
  }

  definisjon(iri);
  const openapi = {
    openapi: "3.1.1", info: { title: navn(iri), version: "1.0.0" },
    paths: {}, components: { schemas: skjemaer },
  };
  const linkml = {
    id: iri, name: navn(iri), prefixes: { begrep, linkml: "https://w3id.org/linkml/" },
    imports: ["linkml:types"], default_prefix: "begrep",
    types: Object.keys(typer).length ? typer : undefined, classes: klasser,
  };
  const jsonSkjema = {
    $schema: "https://json-schema.org/draft/2020-12/schema",
    title: navn(iri), $ref: "#/$defs/" + navn(iri), $defs: skjemaer,
  };
  const lokaleReferanser = (felt, verdi) =>
    felt === "$ref" ? verdi.replace(apiRef, "#/$defs/") : verdi;
  return [
    { navn: "OpenAPI", kode: JSON.stringify(openapi, null, 2) },
    { navn: "LinkML", kode: Bun.YAML.stringify(linkml, null, 2).trimEnd() },
    { navn: "JSON Schema", kode: JSON.stringify(jsonSkjema, lokaleReferanser, 2) },
    { navn: "Turtle", kode: turtle.trimEnd() },
  ];
}
