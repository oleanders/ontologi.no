import { Writer } from "n3";

export function skrivTurtle(tripler, prefikser) {
  return new Promise((resolve, reject) => {
    const skriver = new Writer({ prefixes: prefikser });
    skriver.addQuads(tripler);
    skriver.end((feil, turtle) => feil ? reject(feil) : resolve(turtle));
  });
}
