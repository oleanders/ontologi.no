import { expect, test } from "bun:test";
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
  expect(await lesModell(new File(["# Bare en kommentar"], "tom.ttl"))).toEqual({ filnavn: "tom.ttl", utsagn: [] });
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
