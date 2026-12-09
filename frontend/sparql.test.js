import { expect, test } from "bun:test";
import { kjorSparql, lesGraf } from "../dist/sparql-worker.js";

const graf = lesGraf(`
  @prefix e: <https://example.org/> .
  e:besetning e:harSau e:sau .
  e:sau e:etikett "Sau"@nb .
`);

test("SELECT følger kolonnerekkefølgen og beholder språkmerke", async () => {
  const svar = await kjorSparql(graf, `
    PREFIX e: <https://example.org/>
    SELECT ?sau ?navn WHERE { e:besetning e:harSau ?sau . ?sau e:etikett ?navn }
  `);
  expect(svar).toEqual({
    kolonner: ["sau", "navn"],
    rader: [["https://example.org/sau", '"Sau"@nb']],
    avkortet: false,
    feil: "",
  });
  const tom = await kjorSparql(graf, "SELECT ?s WHERE { ?s <urn:ukjent> ?o }");
  expect(tom.kolonner).toEqual(["s"]);
  expect(tom.rader).toEqual([]);
});

test("ASK, CONSTRUCT og DESCRIBE gir lesbare svar", async () => {
  expect((await kjorSparql(graf, "ASK { ?s ?p ?o }")).rader).toEqual([["Sant"]]);
  expect((await kjorSparql(graf, "ASK { ?s <urn:ukjent> ?o }")).rader).toEqual([["Usant"]]);
  const rader = [["https://example.org/besetning", "https://example.org/harSau", "https://example.org/sau"]];
  expect((await kjorSparql(graf, "DESCRIBE <https://example.org/besetning>")).rader).toEqual(rader);
  expect((await kjorSparql(graf, `
    CONSTRUCT { <https://example.org/besetning> ?p ?o }
    WHERE { <https://example.org/besetning> ?p ?o }
  `)).rader).toEqual(rader);
});

test("resultatet stopper etter 200 rader", async () => {
  const verdier = Array.from({ length: 201 }, (_, i) => i).join(" ");
  const svar = await kjorSparql(graf, `SELECT ?tall WHERE { VALUES ?tall { ${verdier} } }`);
  expect(svar.rader).toHaveLength(200);
  expect(svar.avkortet).toBe(true);
});

test("ugyldig syntaks og endringer av grafen avvises", async () => {
  await expect(kjorSparql(graf, "SELECT WHERE {")).rejects.toThrow();
  await expect(kjorSparql(graf, "INSERT DATA { <urn:s> <urn:p> <urn:o> }")).rejects.toThrow();
  await expect(kjorSparql(graf, "LOAD <https://example.invalid/graf>")).rejects.toThrow();
  expect(graf.size).toBe(2);
});

test("SERVICE og FROM henter aldri eksterne data", async () => {
  const opprinnelig = globalThis.fetch;
  let forespørsler = 0;
  globalThis.fetch = () => {
    forespørsler += 1;
    throw new Error("Spørringen forsøkte å bruke nettverket.");
  };
  try {
    await expect(kjorSparql(graf, `
      SELECT * WHERE { SERVICE <https://example.invalid/sparql> { ?s ?p ?o } }
    `)).rejects.toThrow();
    const svar = await kjorSparql(graf, `
      SELECT * FROM <https://example.invalid/graf> WHERE { ?s ?p ?o }
    `);
    expect(svar.rader).toEqual([]);
    const navngitt = await kjorSparql(graf, `
      SELECT * FROM NAMED <https://example.invalid/graf> WHERE { GRAPH ?g { ?s ?p ?o } }
    `);
    expect(navngitt.rader).toEqual([]);
    expect(forespørsler).toBe(0);
  } finally {
    globalThis.fetch = opprinnelig;
  }
});
