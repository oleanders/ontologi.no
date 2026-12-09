import { createRequire } from "node:module";
import { join } from "node:path";

const rot = join(import.meta.dir, "..");
const ut = join(rot, "elm-stuff", "formatprove.js");
const bygg = Bun.spawnSync([process.execPath, "run", "elm", "make", "teststotte/Formatprove.elm", "--optimize", "--output", ut], { cwd: rot });
if (bygg.exitCode !== 0) throw new Error(bygg.stderr.toString() || bygg.stdout.toString());
const { Elm } = createRequire(import.meta.url)(ut);

export function provFormater(flags) {
  const app = Elm.Formatprove.init({ flags: { iri: "", turtle: "", utsagn: [], sider: [], eksempler: [], sparql: [], ...flags } });
  return new Promise(resolve => app.ports.ferdig.subscribe(resolve));
}
