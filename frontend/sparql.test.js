import { expect, test } from "bun:test";
import { kjorSparql, lesGraf } from "../dist/sparql-worker.js";
import { opprettSpørremotor } from "./sparql.js";
import { provFormater } from "./teststotte/elm.js";

const graf = lesGraf(`
  @prefix e: <https://example.org/> .
  e:besetning e:harSau e:sau .
  e:sau e:etikett "Sau"@nb .
`);

async function spor(sporring) {
  const resultat = await kjorSparql(graf, sporring);
  const { sparql } = await provFormater({ sparql: [resultat] });
  return sparql[0];
}

const tekstCelle = tekst => ({ tekst, iri: null });

test("SELECT følger kolonnerekkefølgen og beholder språkmerke", async () => {
  const svar = await spor(`
    PREFIX e: <https://example.org/>
    SELECT ?sau ?navn WHERE { e:besetning e:harSau ?sau . ?sau e:etikett ?navn }
  `);
  expect(svar).toEqual({
    kolonner: ["sau", "navn"],
    rader: [["https://example.org/sau", '"Sau"@nb'].map(tekstCelle)],
    avkortet: false,
    feil: "",
  });
  const tom = await spor("SELECT ?s WHERE { ?s <urn:ukjent> ?o }");
  expect(tom.kolonner).toEqual(["s"]);
  expect(tom.rader).toEqual([]);
});

test("Elm forkorter kjente IRI-er uten å miste lenkemålet", async () => {
  const { rader } = await spor(`
    SELECT ?klasse ?type ?tekst WHERE {
      VALUES (?klasse ?type ?tekst) {
        (<https://ontologi.no/begrep/Person> <http://www.w3.org/2002/07/owl#Class> "https://ontologi.no/begrep/Person")
      }
    }
  `);
  expect(rader).toEqual([[
    { tekst: "begrep:Person", iri: "https://ontologi.no/begrep/Person" },
    { tekst: "owl:Class", iri: "http://www.w3.org/2002/07/owl#Class" },
    tekstCelle('"https://ontologi.no/begrep/Person"'),
  ]]);
});

test("Elm viser uinnbundet variabel, blanknode og typet literal", async () => {
  const { rader } = await spor("SELECT ?tom ?node (42 AS ?tall) WHERE { BIND(BNODE() AS ?node) }");
  expect(rader[0][0]).toEqual(tekstCelle("—"));
  expect(rader[0][1].tekst).toMatch(/^_:.+/);
  expect(rader[0][2]).toEqual(tekstCelle('"42"^^<http://www.w3.org/2001/XMLSchema#integer>'));
});

test("ASK, CONSTRUCT og DESCRIBE gir lesbare svar", async () => {
  expect((await spor("ASK { ?s ?p ?o }")).rader).toEqual([[tekstCelle("Sant")]]);
  expect((await spor("ASK { ?s <urn:ukjent> ?o }")).rader).toEqual([[tekstCelle("Usant")]]);
  const rader = [["https://example.org/besetning", "https://example.org/harSau", "https://example.org/sau"].map(tekstCelle)];
  expect((await spor("DESCRIBE <https://example.org/besetning>")).rader).toEqual(rader);
  expect((await spor(`
    CONSTRUCT { <https://example.org/besetning> ?p ?o }
    WHERE { <https://example.org/besetning> ?p ?o }
  `)).rader).toEqual(rader);
});

test("resultatet stopper etter 200 rader", async () => {
  const verdier = Array.from({ length: 201 }, (_, i) => i).join(" ");
  const svar = await spor(`SELECT ?tall WHERE { VALUES ?tall { ${verdier} } }`);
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
    const svar = await spor(`
      SELECT * FROM <https://example.invalid/graf> WHERE { ?s ?p ?o }
    `);
    expect(svar.rader).toEqual([]);
    const navngitt = await spor(`
      SELECT * FROM NAMED <https://example.invalid/graf> WHERE { GRAPH ?g { ?s ?p ?o } }
    `);
    expect(navngitt.rader).toEqual([]);
    expect(forespørsler).toBe(0);
  } finally {
    globalThis.fetch = opprinnelig;
  }
});

test("sender lokal modell til hver ny arbeider og avbryter ventende svar ved navigasjon", () => {
  const arbeidere = [];
  const opprinnelig = globalThis.Worker;
  globalThis.Worker = class {
    meldinger = [];
    stoppet = false;
    constructor() { arbeidere.push(this); }
    postMessage(data) { this.meldinger.push(data); }
    terminate() { this.stoppet = true; }
  };
  const kilde = { turtle: "<#bil> <urn:navn> \"Bilen\" .", baseIRI: "file:///bil.ttl" };
  const spørring = "SELECT * WHERE { ?s ?p ?o }";
  const svar = [];
  const kjør = opprettSpørremotor(rad => svar.push(rad), kilde);
  try {
    kjør(spørring);
    expect(arbeidere[0].meldinger).toEqual([kilde, spørring]);
    arbeidere[0].onmessage({ data: { boolsk: true } });
    kjør(spørring);
    expect(arbeidere[0].meldinger).toEqual([kilde, spørring, spørring]);

    arbeidere[0].onerror();
    kjør(spørring);
    expect(arbeidere[0].stoppet).toBe(true);
    expect(arbeidere[1].meldinger).toEqual([kilde, spørring]);
    kjør.stopp();
    expect(arbeidere[1].stoppet).toBe(true);
    expect(arbeidere[1].onmessage).toBe(null);
    expect(svar).toHaveLength(2);
  } finally {
    kjør.stopp();
    globalThis.Worker = opprinnelig;
  }
});
