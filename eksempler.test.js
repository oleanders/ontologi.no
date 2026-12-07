import { expect, test } from "bun:test";
import { apiFormater } from "./eksempler.js";

const sau = { iri: "https://example.org/ulla", type: "Sau", sauenavn: "Ulla" };
const besetning = { iri: "https://example.org/flokk", type: "Besetning", harSau: [sau.iri] };

test.each([[sau], [besetning, sau]].map(modeller => ({ modeller })))(
  "cURL, OpenAPI og JSON beskriver samme eksempel",
  ({ modeller }) => {
    const faner = Object.fromEntries(apiFormater("sauehold", modeller).map(f => [f.navn, f.kode]));
    const api = JSON.parse(faner.OpenAPI);
    const sti = "/eksempler/sauehold";
    const respons = api.paths[sti].get.responses["200"].content["application/json"];
    expect(faner.cURL).toContain(api.servers[0].url + sti);
    expect(JSON.parse(faner.JSON)).toEqual(respons.example);
    if (modeller.length === 1) {
      expect(respons.example).toEqual({ type: "Sau", sauenavn: "Ulla" });
      expect(respons.schema.properties.sauenavn.type).toBe("string");
    } else {
      expect(respons.example).toEqual([{ type: "Besetning", harSau: [sau.iri] }, { type: "Sau", sauenavn: "Ulla" }]);
      expect(respons.schema.items.anyOf[0].properties.harSau).toEqual({ type: "array", items: { type: "string" } });
    }
    const skjemaer = modeller.length === 1 ? [respons.schema] : respons.schema.items.anyOf;
    for (const skjema of skjemaer) {
      expect(skjema.required).not.toContain("iri");
      expect(skjema.properties).not.toHaveProperty("iri");
    }
  },
);
