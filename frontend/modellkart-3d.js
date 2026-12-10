import ForceGraph3D from "3d-force-graph";
import { BoxGeometry, EdgesGeometry, Group, LineBasicMaterial, LineSegments, Mesh, MeshLambertMaterial } from "three";
import SpriteText from "three-spritetext";

class Modellkart3D extends HTMLElement {
  static observedAttributes = ["valgt"];

  connectedCallback() {
    if (this.kart) return;
    if (!this.grafdata) return;

    const geometri = new BoxGeometry(11, 11, 11);
    const kanter = new EdgesGeometry(geometri);
    const blekk = new LineBasicMaterial({ color: 0x191716 });
    const gul = new MeshLambertMaterial({ color: 0xffcf24 });
    const blå = new MeshLambertMaterial({ color: 0x69a2ff });
    this.brikker = new Map();
    this.ressurser = [geometri, kanter, blekk, gul, blå];

    try {
      this.kart = new ForceGraph3D(this, { controlType: "orbit" });
      const kart = this.kart;
      const data = structuredClone(this.grafdata);
      kart.d3Force("charge").strength(-175);
      kart.d3Force("link").distance(71);
      kart.d3Force("sentrum", alpha => {
        for (const node of data.nodes) {
          node.vx -= node.x * 0.10 * alpha;
          node.vy -= node.y * 0.10 * alpha;
          node.vz -= node.z * 0.27 * alpha;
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
          const brikke = new Group();
          const boks = new Mesh(geometri, gul);
          const etikett = new SpriteText(node.navn, 6.2, "#191716");
          etikett.fontFace = "Arial";
          etikett.fontWeight = "bold";
          etikett.backgroundColor = "#ffcf24";
          etikett.borderColor = "#191716";
          etikett.borderWidth = 0.3;
          etikett.padding = 0.9;
          etikett.position.y = 11;
          brikke.add(boks, new LineSegments(kanter, blekk), etikett);
          this.brikker.set(node.id, { boks, etikett });
          return brikke;
        })
        .linkLabel(link => Object.assign(document.createElement("span"), { textContent: link.navn }))
        .linkColor(link => link.navn === "er en type" ? "#1649b6" : "#191716")
        .linkWidth(0.65)
        .linkOpacity(0.78)
        .linkDirectionalArrowLength(4)
        .linkDirectionalArrowRelPos(0.8)
        .onNodeClick(node => this.dispatchEvent(new CustomEvent("begrep-valgt", { detail: node.id })))
        .onEngineStop(() => {
          requestAnimationFrame(() => kart.zoomToFit(0, 40));
          kart.onEngineStop(() => {});
        })
        .graphData(data);

      this.gul = gul;
      this.blå = blå;
      this.attributeChangedCallback();
      this.størrelse = new ResizeObserver(() => kart.width(this.clientWidth).height(this.clientHeight));
      this.størrelse.observe(this);
    } catch {
      this.kart?._destructor();
      this.kart = null;
      this.textContent = "3D-visningen trenger WebGL. Du kan fortsatt velge begrep fra lista og lese relasjonene nedenfor.";
    }
  }

  attributeChangedCallback() {
    if (!this.kart || !this.blå) return;
    const valgt = this.getAttribute("valgt");
    for (const [id, { boks, etikett }] of this.brikker) {
      boks.material = valgt === id ? this.blå : this.gul;
      const farge = valgt === id ? "#dce8ff" : "#ffcf24";
      if (etikett.backgroundColor !== farge) etikett.backgroundColor = farge;
    }
  }

  disconnectedCallback() {
    this.størrelse?.disconnect();
    this.kart?._destructor();
    for (const { etikett } of this.brikker?.values() ?? []) {
      etikett.material.map.dispose();
      etikett.material.dispose();
    }
    for (const ressurs of this.ressurser ?? []) ressurs.dispose();
    this.brikker?.clear();
    this.kart = null;
  }
}

customElements.define("modellkart-3d", Modellkart3D);
