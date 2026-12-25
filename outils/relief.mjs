// Hauteurs exactes du terrain, pour poser la ligne au sol. Un addon chargé à la demande par continent.
// Source : terrain du jeu déjà lu par BigiTools (129 × 129 hauteurs par bloc de 533,33 m, gardées dans data\pathing).
// Usage : node outils/relief.mjs <dossier BigiTools>
// Un bloc = hauteurs au quart de mètre, écart avec la prévision des trois voisins, octets de poids faible puis fort, zlib.
import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import { fileURLToPath } from "node:url";

const L = 129, SOURCE = path.join(process.argv[2], "data", "pathing");
const SORTIE = path.join(path.dirname(fileURLToPath(import.meta.url)), "..", "addon");
const CARTES = { 0: ["BIGILUA_Relief_EK", "Royaumes de l'Est"], 1: ["BIGILUA_Relief_Kalimdor", "Kalimdor"], 2991: ["BIGILUA_Relief_Zephras", "île de Zéphras"] };

function chaine(b) {
  let s = '"';
  for (const c of b) s += c === 0 || c === 10 || c === 13 || c === 34 || c === 92 ? "\\" + String(c).padStart(3, "0") : String.fromCharCode(c);
  return s + '"';
}
for (const [c, [nom, titre]] of Object.entries(CARTES)) {
  const blocs = [];
  for (const f of fs.readdirSync(SOURCE).filter((f) => f.startsWith(`v2_${c}_`)).sort()) {
    const b = fs.readFileSync(path.join(SOURCE, f)), H = new Float32Array(b.buffer.slice(b.byteOffset, b.byteOffset + L * L * 4));
    if (H.every(Number.isNaN)) continue;
    const q = new Int16Array(L * L), d = Buffer.alloc(L * L * 2);
    let vu = H.find((h) => !Number.isNaN(h));
    H.forEach((h, i) => { if (!Number.isNaN(h)) vu = h; q[i] = Math.round(vu * 4); });
    for (let y = 0; y < L; y++) for (let x = 0; x < L; x++) {
      const i = y * L + x, a = x ? q[i - 1] : 0, h = y ? q[i - L] : 0, e = q[i] - (a + h - (x && y ? q[i - L - 1] : 0));
      const z = e < 0 ? -2 * e - 1 : 2 * e;
      d[i] = z & 255; d[L * L + i] = z >> 8;
    }
    blocs.push(`R["${f.slice(4 + c.length, -4)}"]=${chaine(zlib.deflateSync(d, { level: 9 }))}\n`);
  }
  const dossier = path.join(SORTIE, nom), toc = [];
  fs.rmSync(dossier, { recursive: true, force: true }); fs.mkdirSync(dossier, { recursive: true });
  let n = 0, total = 0;
  while (blocs.length) {
    let t = `BIGILUARelief=BIGILUARelief or {} BIGILUARelief[${c}]=BIGILUARelief[${c}] or {} local R=BIGILUARelief[${c}]\n`;
    while (blocs.length && t.length < 2e6) t += blocs.shift();
    toc.push(`Bloc${++n}.lua`); total += t.length;
    fs.writeFileSync(path.join(dossier, `Bloc${n}.lua`), Buffer.from(t, "latin1"));
  }
  fs.writeFileSync(path.join(dossier, nom + ".toc"), `## Interface: 16001\n## Title: BigiUI - relief (${titre})\n## Notes: Hauteurs du terrain pour le feu follet, chargées à l'arrivée sur ce continent.\n## Version: 1.0.0\n## Author: BigiUI\n## LoadOnDemand: 1\n## Dependencies: BIGILUA\n\n${toc.join("\n")}\n`);
  console.log(nom, n, "fichiers", (total / 1e6).toFixed(1), "Mo");
}
