# Usage : python -B tests/globales.py <dossier Interface/AddOns du code Blizzard>. Liste les fonctions globales appelées par l'addon que le jeu n'utilise nulle part.
import re, sys, pathlib
P = pathlib.Path(__file__).resolve().parents[1]
jeu = set()
for f in pathlib.Path(sys.argv[1]).rglob("*.lua"): jeu |= set(re.findall(r"\w+", f.read_text(encoding="utf-8", errors="replace")))
for f in sorted((P / "addon/BIGILUA").glob("*.lua")):
    s = re.sub(r'\[\[.*?\]\]|"[^"\n]*"', '""', re.sub(r"--[^\n]*", "", f.read_text(encoding="utf-8")), flags=re.S)
    mots = set(re.findall(r"(?<![\w.:])([A-Z]\w+)\s*[(.\[]", s)) | set(re.findall(r"(?<![\w.:])(\w+)\(", s)); loc = set(re.findall(r"local function (\w+)", s)) | {x for l in re.findall(r"local ([\w, ]+)", s) for x in re.split(r"\W+", l)} | {x for l in re.findall(r"function[ \w.:]*\(([\w, ]*)\)", s) for x in re.split(r"\W+", l)}
    print(f.name, sorted(m for m in mots - loc - jeu if not m.startswith("BIGILUA")))
