import {
  Box3, BufferGeometry, ConeGeometry, CylinderGeometry, Group, Line, LineBasicMaterial,
  LineDashedMaterial, LineLoop, Mesh, MeshBasicMaterial, SphereGeometry, Vector3,
} from "three";

const opp = new Vector3(0, 1, 0);
const punkt = (x, y) => new Vector3(x, y, 0);

export function lagPil(arv) {
  const pil = new Group();
  const color = arv ? "#1649b6" : "#191716";
  const lengde = arv ? 8 : 4.5;
  const stamme = arv
    ? new Line(new BufferGeometry().setFromPoints([punkt(0, 0), punkt(0, 1)]),
      new LineDashedMaterial({ color, dashSize: 3.7, gapSize: 2.4 }))
    : new Mesh(new CylinderGeometry(0.35, 0.35, 1, 6), new MeshBasicMaterial({ color }));
  const spiss = arv
    ? new LineLoop(new BufferGeometry().setFromPoints([punkt(0, lengde), punkt(-3.8, 0), punkt(3.8, 0)]),
      new LineBasicMaterial({ color }))
    : new Mesh(new ConeGeometry(1.35, lengde, 8).translate(0, lengde / 2, 0), new MeshBasicMaterial({ color }));
  pil.add(stamme, spiss);

  function tilKant(retning, boks) {
    return Math.min(boks.x / Math.abs(retning.x), boks.y / Math.abs(retning.y), boks.z / Math.abs(retning.z)) / 2;
  }

  pil.plasser = (start, slutt, kilde, mål, kameravinkel) => {
    const retning = slutt.clone().sub(start);
    const avstand = retning.length();
    if (avstand === 0) {
      pil.visible = false;
      return;
    }
    retning.normalize();
    const lokalRetning = retning.clone().applyQuaternion(kameravinkel.clone().invert());
    const fra = tilKant(lokalRetning, kilde);
    const til = tilKant(lokalRetning, mål);
    const strek = avstand - fra - til - lengde;
    pil.visible = strek > 0;
    if (!pil.visible) return;
    pil.position.copy(start).addScaledVector(retning, fra);
    pil.quaternion.setFromUnitVectors(opp, retning);
    spiss.position.y = strek;
    if (arv) {
      stamme.geometry.setFromPoints([punkt(0, 0), punkt(0, strek)]);
      stamme.geometry.computeBoundingSphere();
      stamme.computeLineDistances();
    } else {
      stamme.scale.y = strek;
      stamme.position.y = strek / 2;
    }
  };

  pil.demp = av => {
    for (const del of pil.children) {
      del.material.transparent = av;
      del.material.depthWrite = !av;
      del.material.opacity = av ? 0.13 : 1;
    }
  };
  return pil;
}

export function temaskyer(temaer, noder) {
  const palett = ["#76ac5c", "#d48553", "#9a7ccf", "#50aebc"];
  const tilhørighet = new Map(noder.map(node => [node.id, temaer.filter(tema => tema.medlemmer.includes(node.id))]));
  for (const [i, tema] of temaer.entries()) {
    const vinkel = Math.PI * 2 * i / temaer.length + Math.PI / 4;
    tema.senter = punkt(104 * Math.cos(vinkel), 92 * Math.sin(vinkel));
    tema.noder = noder.filter(node => tilhørighet.get(node.id).length === 1 && tilhørighet.get(node.id)[0] === tema);
  }
  const mål = noder.map(node => {
    const tema = tilhørighet.get(node.id);
    const senter = tema.reduce((sum, t) => sum.add(t.senter), new Vector3()).divideScalar(tema.length || 1);
    return [node, senter];
  });
  const skyer = new Group();
  const kule = new SphereGeometry(1, 32, 18);
  const materialer = [];
  function tegn(brikker) {
    for (const [i, tema] of temaer.entries()) {
      if (!tema.noder.length) continue;
      const boks = new Box3();
      for (const node of tema.noder) {
        const halv = brikker.get(node.id).brikke.scale.clone().multiplyScalar(0.5);
        const sted = new Vector3(node.x, node.y, node.z);
        boks.expandByPoint(sted.clone().sub(halv));
        boks.expandByPoint(sted.add(halv));
      }
      const materiale = new MeshBasicMaterial({ color: palett[i % 4], transparent: true, opacity: 0.13, depthWrite: false });
      materialer.push(materiale);
      const sky = new Mesh(kule, materiale);
      sky.raycast = () => {};
      sky.userData.temaId = tema.id;
      boks.getCenter(sky.position);
      boks.getSize(sky.scale).multiplyScalar(0.66).add(new Vector3(9, 9, 9));
      skyer.add(sky);
    }
  }
  function samle(alpha) {
    // Keep labels apart in the default view without packing away the Z axis.
    for (let i = 0; i < noder.length; i++) {
      const a = noder[i];
      for (let j = i + 1; j < noder.length; j++) {
        const b = noder[j];
        const dx = b.x - a.x;
        const dy = b.y - a.y;
        const trangtX = (a.navn.length + b.navn.length) * 1.75 + 9 - Math.abs(dx);
        const trangtY = 18 - Math.abs(dy);
        if (trangtX <= 0 || trangtY <= 0) continue;
        if (trangtX < trangtY) {
          const skyv = (dx < 0 ? -1 : 1) * trangtX * alpha * 0.7;
          a.vx -= skyv;
          b.vx += skyv;
        } else {
          const skyv = (dy < 0 ? -1 : 1) * trangtY * alpha * 0.7;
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
  return { skyer, samle, tegn, frigi: () => { kule.dispose(); materialer.forEach(m => m.dispose()); } };
}
