export function opprettSpørremotor(motta, kilde) {
  let worker;
  let tidsur;

  function stopp() {
    clearTimeout(tidsur);
    tidsur = undefined;
    if (worker) {
      worker.onmessage = null;
      worker.onerror = null;
      worker.terminate();
      worker = undefined;
    }
  }

  function medFeil(feil) {
    stopp();
    motta({ feil });
  }

  function kjør(sporring) {
    if (tidsur !== undefined) return;
    try {
      if (!worker) {
        worker = new Worker(new URL("./sparql-worker.js", import.meta.url), { type: "module" });
        worker.onmessage = ({ data }) => {
          clearTimeout(tidsur);
          tidsur = undefined;
          motta(data);
        };
        worker.onerror = () => medFeil("Kunne ikke starte SPARQL-motoren.");
        if (kilde) worker.postMessage(kilde);
      }
      tidsur = setTimeout(() => medFeil("Spørringen tok for lang tid. Prøv med et mindre resultat."), 15000);
      worker.postMessage(sporring);
    } catch (feil) {
      medFeil(feil.message);
    }
  }

  kjør.stopp = stopp;
  return kjør;
}
