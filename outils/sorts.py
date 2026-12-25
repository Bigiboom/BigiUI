# Usage : python -B outils/sorts.py <game.db>. Écrit addon/BIGILUA/Sorts.lua : sorts enseignés par les maîtres de classe, avec leur niveau.
# Le client ne liste pas les sorts à venir : cette table les remplace. Source : tables du client (wago.tools), rangées à côté de la base.
import sys, csv, re, sqlite3, pathlib, collections
base = pathlib.Path(sys.argv[1]).resolve()
W = base.parent / "raw/wago"
def lignes(n): return csv.DictReader(open(W / (n + ".csv"), encoding="utf-8-sig", newline=""))
c = sqlite3.connect("file:%s?mode=ro" % base.as_posix(), uri=True)
CLASSES = {"Guerrier": "WARRIOR", "Paladin": "PALADIN", "Chasseur": "HUNTER", "Voleur": "ROGUE", "Prêtre": "PRIEST", "Chaman": "SHAMAN", "Mage": "MAGE", "Démoniste": "WARLOCK", "Druide": "DRUID"}
livres = {int(r["SpellID"]) for r in lignes("ItemEffect") if r["TriggerType"] == "6"} # appris d'un objet : jamais chez le maître
talents = {int(r["SpellRank_%d" % k]) for r in lignes("Talent") for k in range(9) if r["SpellRank_%d" % k] not in ("", "0")}
race = {}
for r in lignes("SkillLineAbility"): race.setdefault(int(r["Spell"]), (r["RaceMasks_0"], r["RaceMasks_1"]))
HORDE, ALLIANCE = race[11417], race[11416] # portails d'Orgrimmar et de Hurlevent : un masque par camp
def camp(i): m = race.get(i, ("0", "0")); return "" if m == ("0", "0") else "h" if m == HORDE else "a" if m == ALLIANCE else None
sorts, ecartes = collections.defaultdict(list), []
for i, nom, rang, niv, cl, cout, recharge in c.execute("select id, name, rank, level, classes, cost, cooldown from spell_info where trainer = 1 and classes is not null and id <> 24530 and coalesce(tree, '') <> 'Dressage des bêtes' and coalesce(tree, '') not like 'Familier%'"):
    if not cout and not recharge and not rang and not (re.match("(Aura|Aspect) d", nom) and "amélior" not in nom) or "amélior" in nom: ecartes.append(nom); continue # effet déclenché, posture ou passif : rien à acheter
    if cl in CLASSES: sorts[cl].append((i, nom, int((re.search(r"\d+", rang or "") or [0])[0]), rang, niv))
out = ["local _, B = ...", "-- Sorts des maîtres de classe : identifiant, niveau, puis talent à posséder ou camp. Écrit par outils/sorts.py.", "B.SORTS = {"]
for cl, l in sorted(sorts.items()):
    premier = {}
    for i, nom, n, rang, niv in l:
        if i in talents and (nom not in premier or n <= 1): premier[nom] = i
    g = []
    for i, nom, n, rang, niv in sorted(l, key=lambda x: (x[4] or 0, x[0])):
        k = camp(i)
        if not niv or i in livres or i in talents or k is None or rang and not n: continue
        g.append("%d,%d,%s" % (i, niv, premier.get(nom) or k))
    out.append('%s = "%s",' % (CLASSES[cl], " ".join(g))); print(cl, len(l), "->", len(g))
p = pathlib.Path(__file__).resolve().parent.parent / "addon/BIGILUA/Sorts.lua"
p.write_text("\n".join(out + ["}", ""]), encoding="utf-8", newline="\n"); print(p.stat().st_size, "octets ; écartés :", ", ".join(sorted(set(ecartes)))[:1500])
