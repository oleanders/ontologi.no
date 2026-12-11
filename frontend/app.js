export function startApp(flags) {
  try { if (flags) flags.forrigeReplikk = sessionStorage.getItem("ontologi.sisteReplikk"); } catch {}
  const app = Elm.Main.init({node: document.getElementById("app"), flags});
  app.ports.lagreReplikk.subscribe(tekst => {
    try { sessionStorage.setItem("ontologi.sisteReplikk", tekst); } catch {}
  });
  app.ports.apneHefte.subscribe(async () => {
    const dialog = document.getElementById("sparql-hefte");
    const bok = dialog.querySelector(".heftebok");
    delete dialog.dataset.lukker;
    dialog.showModal();
    bok.scrollTop = 0;

    async function lukk(hendelse) {
      hendelse.preventDefault();
      if (dialog.hasAttribute("data-lukker")) return;
      bok.style.setProperty("--hefterull", bok.scrollTop + "px");
      dialog.dataset.lukker = "";
      bok.inert = true;
      const vendinger = bok.getAnimations({ subtree: true }).filter(vending => vending.currentTime > 0);
      await Promise.allSettled(vendinger.map(vending => {
        vending.playbackRate = -2;
        vending.play();
        return vending.finished;
      }));
      dialog.close();
    }

    dialog.oncancel = lukk;
    dialog.querySelector(".heftelukk").onsubmit = lukk;
    const vending = bok.querySelector(".hefteblad").getAnimations()[0];
    bok.inert = Boolean(vending);
    if (vending) {
      // Endret bevegelsesinnstilling kan avbryte vendingen.
      await vending.finished.catch(() => {});
      if (!dialog.hasAttribute("data-lukker")) bok.inert = false;
    }
  });
  function lagre(nøkkel, format) {
    try { localStorage.setItem(nøkkel, format); } catch {}
  }
  app.ports.lagreFormat.subscribe(format => lagre("ontologi.eksempelformat", format));
  app.ports.lagreKlasseformat.subscribe(format => lagre("ontologi.klasseformat", format));
  function lesFormat() {
    try {
      app.ports.lagretFormat.send({
        eksempel: localStorage.getItem("ontologi.eksempelformat") ?? "",
        klasse: localStorage.getItem("ontologi.klasseformat") ?? "",
      });
    } catch {}
  }
  lesFormat();
  window.addEventListener("pageshow", event => { if (event.persisted) lesFormat(); });

  let motor;
  let kilde;
  app.ports.kjorSparql.subscribe(async tekst => {
    const gjeldende = kilde;
    try {
      const modul = await import("/sparql.js");
      if (gjeldende !== kilde) return;
      motor ??= modul.opprettSpørremotor(svar => app.ports.mottaSparql.send(svar), kilde);
      motor(tekst);
    } catch {
      if (gjeldende === kilde) app.ports.mottaSparql.send({ feil: "Kunne ikke laste spørremotoren." });
    }
  });

  function byttKilde(nyKilde) {
    motor?.stopp();
    motor = undefined;
    kilde = nyKilde;
    document.getElementById("sparql-hefte")?.close();
    lesFormat();
  }

  return { ports: app.ports, byttKilde };
}
