# Usage : python -B tests/test_classes.py [CLASSE]. L'addon chargé avec chacune des neuf classes : ressource, points de combo, totems, familier, postures.
# Sans argument, les classes tournent en même temps.
import sys, os, pathlib, subprocess
ici = pathlib.Path(__file__).resolve().parent
# Classe : ressource de départ, postures.
CLASSES = {"WARRIOR": ("RAGE", 3), "PALADIN": ("MANA", 3), "HUNTER": ("MANA", 2), "ROGUE": ("ENERGY", 1), "PRIEST": ("MANA", 1), "SHAMAN": ("MANA", 1), "MAGE": ("MANA", 0), "WARLOCK": ("MANA", 0), "DRUID": ("MANA", 3)}
RANG = {"MANA": 0, "RAGE": 1, "ENERGY": 3}
if __name__ == "__main__" and len(sys.argv) < 2:
    ps = [subprocess.Popen([sys.executable, "-B", __file__, c], stdout=subprocess.PIPE, stderr=subprocess.STDOUT) for c in CLASSES]
    ko = 0
    for x in ps: print(x.communicate()[0].decode("utf-8", "replace"), end=""); ko += x.returncode != 0
    sys.exit(1 if ko else 0)
sys.path.insert(0, str(ici))
def avant(c):
    r, n = CLASSES[c]
    # Les points de combo sont sur la cible : UnitPower rend zéro, comme le client de Forever.
    return """
CLASSE, RESSOURCE, POINTS, FAMILIER = "%s", { %d, "%s" }, 0, %s
do local avant = UnitClass function UnitClass(u) if u == "player" then return CLASSE, CLASSE end return avant(u) end end
function UnitPowerType(u) if u == "player" then return RESSOURCE[1], RESSOURCE[2] end return 0, "MANA" end
function UnitPower(u, t) if t == Enum.PowerType.ComboPoints then return secret(0) elseif t == Enum.PowerType.Mana then return secret(2400) end return secret(70) end
function UnitPowerMax(u, t) if t == Enum.PowerType.ComboPoints then return 5 elseif t == Enum.PowerType.Mana then return 4000 end return 100 end
function GetComboPoints(u, c) assert(u == "player" and c == "target") return secret(CIBLE and POINTS or 0) end
function GetNumShapeshiftForms() return %d end
function GetPetExperience() return 300, 1000 end
do local avant = UnitExists function UnitExists(u) if u == "pet" then return FAMILIER end return avant(u) end end
MultiCastActionBarFrame = CreateFrame("Frame", "MultiCastActionBarFrame", UIParent) MultiCastActionBarFrame:SetSize(230, 38) MultiCastActionBarFrame:SetPoint("RIGHT", UIParent, "BOTTOM", -28, 128)
""" % (c, RANG[r], r, "true" if c in ("HUNTER", "WARLOCK") else "false", n)
OUTILS = """
MOI = function() for _, f in ipairs(CADRES) do if f.unite == 'player' and f.auras and f.energie and not f.u then return f end end end
PLEINS = function() local n = 0 for _, f in ipairs(CADRES) do if f.parent and f.parent.parent == BIGILUACombo and f.genre == 'StatusBar' and f.maxi and f.w == 42 and f.valeur >= f.maxi then n = n + 1 end end return n end
VU = function() for _, f in ipairs(CADRES) do if f.genre == 'StatusBar' and f.w == 42 and f.parent.parent == BIGILUACombo then return f.parent.alpha end end return 0 end
FRAPPE = function(n) POINTS = n EV('UNIT_POWER_UPDATE', 'player', 'COMBO_POINTS') end
COMBATTRE = function(v) COMBAT, CIBLE = v, v EV(v and 'PLAYER_REGEN_DISABLED' or 'PLAYER_REGEN_ENABLED') EV('PLAYER_TARGET_CHANGED') AVANCE(1) end
"""
if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    import client
    c, ko = sys.argv[1], 0
    rt = client.monte(avant=avant(c)); rt.execute(OUTILS); x = rt.execute
    def ok(nom, v):
        global ko
        if v is not True: ko += 1
        print("ok  " if v is True else "KO  ", c, ":", nom, "" if v is True else v, flush=True)
    ok("lames et cadres en combat", x("COMBATTRE(true) return BIGILUALame1 ~= nil and MOI().alpha > .9 or MOI().alpha"))
    ok("ressource aux couleurs de la classe", x("local f = MOI() return f.energie.alpha == 1 and f.pe.texte ~= ''"))
    n = CLASSES[c][1]
    ok("postures ou formes affichées", x("local n = 0 for i = 1, 10 do local b = _G['BIGILUAStanceButton' .. i] if b and b.shown then n = n + 1 end end return n == GetNumShapeshiftForms() or n"))
    if c in ("ROGUE", "DRUID"):
        if c == "DRUID":
            ok("caster : points de combo cachés", x("return VU() < .02 or VU()"))
            x("RESSOURCE = { 3, 'ENERGY' } EV('UNIT_DISPLAYPOWER', 'player') EV('UPDATE_SHAPESHIFT_FORM') AVANCE(1)")
            ok("en forme de chat : le mana reste affiché", x("for _, f in ipairs(CADRES) do if f.genre == 'StatusBar' and f.w == 226 and f.parent == BIGILUACombo then return f.alpha > .9 and f.t.texte == '2400' or f.alpha .. ' ' .. tostring(f.t.texte) end end return 'absent'"))
        ok("rangée visible en combat", x("return VU() > .9 or VU()"))
        for k in range(1, 6): ok("%d point%s, valeur cachée par le jeu" % (k, "s" if k > 1 else ""), x("FRAPPE(%d) return PLEINS() == %d or PLEINS()" % (k, k)))
        ok("coup de grâce : points vidés", x("FRAPPE(0) return PLEINS() == 0 or PLEINS()"))
        ok("cible quittée : points vidés", x("FRAPPE(3) CIBLE = false EV('PLAYER_TARGET_CHANGED') local n = PLEINS() CIBLE = true EV('PLAYER_TARGET_CHANGED') return n == 0 and PLEINS() == 3 or n .. ' ' .. PLEINS()"))
        ok("lames éteintes : la rangée reste", x("NS.db.modes.lames = 'survol' AVANCE(3) local v = VU() NS.db.modes.lames = nil return v > .9 or v"))
        ok("croix de la manette : mêmes points", x("return NS.PointsCombo() ~= nil and (CLAIR[NS.PointsCombo()] or NS.PointsCombo()) == 3"))
        ok("effacée hors combat", x("COMBATTRE(false) AVANCE(3) return VU() < .02 or VU()"))
        if c == "DRUID": ok("en ours : mana sans points", x("RESSOURCE = { 1, 'RAGE' } EV('UNIT_DISPLAYPOWER', 'player') COMBATTRE(true) return VU() < .02 or VU()"))
    else: ok("pas de points de combo", x("return BIGILUACombo == nil"))
    ok("cible sans mana : pas de « 0 / 0 »", x("local p, m = UnitPower, UnitPowerMax UnitPower = function(u, t) if u == 'target' then return secret(0) end return p(u, t) end UnitPowerMax = function(u, t) if u == 'target' then return secret(0) end return m(u, t) end COMBATTRE(true) local t for _, f in ipairs(CADRES) do if f.unite == 'target' and f.pe then t = f.pe.texte end end UnitPower, UnitPowerMax = p, function(u, t) return secret(m(u, t)) end EV('UNIT_MAXPOWER', 'player') EV('UNIT_POWER_UPDATE', 'player') local v = MOI().pe.texte UnitPowerMax = m return t == '' and v == '70 / 100' or tostring(t) .. ' ' .. tostring(v)"))
    if c == "SHAMAN":
        ok("barre de totems au-dessus des lames", x("local f = MultiCastActionBarFrame if f.parent ~= BIGILUATotems then return 'non placée' end local _, b, _, t = RECT(f) return b >= 128 and t <= 180 or b .. ' ' .. t"))
        ok("remise en place par le jeu en combat : corrigée après", x("local f = MultiCastActionBarFrame f.parent = UIParent EV('EDIT_MODE_LAYOUTS_UPDATED') local a = f.parent == UIParent COMBATTRE(false) return a and f.parent == BIGILUATotems"))
    else: ok("barre de totems laissée au jeu", x("return MultiCastActionBarFrame.parent == UIParent"))
    if c == "HUNTER": ok("munitions : un petit rachat réarme les avis", x("local n GetInventoryItemID = function() return 1 end GetInventoryItemCount = function() return n end local vus = {} local avis = NS.Avis NS.Avis = function(...) vus[#vus + 1] = n return avis(...) end for _, v in ipairs({ 1000, 190, 45, 44, 300, 190, 45, 130, 40 }) do n = v EV('BAG_UPDATE_DELAYED') AVANCE(.3) end NS.Avis = avis return table.concat(vus, ' ') == '190 45 190 45 40' or table.concat(vus, ' ')"))
    if c == "HUNTER": ok("expérience du familier", x("EV('UNIT_PET_EXPERIENCE') for _, f in ipairs(CADRES) do if f.genre == 'StatusBar' and f.parent == BIGILUAUnite_pet and f.w == 152 and f.t then return f.shown and f.t.texte:find('30 %%') ~= nil or tostring(f.t.texte) end end return 'absente'"))
    x("COMBATTRE(false) AVANCE(2)")
    j = [l[9:300] for l in rt.eval("table.concat(BIGILUA_DB.journal, '\\n')").splitlines() if "ERREUR" in l or "BLOQU" in l]
    ok("aucune erreur", not j or " | ".join(j[:4]))
    sys.exit(1 if ko else 0)
