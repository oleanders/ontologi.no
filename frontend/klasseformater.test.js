import { expect, test } from "bun:test";
import { Parser, Store } from "n3";
import { klasseformater } from "./klasseformater.js";

const begrep = "https://ontologi.no/begrep/";
const graf = new Store(new Parser().parse(await Bun.file("ontologi.ttl").text()));

function les(klasse) {
  const faner = Object.fromEntries(klasseformater(graf, begrep + klasse, begrep, "").map(f => [f.navn, f.kode]));
  return { api: JSON.parse(faner.OpenAPI).components.schemas, linkml: Bun.YAML.parse(faner.LinkML), json: JSON.parse(faner["JSON Schema"]) };
}

test("Bil arver deklarerte felter fra Eiendel i begge representasjoner", () => {
  const { api, linkml } = les("Bil");
  expect(api.Bil.allOf).toEqual([{ $ref: "#/components/schemas/Eiendel" }]);
  expect(api.Bil.properties.kilometerstand.items.type).toBe("number");
  expect(linkml.classes.Bil.is_a).toBe("Eiendel");
  expect(linkml.classes.Eiendel.attributes.arsmodell.range).toBe("gYear");
  expect(linkml.types.gYear.uri).toBe("http://www.w3.org/2001/XMLSchema#gYear");
});

test("JSON Schema kan brukes alene med Bil som rot og lokale referanser", () => {
  const { json } = les("Bil");
  expect(json.$schema).toBe("https://json-schema.org/draft/2020-12/schema");
  expect(json.$ref).toBe("#/$defs/Bil");
  expect(json.$defs.Bil.allOf).toEqual([{ $ref: "#/$defs/Eiendel" }]);
  expect(json.$defs.Eiendel.properties.eiesAvPerson.items.$ref).toBe("#/$defs/Person");
  expect(json.$defs.Person.properties.fulltNavn.items.type).toBe("string");
});

test("Besetning tar med Sau, også feltene som mangler i eksempeldataene", () => {
  const { api, linkml } = les("Besetning");
  expect(api.Besetning.properties.harSau.items.$ref).toBe("#/components/schemas/Sau");
  expect(api.Sau.properties.opprinnelsesmerke.items.type).toBe("string");
  expect(linkml.classes.Besetning.attributes.harSau.range).toBe("Sau");
  expect(linkml.classes.Sau.attributes.fodselsdatoForSau.range).toBe("date");
  expect(linkml.classes.Person).toBeUndefined();
});

test("Turtle vises først, og formatet beholder prefiksene", () => {
  const turtle = "@prefix begrep: <https://ontologi.no/begrep/> .\n\nbegrep:Person a <http://www.w3.org/2002/07/owl#Class> .\n";
  const formater = klasseformater(graf, begrep + "Person", begrep, turtle);
  expect(formater[0]).toEqual({ navn: "Turtle", kode: turtle.trimEnd() });
});
