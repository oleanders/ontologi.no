import ForceGraph3D from "3d-force-graph";
import { BoxGeometry, CanvasTexture, EdgesGeometry, Group, LineBasicMaterial, LineSegments, Mesh, MeshBasicMaterial, SRGBColorSpace } from "three";

const blekk = "#191716";
const gul = "#ffcf24";
const blå = "#dce8ff";
const kantfarge = kant => kant.arv ? "#1649b6" : blekk;

function lagBrikke(navn, geometri, kanter, strek, side) {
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
  brikke.add(boks, new LineSegments(kanter, strek));
  brikke.scale.set(lerret.width * 10 / lerret.height, 10, 4);

  let farge;
  function velg(valgt) {
    const ny = valgt ? blå : gul;
    if (ny === farge) return;
    farge = ny;
    flate.fillStyle = farge;
    flate.fillRect(0, 0, lerret.width, lerret.height);
    flate.fillStyle = blekk;
    flate.fillText(navn, lerret.width / 2, lerret.height / 2 + 1);
    tekstur.needsUpdate = true;
  }

  return { brikke, velg, frigi: () => { tekstur.dispose(); forside.dispose(); } };
}

class Modellkart3D extends HTMLElement {
  static observedAttributes = ["valgt", "vis-arv"];

  connectedCallback() {
    if (this.kart || !this.grafdata) return;

    const geometri = new BoxGeometry();
    const kanter = new EdgesGeometry(geometri);
    const strek = new LineBasicMaterial({ color: blekk });
    const skygge = new MeshBasicMaterial({ color: "#c08713" });
    const lys = new MeshBasicMaterial({ color: "#ffe57b" });
    this.brikker = new Map();
    this.ressurser = [geometri, kanter, strek, skygge, lys];

    try {
      const kart = new ForceGraph3D(this, { controlType: "orbit" });
      this.kart = kart;
      const data = structuredClone(this.grafdata);
      kart.d3Force("charge").strength(-300);
      kart.d3Force("link").distance(94);
      kart.d3Force("sentrum", alpha => {
        for (const node of data.nodes) {
          node.vx -= node.x * 0.10 * alpha;
          node.vy -= node.y * 0.10 * alpha;
          node.vz -= node.z * 0.28 * alpha;
        }
      });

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
          const etikett = lagBrikke(node.navn, geometri, kanter, strek, [skygge, skygge, lys, skygge]);
          etikett.velg(node.id === this.getAttribute("valgt"));
          this.brikker.set(node.id, etikett);
          return etikett.brikke;
        })
        .linkLabel(link => Object.assign(document.createElement("span"), { textContent: link.arv ? "Arv: er en type" : link.navn }))
        .linkColor(kantfarge)
        .linkWidth(link => link.arv ? 1.2 : 0.55)
        .linkOpacity(1)
        .linkDirectionalArrowLength(link => link.arv ? 5 : 3.5)
        .linkDirectionalArrowRelPos(0.62)
        .onNodeClick(node => this.dispatchEvent(new CustomEvent("begrep-valgt", { detail: node.id })))
        .onEngineStop(() => {
          requestAnimationFrame(() => kart.zoomToFit(0, 44));
          kart.onEngineStop(() => {});
        })
        .graphData(data);

      this.attributeChangedCallback("vis-arv");
      this.størrelse = new ResizeObserver(() => kart.width(this.clientWidth).height(this.clientHeight));
      this.størrelse.observe(this);
    } catch {
      this.disconnectedCallback();
      this.textContent = "3D-visningen trenger WebGL. Du kan fortsatt velge begrep fra lista og lese relasjonene nedenfor.";
    }
  }

  attributeChangedCallback(navn) {
    if (!this.kart) return;
    if (navn === "vis-arv") {
      const visArv = this.getAttribute("vis-arv") !== "nei";
      this.kart.linkVisibility(link => visArv || !link.arv);
    } else {
      const valgt = this.getAttribute("valgt");
      for (const [id, etikett] of this.brikker) etikett.velg(valgt === id);
    }
  }

  disconnectedCallback() {
    this.størrelse?.disconnect();
    this.kart?._destructor();
    for (const etikett of this.brikker?.values() ?? []) etikett.frigi();
    for (const ressurs of this.ressurser ?? []) ressurs.dispose();
    this.brikker?.clear();
    this.kart = null;
  }
}

customElements.define("modellkart-3d", Modellkart3D);
