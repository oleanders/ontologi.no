import {
  Box2, Box3, BufferGeometry, ConeGeometry, CylinderGeometry, Group, Line, LineBasicMaterial,
  LineDashedMaterial, LineLoop, Mesh, MeshBasicMaterial, SphereGeometry, Vector2, Vector3,
} from "three";

const punkt = (x, y) => new Vector3(x, y, 0);
const kameraakse = new Vector3(0, 0, 1);

// Brikkene vender mot kameraet. Projiser både for- og baksiden på
// samme plan som pilen, slik at også kanten på en skråstilt siktlinje får plass.
function brikkePåPlan(sted, størrelse, dybde) {
  const boks = new Box2();
  for (const z of [sted.z - størrelse.z / 2, sted.z + størrelse.z / 2]) {
    const skala = dybde / -z;
    boks.expandByPoint(new Vector2(sted.x - størrelse.x / 2, sted.y - størrelse.y / 2).multiplyScalar(skala));
    boks.expandByPoint(new Vector2(sted.x + størrelse.x / 2, sted.y + størrelse.y / 2).multiplyScalar(skala));
  }
  return boks.expandByScalar(1.2 * dybde / -sted.z);
}

function avstandTilKant(senter, retning, boks) {
  const x = retning.x > 0 ? boks.max.x : boks.min.x;
  const y = retning.y > 0 ? boks.max.y : boks.min.y;
  return Math.min(
    retning.x === 0 ? Infinity : (x - senter.x) / retning.x,
    retning.y === 0 ? Infinity : (y - senter.y) / retning.y,
  );
}

export function lagPil(arv) {
  const pil = new Group();
  pil.raycast = () => pil.visible;
  const materiale = { color: arv ? "#1649b6" : "#191716", transparent: true, depthWrite: false };
  const lengde = arv ? 8 : 4.5;
  const stamme = arv
    ? new Line(new BufferGeometry().setFromPoints([punkt(0, 0), punkt(0, 1)]),
      new LineDashedMaterial({ ...materiale, dashSize: 3.7, gapSize: 2.4 })).computeLineDistances()
    : new Mesh(new CylinderGeometry(0.35, 0.35, 1, 6), new MeshBasicMaterial(materiale));
  const spiss = arv
    ? new LineLoop(new BufferGeometry().setFromPoints([punkt(0, lengde), punkt(-3.8, 0), punkt(3.8, 0)]),
      new LineBasicMaterial(materiale))
    : new Mesh(new ConeGeometry(1.35, lengde, 8).translate(0, lengde / 2, 0), new MeshBasicMaterial(materiale));
  pil.add(stamme, spiss);

  pil.plasser = (start, slutt, kilde, mål, kamera) => {
    const a = kamera.worldToLocal(new Vector3().copy(start));
    const b = kamera.worldToLocal(new Vector3().copy(slutt));
    const dybde = -b.z;
    // Perspektivprojeksjonen er bare definert foran kameraet.
    if (-a.z - kilde.z / 2 <= kamera.near || dybde - mål.z / 2 <= kamera.near) {
      pil.visible = false;
      return;
    }

    // Tegn i målbrikkens dybdeplan. Da beholder den åpne trekanten
    // formen også når koblingen går nesten rett mot kameraet.
    const fra = new Vector2(a.x, a.y).multiplyScalar(dybde / -a.z);
    const til = new Vector2(b.x, b.y);
    const retning = til.clone().sub(fra).normalize();
    const ut = avstandTilKant(fra, retning, brikkePåPlan(a, kilde, dybde));
    const inn = avstandTilKant(til, retning.clone().negate(), brikkePåPlan(b, mål, dybde));
    const friLengde = fra.distanceTo(til) - ut - inn;
    pil.visible = friLengde > 0;
    if (!pil.visible) return;

    fra.addScaledVector(retning, ut);
    pil.position.copy(kamera.localToWorld(new Vector3(fra.x, fra.y, b.z)));
    kamera.getWorldQuaternion(pil.quaternion);
    pil.rotateOnAxis(kameraakse, Math.atan2(-retning.x, retning.y));

    const hode = Math.min(lengde, friLengde * 0.6);
    const strek = friLengde - hode;
    spiss.position.y = strek;
    spiss.scale.setScalar(hode / lengde);
    stamme.scale.y = strek;
    if (arv) {
      stamme.material.scale = strek;
    } else {
      stamme.position.y = strek / 2;
    }
  };

  pil.demp = av => {
    for (const del of pil.children) del.material.opacity = av ? 0.13 : 1;
  };
  return pil;
}

export function temaskyer(temaer, noder, brikker, sideforhold, synsvinkel) {
  const palett = ["#76ac5c", "#d48553", "#9a7ccf", "#50aebc"];
  const tilhørighet = new Map(noder.map(node => [node.id, temaer.filter(tema => tema.medlemmer.includes(node.id))]));
  const synsfeltY = Math.tan(synsvinkel * Math.PI / 360);
  const synsfeltX = synsfeltY * sideforhold;
  const strekk = Math.sqrt(Math.max(0.5, Math.min(sideforhold || 1, 2)));
  for (const [i, tema] of temaer.entries()) {
    const vinkel = Math.PI * 2 * i / temaer.length + Math.PI / 4;
    tema.senter = punkt(104 * strekk * Math.cos(vinkel), 92 / strekk * Math.sin(vinkel));
    tema.noder = noder.filter(node => tilhørighet.get(node.id).length === 1 && tilhørighet.get(node.id)[0] === tema);
  }
  const mål = noder.map(node => {
    const tema = tilhørighet.get(node.id);
    const senter = tema.reduce((sum, t) => sum.add(t.senter), new Vector3()).divideScalar(tema.length || 1);
    return [node, senter];
  });
  const skyer = new Group();
  skyer.renderOrder = -2;
  const kule = new SphereGeometry(1, 32, 18);
  const skyPerTema = temaer.map((tema, i) => {
    const materiale = new MeshBasicMaterial({ color: palett[i % palett.length], transparent: true, opacity: 0.13, depthWrite: false });
    const sky = new Mesh(kule, materiale);
    sky.raycast = () => {};
    skyer.add(sky);
    return { tema, sky };
  });

  function visSkyer(filter) {
    skyer.visible = filter.visTema;
    for (const { tema, sky } of skyPerTema) {
      const boks = new Box3();
      for (const node of tema.noder) {
        const brikke = brikker.get(node.id)?.brikke;
        if (!brikke || !filter.noder.has(node.id)) continue;
        const halv = brikke.scale.clone().multiplyScalar(0.5);
        const sted = new Vector3(node.x, node.y, node.z);
        boks.expandByPoint(sted.clone().sub(halv));
        boks.expandByPoint(sted.add(halv));
      }
      sky.visible = !filter.skjulteTemaer.has(tema.id) && !boks.isEmpty();
      if (sky.visible) {
        boks.getCenter(sky.position);
        boks.getSize(sky.scale).multiplyScalar(0.66).add(new Vector3(9, 9, 9));
      }
    }
  }

  function samle(alpha) {
    // Hold av plass til de målte navnebrikkene i startutsnittet.
    for (let i = 0; i < noder.length; i++) {
      const a = noder[i];
      for (let j = i + 1; j < noder.length; j++) {
        const b = noder[j];
        const dx = (b.x + b.vx) - (a.x + a.vx);
        const dy = (b.y + b.vy) - (a.y + a.vy);
        const bredde = (brikker.get(a.id).brikke.scale.x + brikker.get(b.id).brikke.scale.x) / 2;
        // En nær brikke kan dekke en fjern selv med god avstand i XY.
        // Ytterst i synsfeltet forskyver perspektivet dem mest.
        const dybdeforskjell = Math.abs(a.z - b.z);
        const trangtX = bredde + 8 + dybdeforskjell * synsfeltX - Math.abs(dx);
        const trangtY = 16 + dybdeforskjell * synsfeltY - Math.abs(dy);
        if (trangtX <= 0 || trangtY <= 0) continue;
        if (trangtX < trangtY) {
          const skyv = (dx < 0 ? -1 : 1) * trangtX * 0.5;
          a.vx -= skyv;
          b.vx += skyv;
        } else {
          const skyv = (dy < 0 ? -1 : 1) * trangtY * 0.5;
          a.vy -= skyv;
          b.vy += skyv;
        }
      }
    }
    for (const [node, senter] of mål) {
      node.vx += (senter.x - node.x) * 0.25 * alpha;
      node.vy += (senter.y - node.y) * 0.25 * alpha;
      node.vz -= node.z * 0.32 * alpha;
    }
  }
  function frigi() {
    kule.dispose();
    for (const { sky } of skyPerTema) sky.material.dispose();
  }
  return { skyer, samle, visSkyer, frigi };
}
