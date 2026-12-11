import { expect, test } from "bun:test";
import { Parser } from "n3";
import { provFormater } from "./teststotte/elm.js";
import { ledd } from "./rdf-ledd.js";
import { lesModell } from "./modell-worker.js";

const begrep = "https://ontologi.no/begrep/";
const tripler = new Parser().parse(await Bun.file("ontologi.ttl").text());
const utsagn = tripler.map(({ subject, predicate, object }) => ({
  subjekt: ledd(subject), predikat: ledd(predicate), objekt: ledd(object),
}));
const sider = tripler.filter(q => q.object.value === "http://www.w3.org/2002/07/owl#Class")
  .map(q => ({ iri: q.subject.value, sti: "", erEmne: false }));

async function les(klasse) {
  const svar = await provFormater({ iri: begrep + klasse, sider, utsagn });
  const faner = Object.fromEntries(svar.klasse.map(f => [f.navn, f.kode]));
  return { api: JSON.parse(faner.OpenAPI).components.schemas, linkml: Bun.YAML.parse(faner.LinkML), json: JSON.parse(faner["JSON Schema"]) };
}

test("Bil arver deklarerte felter fra Eiendel i begge representasjoner", async () => {
  const { api, linkml } = await les("Bil");
  expect(api.Bil.allOf).toEqual([{ $ref: "#/components/schemas/Eiendel" }]);
  expect(api.Bil.properties.kilometerstand.items.type).toBe("number");
  expect(linkml.classes.Bil.is_a).toBe("Eiendel");
  expect(linkml.classes.Eiendel.attributes.arsmodell.range).toBe("gYear");
  expect(linkml.types.gYear.uri).toBe("http://www.w3.org/2001/XMLSchema#gYear");
});

test("JSON Schema kan brukes alene med Bil som rot og lokale referanser", async () => {
  const { json } = await les("Bil");
  expect(json.$schema).toBe("https://json-schema.org/draft/2020-12/schema");
  expect(json.$ref).toBe("#/$defs/Bil");
  expect(json.$defs.Bil.allOf).toEqual([{ $ref: "#/$defs/Eiendel" }]);
  expect(json.$defs.Eiendel.properties.eiesAvPerson.items.$ref).toBe("#/$defs/Person");
  expect(json.$defs.Person.properties.fulltNavn.items.type).toBe("string");
});

test("Besetning tar med Sau, også feltene som mangler i eksempeldataene", async () => {
  const { api, linkml } = await les("Besetning");
  expect(api.Besetning.properties.harSau.items.$ref).toBe("#/components/schemas/Sau");
  expect(api.Sau.properties.opprinnelsesmerke.items.type).toBe("string");
  expect(linkml.classes.Besetning.attributes.harSau.range).toBe("Sau");
  expect(linkml.classes.Sau.attributes.fodselsdatoForSau.range).toBe("date");
  expect(linkml.classes.Person).toBeUndefined();
});

test("Turtle vises først, og formatet beholder prefiksene", async () => {
  const turtle = "@prefix begrep: <https://ontologi.no/begrep/> .\n\nbegrep:Person a <http://www.w3.org/2002/07/owl#Class> .\n";
  const { klasse: formater } = await provFormater({ iri: begrep + "Person", sider, utsagn, turtle: turtle.trimEnd() });
  expect(formater[0]).toEqual({ navn: "Turtle", kode: turtle.trimEnd() });
});

test("en opplastet klasse arver felter på tvers av navnerom med like klassenavn", async () => {
  const fil = new File([`
    @prefix rdfs: <http://www.w3.org/2000/01/rdf-schema#> .
    @prefix a: <https://a.example/> .
    @prefix b: <https://b.example/#> .
    a:Sted a rdfs:Class ; rdfs:subClassOf b:Sted .
    b:Sted a rdfs:Class ; rdfs:comment "Place"@en, "Sted"@nb .
    b:navn rdfs:domain b:Sted .
  `], "steder.ttl");
  const modell = await lesModell(fil);
  const iri = "https://a.example/Sted";
  const side = modell.sider.find(s => s.iri === iri);
  const { klasse } = await provFormater({
    iri, sider: modell.sider, utsagn: modell.utsagn, turtle: modell.utdrag[side.sti],
  });
  const faner = Object.fromEntries(klasse.map(f => [f.navn, f.kode]));
  const linkml = Bun.YAML.parse(faner.LinkML);
  const barn = linkml.classes[linkml.name];
  const forelder = linkml.classes[barn.is_a];
  expect(forelder.class_uri).toBe("https://b.example/#Sted");
  expect(forelder.attributes.navn.slot_uri).toBe("https://b.example/#navn");
  expect(forelder.description).toBe("Sted");
  const json = JSON.parse(faner["JSON Schema"]);
  expect(json.$defs[linkml.name].allOf).toEqual([{ $ref: "#/$defs/" + barn.is_a }]);
});
