# Prépare les données de la carte : python outils/carte.py <dossier OpenMap> <caves.json> <Map.csv> <dossier contenant lupa>
# Source : OpenMap (licence MIT, © OpenMap contributors), tables et contours de zones. Aucune image du jeu n'est copiée :
# seuls ses numéros de fichiers sont repris, le client affiche les siennes.
import csv, json, pathlib, sys
from PIL import Image
sys.path.insert(0, sys.argv[4])
from lupa.lua51 import LuaRuntime
OM, GROTTES, CARTES = map(pathlib.Path, sys.argv[1:4])
A = pathlib.Path(__file__).resolve().parents[1] / "addon/BIGILUA"
rt = LuaRuntime(unpack_returned_tuples=True)
ns = rt.eval("{ Media = { tex = '' } }")
rt.execute("GetLocale = function() return 'frFR' end")
for f in ("Minimap", "Reveal", "Places", "Levels", "DungeonMaps"):
    rt.eval("function(s, n) assert(loadstring(s))('OpenMap', n) end")((OM / "Data/Forever" / (f + ".lua")).read_text(encoding="utf-8"), ns)
def py(t):
    if not hasattr(t, "items"): return t
    k = list(t.keys())
    return [py(t[i]) for i in range(1, len(k) + 1)] if k and all(isinstance(i, int) for i in k) and sorted(k) == list(range(1, len(k) + 1)) else {i: py(v) for i, v in t.items()}
def lua(v):
    if v is None: return "nil"
    if isinstance(v, bool): return "true" if v else "false"
    if isinstance(v, float): return ("%.3f" % v).rstrip("0").rstrip(".")
    if isinstance(v, int): return str(v)
    if isinstance(v, str): return '"%s"' % v.replace('"', '\\"')
    if isinstance(v, dict): return "{" + ",".join(("[%d]=" % k if isinstance(k, int) else '["%s"]=' % k if not k.isidentifier() else k + "=") + lua(x) for k, x in v.items()) + "}"
    return "{" + ",".join(map(lua, v)) + "}"
fr = {int(r["ID"]): r["MapName_lang"] for r in csv.DictReader(open(CARTES, encoding="utf-8"))}
S = ["local _, B = ...", "-- Engendré par outils/carte.py à partir des tables d'OpenMap (licence MIT, voir LICENCES.txt). Ne pas modifier à la main.",
     "-- Numéros de fichiers des images du client et leur place, en mètres du monde. Continents : 0 Royaumes de l'Est, 1 Kalimdor."]
def ecrit(nom, note, v): S.append("-- " + note + "\n" + nom + " = " + lua(v))
ecrit("B.CarteSol", "Vue du ciel : [continent][x * 64 + y] = image, une tuile fait 533,33 m.", {int(c): {k: v for k, v in sorted(t.items()) if not (int(c) == 1 and k // 64 < 3)} for c, t in py(ns.MapMinimap).items() if isinstance(c, int)} # sans l'île cachée des développeurs)
rev = {}
for art, t in ns.MapReveal.items():
    if isinstance(art, int): rev[art] = [[int(x) for x in k.split(":")] + [[int(i) for i in str(v).split(",")]] for k, v in sorted(t.items()) if isinstance(v, str)]
ecrit("B.CartePieces", "Morceaux de zone : [dessin] = { largeur, hauteur, x, y, images }.", {k: v for k, v in sorted(rev.items()) if v})
ecrit("B.CarteNiveaux", "Niveaux des zones.", py(ns.MapLevels))
P = py(ns.MapPlaces); lieux = []
def de(v): return v if isinstance(v, dict) else dict(enumerate(v, 1))
for i in map(de, P["instances"]):
    lieux.append({"c": i.get(1), "x": i[2], "y": i[3], "carte": i.get("map"), "l": [[m[1], fr.get(m[1]) or m[2], m[2], bool(m.get(3)), m.get(4) or 0, m.get(5) or 0] for m in map(de, i[4])]})
for l in lieux:
    for k in [k for k, v in l.items() if v is None]: del l[k]
ecrit("B.CarteLieux", "Entrées de donjons et de raids : { instance, nom, nom anglais, raid, niveau min, niveau max }.", lieux)
ecrit("B.CarteTransports", "Bateaux et zeppelins : { sorte, continent, nord, ouest, continent d'arrivée, nord, ouest, faction }.", [[x[1], x[3], x[4], x[5], x[6], x[7], x[8], x.get("faction") or ""] for x in map(de, P["transports"]) if x[3] in (0, 1) and x[6] in (0, 1)])
# Noms des étages : ceux du client français quand il les connaît, traduits sinon.
ETAGES = json.loads((pathlib.Path(__file__).with_name("etages.json")).read_text(encoding="utf-8"))
D = {}
for k, t in ns.MapDungeonMaps.items(): D[k] = [dict(t=py(e["tiles"]), **({"n": ETAGES.get(e["name"], e["name"])} if e["name"] else {})) for e in t.values()]
ecrit("B.CarteDonjons", "Étages des donjons : 12 images chacun.", D)
G = json.loads(GROTTES.read_text(encoding="utf-8")); T = 533.33333
# rect : tuiles de terrain, x vers l'est, y vers le sud. En mètres : nord = (32 - y) * T, ouest = (32 - x) * T.
ecrit("B.CarteGrottes", "Grottes : continent, nord max, ouest max, nord min, ouest min, nom, nom anglais, images.",
      [[g["cont"], round((32 - g["rect"][1]) * T, 1), round((32 - g["rect"][0]) * T, 1), round((32 - g["rect"][3]) * T, 1), round((32 - g["rect"][2]) * T, 1), g.get("nameFr") or g["name"], g["name"], g["tiles"]] for g in G["caves"]])
ecrit("B.CarteMini", "Autres souterrains, dessinés comme sur la minicarte : { continent, nord min, ouest min, nord max, ouest max, { image, nord, ouest, côté, rotation, u, v… } }.",
      [[g["cont"]] + g["yards"] + [[x for p in g["pics"] if isinstance(p[0], int) for x in p]] for g in G["mini"]])
(A / "CarteDonnees.lua").write_text("\n".join(S) + "\n", encoding="utf-8", newline="\n")
(A / "Zones").mkdir(exist_ok=True); n = 0
for d, c in (("MapTerritory", 128), ("MapCityMask", 64)):
    for f in sorted((OM / "Media/Textures/Forever" / d).glob("*.tga")):
        a = Image.open(f).convert("RGBA").getchannel("A").resize((c, c), Image.LANCZOS); im = Image.new("RGBA", (c, c), (255, 255, 255, 0)); im.putalpha(a); im.save(A / "Zones" / ("z" + f.name)); n += 1
ecrit_ = sorted(int(f.stem[1:]) for f in (A / "Zones").glob("z[0-9]*.tga"))
with open(A / "CarteDonnees.lua", "a", encoding="utf-8", newline="\n") as f: f.write("-- Zones qui ont un contour dans le dossier Zones.\nB.CarteContours = " + lua({i: True for i in ecrit_}) + "\n")
# Bord fondu pour les continents et les cartes sans contour.
q = [min(1, max(0, min(i, 127 - i) / 20)) for i in range(128)]; q = [x * x * (3 - 2 * x) for x in q]
m = Image.new("L", (128, 128)); m.putdata([round(255 * a * b) for a in q for b in q]); im = Image.new("RGBA", (128, 128), (255, 255, 255, 0)); im.putalpha(m); im.save(A / "Zones" / "zbord.tga")
print((A / "CarteDonnees.lua").stat().st_size // 1024, "Ko,", n, "contours,", len(lieux), "entrées,", len(G["caves"]) + len(G["mini"]), "grottes")
