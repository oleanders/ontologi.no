const feilSvar = (feil) => ({ kolonner: [], rader: [], avkortet: false, feil });

export function kobleTilSparql(app) {
  let worker;
  let tidsur;
  const svar = (resultat) => {
    clearTimeout(tidsur);
    tidsur = undefined;
    app.ports.mottaSparql.send(resultat);
  };
  const stopp = (feil) => {
    worker?.terminate();
    worker = undefined;
    svar(feilSvar(feil));
  };

  app.ports.kjorSparql.subscribe((sporring) => {
    if (tidsur !== undefined) return;
    try {
      if (!worker) {
        worker = new Worker(new URL("./sparql-worker.js", import.meta.url), { type: "module" });
        worker.onmessage = ({ data }) => svar(data);
        worker.onerror = () => stopp("Kunne ikke starte SPARQL-motoren.");
      }
      tidsur = setTimeout(() => stopp("Spørringen tok for lang tid. Prøv med et mindre resultat."), 15000);
      worker.postMessage(sporring);
    } catch (feil) {
      stopp(feil.message);
    }
  });
}
