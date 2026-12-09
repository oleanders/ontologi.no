import { Parser } from "n3";

const rdfType = "http://www.w3.org/1999/02/22-rdf-syntax-ns#type";
const xsd = "http://www.w3.org/2001/XMLSchema#";
const xsdString = xsd + "string";
const xsdDate = xsd + "date";
const html = (verdi) => verdi.replaceAll("&", "&amp;").replaceAll("<", "&lt;")
  .replaceAll(">", "&gt;").replaceAll('"', "&quot;");
const lenke = (ledd) => ledd.termType === "NamedNode" && /^https?:\/\//.test(ledd.value);

export function apiFormater(id, noder) {
  const modeller = noder.map(({ iri, ...modell }) => modell);
  const server = "https://api.example.org";
  const sti = "/eksempler/" + encodeURIComponent(id).replaceAll("'", "%27");
  const enkelt = modeller.length === 1;
  const svar = enkelt ? modeller[0] : modeller;
  const skjemaer = modeller.map(modell => ({
    type: "object",
    required: ["type"],
    properties: Object.fromEntries(Object.entries(modell).map(([felt, verdi]) => [
      felt, Array.isArray(verdi) ? { type: "array", items: { type: "string" } } : { type: "string" },
    ])),
  }));
  const openapi = {
    openapi: "3.1.1",
    info: { title: `Eksempel-API for ${id}`, version: "1.0.0" },
    servers: [{ url: server }],
    paths: {
      [sti]: {
        get: {
          summary: `Hent eksemplet ${id}`,
          responses: {
            "200": {
              description: "Eksempeldata fra modellen",
              content: {
                "application/json": {
                  schema: enkelt ? skjemaer[0] : { type: "array", items: { anyOf: skjemaer } },
                  example: svar,
                },
              },
            },
          },
        },
      },
    },
  };
  return [
    { navn: "JSON", kode: JSON.stringify(svar, null, 2) },
    { navn: "OpenAPI", kode: JSON.stringify(openapi, null, 2) },
    { navn: "cURL", kode: `curl -H 'Accept: application/json' '${server}${sti}'` },
  ];
}

export async function lesEksempler(begrep, klasser, etiketter, egenskaper) {
  const perKlasse = new Map();
  const kort = (iri) => iri.startsWith(begrep) ? iri.slice(begrep.length) : iri;
  const navn = (iri) => etiketter.get(iri) ?? kort(iri);

  for (const fil of [...new Bun.Glob("*.ttl").scanSync("eksempler")].sort()) {
    const turtle = (await Bun.file("eksempler/" + fil).text()).trim();
    const graf = new Parser({ format: "Turtle" }).parse(turtle);
    const noder = Object.entries(Object.groupBy(graf, ({ subject }) => subject.value))
      .map(([id, utsagn]) => {
        const typer = utsagn.filter(({ predicate }) => predicate.value === rdfType).map(({ object }) =>
          object.termType === "NamedNode" ? object.value : ""
        );
        const felter = utsagn.filter(({ predicate }) => predicate.value !== rdfType);
        // Snarvei: dokumentasjonseksempler bruker navngitte instanser og lokale begreper, ikke blanknoder.
        if (!lenke(utsagn[0].subject) || !typer.length || typer.some((type) => !klasser.has(type)) ||
            felter.some(({ predicate, object }) => !egenskaper.has(predicate.value) ||
              !(object.termType === "Literal" || lenke(object)))) {
          throw new Error(`Ugyldig eksempelnode ${id} i ${fil}`);
        }
        return { id, typer, felter };
      });
    if (!noder.length) throw new Error(`Tomt eksempel: ${fil}`);

    const somHtml = (format) => noder.map(({ id, typer, felter }) => {
      const rdfa = format === "RDFa";
      const typeAttributter = (rdfa ? typer.map(kort) : typer).map(html).join(" ");
      const attributter = rdfa ? ` vocab="${html(begrep)}" about="${html(id)}" typeof="${typeAttributter}"`
        : format === "Microdata" ? ` itemscope itemtype="${typeAttributter}" itemid="${html(id)}"` : "";
      const rader = felter.map(({ predicate, object }) => {
        const prop = html(kort(predicate.value));
        const verdi = html(object.value);
        const språk = object.language ? ` lang="${html(object.language)}"` : "";
        const felt = rdfa ? ` property="${prop}"` : format === "Microdata" ? ` itemprop="${prop}"` : "";
        const type = object.datatype?.value;
        const datatype = rdfa && !språk && type
          ? ` datatype="${html(type.startsWith(xsd) ? "xsd:" + type.slice(xsd.length) : type)}"` : "";
        const verdiHtml = lenke(object) ? `<a${felt} href="${verdi}">${verdi}</a>`
          : format === "Microdata" && object.datatype?.value === xsdDate ? `<time${felt} datetime="${verdi}">${verdi}</time>`
          : `<span${felt}${språk}${datatype}${rdfa ? ` content="${verdi}"` : ""}>${verdi}</span>`;
        return `  <p>${html(navn(predicate.value))}: ${verdiHtml}</p>`;
      });
      return [`<section${attributter}>`, `  <h2>${typer.map((type) => html(navn(type))).join(", ")}</h2>`, ...rader, "</section>"].join("\n");
    }).join("\n\n");

    const verdier = (felter, vis) => Object.fromEntries(
      Object.entries(Object.groupBy(felter, ({ predicate }) => kort(predicate.value)))
        .map(([felt, rader]) => [felt, rader.length === 1 ? vis(rader[0].object) : rader.map(({ object }) => vis(object))])
    );
    const rdfVerdi = (objekt) => lenke(objekt) ? { "@id": objekt.value }
      : objekt.language ? { "@value": objekt.value, "@language": objekt.language }
      : objekt.datatype.value === xsdString ? objekt.value
      : { "@value": objekt.value, "@type": objekt.datatype.value };
    const kompaktType = (typer) => typer.length === 1 ? kort(typer[0]) : typer.map(kort);
    const jsonNoder = noder.map(({ id, typer, felter }) => ({
      "@id": id, "@type": kompaktType(typer), ...verdier(felter, rdfVerdi),
    }));
    const json = { "@context": { "@vocab": begrep }, ...(jsonNoder.length === 1 ? jsonNoder[0] : { "@graph": jsonNoder }) };
    const modeller = noder.map(({ id, typer, felter }) => ({
      iri: id, type: kompaktType(typer), ...verdier(felter, (objekt) => objekt.value),
    }));
    // JSON-strenger og enkle JSON-lister er også gyldig YAML, og beskytter f.eks. datoer og ledende nuller.
    const yaml = modeller.map(modell => Object.entries(modell)
      .map(([felt, verdi]) => `${felt}: ${JSON.stringify(verdi)}`).join("\n")).join("\n---\n");

    const id = fil.slice(0, -4);

    const eksempel = {
      id,
      formater: [
        { navn: "Uten markering", kode: somHtml("HTML") },
        { navn: "Microdata", kode: somHtml("Microdata") },
        { navn: "RDFa", kode: somHtml("RDFa") },
        { navn: "JSON-LD", kode: JSON.stringify(json, null, 2) },
        { navn: "Turtle", kode: turtle },
        { navn: "Forenklet YAML", kode: yaml },
        ...apiFormater(id, modeller),
      ],
    };
    for (const type of new Set(noder.flatMap(({ typer }) => typer))) {
      if (!perKlasse.has(type)) perKlasse.set(type, []);
      perKlasse.get(type).push(eksempel);
    }
  }
  for (const type of klasser) {
    if (!perKlasse.has(type)) throw new Error(`Mangler eksempel for ${type}`);
  }
  return perKlasse;
}
