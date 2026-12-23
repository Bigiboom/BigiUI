"""Alegreya et Alegreya Sans dessinent par défaut des chiffres qui montent et descendent. Les chiffres alignés, fournis par la même police, passent par défaut : une barre de vie se lit mieux."""
import pathlib
from fontTools.ttLib import TTFont

DOSSIER = pathlib.Path(__file__).resolve().parents[1] / "addon/BIGILUA/Fonts"
for p in sorted(DOSSIER.glob("Alegreya*.ttf")):
    f = TTFont(p); g = f["GSUB"].table; m = {}
    for i in {i for x in g.FeatureList.FeatureRecord if x.FeatureTag == "lnum" for i in x.Feature.LookupListIndex}:
        for s in g.LookupList.Lookup[i].SubTable: m.update(getattr(getattr(s, "ExtSubTable", s), "mapping", {}))
    n = 0
    for t in f["cmap"].tables:
        for c in range(ord("0"), ord("9") + 1):
            if t.cmap.get(c) in m: t.cmap[c] = m[t.cmap[c]]; n += 1
    if n: f.save(p)
    print(p.name, n, f.getBestCmap()[ord("5")])

# Même largeur pour les dix chiffres : un nombre qui défile ne tremble pas.
for p in sorted(DOSSIER.glob("Alegreya*.ttf")):
    f = TTFont(p); c = f.getBestCmap(); noms = [c[k] for k in range(ord("0"), ord("9") + 1)]; m = f["hmtx"]; large = max(m[n][0] for n in noms)
    if all(m[n][0] == large for n in noms): continue
    for n in noms:
        g = f["glyf"][n]; d = (large - m[n][0]) // 2
        if g.isComposite():
            for x in g.components: x.x += d
        else: g.coordinates.translate((d, 0))
        g.recalcBounds(f["glyf"]); m[n] = (large, m[n][1] + d)
    f.save(p); print(p.name, "chiffres de même largeur", large)
