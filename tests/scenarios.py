# Les plans filmés. Chaque plan : une préparation (hors caméra) puis des étapes (Lua, secondes filmées après).
# Outils Lua : GLISSE(x, y, s) souris (origine en bas à gauche, 1920 x 1080), CLIQUE([bouton]), APPUIE(), RELACHE(), MOLETTE(sens), TOUCHE(k), SUR(cadre[, s]) glisse au centre d'un cadre.
OUTILS = """
TOUCHE = function(k) local b = _G[TOUCHES[k] or ''] if b then b.scripts.OnClick(b) else error('touche ' .. k .. ' non reliée') end end
SUR = function(f, s) local x, y = f:GetCenter() local e = f:GetEffectiveScale() GLISSE(x * e, y * e, s or .5) end
FERME = function(k) _G['BIGILUAFen_' .. k]:Hide() end
"""
COMBAT = """
INCANTES = {} VIE = 5000 GROUPE = { party1 = { 'Kharzog', 4800, 'WARRIOR', vise = true }, party2 = { 'Lunécume', 2900, 'PRIEST' }, party3 = { 'Rokhan', 3600, 'HUNTER' } }
VIES.target = 5000 PLAQUE.w, PLAQUE.h = 110, 30 PLAQUE:SetPoint('CENTER', UIParent, 'CENTER', 140, 150)
EV('GROUP_ROSTER_UPDATE') EV('ACTIONBAR_SLOT_CHANGED') AVANCE(1)
FRAPPE = function(v) VIES.target = v EV('UNIT_HEALTH', 'target') end
SUBIT = function(v) VIE = v EV('UNIT_HEALTH', 'player') end
"""
PLANS = {
    "personnage": ("", [("", .4), ("TOUCHE('C')", 1.6), ("GLISSE(880, 700, .5)", .8), ("GLISSE(840, 480, .8)", 1), ("GLISSE(1300, 760, .4) EV('PLAYER_EQUIPMENT_CHANGED', 5, false)", 1.2), ("NS.fenetres.perso.segments.Va(3)", 1.4), ("TOUCHE('P9')", 1.3), ("FERME('grimoire')", .6)]),
    "sacs": ("", [("", .3), ("OpenAllBags()", 1.5), ("GLISSE(1500, 470, .5)", .7), ("GLISSE(1720, 470, .7)", .9), ("GLISSE(1560, 330, .5)", .8), ("CloseAllBags()", .6)]),
    "talents": ("", [("", .3), ("TOUCHE('N')", 1.7), ("SUR((function() for _, f in ipairs(CADRES) do if type(f.n) == 'table' and f.n.ID == 5 then return f end end end)(), .6)", .7), ("CLIQUE()", .6), ("CLIQUE()", .6), ("CLIQUE()", .9), ("GLISSE(640, 420, .5)", .8), ("FERME('talents')", .5)]),
    "grimoire": ("", [("", .3), ("TOUCHE('P9')", 1), ("SUR(NS.fenetres.grimoire.familles.rangs[3], .4)", .5), ("CLIQUE()", 1.3), ("GLISSE(900, 700, .5)", .8), ("GLISSE(1300, 520, .6)", .9), ("FERME('grimoire')", .5)]),
    "journal": ("", [("", .3), ("TOUCHE('L')", 1.7), ("SUR(NS.fenetres.journal.liste.rangs[4], .5)", .7), ("CLIQUE()", 1.6), ("GLISSE(760, 560, .5)", .7), ("FERME('journal')", .5)]),
    "marchand": ("PNJ = 'Aubergiste Kauth'", [("", .3), ("OpenAllBags() EV('MERCHANT_SHOW')", 1.7), ("SUR(NS.fenetres.marchand.liste.rangs[2], .4)", .7), ("SUR(NS.fenetres.marchand.liste.rangs[5], .5)", .7), ("CLIQUE()", 1.2), ("FERME('marchand') CloseAllBags()", .6)]),
    "butin": ("", [("", .3), ("EV('LOOT_OPENED', false)", 1.4), ("SUR(NS.fenetres.butin.liste.rangs[2], .4)", .6), ("CLIQUE()", 1), ("SUR(NS.fenetres.butin.liste.rangs[1], .3)", .4), ("CLIQUE()", 1.1)]),
    "combat": (COMBAT, [("", .3), ("CIBLE, COMBAT = true, true EV('PLAYER_REGEN_DISABLED') EV('PLAYER_TARGET_CHANGED') EV('NAME_PLATE_UNIT_ADDED', 'target') INCANTES.player = 'Éclair de givre' EV('UNIT_SPELLCAST_START', 'player')", 1.1), ("CLIC(BIGILUALame1 or BIGILUAEmplacement1, true) FRAPPE(3600)", .7), ("INCANTES.target = 'Hurlement' EV('UNIT_SPELLCAST_START', 'target') SUBIT(3400)", .6), ("FROID[2] = true EV('ACTIONBAR_UPDATE_COOLDOWN') FRAPPE(1900)", .8), ("SUBIT(1500)", 1), ("INCANTES = {} EV('UNIT_SPELLCAST_STOP', 'player') EV('UNIT_SPELLCAST_STOP', 'target') FRAPPE(250)", .9), ("SUBIT(3900) CIBLE = false COMBAT = false EV('NAME_PLATE_UNIT_REMOVED', 'target') EV('PLAYER_REGEN_ENABLED') EV('PLAYER_TARGET_CHANGED')", .9)]),
    "niveau": ("", [("", .3), ("XP = 88000 EV('PLAYER_XP_UPDATE', 'player')", 1.2), ("NIVEAU, XP = 58, 2000 EV('PLAYER_LEVEL_UP', 58, 40, 60, 0, 0, 1, 1, 1, 1, 1) EV('PLAYER_XP_UPDATE', 'player')", 4)]),
    "lieu": ("", [("", .3), ("ZONE, SOUSZONE = 'Les Tarides', 'La Croisée' EV('ZONE_CHANGED_NEW_AREA')", 4.2)]),
}
