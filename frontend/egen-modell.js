import { startApp } from "./app.js";

const { ports, byttKilde } = startApp(null);
const lagringsnøkkel = "ontologi.egenModell";
let aktivArbeider;
let modell;
let sideUrl;

function turtleUrl(tekst) {
  return URL.createObjectURL(new Blob([tekst], { type: "text/turtle;charset=utf-8" }));
}

function visSide(nyGraf) {
  const { sider, utdrag, turtle, baseIRI, filnavn, modellSti } = modell;
  // Historikken kan inneholde sidetall fra en tidligere fil.
  if (history.state?.modellId && history.state.modellId !== modell.id) {
    history.replaceState(null, "", "#oversikt");
  }
  history.replaceState({ modellId: modell.id }, "");
  const side = sider.find(s => s.sti === location.hash);
  const tekst = side && utdrag[side.sti];
  if (sideUrl) URL.revokeObjectURL(sideUrl);
  sideUrl = tekst ? turtleUrl(tekst) : null;

  const valg = {
    iri: side?.iri ?? "",
    turtleSti: sideUrl ?? modellSti,
    klasseTurtle: side && !side.erEmne ? tekst.trimEnd() : null,
  };
  byttKilde({ turtle, baseIRI });
  if (nyGraf) {
    ports.modellLest.send({ filnavn, modellSti, sider, utsagn: nyGraf, side: valg });
  } else {
    ports.byttSide.send(valg);
  }
  document.querySelectorAll("main details[open]").forEach(meny => { meny.open = false; });
  window.scrollTo(0, 0);
  requestAnimationFrame(() => {
    const tittel = document.querySelector("main h1");
    document.title = tittel.textContent + " | " + filnavn;
    tittel.tabIndex = -1;
    tittel.focus({ preventScroll: true });
  });
}

function åpne({ utsagn, filnavn, turtle, baseIRI, sider, utdrag }, lagretId) {
  if (modell) URL.revokeObjectURL(modell.modellSti);
  const id = lagretId ?? crypto.randomUUID();
  modell = { id, filnavn, turtle, baseIRI, sider, utdrag, modellSti: turtleUrl(turtle) };
  if (!lagretId) {
    history.replaceState(null, "", "#oversikt");
    // Ved full eller sperret øktlagring kan filen fortsatt brukes i minnet.
    try {
      sessionStorage.removeItem(lagringsnøkkel);
      sessionStorage.setItem(lagringsnøkkel, JSON.stringify({ id, filnavn, turtle }));
    } catch {}
  }
  visSide(utsagn);
}

function les(fil, lagretId) {
  aktivArbeider?.terminate();
  aktivArbeider = null;
  ports.filstatus.send("Leser " + fil.name + " …");

  const lesefeil = `Kunne ikke åpne «${fil.name}». Prøv å velge filen på nytt.`;
  try {
    const arbeider = new Worker(new URL("./modell-worker.js", import.meta.url), { type: "module" });
    aktivArbeider = arbeider;

    function ferdig(resultat) {
      if (arbeider !== aktivArbeider) return;
      arbeider.terminate();
      aktivArbeider = null;
      if (resultat.feil) ports.filstatus.send(resultat.feil);
      else åpne(resultat, lagretId);
    }

    arbeider.onmessage = ({ data }) => ferdig(data);
    arbeider.onerror = () => ferdig({ feil: lesefeil });
    arbeider.postMessage(fil);
  } catch {
    aktivArbeider?.terminate();
    aktivArbeider = null;
    ports.filstatus.send(lesefeil);
  }
}

window.addEventListener("hashchange", () => {
  if (modell) visSide();
});

document.addEventListener("change", ({ target }) => {
  if (target.id !== "modellfil") return;
  const fil = target.files[0];
  target.value = "";
  if (fil) les(fil);
});

document.addEventListener("click", event => {
  if (event.target.id !== "lukk-modell") return;
  try { sessionStorage.removeItem(lagringsnøkkel); } catch {}
});

if (location.hash) {
  try {
    const lagret = JSON.parse(sessionStorage.getItem(lagringsnøkkel));
    if (lagret) les(new File([lagret.turtle], lagret.filnavn), lagret.id);
  } catch {}
}
