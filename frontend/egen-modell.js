const { ports } = Elm.EgenModell.init({ node: document.getElementById("app") });
const filvelger = document.getElementById("modellfil");
let aktivArbeider;

// La brukeren velge samme fil etter å ha rettet den.
filvelger.addEventListener("click", () => { filvelger.value = ""; });
filvelger.addEventListener("change", () => {
  const fil = filvelger.files[0];
  if (!fil) return;
  aktivArbeider?.terminate();
  aktivArbeider = null;
  ports.leserModell.send(fil.name);

  const lesefeil = `Kunne ikke åpne «${fil.name}». Prøv å velge filen på nytt.`;
  try {
    const arbeider = new Worker(new URL("./modell-worker.js", import.meta.url), { type: "module" });
    aktivArbeider = arbeider;

    function ferdig(resultat) {
      if (arbeider !== aktivArbeider) return;
      arbeider.terminate();
      aktivArbeider = null;
      if (resultat.feil) ports.modellFeil.send(resultat.feil);
      else ports.modellLest.send(resultat);
    }

    arbeider.onmessage = ({ data }) => ferdig(data);
    arbeider.onerror = () => ferdig({ feil: lesefeil });
    arbeider.postMessage(fil);
  } catch {
    aktivArbeider?.terminate();
    aktivArbeider = null;
    ports.modellFeil.send(lesefeil);
  }
});
