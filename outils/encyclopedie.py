# Usage : python -B outils/encyclopedie.py <game.db de BigiTools>. Écrit addon/BIGILUA_Encyclopedie : objets, créatures, objets du monde, quêtes.
# Une fiche par ligne, champs séparés par « | », lignes groupées par 64 et triées par numéro : le jeu ne découpe que la fiche ouverte.
import sys, csv, json, re, sqlite3, pathlib, unicodedata, collections, datetime
D = pathlib.Path(__file__).resolve().parents[1] / "addon/BIGILUA_Encyclopedie"; D.mkdir(exist_ok=True)
c = sqlite3.connect("file:%s?mode=ro" % pathlib.Path(sys.argv[1]).resolve().as_posix(), uri=True); c.row_factory = sqlite3.Row
ECARTE = re.compile(r"deprecat|p[ée]rim[ée]|\btest\b|unused|^\[|monster ?-|\bOLD\b|placeholder|zzold|\bNYI\b|\bDND\b|\bDNT\b|^<|_|NPC Equip", re.I)
def net(s): return re.sub(r"\s+", " ", str(s or "")).replace("|", "/").strip()
def plie(s):
    s = s.replace("œ", "oe").replace("Œ", "OE").replace("æ", "ae").replace("Æ", "AE").replace("’", "'").replace("\u2019", "'")
    return "".join(x for x in unicodedata.normalize("NFD", s) if not unicodedata.combining(x)).lower()
def lit(s):
    try: return json.loads(s) or {}
    except Exception: return {}
def liste(v, i):
    """Rang i, compté depuis 1, d'une liste ou d'un dictionnaire {« 3 » : …}."""
    if isinstance(v, dict): return v.get(str(i)) or []
    return (v[i - 1] if isinstance(v, list) and len(v) >= i else None) or []
def ids(v, n=60): return ",".join(str(x) for x in list(dict.fromkeys(x for x in v or [] if isinstance(x, int)))[:n])
class Table(dict): pass
items, npcs, choses, quetes = {}, {}, {}, {}
for t, d in (("item", items), ("npc", npcs), ("object", choses), ("quest", quetes)):
    for r in c.execute("select * from %s order by id" % t):
        nom = net(r["name"] or r["name_en"])
        if not nom or ECARTE.search(nom) or ECARTE.search(net(r["name_en"])): continue
        d[r["id"]] = (r, lit(r["data"]), nom)
cartes = {r["area_id"]: r["uimap_id"] for r in c.execute("select area_id, uimap_id from uimap_area")}
zones = {r["id"]: (re.sub(r" \([^)]*\)$", "", net(r["name"])), r["parent_id"]) for r in c.execute("select id, name, parent_id from area")}
def places(sp, zmax=5, pmax=10):
    """Zones, de la plus peuplée à la moins, avec quelques points bien répartis."""
    l = []
    for z, pts in sorted((sp or {}).items(), key=lambda x: -len(x[1])):
        pts = [p for p in pts if isinstance(p, list) and len(p) >= 2 and p[0] >= 0]
        if len(pts) > pmax: # le plus éloigné des points déjà gardés, à chaque tour
            g = [pts[0]]
            while len(g) < pmax: g.append(max(pts, key=lambda p: min((p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2 for q in g)))
            pts = g
        l.append("%s:%s" % (z, ";".join("%g,%g" % (round(p[0], 1), round(p[1], 1)) for p in pts)))
    return "/".join(l[:zmax])
vend, donne, contient, sert, recompense = (collections.defaultdict(list) for _ in range(5))
def qualite(i): return -(items[i][0]["quality"] or 0)
for i, (r, d, _) in items.items():
    for n in d.get("vendors") or []: vend[n].append(i)
    for n in d.get("npcDrops") or []: donne[n].append(i)
    for n in d.get("objectDrops") or []: contient[n].append(i)
for q, (r, d, _) in quetes.items():
    for o in liste(d.get("objectives"), 3):
        for i in (o[0] if isinstance(o[0], list) else [o[0]]): sert[i].append(q)
    for i in d.get("requiredSourceItems") or []: sert[i].append(q)
for i, (r, d, _) in items.items():
    for q in d.get("relatedQuests") or []:
        if q not in sert[i]: sert[i].append(q)
def tri(l): return sorted(dict.fromkeys(i for i in l if i in items), key=lambda i: (qualite(i), i))
ordre = {n: (-(npcs[n][0]["rank"] or 0 in (1, 2, 3)), n) for n in npcs}
def vivants(l): return [n for n in l or [] if n in npcs]
S = {}
S["objet"] = [(i, nom, [r["quality"] if r["quality"] is not None else 1, r["ilvl"] or 0, r["req_level"] or 0, "%s.%s" % (r["class"] if r["class"] is not None else 15, r["subclass"] or 0), r["sell_price"] or 0,
    ids(vivants(d.get("npcDrops"))), ids([x for x in d.get("objectDrops") or [] if x in choses], 30), ids([x for x in d.get("itemDrops") or [] if x in items], 20), ids(vivants(d.get("vendors")), 40),
    ids([q for q in d.get("questRewards") or [] if q in quetes], 20), ids([q for q in sert[i] if q in quetes], 20), d.get("startQuest") if d.get("startQuest") in quetes else ""]) for i, (r, d, nom) in items.items()]
S["creature"] = [(i, nom, [net(r["subname"]), r["min_level"] or 0, r["max_level"] or 0, r["rank"] or 0, d.get("friendlyToFaction") or "", d.get("npcFlags") or 0, places(d.get("spawns")) or (str(r["zone_id"]) + ":" if r["zone_id"] else ""),
    ids(tri(vend[i])), ids(tri(donne[i]), 50), ids([q for q in d.get("questStarts") or [] if q in quetes]), ids([q for q in d.get("questEnds") or [] if q in quetes])]) for i, (r, d, nom) in npcs.items()]
S["chose"] = [(i, nom, [places(d.get("spawns"), 8, 12), ids(tri(contient[i]), 50), ids([q for q in d.get("questStarts") or [] if q in quetes]), ids([q for q in d.get("questEnds") or [] if q in quetes])]) for i, (r, d, nom) in choses.items() if d.get("spawns") or contient[i]]
def bouts(v): return "%s/%s/%s" % (ids(vivants(liste(v, 1)), 6), ids([x for x in liste(v, 2) if x in choses], 6), ids([x for x in liste(v, 3) if x in items], 6))
def cible(l, ou): return ids([x for o in l if o for x in (o[0] if isinstance(o[0], list) else [o[0]]) if x in ou], 12)
def quete(i, r, d, nom):
    o = d.get("objectives"); t = lit(r["objectives_fr"]) or []
    avant = [abs(x) for x in d.get("preQuestSingle") or []]; tous = [abs(x) for x in d.get("preQuestGroup") or []]
    return (i, nom, [r["level"] or 0, r["req_level"] or 0, d.get("zoneOrSort") or 0, (d.get("requiredRaces") or 0) & 0xFFFF, d.get("requiredClasses") or 0, bouts(d.get("startedBy")), bouts(d.get("finishedBy")),
        ids(avant), ids(tous), d.get("nextQuestInChain") or "", ids(d.get("exclusiveTo") or [], 12), cible(liste(o, 1), npcs), cible(liste(o, 2), choses), cible(liste(o, 3), items),
        1 if (d.get("specialFlags") or 0) & 1 else "", 1 if d.get("requiredSkill") or d.get("requiredMinRep") or d.get("requiredSpell") or d.get("requiredSpecialization") else "", net(" ".join(t if isinstance(t, list) else [str(t)]))])
S["quete"] = [quete(i, *x) for i, x in quetes.items()]
# Récompenses de quête, à l'envers des objets.
for i, (r, d, _) in items.items():
    for q in d.get("questRewards") or []: recompense[q].append(i)
S["quete"] = [(i, n, x + [ids(tri(recompense[i]), 12)]) for i, n, x in S["quete"]]
FICHIER = {"objet": "Objets", "creature": "Creatures", "chose": "Choses", "quete": "Quetes"}
total = 0
for k, l in S.items():
    l.sort(); blocs, noms = [], []
    for a in range(0, len(l), 64):
        b = l[a:a + 64]
        blocs.append("{%d,[==[\n\n%s\n]==]}" % (b[0][0], "\n".join("%d|%s|%s" % (i, n, "|".join(str(v) for v in x)) for i, n, x in b)))
    for i, n, x in l: noms.append("%s|%d" % (plie(n), i))
    s = "local _, E = ...\nE.%s = {\n%s\n}\nE.noms_%s = [==[\n\n%s\n]==]\n" % (k, ",\n".join(blocs), k, "\n".join(noms))
    (D / (FICHIER[k] + ".lua")).write_text(s, encoding="utf-8", newline="\n"); total += len(s.encode()); print(k, len(l), round(len(s.encode()) / 1e6, 2), "Mo")
s = "local _, E = ...\n-- Zone du jeu : carte à l'écran, puis nom.\nE.zones = {\n%s\n}\n" % "\n".join('[%d]={%s,"%s"%s},' % (z, cartes.get(z, 0), n.replace('"', '\\"'), ",%d" % p if p else "") for z, (n, p) in sorted(zones.items()) if n and not ECARTE.search(n))
(D / "Zones.lua").write_text(s, encoding="utf-8", newline="\n"); total += len(s.encode())
# Recettes : sort appris, plans qui l'apprennent, rang de métier demandé. Le lien vient des tables du client (wago.tools), à côté de la base.
W = pathlib.Path(sys.argv[1]).resolve().parent / "raw/wago"
def csvs(n): return csv.DictReader(open(W / (n + ".csv"), encoding="utf-8-sig", newline=""))
effet = {r["ID"]: int(r["SpellID"]) for r in csvs("ItemEffect") if r["TriggerType"] == "6"}
plans = collections.defaultdict(list)
for r in csvs("ItemXItemEffect"):
    i = int(r["ItemID"])
    if r["ItemEffectID"] in effet and i in items and items[i][0]["class"] == 9 and lit(items[i][0]["sparse"]).get("reqSkill"): plans[effet[r["ItemEffectID"]]].append(i)
def rang(i): return lit(items[i][0]["sparse"]).get("reqSkillRank") or 0
MAITRES = {171: "alchimi", 164: "forgeron|d'arm(es|ures)$", 333: "enchant", 202: "ing[ée]nieu", 165: "du cuir", 197: "tailleu|coutur", 185: "cuisini", 129: "premiers soins|chirurg|m[ée]decin", 186: "mineu", 182: "herborist", 393: "d[ée]peceu", 356: "p[êe]cheu"}
def enseigne(motif): return [n for n, (r, d, _) in npcs.items() if (r["npc_flags"] or 0) & 80 and d.get("spawns") and re.search(motif, net(r["subname"]), re.I) and net(r["subname"]) != "Maître d'armes"]
s = "local _, E = ...\n-- Sort d'une recette, plans qui l'apprennent, rang demandé.\nE.recettes = [==[\n%s\n]==]\n-- Métier : ceux qui l'enseignent.\nE.maitres = {\n%s\n}\n" % (
    "\n".join("%d|%s|%s" % (k, ids(v, 6), rang(v[0]) or "") for k, v in sorted(plans.items())), "\n".join('[%d]="%s",' % (k, ids(enseigne(m), 80)) for k, m in sorted(MAITRES.items())))
(D / "Recettes.lua").write_text(s, encoding="utf-8", newline="\n"); total += len(s.encode()); print("recettes", len(plans), {k: len(enseigne(m)) for k, m in MAITRES.items()})
meta = dict(c.execute("select k, v from meta").fetchall())
(D / "BIGILUA_Encyclopedie.toc").write_text("""## Interface: 16001
## Title: BigiUI - encyclopédie
## Notes: Objets, créatures et quêtes du jeu, consultables dans BigiUI. Chargée au premier usage.
## Version: 1.0.0
## Author: BigiUI
## LoadOnDemand: 1
## Dependencies: BIGILUA

Zones.lua
Objets.lua
Creatures.lua
Choses.lua
Quetes.lua
Recettes.lua
Fin.lua
""", encoding="utf-8", newline="\n")
(D / "Fin.lua").write_text("local _, E = ...\nBIGILUA_ENCYCLOPEDIE = E\n", encoding="utf-8", newline="\n")
(D / "LICENCE.txt").write_text("Données de QuestieDB (https://github.com/Questie/QuestieDB), GPL-3, et des tables du client World of Warcraft lues sur wago.tools.\nMises en forme par outils/encyclopedie.py. Relevé : %s.\nBase distribuée sous GPL-3.0-or-later, comme BigiUI. World of Warcraft et ses textes appartiennent à Blizzard Entertainment.\n" % (meta.get("built_at", "")[:10]), encoding="utf-8", newline="\n")
print("total", round(total / 1e6, 2), "Mo")
