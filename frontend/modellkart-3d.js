import ForceGraph3D from "3d-force-graph";
import { BoxGeometry, CanvasTexture, EdgesGeometry, Group, LineBasicMaterial, LineSegments, Mesh, MeshBasicMaterial, SRGBColorSpace, Vector3 } from "three";

import { lagPil, temaskyer } from "./modellkart-former.js";

const blekk = "#191716";
const gul = "#ffcf24";
const blå = "#dce8ff";
const id = node => typeof node === "string" ? node : node.id;

function lagBrikke(navn, geometri, kanter, strek, dempetStrek, side, dempetSide) {
  const lerret = document.createElement("canvas");
  const flate = lerret.getContext("2d");
  lerret.height = 64;
  const font = "bold 36px Arial";
  flate.font = font;
  lerret.width = Math.ceil(flate.measureText(navn).width + 32);
  flate.font = font;
  flate.textAlign = "center";
  flate.textBaseline = "middle";
  const tekstur = new CanvasTexture(lerret);
  tekstur.colorSpace = SRGBColorSpace;
  const forside = new MeshBasicMaterial({ map: tekstur });

  const boks = new Mesh(geometri, [...side, forside, forside]);
  const brikke = new Group();
  const ramme = new LineSegments(kanter, strek);
  brikke.add(boks, ramme);
  brikke.scale.set(lerret.width * 10 / lerret.height, 10, 4);

  let farge;
  function velg(valgt, dempet) {
    const ny = valgt ? blå : dempet ? "#f3ebd5" : gul;
    if (ny === farge) return;
    farge = ny;
    flate.fillStyle = farge;
    flate.fillRect(0, 0, lerret.width, lerret.height);
    ramme.material = dempet ? dempetStrek : strek;
    for (let i = 0; i < 4; i++) boks.material[i] = dempet ? dempetSide : side[i];
    flate.fillStyle = dempet ? "#928877" : blekk;
    flate.fillText(navn, lerret.width / 2, lerret.height / 2 + 1);
    tekstur.needsUpdate = true;
  }

  return { brikke, velg, frigi: () => { tekstur.dispose(); forside.dispose(); } };
}

class Modellkart3D extends HTMLElement {
  static observedAttributes = ["valgt", "vis-arv", "vis-tema"];

  connectedCallback() {
    if (this.kart || !this.grafdata) return;

    const geometri = new BoxGeometry();
    const kanter = new EdgesGeometry(geometri);
    const strek = new LineBasicMaterial({ color: blekk });
    const skygge = new MeshBasicMaterial({ color: "#c08713" });
    const lys = new MeshBasicMaterial({ color: "#ffe57b" });
    const dempetStrek = new LineBasicMaterial({ color: "#c7beab" });
    const dempetSide = new MeshBasicMaterial({ color: "#e7ddc6" });
    this.brikker = new Map();
    this.piler = new Map();
    this.ressurser = [geometri, kanter, strek, skygge, lys, dempetStrek, dempetSide];

    try {
      const kart = new ForceGraph3D(this, { controlType: "orbit" });
      this.kart = kart;
      const data = structuredClone(this.grafdata);
      this.tema = temaskyer(data.temaer, data.nodes);
      kart.scene().add(this.tema.skyer);
      kart.d3Force("charge").strength(-190);
      kart.d3Force("link").distance(94);
      kart.d3Force("tema", this.tema.samle);

      kart
        .width(this.clientWidth)
        .height(this.clientHeight)
        .backgroundColor("#faf5e8")
        .showNavInfo(false)
        .numDimensions(3)
        .warmupTicks(100)
        .cooldownTicks(0)
        .enableNodeDrag(false)
        .nodeLabel("")
        .nodeThreeObject(node => {
          const etikett = lagBrikke(node.navn, geometri, kanter, strek, dempetStrek, [skygge, skygge, lys, skygge], dempetSide);
          etikett.velg(node.id === this.getAttribute("valgt"), false);
          this.brikker.set(node.id, etikett);
          return etikett.brikke;
        })
        .linkLabel(link => Object.assign(document.createElement("span"), { textContent: link.arv ? "Arv: er en type" : link.navn }))
        .linkThreeObject(kant => {
          const pil = lagPil(kant.arv);
          this.piler.set(kant, pil);
          pil.demp(this.erDempet(kant));
          return pil;
        })
        .linkPositionUpdate((pil, { start, end }, kant) => {
          this.plasserPil(pil, kant, start, end);
          return true;
        })
        .onNodeClick(node => this.velg(this.getAttribute("valgt") === node.id ? "" : node.id))
        .onBackgroundClick(() => this.velg(""))
        .onEngineStop(() => {
          this.tema.tegn(this.brikker);
          requestAnimationFrame(() => kart.zoomToFit(0, 44));
          kart.onEngineStop(() => {});
        })
        .graphData(data);

      this.kamerakontroll = kart.controls();
      this.kamerakontroll.addEventListener("change", this.vendMotKamera);
      this.vendMotKamera();
      this.attributeChangedCallback("vis-arv");
      this.attributeChangedCallback("vis-tema");
      this.størrelse = new ResizeObserver(() => kart.width(this.clientWidth).height(this.clientHeight));
      this.størrelse.observe(this);
    } catch {
      this.disconnectedCallback();
      this.textContent = "3D-visningen trenger WebGL. Du kan fortsatt velge begrep fra lista og lese relasjonene nedenfor.";
    }
  }

  plasserPil(pil, kant, start, slutt) {
    const kilde = this.brikker.get(id(kant.source))?.brikke;
    const mål = this.brikker.get(id(kant.target))?.brikke;
    if (!kilde || !mål) return;
    pil.plasser(new Vector3(start.x, start.y, start.z), new Vector3(slutt.x, slutt.y, slutt.z),
      kilde.scale, mål.scale, this.kart.camera().quaternion);
  }

  vendMotKamera = () => {
    const vinkel = this.kart.camera().quaternion;
    for (const { brikke } of this.brikker.values()) brikke.quaternion.copy(vinkel);
    const visArv = this.getAttribute("vis-arv") !== "nei";
    for (const [kant, pil] of this.piler) {
      if ((visArv || !kant.arv) && Number.isFinite(kant.source.x) && Number.isFinite(kant.target.x)) {
        this.plasserPil(pil, kant, kant.source, kant.target);
      }
    }
  };

  velg(id) {
    this.dispatchEvent(new CustomEvent("begrep-valgt", { detail: id }));
  }

  erDempet(kant) {
    const valgt = this.getAttribute("valgt");
    return Boolean(valgt && id(kant.source) !== valgt && id(kant.target) !== valgt);
  }

  attributeChangedCallback(navn) {
    if (!this.kart) return;
    if (navn === "vis-tema") {
      this.tema.skyer.visible = this.getAttribute("vis-tema") !== "nei";
      return;
    }

    const visArv = this.getAttribute("vis-arv") !== "nei";
    const vises = kant => visArv || !kant.arv;
    if (navn === "vis-arv") this.kart.linkVisibility(vises);

    const valgt = this.getAttribute("valgt");
    const naboer = new Set([valgt]);
    for (const kant of this.kart.graphData().links) {
      if (vises(kant) && !this.erDempet(kant)) {
        naboer.add(id(kant.source));
        naboer.add(id(kant.target));
      }
      this.piler.get(kant)?.demp(this.erDempet(kant));
    }
    for (const [iri, etikett] of this.brikker) etikett.velg(valgt === iri, Boolean(valgt && !naboer.has(iri)));
  }

  disconnectedCallback() {
    this.størrelse?.disconnect();
    this.kamerakontroll?.removeEventListener("change", this.vendMotKamera);
    this.tema?.skyer.removeFromParent();
    this.tema?.frigi();
    this.kart?._destructor();
    for (const etikett of this.brikker?.values() ?? []) etikett.frigi();
    for (const ressurs of this.ressurser ?? []) ressurs.dispose();
    this.brikker?.clear();
    this.kart = null;
  }
}

customElements.define("modellkart-3d", Modellkart3D);
