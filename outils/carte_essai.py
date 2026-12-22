# Engendre tests/simule_carte.lua depuis les tables wago de BigiTools : python outils/carte_essai.py <dossier wago>
import csv, pathlib, sys
W = pathlib.Path(sys.argv[1]); rd = lambda n: list(csv.DictReader(open(W / (n + ".csv"), encoding="utf-8")))
nom = {int(r["ID"]): r for r in rd("UiMap")}; art = {}; tuiles = {}
for r in rd("UiMapXMapArt"):
    if r["PhaseID"] == "0": art.setdefault(int(r["UiMapID"]), int(r["UiMapArtID"]))
for r in rd("UiMapArtTile"):
    if r["LayerIndex"] == "0": tuiles.setdefault(int(r["UiMapArtID"]), []).append((int(r["RowIndex"]), int(r["ColIndex"]), int(r["FileDataID"])))
A = [r for r in rd("UiMapAssignment")]
reg = lambda z: next(((int(r["MapID"]), *(float(r["Region_%d" % i]) for i in (3, 4, 0, 1)), *(float(r[k]) for k in ("UiMin_0", "UiMin_1", "UiMax_0", "UiMax_1"))) for r in A if int(r["UiMapID"]) == z), None)
mondes = {}
for r in A:
    if int(r["UiMapID"]) == 947 and r["AreaID"] == "0": mondes[int(r["MapID"])] = [float(r["Region_%d" % i]) for i in (3, 4, 0, 1)] + [float(r[k]) for k in ("UiMin_0", "UiMin_1", "UiMax_0", "UiMax_1")]
o = ["-- Engendré par outils/carte_essai.py : cartes du client (nom, parent, sorte, dessin, place, images).", "CARTES = {"]
for z in [947, 1414, 1415] + list(range(1411, 1414)) + list(range(1416, 1460)) + [2482, 2521, 2548, 2652]:
    if z not in nom or z not in art: continue
    r = reg(z); m = mondes.get(r[0]) if r else None; rect = "nil"
    if m and z != 947:
        N0, O0, N1, O1, u0, v0, u1, v1 = m; fu = lambda w: u0 + (O0 - w) / (O0 - O1) * (u1 - u0); fv = lambda n: v0 + (N0 - n) / (N0 - N1) * (v1 - v0)
        rect = "{%.6f,%.6f,%.6f,%.6f}" % (fu(r[2]), fu(r[4]), fv(r[1]), fv(r[3]))
    o.append('  [%d] = { "%s", %s, %s, %d, %s, %s, { %s } },' % (z, nom[z]["Name_lang"], nom[z]["ParentUiMapID"], nom[z]["Type"], art[z], rect, "{%d,%.2f,%.2f,%.2f,%.2f}" % r[:5] if r else "nil", ",".join(str(f) for _, _, f in sorted(tuiles.get(art[z], [])))))
o.append("}")
(pathlib.Path(__file__).resolve().parents[1] / "tests/simule_carte.lua").write_text("\n".join(o) + open(pathlib.Path(__file__).resolve().parents[1] / "outils/carte_essai.lua", encoding="utf-8").read(), encoding="utf-8", newline="\n")
