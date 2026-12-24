# Dégâts sur la durée des sorts de classe : lit les tables du jeu (CSV de wago.tools) et écrit addon/BIGILUA/DegatsDuree.lua.
# Usage : python outils/degats_duree.py <dossier des CSV>
import csv, os, re, sys

W = sys.argv[1]
SORTIE = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "addon", "BIGILUA", "DegatsDuree.lua")
# Au sol, sur soi, sur le familier, ou une seule frappe très lointaine : rien à annoncer sur la barre de la cible.
ECARTES = {"Captation de vie", "Flammes infernales", "Piège d’immolation", "Faux Jeff 1", "Flamme vivante", "Marque de mort", "Plaie funeste"}
FINISSEURS = {"Déchirure", "Rupture"}
CANAUX = {"Drain de vie", "Siphon d'âme", "Siphon d’âme", "Fouet mental", "Eclats stellaires", "Calvaire"}


def lit(nom):
    with open(os.path.join(W, nom), encoding="utf-8", newline="") as f:
        yield from csv.DictReader(f)


classe = {r["Spell"] for r in lit("SkillLineAbility.csv") if int(r["ClassMask"]) > 0}
duree = {r["ID"]: int(r["Duration"]) / 1000 for r in lit("SpellDuration.csv")}
divers = {r["SpellID"]: r for r in lit("SpellMisc.csv") if r["SpellID"] in classe}
noms = {r["ID"]: r["Name_lang"] for r in lit("SpellName.csv") if r["ID"] in classe}
textes = {r["ID"]: r["Description_lang"] for r in lit("Spell.csv") if r["ID"] in classe}
JETON = re.compile(r"\$\{[^}]*\}|\$\d*[a-zA-Z]\d?|\d+")


def rangs(texte, effet):
    """Rang, parmi les nombres affichés, du montant et de la durée. « p » : le montant vaut pour un seul coup."""
    t = re.sub(r"\$l[^;]*;", "points", texte)
    # « de 34 à 36 » compte pour un seul nombre, comme dans l'addon.
    t = re.sub(r"(\$\{[^}]*\}) à \$\{[^}]*\}", r"\1", t)
    jetons = [m.group(0) for m in JETON.finditer(t)]
    n = effet + 1
    d = jetons.index("$d") + 1 if "$d" in jetons else 0
    if f"$o{n}" in jetons:
        return jetons.index(f"$o{n}") + 1, d, False
    if f"$s{n}" in jetons and (f"$t{n}" in jetons or "$t" in jetons or "toutes les secondes" in t):
        return jetons.index(f"$s{n}") + 1, d, True
    par_coup = re.search(r"\$\{[^}]*\}\s*points de dégâts toutes les", t)
    if par_coup:
        return len(JETON.findall(t[: par_coup.start()])) + 1, d, True
    if d > 1:
        return d - 1, d, False
    return 0, d, False


lignes = {}
for e in lit("SpellEffect.csv"):
    s = e["SpellID"]
    if s not in classe or e["EffectAura"] not in ("3", "53", "89") or noms.get(s) in ECARTES or s in lignes:
        continue
    pas, total = int(e["EffectAuraPeriod"]) / 1000, duree.get(divers[s]["DurationIndex"], 0)
    if pas <= 0 or total < pas:
        continue
    texte, nom = textes[s], noms[s]
    coups = round(total / pas)
    n, d, un = rangs(texte, int(e["EffectIndex"]))
    # Montant calculé par une formule propre au sort : les dégâts de base de la table n'ont pas de sens seuls.
    formule = texte != "" and f"$o{int(e['EffectIndex']) + 1}" not in texte and not (un and "$AP" not in texte and "$<" not in texte)
    base = 0 if formule else round(float(e["EffectBasePointsF"]) * coups)
    genre = "f" if nom in FINISSEURS else ("c" if nom in CANAUX else "") + ("p" if un else "") + ("m" if "progressifs" in texte else "")
    coef = 0 if formule else round(float(e["EffectBonusCoefficient"]) * coups, 3)
    lignes[s] = (int(s), nom, pas, total, int(divers[s]["SchoolMask"]), base, coef, 0 if genre == "f" else n, 0 if genre == "f" else d, genre)

g = lambda x: f"{x:g}"
par_nom = {}
for l in sorted(lignes.values()):
    par_nom.setdefault(l[1], []).append(l)
with open(SORTIE, "w", encoding="utf-8", newline="\n") as f:
    f.write("local _, B = ...\n-- Écrit par outils/degats_duree.py d'après les tables du jeu. Ne pas modifier à la main.\n")
    f.write("-- Sort = { intervalle, durée, école, dégâts de base, part de la puissance des sorts, rang du montant dans la description, rang de la durée, genre }\n")
    f.write("-- Genres : c canalisé, f finisseur, m montant progressif, p montant d'un seul coup.\nB.DUREES = {\n")
    for nom, l in par_nom.items():
        f.write(f"  -- {nom}\n")
        for i in range(0, len(l), 4):
            f.write("  " + " ".join(f"[{x[0]}] = {{ {', '.join(map(g, x[2:9]))}, \"{x[9]}\" }}," for x in l[i:i + 4]) + "\n")
    f.write("}\n")
print(len(lignes), "sorts,", len(par_nom), "noms")
