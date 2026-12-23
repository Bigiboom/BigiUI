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
