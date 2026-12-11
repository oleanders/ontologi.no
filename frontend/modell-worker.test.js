import { expect, test } from "bun:test";
import { Parser, Store } from "n3";
import { lesModell } from "./modell-worker.js";

test("leser lokale referanser, blanknoder og språkmerker fra en valgt fil", async () => {
  const fil = new File(['<#bil> <urn:har> [ <urn:navn> "Blåbær"@nb ] .'], "min #modell.ttl");
  const { filnavn, utsagn } = await lesModell(fil);
  expect(filnavn).toBe(fil.name);
  expect(utsagn).toHaveLength(2);
  const bil = utsagn.find(rad => rad.predikat.verdi === "urn:har");
  const navn = utsagn.find(rad => rad.predikat.verdi === "urn:navn");
  expect(bil.subjekt.verdi).toBe("file:///min%20%23modell.ttl#bil");
  expect(bil.objekt.slag).toBe("BlankNode");
  expect(bil.objekt).toEqual(navn.subjekt);
  expect(navn.objekt).toMatchObject({ slag: "Literal", verdi: "Blåbær", språk: "nb" });
});

test("eksplisitt base har forrang og duplikater gir bare ett utsagn", async () => {
  const { utsagn } = await lesModell(new File(["@base <https://example.org/> . <s> <p> <o>, <o> ."], "graf.ttl"));
  expect(utsagn).toHaveLength(1);
  expect(utsagn[0].subjekt.verdi).toBe("https://example.org/s");
});

test("godtar en tom graf og peker på linjen for en syntaksfeil", async () => {
  const turtle = "# Bare en kommentar";
  expect(await lesModell(new File([turtle], "tom.ttl"))).toEqual({
    filnavn: "tom.ttl", turtle, baseIRI: "file:///tom.ttl", utsagn: [], sider: [], utdrag: {},
  });
  const svar = await lesModell(new File(["<urn:s> <urn:p> <urn:o> .\n<ødelagt"], "ugyldig.ttl"));
  expect(svar.feil).toContain("«ugyldig.ttl» på linje 2");
  expect(svar).not.toHaveProperty("utsagn");
});

test("viser tripletermer og tekstretning fra Turtle 1.2", async () => {
  const fil = new File(['<urn:s> <urn:p> <<( <urn:a> <urn:b> "abc" )>>, "abc"@en--ltr .'], "graf.ttl");
  const { utsagn } = await lesModell(fil);
  expect(utsagn.map(rad => rad.objekt)).toContainEqual(expect.objectContaining({
    slag: "Quad", verdi: '<<( <urn:a> <urn:b> "abc" )>>',
  }));
  expect(utsagn.map(rad => rad.objekt)).toContainEqual(expect.objectContaining({
    slag: "Literal", verdi: "abc", språk: "en--ltr",
  }));
});

test("bygger temasider og begrepssider fra filens eget navnerom", async () => {
  const turtle = `
    @prefix : <https://example.org/model#> .
    @prefix skos: <http://www.w3.org/2004/02/skos/core#> .
    @prefix rdfs: <http://www.w3.org/2000/01/rdf-schema#> .
    @prefix owl: <http://www.w3.org/2002/07/owl#> .
    :tema a skos:Concept ; skos:narrower :undertema .
    :samling skos:hasTopConcept :tema .
    :tilstand a rdfs:Class .
    :bil a owl:Class ; rdfs:subClassOf [ a owl:Restriction ; owl:onProperty :merke ] .
    :bil rdfs:subClassOf :kjøretøy .
    :merke rdfs:domain :bil ; rdfs:range rdfs:Literal .
    :har a owl:ObjectProperty ; rdfs:domain :eier ; rdfs:range :parkering .
    :bilen a :bil .
  `;
  const { sider, utdrag } = await lesModell(new File([turtle], "fremmed.ttl"));
  const base = "https://example.org/model#";
  const registrert = Object.fromEntries(sider.map(side => [side.iri.slice(base.length), side.erEmne]));
  expect(registrert).toEqual({
    tema: true, undertema: true, tilstand: false, bil: false,
    kjøretøy: false, eier: false, parkering: false,
  });
  expect(sider.map(side => side.sti)).toEqual(sider.map((_, i) => "#side-" + (i + 1)));
  const lesUtdrag = navn => {
    const sti = sider.find(side => side.iri === base + navn).sti;
    return new Store(new Parser({ format: "Turtle" }).parse(utdrag[sti]));
  };
  const biltekst = utdrag[sider.find(side => side.iri === base + "bil").sti];
  expect(biltekst).toContain("@prefix : <https://example.org/model#>");
  expect(biltekst).toContain("owl:Class");
  expect(biltekst).not.toContain("@prefix skos:");
  const bil = lesUtdrag("bil");
  const rdfs = "http://www.w3.org/2000/01/rdf-schema#";
  expect(bil.countQuads(base + "merke", rdfs + "domain", base + "bil", null)).toBe(1);
  expect(bil.countQuads(null, "http://www.w3.org/2002/07/owl#onProperty", base + "merke", null)).toBe(1);
  expect(bil.countQuads(base + "har", null, null, null)).toBe(0);
  expect(lesUtdrag("kjøretøy").countQuads(base + "bil", rdfs + "subClassOf", base + "kjøretøy", null)).toBe(1);
  expect(lesUtdrag("undertema").size).toBe(1);
});

test("en vanlig instansfil får ingen oppdiktede klasser eller temaer", async () => {
  const fil = new File(["<urn:tora> a <urn:person> ."], "instans.ttl");
  const { sider, utsagn } = await lesModell(fil);
  expect(sider).toEqual([]);
  expect(utsagn).toHaveLength(1);
});

test("bevarer en absolutt IRI som også ligner på et prefiksnavn", async () => {
  const turtle = `@prefix id: <https://example.org/> .
    id:Bil a <http://www.w3.org/2002/07/owl#Class> ; id:merke <id:ekstern> .`;
  const { utdrag } = await lesModell(new File([turtle], "modell.ttl"));
  const tripler = new Parser({ format: "Turtle" }).parse(utdrag["#side-1"]);
  expect(tripler.find(t => t.predicate.value === "https://example.org/merke").object.value).toBe("id:ekstern");
});
