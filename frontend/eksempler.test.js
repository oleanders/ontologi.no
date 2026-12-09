import { expect, test } from "bun:test";
import { provFormater } from "./teststotte/elm.js";

const begrep = "https://ontologi.no/begrep/";
const iri = "https://example.org/ulla";
const sau = { id: iri, typer: [begrep + "Sau"], felter: [
  { iri: begrep + "sauenavn", objekt: { slag: "Literal", verdi: "Ulla", språk: null, datatype: "http://www.w3.org/2001/XMLSchema#string" } },
] };
const sauer = [iri, "https://example.org/dolly"];
const besetning = { id: "https://example.org/flokk", typer: [begrep + "Besetning"],
  felter: sauer.map(verdi => ({ iri: begrep + "harSau", objekt: { slag: "NamedNode", verdi, språk: null, datatype: null } })),
};

test.each([[sau], [besetning, sau]].map(noder => ({ noder })))(
  "cURL, OpenAPI og JSON beskriver samme eksempel",
  async ({ noder }) => {
    const { eksempler } = await provFormater({ eksempler: [{ id: "sauehold", turtle: "", noder }] });
    const faner = Object.fromEntries(eksempler[0].map(f => [f.navn, f.kode]));
    const api = JSON.parse(faner.OpenAPI);
    const sti = "/eksempler/sauehold";
    const respons = api.paths[sti].get.responses["200"].content["application/json"];
    expect(faner.cURL).toContain(api.servers[0].url + sti);
    expect(JSON.parse(faner.JSON)).toEqual(respons.example);
    if (noder.length === 1) {
      expect(respons.example).toEqual({ type: "Sau", sauenavn: "Ulla" });
      expect(respons.schema.properties.sauenavn.type).toBe("string");
    } else {
      expect(respons.example).toEqual([{ type: "Besetning", harSau: sauer }, { type: "Sau", sauenavn: "Ulla" }]);
      expect(respons.schema.items.anyOf[0].properties.harSau).toEqual({ type: "array", items: { type: "string" } });
    }
    const skjemaer = noder.length === 1 ? [respons.schema] : respons.schema.items.anyOf;
    for (const skjema of skjemaer) {
      expect(skjema.required).not.toContain("iri");
      expect(skjema.properties).not.toHaveProperty("iri");
    }
  },
);

test("RDFa, Microdata og JSON-LD bevarer datoer, språk og spesialtegn", async () => {
  const dag = "2026-01-01";
  const tekst = 'Ulla & "<B>"';
  const felt = (navn, verdi, datatype, språk = null) => ({
    iri: begrep + navn, objekt: { slag: "Literal", verdi, datatype, språk },
  });
  const node = { ...sau, felter: [
    felt("fodselsdatoForSau", dag, "http://www.w3.org/2001/XMLSchema#date"),
    felt("sauenavn", tekst, "http://www.w3.org/1999/02/22-rdf-syntax-ns#langString", "nb"),
  ] };
  const { eksempler } = await provFormater({ eksempler: [{ id: "sau", turtle: "", noder: [node] }] });
  const faner = Object.fromEntries(eksempler[0].map(f => [f.navn, f.kode]));
  expect(faner.Microdata).toContain('<time itemprop="fodselsdatoForSau" datetime="2026-01-01">');
  expect(faner.RDFa).toContain('property="fodselsdatoForSau" datatype="xsd:date"');
  expect(faner.RDFa).toContain('lang="nb" content="Ulla &amp; &quot;&lt;B&gt;&quot;"');
  expect(JSON.parse(faner["JSON-LD"]).sauenavn).toEqual({ "@value": tekst, "@language": "nb" });
});
