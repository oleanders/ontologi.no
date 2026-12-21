import { expect, test } from "bun:test";
import { Box2, PerspectiveCamera, Vector2, Vector3 } from "three";
import { lagPil } from "./modellkart-former.js";

const brikkestørrelse = new Vector3(38, 10, 4);

function skjermboks(senter, kamera) {
  const boks = new Box2();
  for (const x of [-0.5, 0.5]) {
    for (const y of [-0.5, 0.5]) {
      for (const z of [-0.5, 0.5]) {
        const hjørne = new Vector3(x, y, z).multiply(brikkestørrelse)
          .applyQuaternion(kamera.quaternion).add(senter).project(kamera);
        boks.expandByPoint(new Vector2(hjørne.x, hjørne.y));
      }
    }
  }
  return boks;
}

test("arvepilen går fra kant til kant og trekanten er lesbar etter rotasjon", () => {
  const kamera = new PerspectiveCamera(55, 1.5, 0.1, 1000);
  const fra = new Vector3(-50, -2, 25);
  const til = new Vector3(45, 8, -20);
  const pil = lagPil(true);
  const spiss = pil.children[1];

  for (const kamerasted of [new Vector3(0, 0, 130), new Vector3(90, 35, 105)]) {
    kamera.position.copy(kamerasted);
    kamera.lookAt(0, 0, 0);
    pil.plasser(fra, til, brikkestørrelse, brikkestørrelse, kamera);
    expect(pil.visible).toBe(true);

    const start = pil.getWorldPosition(new Vector3()).project(kamera);
    const [tupp, venstre, høyre] = [0, 1, 2].map(i =>
      spiss.localToWorld(new Vector3().fromBufferAttribute(spiss.geometry.attributes.position, i)).project(kamera));
    expect(start.x).toBeGreaterThan(skjermboks(fra, kamera).max.x);
    expect(tupp.x).toBeLessThan(skjermboks(til, kamera).min.x);
    expect(start.x).toBeLessThan(tupp.x);
    expect(Math.abs(tupp.z - venstre.z)).toBeLessThan(1e-6);
    expect(Math.abs(tupp.z - høyre.z)).toBeLessThan(1e-6);
    expect(venstre.distanceTo(høyre)).toBeGreaterThan(0.025);
  }
});

test("pilen forsvinner ved overlapp eller bak kameraet og kommer tilbake når det er plass", () => {
  const kamera = new PerspectiveCamera(55, 1, 0.1, 1000);
  const pil = lagPil(false);
  const fra = new Vector3(0, 0, -60);
  for (const [til, synlig] of [
    [new Vector3(80, 0, -100), true],
    [new Vector3(1, 1, -100), false],
    [new Vector3(0, 0, 10), false],
    [new Vector3(0, 70, -100), true],
  ]) {
    pil.plasser(fra, til, brikkestørrelse, brikkestørrelse, kamera);
    expect(pil.visible).toBe(synlig);
  }
});
